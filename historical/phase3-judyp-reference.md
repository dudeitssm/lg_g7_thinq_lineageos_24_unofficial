# Phase 3 reference — porting g710ulm/judyln-common to A17 (LOS 24)

Written 2026-12-20 (while re-syncing after the /opt/data persistence loss). Line-by-line
reference for Phase 3, derived from sonseh's judyp series and the already-applied
sdm845-common series. Patch files: our ported copies under `build/patches/<project>/`
(same numbering). The original source is sonseh's release at
https://github.com/sonseh/lg-v35-judyp-lineage/releases.

## Work split

### Already in our tree via Phase 2 (applied to local g710ulm-24.0 branches)
device/lge/sdm845-common (26 patches) + vendor/lge/sdm845-common. The latter ships the lgdata
prebuilt drop only. sonseh's other two (a USB init script add + its revert) are net zero, and we
did not port them. See the correction note at the end of this file. Shared Android patches:
netd/Connectivity/DnsResolver/vold/core/zygote/libhidl/soong/vendor-lineage:

| A17 requirement | sonseh patch (device_lge_sdm845-common unless noted) |
|---|---|
| LGE AIDL touch HAL (base) | 01/26 |
| Manifest target level raise | 02/26 |
| Android 17 HALs with kernel 4.9 | 03/26 |
| Drop obsolete GSI key paths | 04/26 |
| SELinux: shared LG filesystem policy, persdata=metadata label | 05/26, 06/26 |
| SELinux: radio + property policy, device-specific HAL access only | 07/26, 08/26 |
| Build vendor.lge.hardware.lgdata@1.0 from source | 09/26 (+vendor 1/3) |
| SELinux: drop vendor_sensors_prop, 24.0 legacy-um rules | 10/26, 11/26 |
| USB init script as vendor module | 12/26 |
| Network stack without eBPF (kernel 4.9) | 13/26 (+system/netd, Connectivity, DnsResolver series) |
| prng_seeder waits for /dev/hw_random | 14/26 |
| libui uses Gralloc2 mapper | 15/26 |
| Keep declaring IGnss 1.1/default | 16/26 |
| SELinux: QMI over MSM IPC, boot denials, laser AF sysfs, display HAL access, laf/oem UFS labels, sensors.qti access | 17-22, 24-26 |
| Stop LG multi-configuration USB | 23/26 |

### Remaining in the G7 trees (Phase 3 proper)
Base: local `g710ulm-24.0` branches of device/lge/g710ulm + device/lge/judyln-common,
starting from their lineage-22.2 content (no official/unofficial A17 G7 tree exists to fork).
Keep all G7-specific hardware config from 22.2 (display, audio, camera, sensors, fstab, init rc).
Adapt only what A17 requires, using judyp's series as the line-by-line reference:

1. **Gesture map** (judyp 01/24): create `device/lge/g710ulm/touch/lge_touch.h` with
   `device_kGestureInfoMap` — take the mapping from the G7's 22.2 HIDL touch service, not
   blindly from V35 (V35: {0:{0,248,Up} 1:{1,247,Down} 2:{2,250,Right} 3:{3,249,Left}}).
   Add `$(call soong_config_set,LGE_TOUCH,LEGACY_TOUCHSCREEN_INTERFACE_HEADERS,device/lge/g710ulm/touch)`
   to device.mk IF the G7 touch driver lacks a swipe_available node. V35's lge_qos has one,
   which is why it uses the legacy interface. Verify against the G7 kernel driver in our tree.
2. **Fingerprint compat-matrix dedup** (judyp 02/24): if g710ulm/judyln-common carries a
   framework_compatibility_matrix.xml duplicating hardware/lge/vintf/device_framework_matrix.xml
   (covers vendor.lge.hardware.biometrics.fingerprint 2.1-2.2), delete the file + drop the
   DEVICE_FRAMEWORK_COMPATIBILITY_MATRIX_FILE line from BoardConfig.mk.
3. **Fingerprint sepolicy dedup** (judyp 03/24): if device-local hal_fingerprint_default.te
   repeats rules now in hardware/lge's shared policy (tee_device chr_file access,
   sysfs_lge_touch), delete the duplicates. Keep the stock service label, fpc_kpi property,
   fingerprint sysfs label, and enrollment data rules.
4. **Uncompressed APEXes** (judyp 05/24): add `PRODUCT_COMPRESSED_APEX := false` to
   lineage_g710ulm.mk. Why: kernel 4.9 with inline crypto returns wrong data on the O_DIRECT
   loop-mount path that apexd uses for compressed APEXes on FBE /data (pre-4.19). Verify the G7
   system partition size against the g710ulm partition map (V35's is 4.7 GB, and we need ~+155 MiB).
5. **Updater OTA list + changelog RRO** (judyp 14/24, 15/24): DEFERRED until a GitHub
   account exists (watchlist in HANDOFF.md). Skipping is harmless for the first flash — the
   built-in Updater simply finds no official 24.0 builds for g710ulm on download.lineageos.org.
6. **Everything else**: port only what breaks at build/boot time. Log every change as a commit
   referencing the originating sonseh patch (Phase 5 convention).

## Kernel tarball facts (verified 2026-12-20 from the listing/extracted files)
- The "V35 kernel tarball" is the SHARED LG SDM845 family tree. dts/lge/sdm845-judy/ contains
  judyln_lao_com (OUR device — matches TARGET_VENDOR_PRODUCT_NAME), plus judyp/judypn/style3lm/
  caymanslm variants, and arch/arm64/configs/lineageos_judyln_defconfig (what Milestone 1 built).
- G7 DTS: sdm845-judyln_lao_com/*.dtsi incl. -touch.dtsi (sw49408/9/10 on qupv3_se5_spi),
  -fingerprint.dtsi, -nfc.dtsi, -panel.dtsi, overlay .dts per board rev (v2/v2.1, kr/com).

## Reference material
- sonseh's release README (accessed 2026-12-20): tested V35 feature matrix (our Phase 7
  baseline) + his change summary. It lives in his repo —
  https://github.com/sonseh/lg-v35-judyp-lineage (we no longer keep a local copy). His final
  A17-adapted judyp tree is NOT public. The release repo holds the README + ota/ only, with no
  device-tree forks under his GitHub account — the patch series is the only ref.

## Open questions (resolve when the tree is present)
- RESOLVED (2026-12-20, from sonseh's kernel tarball): G7 touch drivers are
  `drivers/input/touchscreen/lge/lgsic/sw4940{8,9} & sw49410` (DTS: sdm845-judyln_lao_com,
  qupv3_se5_spi). They expose ONLY a `swipe_enable` sysfs attr. NO `swipe_available` exists
  anywhere in the lge driver tree. So G7 needs the LEGACY AIDL interface + device gesture header
  (judyp 01/24 pattern), exactly like V35.
- RESOLVED: G7's exact gesture map (DO NOT copy V35's — they differ). Source:
  `kGestureInfoMap_judyln` in touch/TouchscreenGesture.cpp of
  LineageOS/android_device_lge_sdm845-common @ 31815e4878a228df0ee486b38f3dc755a23d42fc. That
  commit is the pinned base in build/pinned-manifest-g710ulm.xml. The file sha256 is
  f3600a5389a6573a5885f7c294cbf35f5e43878223ea2181902955f2a2a96a0a. Verify offline from a synced
  tree: `git -C source/device/lge/sdm845-common show
  31815e4878a2:touch/TouchscreenGesture.cpp | sha256sum`:
  gesture id → keycode/name: 0→249 "Swipe Left", 1→250 "Swipe Right", 2→248 "Swipe Up",
  3→247 "Swipe Down". Sysfs path /sys/devices/virtual/input/lge_touch/swipe_enable,
  written as "<gesture_id> <enable>". So device/lge/g710ulm/touch/lge_touch.h must carry this map (A17 3-field struct
  {swipe_id, keycode, name}, swipe_id = gesture id):
```c
{0, {0, 249, "Swipe Left"}}, {1, {1, 250, "Swipe Right"}},
{2, {2, 248, "Swipe Up"}},   {3, {3, 247, "Swipe Down"}};
```
  plus `$(call soong_config_set,LGE_TOUCH,LEGACY_TOUCHSCREEN_INTERFACE_HEADERS,device/lge/g710ulm/touch)`
  in device.mk.
- G7 system partition size (for uncompressed APEXes, +~155 MiB): NO GPT in the kernel DTS or
  TheMuppets vendor tree (we searched on 2026-12-20). BoardConfigVendor.mk is an auto-gen stub.
  Best proxy: V35's system = 4.7 GB (sonseh's patch 05/24 note) — same sdm845-judy board family,
  so expect similar. If G7's system_a turns out < ~1.9 GB, fall back to compressed APEXes + the
  apexd O_DIRECT workaround. Otherwise keep PRODUCT_COMPRESSED_APEX := false.
- File inventory @lineage-22.2 (GitHub API, 2026-12-20): g710ulm = 8 files only
  (Android.bp, AndroidProducts.mk, BoardConfig.mk, extract-files.py, lineage.dependencies,
  lineage_g710ulm.mk, proprietary-files.txt, setup-makefiles.py). It has NO sepolicy/, NO
  framework_compatibility_matrix.xml, NO touch/. judyln-common = audio/, overlay/,
  overlay-lineage/, rro_overlays/ + BoardConfigCommon.mk, judyln-common.mk, manifest.xml,
  vendor.prop. So judyp's dedup patches (02/24, 03/24) are likely N/A for G7. Verify locally.
- `product_launched_with_o_mr1.mk` inherited by judyln-common.mk — does it still exist in A17? — RESOLVED: yes, it exists (verified in synced tree 2026-12-20)
- HIDL NFC: nfc@1.2-service + vendor.nxp.nxpese@1.0 + nxpnfc@1.0 packages — still
  buildable on A17, or do they need AIDL/porting?
- Fingerprint service package: judyln-common.mk adds
  android.hardware.biometrics.fingerprint-service.lineage. sonseh's notes say the stock
  HAL is what enrolls prints. What did his base do with this line? Verify at build time.
- RESOLVED (2026-12-20): NO keymaster action needed. None of sonseh's 51 patches mention
  keymaster. His A17 build passes VINTF/FCM-7 with the stock HIDL keymaster 3.0 declaration kept
  as-is (hardware/lge@lineage-24.0 has no keymaster HAL either). Keep the G7 manifest.xml
  keymaster entry unchanged. Revisit only if VINTF fails at build time (attestation/Integrity
  limitations are documented known issues, same as V35).
- Whether judyln-common or g710ulm owns each shared file (chain: g710ulm → judyln-common → sdm845-common)

## Concrete edit list (draft — apply once the tree is synced)

### device/lge/g710ulm (branch g710ulm-24.0 off lineage-22.2 content)
1. NEW `touch/lge_touch.h` — A17 legacy gesture header, exact judyln map:
   ```c
   static const std::map<int32_t, GestureInfo> device_kGestureInfoMap = {
           {0, {0, 249, "Swipe Left"}},
           {1, {1, 250, "Swipe Right"}},
           {2, {2, 248, "Swipe Up"}},
           {3, {3, 247, "Swipe Down"}},
   };
   ```
   (struct = {swipe_id, keycode, name} per hardware/lge@24.0 aidl/touch/TouchscreenGesture.h.
   Sysfs /sys/devices/virtual/input/lge_touch/swipe_enable is written "<id> <enable>" — verify
   the AIDL HAL legacy path matches once the tree is in)
2. `lineage_g710ulm.mk` (g710ulm has NO device.mk in 22.2): add
   - `PRODUCT_SOONG_NAMESPACES += $(LOCAL_PATH)`
   - `$(call soong_config_set,LGE_TOUCH,LEGACY_TOUCHSCREEN_INTERFACE_HEADERS,device/lge/g710ulm/touch)`
   - `PRODUCT_COMPRESSED_APEX := false` (judyp 05/24 pattern)

### device/lge/judyln-common (branch g710ulm-24.0 off lineage-22.2 content)
3. RESOLVED (2026-12-20, verified in synced tree): `product_launched_with_o_mr1.mk` EXISTS
   at build/make/target/product/ in A17 — the inherit line stays as-is. judyln-common needs
   NO changes. All its referenced packages are verified present (nfc@1.2-service pn8x, nxpese/nxpnfc
   base interfaces, fingerprint-service.lineage AIDL, QuadDACPanel, dac control 2.0, light/vibrator).
4. Keep everything else as-is:
   - audio XMLs,
   - QuadDACPanel + dac control 2.0,
   - light/vibrator lge services,
   - NXP NFC (nfc@1.2-service + nxpese + nxpnfc — sonseh's patches only drop the legacy
     nxpnfclegacy VINTF decl, not these packages),
   - fingerprint lineage service package (verify at build time),
   - overlays,
   - fstab.judy copy,
   - vendor.prop (rear fingerprint).

### NOT needed (resolved)
- No framework_compatibility_matrix.xml dedup (G7 trees have none. The shared matrix comes via
  patched sdm845-common BoardConfigCommon.mk → hardware/lge/vintf/device_framework_matrix.xml)
- No hal_fingerprint_default.te dedup (G7 trees carry no local sepolicy dir)
- No keymaster manifest change (see resolved questions)

## DEBUG patches in the judyp series (net zero, for awareness)
04/24, 06-13/24 are temporary bring-up diagnostics (kmsg logging, adb-on, single USB config,
metadata log). Each is reverted by its Revert twin 16-24/24. The series as a whole contains
none of them. Do NOT port these.

## Correction (pre-release documentation review, 2026-12-23)

The "Already in our tree via Phase 2" section above originally claimed
vendor/lge/sdm845-common shipped "(3: drop lgdata prebuilt, USB init script add+revert =
net zero)". That was wrong. Ground truth (verified against build/patches/ and the
fresh-machine retest): our pipeline ships exactly ONE adapted commit for
vendor/lge/sdm845-common. That is the lgdata@1.0 prebuilt drop (commit 82d9584, "drop dead
lgdata@1.0 prebuilt decl", per sonseh 09/26). The USB init script add + revert pair was net zero,
and we did not port it. The section header is corrected above. The rest of this document stands as written.
