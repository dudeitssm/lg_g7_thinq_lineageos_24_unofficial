# Credits

This project is an unofficial LineageOS 24 (Android 17) port for the LG G7 ThinQ
(`g710ulm`), plus the research, build pipeline, and documentation around it. It stands
on the work of many people. This file records who did what.

## sonseh — the foundation

**This port does not exist without [sonseh](https://github.com/sonseh)'s LineageOS 24 port
for the LG V35 ThinQ (`judyp`)**. His work lives at https://github.com/sonseh/lg-v35-judyp-lineage
(release `24.0-20261212`). From his work this project uses:

- The 51-patch A17 adaptation series (HIDL→AIDL migration, VINTF level 7, kernel-4.9
  survival kit, SELinux rework, Gralloc2, GNSS). We host 53 patches in `build/patches/`. That is
  his 51, content-identical to the series shipped in his release zip, plus our two G7-specific
  commits (see "This repository" below). 42 of the 53 carry his authorship.
- His 16-patch kernel series (hosted in `build/patches/kernel_lge_sdm845/`), applied by
  `make apply-patches` on top of the official lineage-22.2 base commit. Proven byte-equivalent
  to his pre-patched snapshot (see that directory's README.md).
- His release assets are no longer part of the build inputs. Provenance and
  checksums of the original carrier live in `build/patches/kernel_lge_sdm845/README.md`.

## LineageOS

- **LineageOS** — the operating system base: the lineage-24.0 source tree (1,254 projects,
  pinned to their exact commits in `build/pinned-manifest-g710ulm.xml`) and the build system.
- **Official g710ulm device trees** (lineage-22.2, maintainer:
  [lifehackerhansol](https://github.com/lifehackerhansol)) — the display, audio, camera,
  sensor, fstab, and init configuration this port keeps, plus the official `hardware/lge`
  lineage-24.0 tree. See https://wiki.lineageos.org/devices/g710ulm/ and
  https://download.lineageos.org/devices/g710ulm.

## Upstream authors (cherry-picks in build/patches/)

The hosted patch series also carries a small number of upstream commits, preserved with
their original authorship:

| Author | Commits | Where |
|---|---|---|
| Pierre-Hugues Husson | 5 | Connectivity, DnsResolver, netd |
| Alberto Ponces | 1 | Connectivity |
| Doze-off | 1 | Connectivity |
| Giovanni Ricca | 1 | libhidl |
| ChonDoit | 1 | netd (2022 no-BPF cherry-pick) |
| kyasu | 1 | kernel (patch 0008) |
| Thiébaud Weksteen (Google) | 1 | kernel (patch 0009) |

Full attribution headers live in the patch files themselves.

## AOSP / Android Open Source Project

The bulk of the source tree is AOSP as extended by LineageOS. The kernel is the shared LG
SDM845 family tree (`LineageOS/android_kernel_lge_sdm845`, Linux 4.9). It is the official
lineage-22.2 base with sonseh's 16-patch series applied on top (see
`build/patches/kernel_lge_sdm845/`).

## AI disclosure / Qwen

We developed this project with extensive use of an AI coding agent. A Qwen 3.8 model ran as
`Qwen3.8-27B-GGUF:IQ4_XS` @ 220k ctx (per the README disclosure). It ran autonomously with
terminal and file access. It did the research, patch analysis, build debugging, and
documentation. A human operator directed the work, made all final decisions,
performed every phone-side operation (unlocking, flashing, testing), and reviewed the
results. We used no other LLM.

Citation, per Qwen's citation instructions:

```bibtex
@misc{qwen38,
    title = {{Qwen3.8-Max}: A New Bar for Coding and Cowork},
    url = {https://qwen.ai/blog?id=qwen3.8},
    author = {{Qwen Team}},
    month = {August},
    year = {2026}
}
```

## Tooling

- **asd-ste100-skill** — ASD-STE100 documentation-linting skill, git submodule pinned to
  [danyuchn/asd-ste100-skill](https://github.com/danyuchn/asd-ste100-skill) at commit
  `d48bfca` (master). It serves documentation quality only. It is not part of the
  ROM build.

## This repository

The g710ulm port itself: research, port plan, containerized build pipeline, and two
G7-specific commits hosted in `build/patches/`. The first lives in `device_lge_g710ulm/` (AIDL
touch legacy gesture map, soong namespace, uncompressed APEXes). The second lives in
`vendor_lge_sdm845-common/` (drop of the dead lgdata@1.0 prebuilt declaration).
