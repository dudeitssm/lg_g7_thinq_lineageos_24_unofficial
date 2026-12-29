# BUILD.md — Build LineageOS 24 (Android 17) for the LG G7 ThinQ

Follow this document top to bottom. The result is a flashable LineageOS 24
build for the LG G7 ThinQ (**LM-G710ULM / LM-G710VMX**, codename `g710ulm`):

    lineage-24.0-<YYYYMMDD>-UNOFFICIAL-g710ulm.zip    A/B OTA package, ~1 GB
    boot.img                                           exactly 67,108,864 bytes
    dtbo.img                                           exactly 8,388,608 bytes

Everything runs inside a container. The host needs podman or docker, plus git.
Every build step is one `make` target. All build state lives in this
repository (`./source` and `./ccache`). The build creates these
directories automatically. You can stop at any step and resume later, even on
another machine.

**NO WARRANTY. You do everything at your own risk.**

## Build times (measured)

Cold builds (empty ccache), full pipeline:

| Machine | CPU | Threads | RAM | `make kernel` | `make rom` |
|---|---|---|---|---|---|
| AMD FX-8120 | 8 cores | 8 | 64 GB | ~57 min | ~22 h (range 17 to 26) |
| AMD Ryzen 5 PRO 3400GE | 4 cores | 8 | 62 GB | ~45 min | ~19 h |
| Intel Core i9-9900T | 8 cores | 16 | 62 GB | ~42 min | ~9.3 h |

The i9-9900T run (2026-12-25) is the first fresh-machine ROM build to finish through the pinned path.

## What each target does, and where it lands

| Target | What it does | Where the result lands |
|---|---|---|
| `make image` | Builds the build container image (Ubuntu 24.04 + AOSP toolchain dependencies + ccache). | The container runtime stores it as `g7los24-build:latest`. It is not part of this repository. |
| `make sync` | Clones or updates all 1,254 source projects with `repo`. The first run downloads ~203 GB. | `source/` (the tree plus its `.repo/` metadata) |
| `make apply-patches` | Replays all 69 patch files as local commits across 13 projects, including sonseh's 16-patch kernel series on the official lineage-22.2 base. Idempotent. | Local commits in 13 projects under `source/` |
| `make gen-keys` | One-time generation of your own signing keys (LineageOS lineage-priv template) into `source/vendor/lineage-priv/keys/`. Builds after this are signed with those keys instead of the AOSP test keys. Idempotent. Never overwrites existing keys. | Private keys under `source/vendor/lineage-priv/keys/` (gitignored). |
| `make kernel` | Builds the kernel images (boot.img + dtbo.img). First real signal that the port works. | `source/out/target/product/g710ulm/` |
| `make rom` | Builds the full ROM zip with ccache enabled. | The zip in `source/out/target/product/g710ulm/`. The compile cache in `ccache/`. |
| `make shell` | Opens an interactive bash inside the container. The tree sits at `/src`. | Nothing by itself. |
| `make clean-src` | Discards uncommitted changes in every source project. Removes `source/out/`. | Destructive to `source/` only. This repository survives. |
| `make clean-container-toolkit` | Removes the build container image from the container runtime. Frees its disk space. | Nothing left behind. Re-run `make image` to rebuild it. |

All paths are relative to the repository root. All build state stays inside this
repository. The only thing outside it is the container image.

## What "reproducible" means here

- The pipeline runs fully scripted from this repository. No step needs manual
  edits to the tree.
- **The sync pins the sources to exact commits.** `make sync` (default,
  PINNED=true) pins the base manifest repo to a fixed commit (MANIFEST_REV in
  the Makefile). It also pins all
  1,254 projects to the exact commits of our tested build. The snapshot lives in
  `build/pinned-manifest-g710ulm.xml`. It comes from `build/gen-pinned-manifest.py`.
  Every pinned entry carries a real upstream ref and clone-depth, so the sync fetches each pinned commit directly from its remote. The lineage-24.0 branch keeps moving. The
  sync still produces the same tree we built from.
  The pipeline replays the local-only commits with `make apply-patches`, which
  covers the kernel series too. `make sync PINNED=false` instead follows the live
  branch — for development, not reproducible.
- The sizes of `boot.img` and `dtbo.img` are deterministic. The size tests
  below compare exact byte counts.
- Your ROM zip will **not** be byte-identical to the one we published. Its
  filename carries your build date. The package embeds build timestamps and
  IDs. It is functionally equivalent to the published zip: same sources, same
  patches. Verify it with the size tests below. The definitive test is
  flashing it. The release publishes the verified procedure.

## Prerequisites (host machine)

| Requirement | Details |
|---|---|
| OS | Linux x86_64, any recent distro (verified on Fedora 44). We built and tested the pipeline on Linux only. macOS users should not hit problems. Windows users need WSL (Windows Subsystem for Linux) and might hit issues there. |
| Container runtime | podman (recommended) or docker — switch with `make CONTAINER_TOOL=docker …` |
| Host tools | git, curl, python3, sha256sum |
| Disk | **~350 GB free** in the repo directory. The source tree plus build output measured 343 GB after a full build |
| RAM | 64 GB verified. The build peaks around 55 GB. Less may work, but expect swap thrash. The build uses all CPU cores by default. If a job dies from out-of-memory, re-run the target with fewer jobs, e.g. `make kernel MAKE_JOBS=4` |
| CPU | Any x86_64. Verified on an old AMD FX-8120 (8 cores, no AVX2): it works, but slowly. A quad-core Ryzen 5 PRO 3400GE ran the ROM ~20% faster (~19 h vs ~22 h) — per-core speed helps, but core count still matters |
| Time | First full build ≈ sync (a few hours) + kernel (~45 min to ~1 h) + ROM (~9 to ~22 h cold, see "Build times (measured)" above). Run steps 2 and 5 under tmux or screen. |

## Step 0 — Clone this repository

    git clone <this repo's URL>
    cd lg_g7_thinq_lineageos_24_unofficial

Run every command below from the repository root. The Makefile creates the
`source/` and `ccache/` directories on first use.

## Step 1 — Build the container image

    make image

Builds `g7los24-build:latest` (Ubuntu 24.04 + full AOSP toolchain dependencies
+ ccache). A few minutes. Re-run only if you change `build/Dockerfile`.

## Step 2 — Sync the source tree (long, run under tmux/screen)

    make sync

The default PINNED=true pins every project to the exact commits of our tested
build (see "What 'reproducible' means here"). The target verifies the pinned
snapshot's checksum, installs it as the effective manifest, and runs `repo sync`
with rate-limit retries. All 1,254 projects land on those exact commits —
including the 13 LG/CAF trees the official manifest lacks and sonseh's patch
bases.

Development mode follows the live lineage-24.0 branch instead. Run
`make sync PINNED=false`. That installs `build/local-manifest-g710ulm.xml`,
which adds the 13 LG/CAF trees and pins 9 shared projects to the patch bases.
It is not reproducible.

The first run downloads ~203 GB into `source/` and takes a few hours. The step finishes when
the command exits 0. Checkpoint: `source/.repo/project.list` lists ~1,250
projects. If it fails mid-way, run `make sync` again. The step resumes where
it left off. HTTP 429 from googlesource is the usual cause.

## Step 3 — Apply the port patches

    make apply-patches

The target rebuilds all local commits on top of their pinned base commits. It
covers 13 projects: soong, g710ulm, sdm845-common, the kernel, Connectivity,
DnsResolver, core, libhidl, netd, vold, zygote, vendor/lge/sdm845-common,
vendor/lineage. The 69 patch files under `build/patches/<project>/` are
`git format-patch` output of local commits that exist on no remote. The kernel
series is sonseh's 16 patches (see `build/patches/kernel_lge_sdm845/README.md`).
Each series applies to exactly one pinned base commit. The target resets each
project to that base first. The step is idempotent: re-run it any number of
times without a sync in between. A `make sync` wipes the local commits. Re-run
this step after any sync. The expected output has one "applied N patch(es) to
…" line for each project, plus a final DONE line. A failure means the tree is
not in the state step 2 leaves it in. Run `make sync` again, then retry.

## Step 4 — Build the kernel images (first real signal)

    make kernel            # ~42 to ~57 min depending on CPU (see "Build times")

The target produces `source/out/target/product/g710ulm/boot.img` and
`dtbo.img`. Verify the sizes **exactly**:

    ls -l source/out/target/product/g710ulm/boot.img    # 67,108,864 bytes
    ls -l source/out/target/product/g710ulm/dtbo.img    # 8,388,608 bytes

These sizes are deterministic. They match the on-disk format of the official
LOS 22.2 g710ulm images. If either size differs, stop and inspect the build
log. Do not proceed to step 5.

## Step 5 — Build the full ROM (long, run under tmux/screen)

    make rom               # ~9 to ~22 h cold depending on CPU (see "Build times")

The target produces the flashable package:

    source/out/target/product/g710ulm/lineage-24.0-<YYYYMMDD>-UNOFFICIAL-g710ulm.zip

(`<YYYYMMDD>` is your build date.) The build enables ccache (cache in
`./ccache`, 100 GB cap). The first build on a machine is cold. Later rebuilds
and small iterations run much faster. Keep `./ccache` between builds. To
disable ccache for one run: `make rom ENV_EXTRA='-e USE_CCACHE=false'`.

## Optional: sign your builds with your own keys

By default the pipeline produces a **userdebug** build signed with the public AOSP test
keys — the same variant official LineageOS builds ship. We keep that as the default and can
add our own signing keys on top of it:

    make gen-keys                                        # once per machine, a few minutes
    make kernel rom                                      # userdebug + your keys (default)

With your keys in place, recovery verifies updates against your key set. It accepts only
packages signed by you. If verification fails, recovery prompts "Install anyway?", as in
any other userdebug build.

**Optional `user` variant** (decision 2026-12-27: opt-in only): `make kernel-user rom-user`
lunches with `-user`. Compared with userdebug, recovery hard-aborts on a failed update
signature instead of prompting. Build.TYPE is "user" (a few apps that reject userdebug
builds accept it). Adb is unchanged either way — LineageOS runs ro.debuggable=0 + per-PC adb
authorization in both variants (`vendor/lineage/config/common.mk`), and recovery's adb shell
stays root. Run both `-user` targets or neither, so boot.img matches the ROM. Full
investigation record: `historical/signing-investigation.md`.

- `gen-keys` generates the key set from LineageOS's lineage-priv template into
  `source/vendor/lineage-priv/keys/`. It refuses to overwrite existing keys: the key set is
  your trust anchor. Devices running a build signed by it will only accept updates signed
  by the same set, so never regenerate keys that are in use.
- The keys are private. They live under `source/` (gitignored), are never committed, and must
  be backed up off-machine (encrypted). Losing them forces every device to be re-migrated.
  To build on several machines with one anchor, copy `source/vendor/lineage-priv/keys/`
  between the machines before running `gen-keys` there.
- Both `kernel` and `rom` must use the same LUNCH: `boot.img` carries the recovery ramdisk.
- Verify the result: `out/target/product/g710ulm/build_fingerprint-lineage_g710ulm.txt` ends
  in `:userdebug/release-keys` or `:user/release-keys` (per your LUNCH). Image sizes are
  unchanged (67,108,864 / 8,388,608 bytes). To prove
  that every apk/apex is signed by your key set, run
  `vendor/lineage-priv/keys/check_keys.py out/target/product/g710ulm` inside the container
  (`make shell`). A few prebuilt APEXes are expected exceptions.
- Upgrading a device that runs a test-keys build: see "Changing keys" on the LineageOS wiki
  signing page (the scripts live in-tree under `lineage/scripts/key-migration/`). Or factory
  reset and flash as usual.

## Verifying your result

- The zip exists in `source/out/target/product/g710ulm/` (~1 GB).
- `boot.img` is 67,108,864 bytes and `dtbo.img` is 8,388,608 bytes (exact).
- If you share your build, publish checksums the same way we do:

      cd source/out/target/product/g710ulm
      sha256sum lineage-24.0-*-UNOFFICIAL-g710ulm.zip boot.img dtbo.img > SHA256SUMS.txt

- The definitive test is flashing the build. The README.md in this repository
  holds the verified flashing procedure, the artifact hashes, and a list of what works and what still does not.

## Reverting unintended changes

If you edit the tree by hand and break the build, restore the known-good state
with the two existing targets, in this order:

    make clean-src && make apply-patches

`clean-src` discards every uncommitted change in all 1,254 projects and removes
`source/out/`. `apply-patches` then resets the 13 patched projects to their pinned
bases and replays the exact patch series. The result is content-identical to the
tree that produced our tested build (same tree hashes. Only committer timestamps
differ).

Caveat: this recipe undoes uncommitted edits anywhere, plus anything on the 13
port branches (`g710ulm-24.0`). If you accidentally committed onto a tracked
upstream branch outside those 13 projects, run `make clean-src && make sync`
instead. It resets all 1,254 projects to their pinned commits (incremental,
not a full re-download).

If the tree state is unknown, reset it fully. This covers a tree that is dirty
and patched at once, for example after experiments on another machine. Run the
two targets in this order:

    make clean-src && make sync

`clean-src` first discards uncommitted changes and removes `source/out/`.
Without this step, `repo sync` can stop part-way. The recipe runs with
`--fail-fast`, so one project whose local changes block its checkout aborts the
whole sync. `sync` then resets all 1,254 projects to their pinned commits,
including removing the local patch commits from the 13 port branches. Re-run
`make apply-patches` afterwards.

## Troubleshooting

The tree already contains fixes for the pitfalls we hit. These problems remain:

- **`make sync` stalls with no activity:** read the last line of
  `source/.repo/TRACE_FILE` to find the stuck project, then run `make sync` again.
  The recipe already uses `--no-tags` and `--retry-fetches=15` to avoid the
  known hangs. Do not raise `-j` above 8. googlesource rate-limits bursts.
- **HTTP 429 / RESOURCE_EXHAUSTED during sync:** the error is transient
  rate-limiting. Run `make sync` again. The step resumes.
- **Disk space:** keep ~30 GB free at all times. The build is not safe below
  that level. Run `df -h .` before long steps.
- **`Permission denied` inside the container (SELinux host):** your host may run
  SELinux in enforcing mode. It blocks the container from writing into the
  bind-mounted directories. The error reads
  `fatal: cannot make .repo directory: Permission denied`. First, find the
  denial:

      sudo ausearch -m avc -ts recent -i

  This command lists recent AVC denials with file paths resolved. Read the line
  for your build directory. Then choose one fix. Relabel the mounted volume:

      sudo restorecon -Rv /path/to/repo

  The second option sets SELinux to permissive for the build run (the setting
  resets at the next reboot):

      sudo setenforce 0
      # restore enforcing afterwards:
      sudo setenforce 1
- **soong fails with an lgdata partition error** (clones synced before
  2026-12-23 only): on those clones, device/lge/g710ulm tracked a branch. Reset
  that one project to the pinned commit and re-apply the patches:

      git -C source/device/lge/g710ulm fetch origin lineage-22.2
      git -C source/device/lge/g710ulm checkout -B g710ulm-24.0 ea06a35f8b1f5f490a55f4abff93ce8149201239
      make apply-patches
- **`make sync` fails to resolve a pinned commit** ("could not resolve" / "bad
  revision"): the snapshot references a commit that is no longer reachable on
  its upstream branch. That happens when someone rewrites or force-pushes the
  branch. It is rare. It mostly risks the few archived device repos. Find the
  stuck project in `source/.repo/TRACE_FILE`. Then either re-run once upstream
  settles, or sync in tracking mode (`make sync PINNED=false`) for current
  sources. Never hand-edit the pinned manifest. After a deliberate re-base,
  regenerate it with `python3 build/gen-pinned-manifest.py` and update
  PINNED_SHA in the Makefile.
- **Anything else:** `make shell` opens an interactive bash session inside the
  container. The tree sits at `/src`. Run `. build/envsetup.sh && lunch
  lineage_g710ulm-cp2a-userdebug` there to rebuild individual targets by hand.

## Optional: verify that your sources match ours

To prove your source tree matches the one we tested, read `historical/source-receipts.md`. It
explains the four receipts under `historical/` and gives the exact commands. You do not need
this step to build a working ROM.
