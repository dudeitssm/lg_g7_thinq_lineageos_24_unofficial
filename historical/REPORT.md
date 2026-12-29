# REPORT — LineageOS 24 availability for the LG G7 ThinQ (g710ulm)

**Date of research:** 2026-12-19 (all sources accessed this date).
**Device:** LG G7 ThinQ, LM-G710ULM / LM-G710VMX — codename `g710ulm` (inferred from the build
the user has flashed: `lineage-22.2-20260214-nightly-g710ulm`).
**Question:** Is there an official or unofficial LineageOS 24.xx build for this phone?

---

## 1. Bottom line

**No.** As of 2026-12-19 no LineageOS 24 (Android 17) build exists for any LG G7 ThinQ codename,
official or unofficial. The same is true for LOS 23 (Android 16). The codenames are `g710ulm`,
`judyln`, and `g710n`.

The newest LineageOS the G7 receives is **official LineageOS 22.2 (Android 15)**, which is also what
the user already runs. The user's build (nightly of 2026-02-14) is ~10 months old. The current
official nightly is `lineage-22.2-20261212-nightly-g710ulm-signed.zip` [S3]. An in-place, no-wipe
update within 22.2 is straightforward [S5].

For context: LOS 24 does exist for *other* LG devices. It is official for the V60 (SM8250) [S12].
Fresh community ports exist for the V35 (SDM845, same SoC family as the G7) and the V30 [S9][S10].
So an Android 17 G7 port is technically plausible, but it does not exist yet.

## 2. Device identification and build mapping

The LG G7 ThinQ has three LineageOS codenames. Builds are **not** interchangeable:

| Codename | Models | Stock firmware lineage | Notes |
|---|---|---|---|
| `g710ulm` | LM-G710ULM, LM-G710VMX | Stuck at Android 9 (never got A10) | **The user's variant** (per build filename) [S1][S7] |
| `judyln` | G710AWM/EM/EMW, G7+ ThinQ | Reached Android 10 | Needs ≥30d-class firmware for in-call audio [S7] |
| `g710n` | Korean G7 | — | Separate tree |

Source: XDA official thread (codename split) [S7]. Also the wiki device pages [S1][S2].

Hardware facts relevant to porting: SDM845 (Snapdragon 845), arm64, kernel 4.9
(`LineageOS/android_kernel_lge_sdm845`). The device has A/B partitions with **no dedicated recovery
partition**. Recovery is the `boot.img`, installed by `dd` to `/dev/block/bootdevice/by-name/boot_a|b`.
`dtbo.img` must also be dd'd [S1][S2][S4]. No official bootloader-unlock method exists for this
phone. Only unofficial firehose/EDL methods work (G710TM excluded) [S1][S19].

## 3. Official LineageOS support status (verified, not just wiki prose)

- Wiki device page: "Current version **22.2 (Android 15)**", previously supported 21 (A14),
  22.1 (A15). The maintainer is `lifehackerhansol` [S1].
- Machine-readable wiki metadata: `current_branch: 22.2`, `versions: [21, 22.1, 22.2]`,
  `is_ab_device: true`, `install_method: dd`, and a pre-install requirement of **Android 9 stock
  firmware** (`needs_specific_android_fw`) [S2].
- Upstream device tree branches (GitHub API, checked live): `LineageOS/android_device_lge_g710ulm`
  has exactly `lineage-21`, `lineage-22.1`, `lineage-22.2`. Same for `android_device_lge_judyln`.
  **No lineage-23/24 branch exists upstream** [S16].
- Official download site lists only 22.2 nightlies (latest: 2026-12-12, weekly cadence) [S3].
  Same for `judyln` (latest 2026-12-06) [S17].
- The microG CI project's build-status issue lists `g710ulm`, `judyln`, `g710n` among the
  "22.2 devices" — consistent with no newer branch [S18]. (microG also publishes 22.2-based
  g710ulm builds as an alternative flavor: https://download.lineage.microg.org/g710ulm/)

**Conclusion:** official support for the G7 tops out at LineageOS 22.2 / Android 15. The wiki's
own "upgrade" example ("e.g. lineage-20 -> lineage-22.2") reflects 22.2 as the ceiling [S1].

## 4. Exhaustive search for unofficial LOS 23/24 builds (G7)

Method: live fetch of the XDA G7 ROMs forum thread list. GitHub repository search for `g710ulm`
(3 hits, all pre-existing official/vendor trees) and `judyln`. The 37 judyln hits are old unofficial
ROMs 2019–2025: LameMonster82 LOS 17.1, J0SH1X WIP LOS 18.1, ResurrectionRemix, TWRP/OrangeFox
trees, KernelSU kernel builders. **None of them is on lineage-23/24.** LineageOS issue-tracker search
(results are dominated by the codename table embedded in every issue template). No genuine G7 +
LOS 23/24 bug or feature request exists [S6][S15].

- XDA "LG G7 ThinQ ROMs, Kernels, Recoveries" forum full thread list (fetched 2026-12-19). The
  newest Android available on the G7 in that forum is **crDroid v12.7 = Android 16 QPR2**
  (unofficial, Nov 2025, `judyln`-flavored) [S8][S13]. No LineageOS 23 or 24 thread for any G7
  variant exists in the forum.
- The active official G7 thread ([S7]) still points at wiki + download.lineageos.org (i.e. 22.2).

**Conclusion: no unofficial LOS 23/24 build for g710ulm/judyln/g710n exists as of 2026-12-19.**

## 5. What DOES exist: LOS 24 on other LG devices (feasibility evidence)

| Device | Codename / SoC | Build | Status & source |
|---|---|---|---|
| LG V35 ThinQ | `judyp`, SDM845 | **LOS 24.0 (A17), first public build 2026-12-12** | Unofficial, by XDA user *sonseh*. Only the Korean LM-V350N is tested. Repo: https://github.com/sonseh/lg-v35-judyp-lineage [S9][S10] |
| LG V30 | `joan`, SDM845 | **LOS 24.0 (A17), experimental, mainline Linux kernel** | Unofficial, by *kernel86-64*. Device tree: https://github.com/kernel86-64/android_device_lge_joan [S11] |
| LG V60 ThinQ | `timelm`, SM8250 | **LOS 24.0 — official** (`versions: [22.2, 23.0, 23.2, 24.0]`, maintainer pnguyen879) | Official builds + XDA thread (opened 2025-02-17) [S12][S14] |
| LG G8 ThinQ | `alphaplus`, SM8150 | AOSP/LOS-based Android 17, **untested standalone** | Unofficial, Dec 2026 [S20] |

Details of the V35 port (most relevant — same SoC family as the G7) [S9][S10]:
- Kernel: LG SDM845 kernel **4.9.337 with backports** for Android 17: `MADV_WIPEONFORK`, the
  `F_SEAL_FUTURE_WRITE` memfd seal, EROFS + LZ4 1.7.3 (needed for the Google Play services APEX).
- Framework: Connectivity/DnsResolver/netd adapted to run **without eBPF** (kernel 4.9 lacks the
  BPF features A17 wants). The session keyring is restored in system/core and vold for file
  encryption. A17 HALs + SELinux policy are adapted to kernel 4.9.
- Build type userdebug, signed with public AOSP test-keys. Known gaps: no VoLTE (no IMS service).
  The GPS fix is untested outdoors. Per-app data usage/limits may not work (eBPF). Play Integrity /
  hardware-key attestation will fail. There is no thermal HAL (LG's stock thermal-engine handles
  throttling).
- Install path mirrors official 22.2: sideload in LineageOS Recovery, format data on first boot.
  The release ships its own 24.0 `boot.img` recovery + SHA-256 manifest. The Updater "install local
  update" is tested to preserve data/GApps.

**Feasibility read:** the G7 (`g710ulm`) shares the `android_kernel_lge_sdm845` kernel tree and
much of the `sdm845-common` vendor base with the V35. So a g710ulm port would largely reuse sonseh's
patch set. The deltas are the device tree (`android_device_lge_g710ulm`), display/camera/audio
config, and A9-blob extraction (g710ulm vendor blobs come from Android 9 stock, older than the
V35's). Effort: realistically a multi-week project for an experienced builder. The bricking risk is
nonzero given the unofficial bootloader-unlock path.

## 6. Practical options for the user (ranked)

1. **Update within official 22.2** (recommended, low risk): sideload
   `lineage-22.2-20261212-nightly-g710ulm-signed.zip` via recovery — no wipe. If GApps are
   installed, re-sideload the matching MindTheGapps 15 arm64 package before first boot [S3][S5].
   This brings ~10 months of security patches.
2. **Ask for it:** open a device-request issue on https://github.com/LineageOS/issues requesting
   `lineage-24` support for g710ulm/judyln (none exists. The template's codename table already lists
   all three G7 codenames). Also ask in sonseh's V35 thread whether a G7 port is planned.
   Watch https://github.com/sonseh/lg-v35-judyp-lineage releases — he ports other legacy devices
   regularly (Fire HD 8, Fire 7, Galaxy S2, Mi 9, Xiaomi Pad 6).
3. **Self-port** (advanced): start from the V35 patch set + pinned manifest [S10]. Build against
   `lineage-24.0`. Extract g710ulm blobs from Android 9 stock per the wiki build page [S6]. Expect to
   re-derive display/audio/camera quirks. Kernel 4.9 eBPF limitations apply as in §5.
4. **Newer Android without LineageOS:** crDroid v12.7 (A16 QPR2) is the newest unofficial ROM on
   the G7 forum. But it is not LineageOS, and it targets `judyln` with its own bug reports
   (e.g. speaker audio routing) [S8][S13]. Only worth considering if "newer Android" matters more
   than "LineageOS".

## 7. Flashing procedure reference (official 22.2)

**Same-version update (user's case):** `adb reboot sideload` → `adb sideload <zip>`. Optionally
re-sideload the GApps add-on before first boot. Then reboot. The Updater app does **not** support
cross-version upgrades [S5].

**Clean install from stock (only if ever needed)** [S4]:
1. Stock must be **Android 9** (latest security update of A9). Sign out of the Google accounts (FRP).
2. Push `dtbo.img`, then in `adb shell` as root: `dd` to `dtbo_a` and `dtbo_b`.
3. Push `boot.img` (LineageOS recovery). Run `dd` to `boot_a`/`boot_b`. Then run `reboot recovery`.
4. Sideload `copy-partitions-20261011-signed.zip` (A/B partition copy), reboot to recovery.
5. Factory reset → format data. Sideload the LineageOS zip. Optionally sideload GApps (arm64)
   **before** first boot. Then reboot.

Recovery entry: power off, hold Vol-Down + Power until LG logo, release Power for a second, hold
again [S1]. Bootloader mode: power off, hold Vol-Up, plug USB [S1].

## 8. Known quirks on official G7 builds (carry over to any LOS 24 port)

- **IMS/VoLTE/VoWiFi broken** — listed as a known quirk for g710ulm and in the XDA thread
  ("likely won't be fixed") [S1][S2][S7]. The V35 A17 port has the same gap (no IMS service app) [S9].
- **Device Integrity / Play Integrity** — hardware key attestation fails on these devices [S1].
- Kernel 4.9 eBPF limitations (per-app data usage/limits/firewall) on any Android 17 build [S9].

## 2026-12-20 — Reference study: native containers (Docker/Podman) on Android [S22]

User goal: run Podman (preferred) or Docker inside the ROM. Custom kernel flags will be added at
the next kernel recompile. The gist itself is cited as [S22] below (we no longer keep a local
verbatim copy).

Condensed findings from [S22] (FreddieOliveira, 2021 — pre-dates our tree but mechanism still valid):

- Containers run natively on Android (no VM/chroot), given a rooted device, a recompiled kernel
  with container features enabled, and the docker/podman userland.
- Kernel verification workflow: moby `contrib/check-config.sh` against the built kernel. Enable its
  "Generally Necessary" + "Network Drivers" items plus overlay2 storage support.
- **cgroups**: Android mounts cgroups in non-standard locations. A wrapper script must mount a tmpfs
  at `/sys/fs/cgroup`. It also mounts the v1 controllers (blkio cpu cpuacct cpuset devices freezer
  memory pids schedtune) + cgroup2 before starting the daemon. The kernel must therefore enable those
  v1 controllers
  (CGROUP_SCHED, MEMCG, BLK_DEV_IO_CONTEXT, DEVICE_CGROUP, CGROUP_PIDS, CPUSETS, FREEZER_CGROUP).
- **overlay2 storage**: works only if overlayfs is enabled. The storage root must NOT live under
  /data/data (mount options/FBE break overlay there). Use a dedicated path such as /data/docker.
- **Networking**: bridge driver needs manual iptables/route fixups on Android (`ip route add default
  via <gw> dev wlan0` + `ip rule add from all lookup main pref 30500`, re-applied per network).
  Host networking works out of the box with `--net=host`.
- **FBE caveat**: files under filesystem-encrypted paths appear as random names inside containers
  ("Required key not available"). The workaround is touching/cat-ing them from a host process first.
  This is an Android FBE property, not fixable by kernel flags.
- **xt_qtaguid.c segfault bug** (null-deref in QTagUId traffic accounting when containers run. The
  gist patches it): VERIFIED NOT PRESENT in our kernel tree. `net/netfilter/xt_qtaguid.c` does not
  exist in kernel/lge/sdm845, and no QTAGUID config exists in either defconfig. No patch is needed
  for us.
- Termux root-repo now ships prebuilt docker (`pkg install root-repo && pkg install docker`) —
  relevant if we ever want userland-only testing without rebuilding the whole suite.

Our kernel audit (2026-12-20) against `lineageos_judyln_defconfig` + base defconfig: ALREADY ON =
NAMESPACES, MEMCG, OVERLAY_FS(=y), ZRAM, BPF_SYSCALL, CGROUP_BPF, SECCOMP. OFF (candidates per
[S22] + podman requirements) = USER_NS, NET_NS/MNT_NS/PID_NS/UTS_NS/IPC_NS, FUSE, CGROUP_SCHED,
FAIR_GROUP_SCHED, BLK_DEV_IO_CONTEXT, plus remaining v1 controllers. Final list pending the web
research task. The flags will be injected via `KERNEL_CONFIG_OVERRIDE` / `KERNEL_CONFIG_OVERRIDE_FILES`
in kernel/lge/sdm845/AndroidKernel.mk (final list in the 2026-12-28 entry below).

## 2026-12-22 — First flash SUCCESS (Phase 6): LOS 24 boots on the first try

User flashed our build from LOS 22.2. **First boot succeeded (~3 min), no iteration needed.**
Artifacts used (convenience copies at repo root, gitignored): `lineage-24.0-20261221-UNOFFICIAL-g710ulm.zip`
(1,053,209,021 B), `boot.img` (67,108,864 B), `dtbo.img` (8,388,608 B).

### Verified flash procedure (as executed by the user)

Prereqs: unlocked bootloader. LOS 22.2 + its LineageOS recovery already installed. Adb working on
the PC with USB debugging enabled. The three artifacts staged.

1. Boot into LineageOS recovery (the existing LOS 22 recovery). Power off, hold Vol Down + Power
   until the LG logo appears. Release Power for a second, then press it again. Recovery comes up.
2. Factory reset from recovery (Factory Reset → Format data / factory reset, then choose Yes). Wipes user
   data — required before first boot of the new major version (FBE key migration). Back up anything
   important beforehand.
3. Push the images: `adb push boot.img /sdcard/` and `adb push dtbo.img /sdcard/`.
4. Open a root shell: `adb shell` — recovery's adb shell is already root. No su/Magisk needed.
5. Write dtbo to both A/B slots:
   - `dd if=/sdcard/dtbo.img of=/dev/block/bootdevice/by-name/dtbo_a`
   - `dd if=/sdcard/dtbo.img of=/dev/block/bootdevice/by-name/dtbo_b`
6. Write boot (kernel + our recovery) to both slots:
   - `dd if=/sdcard/boot.img of=/dev/block/bootdevice/by-name/boot_a`
   - `dd if=/sdcard/boot.img of=/dev/block/bootdevice/by-name/boot_b`
7. Sideload the ROM zip from recovery (Apply update → Apply from ADB. On the PC:
   `adb sideload lineage-24.0-20261221-UNOFFICIAL-g710ulm.zip`).
8. "Signature verification failed — continue?" → **Yes**. Expected, not an error. The zip is signed
   with our build keys, not LineageOS's official release key. And the sideload ran from the old LOS
   22 recovery, which performs that check. Superseded (2026-12-27): "our build keys" were in
   fact the public AOSP test keys — see the signing investigation entry below.
9. Reboot system → boots into LineageOS 24 in ~3 minutes.

### Notes
- Both slots were written because A/B can boot from either one. The old recovery's installer
  applied the A/B payload. It also set the slot-switch flag, so the reboot landed on the new slot
  running our boot image.
- Alternative (also valid per the official guide): after step 6, restart into OUR new recovery first —
  then the zip verifies cleanly with no signature prompt. Not required in practice.
- The factory reset before first boot is what makes the A15→A17 FBE migration clean. Skipping it
  risks a bootloop on first boot.
- No add-ons were sideloaded in this flash. If GApps were in use under LOS 22, they are gone after
  the factory reset — an Android 17 arm64 package would need re-sideloading if wanted.

## 2026-12-25 — Kernel decision: why we build on sonseh's kernel as-is

The user asked whether we use sonseh's kernel as-is or only his patches, and why not the kernel that
official LineageOS 22.2 ships. This entry answers it for future readers.

Decision: we build on sonseh's final kernel tree (release `24.0-20261212`, installed by
`make kernel-import`). We do not fork `LineageOS/android_kernel_lge_sdm845`. We do not use the
lineage-22.2-branch kernel. The tree stays unmodified. Our only planned local change is the container
kernel flags (entry 2026-12-20. Final gap list in the 2026-12-28 entry. Task tracked in HANDOFF.md).

Why this was the sensible option:

- The target is LOS 24 / Android 17. Official G7 support ends at 22.2 (§3, [S3][S18]).
- Both options are the same kernel family. LG ships one SDM845 kernel (4.9.337) in
  `android_kernel_lge_sdm845` for all its SDM845 phones. The difference between the 22.2-branch tree
  and sonseh's tree is content, not lineage.
- sonseh's tree adds the Android 17 backports. They cover `MADV_WIPEONFORK`, the `F_SEAL_FUTURE_WRITE`
  memfd seal, and EROFS + LZ4 for the Play services APEX (§5, [S9][S10]). PORTING_PLAN.md also lists
  cpuset v2 mount flags, SELinux xperm handling, module signing (BoringSSL/CMS), and Clang build fixes.
- Android 17 needs those backports. sonseh also adapted the framework (Connectivity/DnsResolver/netd)
  to run without eBPF, because kernel 4.9 lacks the BPF features A17 wants (§5).
- sonseh already did this work for the V35 ThinQ (`judyp`). The G7 shares the kernel tree and most of
  the `sdm845-common` base with it. Our feasibility read (§5) therefore expected no G7-specific
  kernel work.
  PORTING_PLAN.md holds the decision line: "No fork needed — use sonseh's kernel tarball directly."
- Using the 22.2-branch kernel would have meant dropping A17 or redoing his backport work ourselves.
  That is the multi-week effort this plan exists to avoid.

Provenance (done before we trusted the tarball): his sources zip holds exactly 16 kernel patches
(94 files across 13 dirs). All added lines of the series are present in the imported snapshot, except
9 DEBUG lines that patch 0016 reverts. His patches/README.txt documents that exception. The full
session record lived in the pre-release HANDOFF.md, deleted 2026-12-27 with its unique findings
folded into this report.

Relevance to the pending calls test: none of the listed backports touch the telephony/modem driver
path. They are mm, filesystem, cgroup/sched, SELinux, and build-system changes. The modem firmware
itself never comes from our ROM or kernel. It stays stock on the device (Phase 7, HANDOFF.md).

## 2026-12-25 — Kernel rearchitecture: org base + sonseh's published patch series

Supersedes the entry above ("Kernel decision: why we build on sonseh's kernel as-is"). We retired the tarball path. We now build on the official `LineageOS/android_kernel_lge_sdm845` lineage-22.2 base commit 16c83a1f965b45dc6707a5d5afdb0904b419aff2 with sonseh's published 16-patch series applied on top. We host the series in `build/patches/kernel_lge_sdm845/`. `make apply-patches` replays it.

Why the switch was safe: Phase 1 proved that org base + the 16 patches reproduce his pre-patched snapshot byte-for-byte. The run produced zero fuzz and zero rejects, with clean content+mode diffs. The full session record lived in the pre-release HANDOFF.md (deleted 2026-12-27). Its unique
findings were folded into this report (see the 2026-12-27 release doc pass entry).
The two paths feed the build identical on-disk trees.

What changed: `make kernel-import` is gone. `make fetch-assets` and `make verify-assets` are gone too. The build now needs no external download at all. sonseh's release remains the provenance source, cited with checksums in `build/patches/kernel_lge_sdm845/README.md`. The gain is auditability: a finite published patch series on top of a widely-reviewed upstream base, instead of one person's opaque snapshot.

Validation run (this box, FX-8120): make image → sync → apply-patches → kernel, gated by the exact boot.img/dtbo.img size checkpoints. Status: PASSED 2026-12-26 (see the entry below).

## 2026-12-26 — Kernel rearchitecture validation run PASSED (FX-8120)

Closes the "in progress" status in the entry above. `make kernel` passed on the fourth attempt. Attempts 1–3 (2026-12-25) died in soong's BP analysis with exit 137. That was OOM: measured peak demand ~100 GB against this box's 94 GB ceiling (62 GB RAM + 32 GB swap). The user freed RAM by unloading a locally loaded model. The fourth attempt then passed with default settings (no ENV_EXTRA, no MAKE_JOBS): ninja 51m42.41s (11799 steps at 3.80/s), "build completed successfully (55:56)". Gate exact: boot.img 67,108,864 B and dtbo.img 8,388,608 B.

This is the first green kernel build through the rearchitected org-base path (kernel as the 13th apply-patches project). Next milestone: `make rom`, box at the user's choice. Note for release staging: the i9-9900T pinned-path ROM (lineage-24.0-20261225) predates the rearchitecture and was built via the retired kernel-import tarball path. Its kernel tree is content-identical to the org-base path (Phase 1 proof), but it was not built through it.

## 2026-12-27 — Release doc pass: findings preserved from deleted historical records

The release-prep documentation pass (user-approved) deleted three files under historical/. They
are the verbatim FreddieOliveira gist copy, the old 2026-12-21 HANDOFF.md, and the archived sonseh
release README. Nothing unique is lost. Sonseh's README lives in his repo
(https://github.com/sonseh/lg-v35-judyp-lineage). The gist lives at its URL ([S22]). The old
handoff's unique findings are preserved here.

- Milestone 1 dtbo format check (2026-12-20): our dtbo.img is byte-format identical to the
  official LOS 22.2 g710ulm nightly. It has the same `d7 b7 ab 1e` header and the same size. Only
  245 of 8,388,608 bytes differ (content deltas between the 22.2 tree and our 24.0 tree). The
  CAF-style dtbo pack is what this device family runs. No repacking is needed.
- Official standalone artifact URLs: build list API
  `https://download.lineageos.org/api/v2/devices/g710ulm/builds` → e.g.
  `https://mirrorbits.lineageos.org/full/g710ulm/20261219/dtbo.img`. Gotcha: mirrorbits needs a
  browser User-Agent — bare curl returns a silent 0-byte file (download.lineageos.org serves an SPA
  shell for unknown paths. The /full/... path only works on mirrorbits).
- Why sonseh's pinned-manifest.xml can never be the MAIN manifest (learned 2026-12-19): every
  revision in it is a 12-char prefix. Repo only treats a revision as a SHA when it is a full 40-hex
  id. Shorter prefixes are fetched as `refs/heads/<prefix>` → "couldn't find remote ref".
  It only ever worked on his own machine (objects already local). The recipe that actually
  worked: official lineage-24.0 main manifest + our local additions/overrides
  (`build/local-manifest-g710ulm.xml`), later superseded by the pinned-manifest approach (see
  the Decisions entries in HANDOFF.md). Full-SHA revisions work without special server support:
  repo fetches all branch heads + tags first, then resolves the SHA locally.
- Repo sync gotchas hit during the original tracking-mode syncs. (a) Tag-fetch deadlock — a dead
  fetch left stale pack tmp files plus container-git-written .idx/.rev. Every retry fataled
  ("tmp_idx differs in contents") and repo hung on the pipe. Fix: rm the stale tmp_* AND the
  derived .idx/.rev of that pack (pack untouched), then re-fetch tags from the host. The Makefile
  sync now uses `repo init --no-tags`. (b) googlesource throttles bursty parallel fetches with
  HTTP 429 — `--retry-fetches=N` handles it (repo detects "HTTP 429" and backs off).

## 2026-12-27 — Release artifact record: SHA-256 hashes of the flashed build

The README no longer names a specific release zip (we keep testing builds, so the name changes).
The artifacts used for the verified 2026-12-22 first flash are recorded here as the permanent
provenance record:

| File | Size (bytes) | SHA-256 |
|---|---|---|
| `lineage-24.0-20261221-UNOFFICIAL-g710ulm.zip` | 1,053,209,021 | `04efd3a001e22e2f7c9f6fceb5cf13d45ced4ac591324940929a718acbc83d72` |
| `boot.img` | 67,108,864 | `67ca424647efc88bd9ad933a4edd284113e8263f3c29df5680471b00daba6e0a` |
| `dtbo.img` | 8,388,608 | `bfaf7b237db2acdeb5fbac3795604beb6162d4e72aed718f0ef5b35f56080fd4` |

## 2026-12-27 — Signing investigation: self-signed `user` builds (research pass)

Investigated how to sign our builds with our own keys as `user` builds instead of `userdebug`
with the public AOSP test keys (full record: historical/signing-investigation.md). Key findings,
all verified in the pinned tree:

- Our current build is userdebug + **test-keys** (fingerprint evidence under out/). It is not
  "self-built signing keys" as the README currently claims. The pipeline injects no keys at all. The README line needs fixing.
- Recovery verifies updates against `/system/etc/security/otacerts.zip` of the installed slot
  (whole-file PKCS#7 signature in the zip comment). `user` builds hard-abort on failure. Userdebug prompts "Install anyway?". Our system's otacerts currently holds only testkey.
- LOS 24 ships a first-party self-signing mechanism: `lineage/scripts/lineage-priv-template` →
  `vendor/lineage-priv/keys`, auto-included by vendor/lineage/config/common.mk, plus
  `lineage/scripts/key-migration/` for switching an installed device between key sets. The wiki
  signing page (matches our in-tree copy) recommends it. The older ~/.android-certs +
  sign_target_files_apks flow is a post-build alternative that nothing in this tree reads at build
  time.
- Recommended plan: a `make gen-keys` target plus rebuild with LUNCH=lineage_g710ulm-cp2a-user
  (Option A in the doc). Post-release work. Does not block release prep. Superseded as to the
  variant by the decision below (2026-12-27, same day): userdebug stays the default.

## 2026-12-27 — Variant decision for signed builds: keep userdebug default, `user` opt-in

Decision (user, after the signing investigation): signed builds stay **userdebug** by default. The `user` variant becomes an explicit opt-in. Rationale, all verified in-tree or on-device:

- Official LineageOS ships **userdebug** + release keys, so userdebug matches the official
  experience exactly. Evidence: `vendor/lineage/build/envsetup.sh` defaults to userdebug. The
  community statement in the Reddit thread says "official LineageOS builds are not in user mode".
  And empirically: during the 2026-12-22 first flash, the official 22.2 recovery **prompted**
  "Signature verification failed — continue?" on our testkey zip instead of hard-aborting. Only a
  non-`user` build does that (`recovery.cpp:181`).
- Adb is identical in both variants for us. LineageOS sets ro.adb.secure=1 and
  PRODUCT_NOT_DEBUGGABLE_IN_USERDEBUG (ro.debuggable=0) for all non-eng builds
  (`vendor/lineage/config/common.mk:31-44`). So there is no `adb root` in system mode either way.
  Recovery's adb stays root. (This entry updates the earlier "user disables adb" framing.)
- GApps/Play Store: no meaningful difference — Google-signed apps install as ordinary user
  apps on any variant/key set. Play Integrity follows bootloader state, not variant. The only
  app-visible delta is Build.TYPE ("userdebug" vs "user"), which matters only for the few apps
  that explicitly reject userdebug.

Stack change: Makefile gains opt-in targets `make kernel-user` / `make rom-user` (lunch -user. Run both or neither) gen-keys + default `make kernel rom` is the recommended signed flow.
Implementation commits: be753bf (pipeline), b0f0bf9 (adb doc corrections). Note (2026-12-29): these SHAs are from pre-release local history. After the 2026-12-29 squash they exist only on the unpushed backup branch `pre-squash-20261229`. Their content lives in the single release commit.

## 2026-12-28 — Final kernel config audit results (preserved from TODO.md deletion)

Release prep deleted TODO.md (2026-12-28, user decision). This entry preserves the final audit
data that existed only there, and resolves the "Final list pending" state of the 2026-12-20
entry above. Ground truth: the compiled `out/target/product/g710ulm/obj/KERNEL_OBJ/.config`, NOT
the defconfigs (they mislead: `# CONFIG_CGROUPS is not set` coexists with MEMCG=y). The build
uses lineageos_judyln_defconfig per device/lge/judyln-common/BoardConfigCommon.mk:28.

ALREADY ON: CGROUPS, MEMCG, CPUSETS, CGROUP_SCHED, FAIR_GROUP_SCHED, NAMESPACES, NET_NS,
OVERLAY_FS, FUSE_FS, ZRAM, BPF_SYSCALL, SECCOMP, TUN, BRIDGE (+IGMP_SNOOPING), NF_CONNTRACK,
IP_NF_IPTABLES, IP_NF_NAT, NF_NAT, NETFILTER_XTABLES (+XT_MARK/XT_NAT).

GAPS (final list):

- PID_NS, MNT_NS, UTS_NS, IPC_NS — required for runc.
- USER_NS — required for rootless podman. The base defconfig sets =y, but the final config is OFF.
  Investigate why.
- CGROUP_PIDS, BLK_DEV_IO_CONTEXT, DEVICE_CGROUP, FREEZER_CGROUP — missing v1 controllers.
- VETH and NETFILTER_XT_TARGET_MASQUERADE.
- Recommended: CGROUP_NS.
- Optional: IP_VS + XT_MATCH_IPVS.

Podman caveats: rootful works on cgroup v1, but resource limits need v2. The 4.9 kernel has v2
built in with limited controllers (io/memory/pids). It lacks cpu/cpuset/freezer. Rootless needs
subuid/subgid + newuidmap/newgidmap setuid helpers + fuse-overlayfs ≥0.7.6 or vfs + slirp4netns.
UID mapping limit: 65536.

Open task (tracked in HANDOFF.md, post-release): apply the flags at the next kernel recompile
via KERNEL_CONFIG_OVERRIDE_FILES in kernel/lge/sdm845/AndroidKernel.mk (line 211 pattern, lines
221-229). Add our own fragment file. The build appends it to .config post-defconfig + oldconfig.
Fold the work into a ROM-iteration rebuild, not a standalone kernel pass.

## 2026-12-29 — Final shipping build provenance

The release artifact staged in `release/` (gitignored) is the final i9-9900T from-scratch build. User-confirmed 2026-12-29: built on the i9-9900T machine (Intel Core i9-9900T, 8 cores / 16 threads / 62 GB — see BUILD.md "Build times"). The run started 2026-12-28 (bundle restore → `make clean-src` → `make sync` → `make apply-patches` green: all 69 patches across the 13 projects, pinned path) and finished with `make kernel` + `make rom`. It is the first shipping ROM built entirely through the rearchitected org-base + sonseh-16-patch kernel path.

| File | Size (bytes) | SHA-256 |
|---|---|---|
| `lineage-24.0-20261229-UNOFFICIAL-g710ulm.zip` | 1,053,217,321 | `9b770614da67ac23b8d8d9d04772dd02ec896337df4f498fab95f25f91ca0e84` |
| `boot.img` | 67,108,864 | `e3d0c12412b01f40d5af52a2cb24a93d185d366ca22bb66c1eca45d96982ee8a` |
| `dtbo.img` | 8,388,608 | `ea8801199c7ee8eddf2526ebf1c7ce4ad4377da80165a51bc9faf56d306f6660` |

Checksums verified with `sha256sum -c` on 2026-12-29. This settles the "whichever i9 zip is last" question: this build is the shipping one.

Flashed to the reference device on 2026-12-29 (user): clean first boot, no iteration needed. The full
on-device test suite (camera, audio, light sensor, MTP, Wi-Fi, 1080p web playback, Phyphox sensors)
was re-run on this build — all passed.

## Sources

All accessed 2026-12-19.

- [S1] LineageOS wiki — device page `g710ulm`: https://wiki.lineageos.org/devices/g710ulm/
- [S2] Wiki metadata (YAML): https://github.com/LineageOS/lineage_wiki/blob/main/_data/devices/g710ulm.yml
- [S3] Official builds `g710ulm` (latest 22.2 nightly 20261212): https://download.lineageos.org/devices/g710ulm
- [S4] Wiki install guide (A9 requirement, dd install, copy-partitions): https://wiki.lineageos.org/devices/g710ulm/install
- [S5] Wiki upgrade guide (manual same-version/cross-version sideload): https://wiki.lineageos.org/devices/g710ulm/upgrade
- [S6] Wiki build page (supported branches 21.0/22.1/22.2, and `breakfast g710ulm`): https://wiki.lineageos.org/devices/g710ulm/build
- [S7] XDA — [NIGHTLY][judyln] Official LineageOS for the LG G7 (and G7+) ThinQ (codename split, firmware reqs, IMS bug): https://xdaforums.com/t/nightly-judyln-official-lineageos-for-the-lg-g7-and-g7-thinq.4684488/
- [S8] XDA — LG G7 ThinQ ROMs forum (full thread list. No LOS 23/24 for G7): https://xdaforums.com/f/lg-g7-thinq-roms-kernels-recoveries-other-de.7674/
- [S9] XDA — [ROM][17][UNOFFICIAL] LineageOS 24.0 for LG V35 ThinQ [judyp], by sonseh (2026-12-12): https://xdaforums.com/t/rom-17-unofficial-lineageos-24-0-for-lg-v35-thinq-judyp.4812567/
- [S10] GitHub — sonseh/lg-v35-judyp-lineage (port repo + release 24.0-20261212, kernel backports, patch archives): https://github.com/sonseh/lg-v35-judyp-lineage
- [S11] XDA — [ROM][UNOFFICIAL][MAINLINE][17] experimental LineageOS 24.0 for LG V30, by kernel86-64: https://xdaforums.com/t/rom-unofficial-mainline-17-experimental-lineageos-24-0-for-lg-v30.4811617/. Device tree: https://github.com/kernel86-64/android_device_lge_joan
- [S12] XDA — [OFFICIAL] LineageOS 24 for the LG V60 ThinQ (timelm), by pnguyen879: https://xdaforums.com/t/official-lineageos-24-for-the-lg-v60-thinq.4719062/
- [S13] XDA — [ROM][UNOFFICIAL] crDroid v12.7 [Android 16 QPR2][JUDYLN]: https://xdaforums.com/t/rom-unofficial-crdroid-v12-7-android-16-qpr2-judyln.4769601/
- [S14] Wiki metadata `timelm` (current_branch 24.0, versions 22.2/23.0/23.2/24.0): https://raw.githubusercontent.com/LineageOS/lineage_wiki/main/_data/devices/timelm.yml
- [S15] GitHub repo search results for `g710ulm` (3 repos) and `judyln` (37 repos. None on lineage-23/24): https://api.github.com/search/repositories?q=g710ulm , https://api.github.com/search/repositories?q=judyln
- [S16] GitHub API — branch lists: https://api.github.com/repos/LineageOS/android_device_lge_g710ulm/branches (lineage-21, lineage-22.1, lineage-22.2) and same for `android_device_lge_judyln`.
- [S17] Official builds `judyln` (latest 22.2 nightly 20261206): https://download.lineageos.org/devices/judyln
- [S18] microG CI build-status issue listing g710ulm/judyln/g710n as "22.2 devices": https://github.com/lineageos4microg/docker-lineage-cicd/issues/863
- [S19] XDA — [GUIDE] Unlock bootloader for every LG SDM845 except G710TM: https://xdaforums.com/t/guide-guide-to-unlock-bootloader-for-every-lg-sdm845-except-g710tm-with-photos.4168771/
- [S20] XDA — [ROM][UNOFFICIAL][17][alphaplus][UNTESTED] LineageOS/AOSP 17 + MindTheGapps 17 for LG G8 ThinQ: https://xdaforums.com/t/rom-unofficial-17-alphaplus-untested-lineageos-aosp-17-clean-mindthegapps-17-custom-microg.4810598/
- [S21] LineageOS issue tracker (searched for G7 + lineage-23/24. No genuine hits): https://github.com/LineageOS/issues
- [S22] Gist — FreddieOliveira, "Docker on Android" (native containers without VM/chroot. Kernel flag checklist via moby check-config.sh, cgroup mount wrapper, xt_qtaguid.c segfault patch): https://gist.github.com/FreddieOliveira/efe850df7ff3951cb62d74bd770dce27 (accessed 2026-12-20)
