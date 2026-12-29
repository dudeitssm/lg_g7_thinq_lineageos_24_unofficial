# PORTING_PLAN — LineageOS 24 (Android 17) for LG G7 ThinQ (g710ulm)

**Status:** approved approach (user, 2026-12-19). Risk accepted: user is experienced with
unbricking. We reuse the community LOS 24 port work for closely related LG SDM845 devices
instead of starting from scratch — primary reference: **sonseh's V35 (judyp) port**.

## 1. Reference artifact inventory (reuse these)

From sonseh's release `24.0-20261212`
(https://github.com/sonseh/lg-v35-judyp-lineage/releases/tag/24.0-20261212):

| Asset | Size | Use for our port |
|---|---|---|
| `sources-24.0-20261212-judyp.zip` | 0.3 MiB | **Core input.** Per-project git format-patch archives + pinned manifest + local manifest. Rebuild recipe: repo init on `lineage-24.0`, sync with his manifests, `git am` patches per project. |
| `kernel-lge-sdm845-2b3880329-24.0-20261212.tar.xz` | 110 MiB | **Use as-is.** Full LG SDM845 kernel 4.9.337 source with all A17 backports. That includes MADV_WIPEONFORK, the F_SEAL_FUTURE_WRITE memfd seal, EROFS+LZ4 for Play APEX, and the cpuset v2 mount flag. It also has SELinux xperm handling, BoringSSL/CMS module signing, and Clang build fixes. The kernel tree is shared by ALL LG SDM845 devices (judyp/judyln/g710ulm/g710n). No G7-specific kernel work expected. |
| `lineage-24.0-20261212-UNOFFICIAL-judyp.zip` + boot/dtbo/vbmeta | ~1 GiB | Reference binaries. They also prove that his recipe reproduces. (Not downloaded — not needed for our build.) |
| Repo README (porting doc) + `ota/judyp.json` | — | Documentation model + OTA-list format for our own Updater integration later. |

His change categories (from the porting doc, which tells us exactly what to replicate):
1. **Kernel** — done by him. Reuse the tarball.
2. **Device support (common to SDM845)** — the A17 HALs + SELinux policy adapted for kernel
   4.9, plus device manifest target level 7. Also: AIDL touch HAL + gesture map, fingerprint
   TEE access, Gralloc2 mapper, GNSS 1.1, and QMI policy. `prng_seeder` waits for
   `/dev/hw_random`. APEXes are shipped uncompressed. → Port into our common trees (Phase 3).
3. **Device-specific fixes** — laser-AF labels, boot-animation end detection, A/B partition
   labels for `laf`/`oem`, sensor registry access, LG USB helper disabled (Windows ADB),
   Updater OTA list. → Re-derive per device. G7 likely needs the same laf/oem + USB-helper fixes.
4. **Shared Android code** — Connectivity/DnsResolver/netd without eBPF. Also the session
   keyring in system/core + vold for file encryption on kernel 4.9, plus libhidl, zygote, and
   build path/memory tweaks. → Apply verbatim from his patches (device-independent).

## 2. Tree map — what we must create (all currently stop at lineage-22.2)

Verified via GitHub API 2026-12-19: none of these repos has a lineage-23/24 branch.

| Repo | Role in g710ulm build | Our action |
|---|---|---|
| `LineageOS/android_device_lge_g710ulm` | Thin wrapper: inherits `device/lge/judyln-common/judyln-common.mk` + `vendor/lge/g710ulm/g710ulm-vendor.mk`. It sets PRODUCT_NAME/identifiers, GMS client id `android-om-lg`, and vendor name `judyln_lao_com` | Fork → `lineage-24.0` branch. Small edits (inherit paths, identifiers) |
| `LineageOS/android_device_lge_judyln-common` | **Main per-device tree** (device.mk, audio/, overlay/, sepolicy/, manifest.xml, rro_overlays/) — shared by judyln + g710ulm/g710n variants | Fork → `lineage-24.0`. Port using sonseh's judyp device-tree changes as the reference for what A17 requires (target level 7, touch HAL, SELinux, etc.) |
| `LineageOS/android_device_lge_sdm845-common` | Board configs, configs/, gps/, init/, recovery/, rootdir/, sepolicy, system/vendor.prop — shared by all LG SDM845 | Fork → `lineage-24.0`. Largest porting surface. His "device support" category lands here most. |
| `TheMuppets/proprietary_vendor_lge_g710ulm` | Proprietary blobs (A9 stock extraction) | Fork → `lineage-24.0` from the 22.2 tree. Re-extract only if a build demands it (needs A9 stock firmware + `extract-files.py`) |
| Kernel (`android_kernel_lge_sdm845`) | Boot image | **No fork needed** — use sonseh's kernel tarball directly (or mirror it into our own repo for provenance) |

G7 hardware deltas vs V35 to expect during the port. The panel is IPS LCD `lg,sw49410` (vs
V35 OLED). Audio/DAC config differs (G7 has the Hi-Fi quad-DAC). The battery is 3000 mAh. The
rear camera uses laser AF. Panel/audio live in the common + judyln-common trees and already
match the G7 at 22.2 — we keep them. Only the A17-facing interfaces change.

## 2a. Verified tree architecture & containerized pipeline (added 2026-12-19)

**How LOS 22+ finds device trees.** The main manifest (`default.xml`) and its
`snippets/lineage.xml` do NOT list per-device projects. Each device tree declares its own
dependencies in a `lineage.dependencies` file. The build system resolves them at lunch time.
That's why no LG project appears anywhere in the official 22.2 or 24.0 manifests. For our port we pin them explicitly via a local manifest (below).

**g710ulm dependency chain** (from each tree's `lineage.dependencies`, lineage-22.2):

```
device/lge/g710ulm ──▶ device/lge/judyln-common ──▶ device/lge/sdm845-common
                                                                ├──▶ hardware/lge
                                                                └──▶ kernel/lge/sdm845
vendor:  vendor/lge/g710ulm  (+ shared vendor/lge/sdm845-common)
```

**Upstream branch status (GitHub API, 2026-12-19) and what we use:**

| Project | Path in tree | Branch used | Notes |
|---|---|---|---|
| `LineageOS/android_device_lge_g710ulm` | `device/lge/g710ulm` | lineage-22.2 → local `g710ulm-24.0` | stops at 22.2 upstream |
| `LineageOS/android_device_lge_judyln-common` | `device/lge/judyln-common` | lineage-22.2 → local | main per-device tree |
| `LineageOS/android_device_lge_sdm845-common` | `device/lge/sdm845-common` | lineage-22.2 + sonseh's 26 patches | stops at 22.2 upstream |
| `LineageOS/android_kernel_lge_sdm845` | `kernel/lge/sdm845` | **sonseh's tarball (final state)** | plain source snapshot, no `.git`. Top-level dir is `kernel-lge-sdm845-2b3880329/` |
| `LineageOS/android_hardware_lge` | `hardware/lge` | **lineage-24.0 (OFFICIAL branch exists)** | no fork needed — use as-is |
| `TheMuppets/proprietary_vendor_lge_g710ulm` | `vendor/lge/g710ulm` | lineage-22.2 → local | blobs are stock-derived, version-stable |
| `TheMuppets/proprietary_vendor_lge_sdm845-common` | `vendor/lge/sdm845-common` | lineage-22.2 | shared blobs |
| `LineageOS/android_hardware_qcom_{audio,display,media}` | `hardware/qcom-caf/sdm845/{audio,display,media}` | **lineage-23.2-caf-sdm845** | 24.0 snippets dropped sdm845. Sonseh's trick: `extend-project` linkfile `os_pickup_qssi.bp` → `hardware/qcom-caf/sdm845/Android.bp` |

**SUPERSEDED (2026-12-19):** the plan below — using sonseh's pinned-manifest.xml as the MAIN manifest — could not be synced from scratch. Its 12-char commit prefixes are not fetchable SHAs in repo (see historical/REPORT.md, 2026-12-27 entry). The recipe that actually worked: official lineage-24.0 main manifest + local additions/overrides, now encoded in `build/local-manifest-g710ulm.xml` + the Makefile.

**Containerized pipeline.** Everything runs in a container built from `build/Dockerfile` (ubuntu:24.04 + the proven
LineageOS-CI package set). It works with podman or docker, no privileged mode, so the pipeline
runs on any host. The current targets and their checkpoints live in the Makefile and
BUILD.md — this plan's original target list is obsolete (retired by the
2026-12-25 rearchitecture).

## 3. Phased plan

Phase status at release prep (2026-12-27): Phases 0–3, 5 and 6 are DONE (dates below). Phase 4
remains a conditional fallback. Phase 7 is in progress — its matrix is the live baseline.

**Phase 0 — Build environment (containerized)** — DONE 2026-12-19/20. Machines: AMD FX-8120 /
64 GB / 2 TB SATA / Fedora 44 (original) + AMD Ryzen 5 PRO 3400GE / 62 GB / Fedora 44 (fresh
machine). A third fresh machine (Intel i9-9900T, 62 GiB) later verified the pinned path. All
heavy work runs in the container (`build/Dockerfile`), so it is host-distro-independent.

**Phase 1 — Kernel validation** — DONE 2026-12-20 (Milestone 1): bootimage + dtboimage at exact
official sizes. The dtbo byte format is recorded in REPORT.md (2026-12-27 entry).

**Phase 2 — Shared Android patches** — DONE 2026-12-20. `make apply-patches` applied his
device-independent patches cleanly onto local g710ulm-24.0 branches (pinned base commits). The
list: netd, Connectivity, DnsResolver, vold, core, zygote, libhidl, soong, vendor/lineage, plus
all 26 sdm845-common patches. judyp device-tree patches stayed reference-only (V35-specific).

**Phase 3 — Device tree port (the real work)** — DONE 2026-12-20/21. We created local
g710ulm-24.0 branches of the g710ulm + judyln-common trees. The heavy A17 adaptations came in via
Phase 2's sdm845-common patches. They cover target level 7, AIDL touch HAL + gesture map, SELinux
for kernel 4.9, Gralloc2, GNSS 1.1, QMI policy, prng_seeder, and uncompressed APEX. G7-tree work
was small (touch gesture header + mk additions). All G7-specific hardware config from the 22.2
trees is kept.

**Phase 4 — Vendor blobs** — CONDITIONAL, still open. Branch `proprietary_vendor_lge_g710ulm`
at 22.2 → local port branch only if a build demands it. Re-extract from A9 stock as fallback
(needs stock firmware + extract-files.py). The first full ROM built without any vendor change.

**Phase 5 — Build & iterate** — DONE 2026-12-22: `make rom` exit 0, zip + images at exact sizes.
Fixes along the way were logged as commits referencing the originating sonseh patch.

**Phase 6 — First flash (explicit user approval required per AGENTS.md)** — DONE 2026-12-22:
first boot on the first try from LOS 22.2. Verified procedure in REPORT.md (§2026-12-22).

**Phase 7 — Test matrix (g710ulm)** — IN PROGRESS.
Adapt sonseh's V35 matrix. Add G7-specific items from the XDA threads:
- Boot, SELinux enforcing, FBE + metadata encryption, A/B slot switch
- Display: 3120x1440 IPS, brightness, AOD (G7 supports always-on display)
- Wi-Fi incl. 5 GHz, hotspot, BT on/off, NFC
- Calls/SMS/LTE data. **In-call audio** (judyln needed 30d-class firmware for this — verify G7 ULM behavior). VoLTE expected broken (no IMS service, same as all these devices)
- Cameras: rear wide/ultrawide + front, video recording, **laser AF**, camera flash
- Fingerprint enroll/unlock (set PIN first), 30+ sensors, vibration, charging
- Audio: quad-DAC output, headphone jack, BT audio
- GPS outdoor fix (V35 was untested outdoors)
- USB MTP/ADB on Linux and Windows (his USB-helper fix should carry over)
- GApps: MindTheGapps 17 arm64, Play sign-in. Expect Play Integrity failures (documented).

## 4. Risks & mitigations

| Risk | Mitigation |
|---|---|
| Bootloop/soft-brick after first flash | A/B slots: the previous slot still holds working 22.2 until data format completes. EDL/firehose recovery is available (user experienced). Stock A9 firmware + official 22.2 zip are staged for full restore. |
| Vendor blob mismatch at A17 | Re-extract from A9 stock if needed (Phase 4 fallback) |
| Kernel 4.9 eBPF gaps (per-app data/limits/firewall) | Accepted. Same limitation as sonseh's V35 build. |
| Play Integrity / hardware attestation failures | Accepted. Documented in his release notes. |
| His patches don't apply to our trees verbatim | Expected for device-tree projects (judyp ≠ g710ulm). Used as reference, not blind `git am`. |
| Build env cost/time | Containerized pipeline proven before any code work (Phase 0) |

## 5. Provenance & credits (to carry into our releases)

- Port base: sonseh, LG V35 (judyp) unofficial LineageOS 24.0 — XDA thread + GitHub repo
  (link above). No-eBPF patch authors are credited in his patch headers. Also TheMuppets vendor
  files and the LineageOS project device trees/kernel/hardware-lge.
- Our release notes must name all of the above and state test coverage honestly (only models we
  actually tested).

## Container support (Podman/Docker) — user feature request, 2026-12-20

Goal: native containers inside the ROM (Podman preferred, Docker acceptable), plus zram.
Research reference: FreddieOliveira's "Docker on Android" gist (https://gist.github.com/FreddieOliveira/efe850df7ff3951cb62d74bd770dce27). See REPORT.md 2026-12-20 entry for condensed findings + citations. Plan: add the required kernel
CONFIG flags at the next custom-kernel recompile (zram/overlayfs already enabled in our defconfig).
Userland (podman/dockerd + cgroup-mount wrapper) is a Phase 5+ item. Details tracked in
HANDOFF.md (post-release work). The final config gap list sits in REPORT.md (2026-12-28 entry).

## Sources

Accessed 2026-12-19:
- sonseh repo README + release assets (API),
- GitHub API branch listings for `LineageOS/android_device_lge_g710ulm`, `android_device_lge_judyln-common` (via lineage.dependencies), `android_device_lge_sdm845-common`, `TheMuppets/proprietary_vendor_lge_g710ulm`, `LineageOS/android_kernel_lge_sdm845`, `LineageOS/android_hardware_lge`,
- g710ulm wrapper `lineage_g710ulm.mk` + `BoardConfig.mk` (raw files),
- `lineage.dependencies` of judyln-common and sdm845-common (lineage-22.2),
- sonseh's pinned-manifest.xml + local-manifest-judyp.xml (extracted from sources zip),
- official lineage-22.2 default.xml + snippets/lineage.xml,
- ubuntu:24.04 CI Dockerfile (lineageos4microg/docker-lineage-cicd) as the proven container environment.
