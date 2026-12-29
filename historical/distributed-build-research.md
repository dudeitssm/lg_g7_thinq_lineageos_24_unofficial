# Distributed / remote compilation for the g710ulm LOS 24 build — research findings

Date: 2026-12-21. Research only — nothing implemented, no commits.
Tree inspected: `./source`, branch lineage-24.0 (read-only. A build was running during research).
Web sources cited with access date 2026-12-21. Tree facts are marked "verified in source tree at <path>:<line>".

## Bottom-line recommendation

1. **First, just turn ccache on.** It is already installed and mounted in our image but
   `USE_CCACHE` is never set anywhere (verified: no occurrence in Makefile, build/Dockerfile,
   *.md — see §2). One env var gives warm-cache rebuilds on the current machine for free. It is
   also the prerequisite for every shared-cache option below.
2. **For LAN sharing: ccache remote storage over an NFS export (`CCACHE_REMOTE_STORAGE=file://...`).**
   Works with this tree unmodified (ccache ≥ 4.5, noble ships 4.7.x), no daemons, no new packages,
   no Soong patches. This is the option that matches our actual pain: frequent iterations and
   multi-branch experiments across machines sharing one warm cache. It does NOT make a single cold
   `m bacon` faster — it makes everything after the first build much faster.
3. **For the kernel target (57 min): distcc is the classic fit.** Pure C kbuild, and per-TU
   distribution scales even cold builds. But it needs injection into AOSP's kernel make invocation
   and full trees on workers. Do it only if kernel iteration becomes the bottleneck.
4. **Skip sccache for now.** This tree has zero sccache integration (verified: no match anywhere
   in `build/`). It would ride on the generic `CC_WRAPPER` hook + nsjail workarounds — a hack for a
   C/C++-only gain. Revisit if iteration pain persists: its distributed mode (`sccache-dist`) is the
   only off-the-shelf per-TU option with auth/TLS.
5. **RBE is a dead end** for us: verified in source tree at build/make/core/rbe.mk:17 — "this works
   only with Google's RBE service".

## 1. Options compared

### 1a. ccache, local (what the tree officially supports)
- How it works: ccache wraps clang as a compiler wrapper (`CC_WRAPPER`/`CXX_WRAPPER`), keys each
  compile by content hash (source + flags + compiler content), stores .o results in `CCACHE_DIR`.
  Miss = normal compile + store. Hit = copy result. Stateless CLI, no daemon.
- Coverage: **C/C++ only** (device and host). No Rust, no Java/Kotlin/dexing — those are a large
  share of a modern ROM build's wall time. FOSDEM 2026 AOSP talk reports 96% of *compiler calls*
  cacheable and ~58% faster warm rebuilds (47 min) on their setup
  (https://fosdem.org/2026/events/attachments/KX88W8-aosp-build/slides/266749/why_are_a_jha3ym1.pdf,
  accessed 2026-12-21).
- Worker requirements: none (single machine). ccache ≥ 4.x. The cache grows to tens of GB per product
  (38 GB in the FOSDEM example. maksonlee.com recommends `ccache -M 60G`+).
- Setup complexity: trivial — env vars only. It works on AOSP 15+ with no build-system
  changes (https://www.maksonlee.com/how-to-enable-ccache-in-aosp-15/, accessed 2026-12-21).
- Failure modes: corruption is not really a thing (atomic tmp+rename writes, content keys). The
   worst case is stale hits after odd toolchain swaps — the tree's CCACHE_COMPILERCHECK=content
   re-keys them.

### 1b. ccache remote storage (shared cache over LAN) — RECOMMENDED
- How it works: since before v4.5, ccache queries *remote* backends after the local cache.
  `CCACHE_REMOTE_STORAGE` takes URLs. Those are `file:/dir` (documented as "sharing a cache on an NFS
  directory"), `redis://host`, and `http(s)://` via storage helper. The built-in HTTP is deprecated,
  and `read-only`/`shards` properties exist. A miss on both stores compiles and writes both. A remote
  hit backfills the local cache. No auto-cleanup of remote storage — cron `ccache --trim-dir`
  (https://ccache.dev/manual/4.14.4.html, accessed 2026-12-21). Noble ships ccache 4.7.x, which is sufficient.
- Coverage: same as ccache — C/C++ only.
- Worker requirements: any Linux box that can run our container image + has the source tree (203 GB)
  + ~100 GB cache headroom. The server is an NFS export from one machine (or redis-server). No
  daemons beyond ccache.
- Setup complexity: low — NFS export + one env var + one mount per machine (§3).
- Failure modes: NFS slowness (mitigated: the local dir stays local, only results go remote). An
   untrusted LAN writer can poison the cache (unauthenticated) — restrict exports and firewall. A
   dead server just degrades to local-only builds. Manual recommends same OS version across machines for shared caches
  (system headers) — we're fine since everything runs in the identical container image.

### 1c. sccache (remote cache backends: S3/MinIO, Redis, WebDAV, multi-level chains)
- How it works: ccache-like wrapper with a local server daemon. Remote backends come via env/config
  (`SCCACHE_BUCKET`+`SCCACHE_ENDPOINT` for any S3-compatible endpoint incl. MinIO, `SCCACHE_REDIS_ENDPOINT`,
  webdav, gcs, azure, and multi-level chains like `disk,redis,s3`). Latest release v0.22.0 (2026-12-19)
  (https://github.com/mozilla/sccache, docs/Configuration.md, accessed 2026-12-21).
- Coverage: C/C++ + Rust + CUDA in general — **but Rust support is cargo-centric** (`--emit` required,
   no `-o file`, no stdin. See https://github.com/mozilla/sccache/blob/main/docs/Rust.md, accessed 2026-12-21).
   AOSP invokes rustc via Soong's own `rustc_wrapper` (verified in source tree at build/soong/rust/builder.go:35,120).
   So there is **no Rust caching in our tree regardless of wrapper choice** without patching Soong.
- Worker requirements: same as ccache. Install the current sccache from GitHub releases (noble apt
   is 0.7.7 — too old. See https://packages.ubuntu.com/noble/sccache, accessed 2026-12-21). MinIO or redis on the server.
- Setup complexity: medium. Wrapper integration in this tree is a `CC_WRAPPER` hack (§2) plus an
   nsjail bind-mount workaround (§3). You also own the upgrade path for a binary the tree doesn't
   know.
- Failure modes: same poisoning story (MinIO/redis can be auth'd, better than bare NFS). One
   daemon per machine (fine). If the remote is unreachable, builds fall back to local disk.

### 1d. distcc
- How it works: classic per-TU distribution. The compiler wrapper forwards each `-c` job over the
   LAN to a worker running the same compiler at the same absolute path. Results stream back. This is
   the only simple option that speeds up a *single cold build* linearly with added cores (kernel/make parts).
- Coverage: C/C++ (GCC/clang driver level). No Rust, no Java. Known-weak with complex cross setups.
   Pump mode is needed to avoid double preprocessing.
- Worker requirements: same image **and a full source tree at /src** on every worker. AOSP compile
   commands embed absolute paths (include dirs, sysroots), so the remote compiler must see them.
   Community prior art rsyncs trees (https://github.com/milos85vasic/Distributed-AOSP-Building,
   accessed 2026-12-21). Budget ~203 GB per worker + distcc daemon + masquerade symlinks.
- Status: last release v3.4 (2021-05-11). The repo is quiet but not dead. There was a code push in
   Jul 2026, and an open "New maintainers needed" issue since 2023 (https://github.com/distcc/distcc/releases,
   accessed 2026-12-21). No auth/TLS — trusted-LAN only.
- Setup complexity: high for the ROM build (no in-tree hooks. It would ride on `CC_WRAPPER=distcc`
   with all of distcc's quirks). For the kernel target it is medium, if we can inject `CC="distcc cc"`
   into kbuild.
- Failure modes: a worker dies mid-job → that TU fails and the build stops. A re-run resumes
   (ninja). No retries by design. Unauthenticated.

### 1e. sccache distributed compilation (`sccache-dist`)
- How it works: icecream-style per-TU distribution built into sccache. A scheduler daemon parcels
   compiles to build servers. Toolchains are auto-packaged and shipped once per compiler version.
   Auth is token/JWT, TLS runs via reverse proxy, and execution on workers is bubblewrap-sandboxed.
  (https://github.com/mozilla/sccache/blob/main/docs/DistributedQuickstart.md, accessed 2026-12-21.)
- Coverage: C/C++ and Rust in principle. In our tree only C/C++ would ever be wrapped (§2).
- Worker requirements: **root + bubblewrap ≥ 0.3.0 per worker**, Linux scheduler host, ~1 GB+
  toolchain archive per AOSP clang version, full trees (same path issue as distcc).
- Setup complexity: high. Unverified with AOSP specifically (nsjail-in-ninja interaction, AOSP flag
   soup, per-ABI cross targets are all untested territory).
- Failure modes: scheduler/server death is handled by design (retries on other servers) — better than
  distcc. Auth/TLS mitigate poisoning.

### 1f. Prebuilts/tree on NFS — NOT a solution
Putting `prebuilts/` or the whole tree on shared storage adds metadata latency to every build and
contributes zero CPU. Mentioned only to close the option (task explicitly excludes it).

## 2. What our build tree actually supports (lineage-24.0, verified 2026-12-21)

- **ccache is fully wired for C/C++, Make and Soong:**
  - Make side: `USE_CCACHE` + `CCACHE_EXEC` → sets `CC_WRAPPER`/`CXX_WRAPPER` to ccache plus
    `CCACHE_COMPILERCHECK=content`, `CCACHE_SLOPPINESS=time_macros,include_file_mtime,file_macro`,
    `CCACHE_BASEDIR=/`, `CCACHE_CPP2=true` — verified in source tree at build/make/core/ccache.mk:31-59.
  - Soong side: the compile rule prepends `${config.CcWrapper}` (= the `CC_WRAPPER` env var) to every
    clang `-c` invocation — verified in source tree at build/soong/cc/builder.go:56,
    build/soong/cc/config/global.go:581-586. Make exports `CC_WRAPPER`, `CXX_WRAPPER` and all `CCACHE_*`
    vars into Kati/Ninja — verified in source tree at build/soong/ui/build/dumpvars.go:271-283, ninja.go:315-320.
  - Soong also adds `-Wno-unused-command-line-argument` when `USE_CCACHE` is true — verified in source
    tree at build/soong/cc/config/global.go:487-491.
- **Env vars the tree honors:** `USE_CCACHE`, `CCACHE_EXEC`, `CCACHE_DIR`, `CCACHE_COMPILERCHECK`,
  `CCACHE_SLOPPINESS`, `CCACHE_BASEDIR`, `CCACHE_CPP2`, and `CC_WRAPPER`/`CXX_WRAPPER` (generic hook —
  usable with *any* wrapper, e.g. sccache/distcc, without touching the tree).
- **No sccache anywhere:** `grep -rIn sccache build/` → zero matches. No icecream/icecc either.
- **No distcc integration** (only a doc mention, build/soong/docs/best_practices.md:17).
- **RBE exists but is Google-only** — verified in source tree at build/make/core/rbe.mk:17.
- **Rust is not cacheable by anything off-the-shelf in this tree:** rustc runs through Soong's own
   `rustc_wrapper` host tool (verified in source tree at build/soong/rust/builder.go:35,120). There are zero ccache/sccache references in build/soong/rust/.

- **nsjail sandboxing is ON by default** for soong/kati/ninja on Linux (verified in source tree at
   build/soong/ui/build/sandbox_linux.go:42-48. There is a graceful fallback if nsjail fails, :145).
   It bind-mounts the ccache dir automatically via `ccache -k cache_dir` (:354-359). Consequence: a
   non-ccache wrapper (sccache) whose cache lives outside `/tmp` is invisible inside the sandbox. The
   workaround is a patch (`ANDROID_NSJAIL_EXTRA_BINDS`, maksonlee.com article above). Note that /tmp
   is always bound RW.
- **Kernel target:** plain 4.9.337 kbuild C tree at kernel/lge/sdm845, no ccache/distcc hooks in
  scripts/ (`TARGET_KERNEL_CONFIG=lineageos_judyln_defconfig` — verified in source tree at
  device/lge/judyln-common/BoardConfigCommon.mk:28). distcc applies via `CC="distcc cc"` if we can pass
  it through AOSP's kernel make invocation (verify at setup time).
- **Our pipeline today:** Dockerfile installs ccache and sets `CCACHE_DIR=/srv/ccache`, `CCACHE_EXEC=/usr/bin/ccache`
  (build/Dockerfile:22-23,26). The Makefile mounts `./ccache` → `/srv/ccache` (Makefile:18,30). But
  `USE_CCACHE` is set nowhere, so **ccache is currently inert**.

## 3. Concrete setup plan per option (our pipeline: podman image g7los24-build, Makefile `kernel`/`rom`)

### Option A — local ccache (do this first, ~5 min)
- build/Dockerfile: add `USE_CCACHE=1` and `CCACHE_MAXSIZE=100G` to the existing ENV block.
- No Makefile change needed (`./ccache` mount already exists). Rebuild image once per machine.
- Verify: run a target, then `podman run --rm -v $(CCACHE):/srv/ccache $IMAGE ccache -s`. Then
   touch a file and re-run — expect direct hits.

### Option B — shared ccache remote storage over NFS (recommended LAN step)
- Server box (e.g. the Ryzen machine): export `/srv/g7ccache` via NFS to the LAN subnet
  (/etc/exports, `systemctl enable --now nfs-server`), ≥100 GB free. Run cron `ccache --trim-dir /srv/g7ccache`.
- build/Dockerfile: add `CCACHE_REMOTE_STORAGE=file:///srv/nfs-g7ccache` to ENV.
- Makefile: extend RUN/RUN_TTY with `-v /mnt/nfs-g7ccache:/srv/nfs-g7ccache` (mount the export on each
  host at /mnt/nfs-g7ccache). Keep local `/srv/ccache` as-is (stats + backfill).
- Every machine: same image, Option A env, NFS mount. Done — no daemons, no per-machine tuning.
- If you'd rather not run NFS: redis-server on the server box + `CCACHE_REMOTE_STORAGE=redis://<ip>`
  (needs the ccache-storage-redis helper. Verify availability for noble) or MinIO + sccache (Option C).

### Option C — sccache remote cache (alternative to B, with more moving parts)
- build/Dockerfile: fetch the current sccache musl binary from GitHub releases into /usr/local/bin
   (noble apt is too old). Set ENV `SCCACHE_DIR=/tmp/sccache` (inside the always-bound /tmp — nsjail
   workaround) or `/srv/sccache` + ANDROID_NSJAIL_EXTRA_BINDS patch. Set `SCCACHE_CACHE_SIZE=100G`. For
   the remote, run MinIO on the server box → `SCCACHE_BUCKET`, `SCCACHE_ENDPOINT=http://<ip>:9000`, access keys.
- Makefile/Dockerfile: set `CC_WRAPPER=/usr/local/bin/sccache` (the tree's generic hook. The
   `ifndef CC_WRAPPER` guard in ccache.mk means it won't fight us). Leave USE_CCACHE unset or set — harmless.
- Rust stays uncached either way in this tree (§2).

### Option D — distcc for the kernel target (optional, later)
- Workers: run the same image persistently with a full /src tree. Run the `distccd` daemon on the
   LAN IP. Use `update-distcc-symlinks` for the AOSP clang prebuilts paths.
- Injection: pass `CC="distcc <clang>"` into the kbuild invocation for `m bootimage dtboimage`
   (verify how AOSP's kernel rule sets CC. We may need a small local patch — mark it in HANDOFF.md).
   ROM-wide distcc via `CC_WRAPPER=distcc` is not recommended (pump mode, masquerades, no auth,
   untested with Soong flag soup).

### Option E — sccache-dist (park)
Scheduler on one box + root/bwrap build servers per worker + toolchain archives for the AOSP clang
prebuilts. Only revisit if we need true cross-machine parallelism of a single cold build AND accept
maintaining an experimental stack. Same CC_WRAPPER integration as Option C plus `[dist]` client config.

## 4. Expected speedup (FX-8120 8c baseline: ~9.5 h cold bacon, kernel 57 min)

Baseline split (estimate, not measured). S ≈ 1.5 h is the serial/non-parallel tail (dexing, image
packaging, large links, Java/Kotlin — never parallelizable across machines). P ≈ 8 h is parallel
native/C++ work.

**Option A/B (shared cache) — no parallel speedup of one cold build. The win is everything after:**
- First full build per machine: unchanged (~9.5 h). Two machines building simultaneously do NOT help
   each other much on pass 1 (they race the same TUs). They produce two ROMs in ~9.5 h and leave a warm cache.
- Warm full rebuild (clean out/, same tree): cited data points say ~40–58% off the parallel part →
  expect ≈ 4.5–6 h instead of 9.5 h.
- Iterations (your actual workflow): small changes recompile only touched TUs + dependents. With a
   warm shared cache, branch switches, revert experiments and "rebuild after clean-src" drop from hours
   to minutes. A second machine building a different branch shares hits with yours — that's the real LAN win.

**Option D/E (per-TU distribution) — only if it actually works. Ideal model T(W) = S + P·8/(8+W), W = added cores:**

| Added worker cores | Ideal full-ROM time | Realistic (η≈0.85, overhead) |
|---|---|---|
| 0 (today)          | 9.5 h               | 9.5 h                        |
| +8                 | 5.5 h               | ~5.5–6.5 h                   |
| +16                | 4.2 h               | ~4.5–5.5 h                   |
| +24                | 3.5 h               | ~4 h                         |
| +32                | 3.1 h               | ~3.5 h                       |

- Marginal gain per additional 8-core worker: −4.0 h, then −1.3 h, −0.67 h, −0.4 h ... each doubling of
   worker cores roughly halves the *remaining* parallel time. The serial floor (~1.5–2 h) is the hard
   limit. Newer-CPU workers (clang per-core beats FX-8120 by 2–4×) make these lower bounds.
- Kernel via distcc: 57 min → ≈ 30–33 min with +8 cores, ≈ 22–25 min with +16 (kbuild has serial
   steps. η≈0.8).

## 5. Caveats

- **Toolchain matching:** all machines run the same image + tree SHA. Prebuilts/clang is pinned
   in-tree, so identical checkouts ⇒ identical compilers. Ccache keys include compiler content
   (CCACHE_COMPILERCHECK=content), so toolchain changes re-key automatically. Host distro differences
  don't matter for target compiles (everything runs in the container).
- **Cross-branch cache:** content-hashed keys make branch switching safe (different SHAs ⇒ different
  keys). Don't expect hits across *different AOSP releases* — just wasted space, not corruption.
- **Security of the shared cache:** ccache file:/redis backends are unauthenticated — anyone who can
  reach the export/port can write poisoned .o entries into your ROM. Restrict NFS exports to the build
  hosts' IPs, firewall the ports, or use an auth'd backend (MinIO keys / sccache-dist tokens).
- **Worker dies mid-build:** re-run `m` — ninja/make resume from the failed TU. Ccache/sccache entries
   are written atomically (tmp+rename), so a dead worker can't corrupt the shared cache. Sccache-dist
   retries on other servers by design. Distcc just fails the job.
- **Never run two builds against one out/ on different machines** (ninja locks, corruption). Each
  machine keeps its own tree + out/, shares only the cache.
- **NFS hygiene:** keep `CCACHE_DIR` local (stats/tmp live there). Use the remote-storage backend
   rather than putting the whole cache dir on NFS (ccache manual's explicit recommendation). Same
  container image everywhere also satisfies the manual's "same OS version" advice for shared caches.
- **nsjail:** determine whether sandboxing is active in our container. The log line "Build
   sandboxing disabled due to nsjail error" means inactive. Fedora's unprivileged-userns AppArmor
   profile can block it. Ccache is handled by the tree. Sccache needs the /tmp or patch workaround.

## Sources (all accessed 2026-12-21)

- ccache manual 4.14.4 (remote_storage, file/redis backends, NFS guidance, trim-dir, distcc prefix): https://ccache.dev/manual/4.14.4.html
- ccache releases v4.5.1–v4.14.4 (feature dating): https://github.com/ccache/ccache/releases
- Enable ccache in AOSP 15 + nsjail/AppArmor notes: https://www.maksonlee.com/how-to-enable-ccache-in-aosp-15/
- FOSDEM 2026 "AOSP build" talk (ccache coverage/speedup numbers): https://fosdem.org/2026/events/attachments/KX88W8-aosp-build/slides/266749/why_are_a_jha3ym1.pdf
- sccache repo, config/backends: https://github.com/mozilla/sccache (docs/Configuration.md)
- sccache distributed compilation quickstart: https://github.com/mozilla/sccache/blob/main/docs/DistributedQuickstart.md
- sccache Rust caveats: https://github.com/mozilla/sccache/blob/main/docs/Rust.md
- distcc releases/status: https://github.com/distcc/distcc/releases
- Community distcc+sccache+Redis AOSP build (prior art, unverified by us): https://github.com/milos85vasic/Distributed-AOSP-Building
- Ubuntu noble package versions: https://packages.ubuntu.com/noble/sccache (0.7.7), ccache 4.7.x via apt-cache policy
