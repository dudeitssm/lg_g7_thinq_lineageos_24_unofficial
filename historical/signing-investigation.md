# Signing investigation — self-signed `user` builds (2026-12-27)

**Status:** investigation pass. Research + read-only audit of our pinned source tree and web
docs. No build changes, no device actions, nothing downloaded (we read web pages only).
**Question:** how do we sign our builds with our own keys as `user` builds, not `userdebug`
with the public AOSP test keys? And how do we automate it in the make stack?

---

## 1. Where our builds stand today (verified against the tree)

- The pipeline lunches `lineage_g710ulm-cp2a-userdebug` (`LUNCH` in the Makefile).
- Hard evidence from a local build output,
  `source/out/target/product/g710ulm/build_fingerprint-lineage_g710ulm.txt`:

      lge/lineage_g710ulm/g710ulm:17/CP2A.260605.016/eng.root:userdebug/test-keys

  Variant `userdebug`, key tag **`test-keys`**. Nothing in the pipeline generates or injects
  keys (no cert step in the Dockerfile, no `.android-certs` anywhere). So every APK and the OTA
  package carry the public AOSP test keys from `build/make/target/product/security/`.
- **The README line "userdebug build with self-built signing keys" is inaccurate** — the
  current zip is signed with the shared AOSP test keys, not self-built ones. Fix in a doc pass.

Key-selection chain (paths relative to `source/`):

| What | Where | Value in our build |
|---|---|---|
| Default system certificate | `build/make/core/config.mk:859-864` — `DEFAULT_SYSTEM_DEV_CERTIFICATE := $(PRODUCT_DEFAULT_DEV_CERTIFICATE)` else `build/make/target/product/security/testkey` | testkey (we set no override) |
| Fingerprint key tag | `config.mk:1426-1431` — `test-keys` / `dev-keys` (custom path) / `release-keys` (path under `vendor/lineage-priv/`) | `test-keys` |
| OTA package signing key | `build/make/core/Makefile:941` — `DEFAULT_KEY_CERT_PAIR := $(strip $(DEFAULT_SYSTEM_DEV_CERTIFICATE))`. Used at `Makefile:7345` (`ota_from_target_files -k …`) | testkey pair |
| Final zip | `vendor/lineage/build/tasks/bacon.mk:19-25` — `lineage-$(LINEAGE_VERSION).zip` is a hard link of `$(PRODUCT_OUT)/lineage_g710ulm_debug-ota.zip` (the A/B OTA) + `.sha256sum` | our published artifact |

## 2. How update verification works on this device (tree audit)

Facts, with locations:

- A/B device, no recovery partition — recovery is the `boot.img`.
  `AB_OTA_UPDATER := true` and `BOARD_AVB_ENABLE := true`
  (`device/lge/sdm845-common/BoardConfigCommon.mk:10,149`, vbmeta built with `--flags 3`).
- Applying an update in recovery runs `verify_package()`
  (`bootable/recovery/install/install.cpp:775-797`). It loads the trusted keys from
  **`/system/etc/security/otacerts.zip` of the currently installed slot**. It then verifies the
  whole-file PKCS#7 signature embedded in the zip comment
  (`bootable/recovery/otautil/verifier.cpp:113` ff). For A/B packages this is the package
  signature made with the OTA signing key from §1.
- On verification failure, `ask_to_continue_unverified()`
  (`bootable/recovery/recovery.cpp:181-188`), build type **`user` → hard abort, no prompt**. `userdebug`/`eng` →
  "Signature verification failed — Install anyway?" prompt.
  `get_build_type()` reads `ro.build.type` of the installed system
  (`bootable/recovery/recovery_main.cpp:80-82`).
- Contents of `otacerts.zip` (Soong module `otacerts_zip`,
  `build/make/target/product/security/Android.bp` + `build/soong/etc/otacerts_zip.go`):
  - system copy = default system certificate + `PRODUCT_EXTRA_OTA_KEYS` → **testkey only** in our build.
  - recovery-ramdisk copy (`otacerts.recovery`) = default certificate +
    `PRODUCT_EXTRA_RECOVERY_KEYS`. LineageOS preloads the official release public key
    (`vendor/lineage/config/common.mk:300-301`), and silently includes
    `vendor/lineage-priv/keys/keys.mk` (`common.mk:304`) — the hook through which the
    official build injects its private keys.
- Recovery adb: before adbd starts, recovery copies `/data/misc/adb/adb_keys` → `/adb_keys`
  (`recovery_main.cpp:203-217`), so a PC previously authorized in Android keeps working from
  recovery.

Empirical confirmation from the verified 2026-12-22 first flash (README / REPORT.md). Sideload our testkey-signed zip from the official 22.2 recovery and it prompts "Signature
verification failed — continue?" The 22.2 system's otacerts holds the LOS release key, not
testkey. After dd'ing our `boot.img`, the same zip verified cleanly against our own installed
system (testkey ∈ our otacerts). Exactly the model above.

## 3. What signing buys us here

1. **Variant choice is orthogonal to signing, and `user` does not "disable adb".** LineageOS
   already sets `ro.adb.secure=1` and `PRODUCT_NOT_DEBUGGABLE_IN_USERDEBUG := true` for every
   non-eng variant (`vendor/lineage/config/common.mk:31-44`. The flag means "adb root disabled,
   really ro.debuggable=0" per `build/make/core/product.mk:493-495`). So our current userdebug
   build already requires per-PC USB-debugging authorization and refuses `adb root` in system
   mode — root adb is available from recovery only (REPORT.md 2026-12-22). A signed **user**
   variant changes adb behavior essentially not at all. Its real difference is recovery update
   verification. A failed signature verification aborts outright in `user`, but it only prompts
   "Install anyway?" in userdebug (`recovery.cpp:181`). Either variant can be signed with our keys — the default
   userdebug keeps exactly today's adb experience.
2. **Our own keys:** a unique trust anchor. Once our build is installed, only packages signed
   with our key (or keys we explicitly add via `PRODUCT_EXTRA_OTA_KEYS`) verify in recovery.
   The AOSP testkey is public, and every self-builder shares it. A testkey-anchored device will
   accept any update anyone signs with it.
3. **Honest caveat** (from the Reddit thread, still true): with an unlocked bootloader you can
   always dd another boot image. Signing tightens the update path, but it does not make the
   device immutable.

## 4. Web research

- **LineageOS wiki "Signing Builds"** — https://wiki.lineageos.org/signing_builds.html
  (accessed 2026-12-27). The live page matches the in-tree copy
  `lineage/wiki/pages/signing_builds.md` from our pinned sync, so the guidance is version-pinned
  to our build. It says:
  - **Recommended for LOS 24:** the template in `lineage/scripts/lineage-priv-template`. Copy it
    to `vendor/lineage-priv/keys`, run `./keys.sh`. It generates every key the build needs. That means renamed copies of the whole AOSP default
    set (testkey, platform, media, …), one 4096-bit key per APEX module, and an AVB key. The
    build then uses them automatically via `vendor/lineage-priv/keys/keys.mk`. `check_keys.py <product out dir>` verifies that all
    apk/apex files in the build out are signed with keys from that directory (needs the python
    `cryptography` package). Keys are **not** password-protected. Keep the directory private
    and back it up. Losing it forces a key migration.
  - **Manual path:** `~/.android-certs` + `make_key` per certificate, then post-build
    `sign_target_files_apks -o -d ~/.android-certs …` (LOS ≥19.1 needs long
    `--extra_apks` / `--extra_apex_payload_key` lists) and
    `ota_from_target_files -k …/releasekey --block --backup=true`. Note: **nothing in the lineage-24.0 tree reads `~/.android-certs` at build time**. A grep
    across `build/`, `vendor/lineage/`, and `lineage/` finds only the wiki page itself. The
    directory is purely an input to the post-build script.
  - **Changing keys:** two paths exist. The "migration build" (`repopick -f 502462` on LOS
    24.0) resets package keys at every boot — an insecure bridge. Or run
    `lineage/scripts/key-migration/migration.sh` on-device (needs adb root → userdebug). It
    rewrites the certificate fingerprints in `/data/system/packages.xml` between test-keys and
    release keys. `export-keys.sh` prints our own key values in the same format, so the script
    can be pointed at our keys.
- **Reddit r/LineageOS, "Updating a self signed build"** (waltercool, 2021-06, supplied by the user). Describes the same mechanism on older LOS versions. A `user`-mode recovery only accepts
  packages signed by keys it recognizes. Use the recovery produced by your own signing step
  (`sign_target_files_apks` output). `PRODUCT_EXTRA_RECOVERY_KEYS` in
  `vendor/lineage/config/common.mk` controls which public keys the build embeds. Its concrete steps
  (hand-editing common.mk, extracting `recovery.img` from the signed target files) are
  superseded on LOS 24 by the lineage-priv template with build-time integration.
- **Official nightlies:** `userdebug` builds signed with LineageOS release keys (the
  `release-keys` tag. Key material lives in the non-public `vendor/lineage-priv`). Evidence:
  local `breakfast <device>` defaults to `userdebug` (`vendor/lineage/build/envsetup.sh:57-62`).
  Community confirmation says "official LineageOS builds are not in user mode" (Reddit thread
  above). And empirically: during our first flash (2026-12-22), sideloading from the official
  22.2 recovery **prompted** "Signature verification failed — continue?" instead of
  hard-aborting. Only a non-`user` build does that (`recovery.cpp:181`). The "unofficial build = test-keys"
  convention comes from local builds using the AOSP test certificate.

## 5. Options for our stack

### Option A — build-time keys via the lineage-priv template (chosen 2026-12-27, with the `user` variant opt-in)

The template exists in our tree and is wired in already (`common.mk:304`). Steps:

1. Generate keys once into `source/vendor/lineage-priv/keys/` (template + `keys.sh`, inside the
   build container). The directory survives `make sync` and `make clean-src` (it is not a repo
   project, and both only touch repo projects / `out/`) and is gitignored via `/source/`.
2. Rebuild: default is `make kernel rom` (userdebug, what official LOS ships — decision
   2026-12-27, see below). The optional `user` variant is `make kernel-user rom-user`. Whichever
   pair is used, **both** targets must use the same variant. boot.img carries the recovery
   ramdisk and must match the ROM's variant + keys.
3. Effects: every APK/APEX is signed with our key set. The OTA package is signed with
   `vendor/lineage-priv/keys/testkey`. The fingerprint tag becomes **`release-keys`**. That is
   the same tag as official builds — it means "non-test keys under vendor/lineage-priv", not
   "official". `/system/etc/security/otacerts.zip` holds our key, so our own future zips verify
   cleanly in recovery. A `user` build enforces that without prompts. Note: the template's keys.mk
   clears `PRODUCT_EXTRA_RECOVERY_KEYS`, so our recovery will no longer trust the official
   LOS release key (consequence: official nightlies won't verify against our system).

**Decision (2026-12-27):** keep **userdebug** as the default build variant and make `user`
an opt-in (`make kernel-user rom-user`). Rationale: official LineageOS ships userdebug (§4), so we match it exactly. Adb behavior is
identical between the variants here (ro.debuggable=0 + ro.adb.secure=1 in both, §3).
GApps/Play Store install and Play Integrity behave the same on both (Integrity follows
bootloader state, not variant). The only app-visible difference is Build.TYPE ("userdebug" vs
"user"), which matters only for the few apps that explicitly reject userdebug. The `user` variant's real benefit is recovery hard-aborting on a failed update signature
instead of prompting. We want that only if we later decide our update chain should be strictly
enforced.

### Option B — post-build re-signing (wiki manual path / Reddit flow)

Keep building userdebug+testkey, then run `sign_target_files_apks -o -d <keys>` +
`ota_from_target_files -k <key>` on the target files. It can swap the APK/OTA keys without a full rebuild. But it does **not** change the variant
(we also want `user`, which forces a rebuild anyway). It needs the long APEX override lists for
LOS 24, and it leaves two signing stages in the pipeline. Not recommended. Kept here for
completeness.

## 6. Proposed stack changes (next pass — implementation, no device action needed)

1. **Makefile:** new `gen-keys` target, idempotent and refusing to overwrite existing keys
   (key stability *is* the trust anchor). The shipped recipe (run in a container on
   2026-12-27, see §8):

       gen-keys:
       	mkdir -p $(SRC)
       	$(RUN) sh -c 'set -eu; cd /src; \
       		if [ -f vendor/lineage-priv/keys/testkey.pk8 ]; then echo "gen-keys: keys already exist — keeping them (regenerating would change the trust anchor)"; exit 0; fi; \
       		mkdir -p vendor/lineage-priv; \
       		cp -r lineage/scripts/lineage-priv-template vendor/lineage-priv/keys; \
       		cd vendor/lineage-priv/keys; chmod +x keys.sh make_key.sh; \
       		echo "gen-keys: generating the key set (a few minutes)"; ./keys.sh || true; \
       		n_want=$$(( $$(ls ../../../build/make/target/product/security/ | grep -c pk8) + 1 + $$(grep -o ":.*override" keys.mk | sort -u | wc -l) )); \
       		n_have=$$(ls *.pk8 | wc -l); \
       		[ "$$n_have" -ge "$$n_want" ] || { echo "gen-keys: ERROR — expected $$n_want generated keys, found $$n_have. keys.sh failed partway; delete source/vendor/lineage-priv and retry."; exit 1; }; \
       		echo "gen-keys: done ($$n_have key files). Back these private keys up off-machine now:"; sha256sum *.x509.pem'

   Why run `./keys.sh || true` and then count the files instead of trusting the exit code?
   Because `make_key.sh` installs `trap '…; exit 1' EXIT INT QUIT`. So every key generation —
   and therefore `keys.sh` itself — exits 1 **even on success**. The target verifies that the expected number of `.pk8` files exists instead. The count covers
   the default set + avb + unique override keys, computed from the same inputs `keys.sh` uses.
   `-ge` tolerates the template's placeholder releasekey. Signed build flow then reads: `make gen-keys` once, then
   `make kernel rom LUNCH=lineage_g710ulm-cp2a-user`. (A convenience wrapper target is optional. Keep the Makefile simple.)
2. **Dockerfile:** add `python3-cryptography` so `check_keys.py` can run in-container
   (`openssl` 3.0.13 and python3 already verified present in the current `g7los24-build` image.
   `cryptography` is missing).
3. **Key management rules (document in BUILD.md):** private keys live only under
   `source/vendor/lineage-priv/keys/`, never committed, backed up off-machine encrypted.
   Losing the key set means every device running our builds must be migrated again. To build
   on multiple machines with one trust anchor, copy the keys directory between them. A fresh
   machine that runs `gen-keys` without it gets a *different* anchor (its zips will not verify
   on devices anchored to the other key set).
4. **Checkpoints for a signed build:**
   - fingerprint file ends in `:user/release-keys`,
   - boot.img 67,108,864 B / dtbo.img 8,388,608 B (unchanged),
   - zip present,
   - `check_keys.py` reports no unexpected unknown keys (the template README notes some prebuilt
     APEXes are expected exceptions).
5. **Migrating the running phone** (currently on the test-keys userdebug build) — needs
   explicit approval per AGENTS.md either way:
   - data-preserving: `lineage/scripts/key-migration/migration.sh` rewrites
     `/data/system/packages.xml` from testkey certs to our certs (values produced by
     `export-keys.sh`) and needs root in system mode. Our userdebug has no `adb root`
     (ro.debuggable=0), so this path requires another root on the current build (e.g., Magisk) —
     or skip it:
   - clean: factory reset + the README flash procedure (recovery's adb shell is root. No system-mode root needed).

## 7. Open questions / on-device verification items

- **Recovery adb after a factory reset on a `user` build.** Mechanism documented above
  (authorized keys are copied from `/data/misc/adb/adb_keys`). The first flash worked under
  userdebug. Re-verify in the first user-build flash cycle. If a wiped device with no stored
  authorization cannot reach recovery adb, the flash procedure needs an adjustment (e.g., dd
  boot/dtbo *before* the wipe).
- **AVB keys remain testkey.** `AVB_CUSTOM_KEY_PATH`/`WITH_AVB` from the template's keys.mk
  have no consumer in this tree (grep found none), so images stay AVB-signed with the default
  testkey. LG's bootloader does not enforce verified boot (`--flags 3` disables verity and rollback
  enforcement). So this is cosmetic. Optionally set `BOARD_AVB_*_KEY_PATH` later if we want
  full key ownership.
- **Adb needs no re-testing** for a signed or `user`-variant build: both variants run
  ro.debuggable=0 + ro.adb.secure=1 here (§3), so adb behavior is unchanged. What to watch on
  the first such flash: eng-only packages/defaults that differ between variants, and the
  stricter recovery verification in `user` builds.
- The signed rebuild has never been attempted on this port. Expect to find at most minor
  issues (e.g., eng-only packages). The next pass will surface them.

## 8. Validation performed (2026-12-27)

The exact `gen-keys` recipe ran inside the build container against a skeleton of the tree.
The skeleton held make_key + avbtool.py + key name list + template in scratch space. It was not
the real source tree, so no keys were created under `source/`. Result: all 98 keys generated
(9 default-set + 1 AVB + 88 override entries = 80 unique override names), `Android.bp` and
`avb_custom_key.bin` produced, ~9 min on the FX-8120. The first run exposed the `keys.sh`
exit-1 quirk described in §6. After the fix, the recipe exits 0 with the expected file count.
A full signed build (`user` variant) has NOT been attempted — that is the next pass, on the
i9 machine.

## Sources

- In-tree audit (pinned lineage-24.0 sync, all paths under `source/`): files cited inline in
  §1–§2 and §5. Local build fingerprint: `out/target/product/g710ulm/build_fingerprint-lineage_g710ulm.txt`.
- LineageOS wiki "Signing Builds": https://wiki.lineageos.org/signing_builds.html (accessed 2026-12-27, and it matches in-tree `lineage/wiki/pages/signing_builds.md`).
- Reddit r/LineageOS "Updating a self signed build" (waltercool, 2021-06-08) — provided by the user. It gives historical context for the same mechanism on older LOS versions.
