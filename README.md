# LineageOS 24 (Android 17) for LG G7 ThinQ — unofficial port

**Status:** working build. The released build was flashed to a real device on 2026-12-29 and booted
on the first try.
**Build:** `lineage-24.0-<YYYYMMDD>-UNOFFICIAL-g710ulm.zip` — Android 17, userdebug, A/B OTA package.
**Device:** LG G7 ThinQ, **LM-G710ULM / LM-G710VMX only** (codename `g710ulm`). Do not attempt this
on any other model — builds are model-specific.

**NO WARRANTY. You do everything at your own risk.**

> 🤖 **AI disclosure:** We developed this project with extensive use of an AI coding agent
> (Qwen 3.8). It ran autonomously with terminal and file access. A human operator directed the work,
> made all final decisions, performed every phone-side operation (unlocking, flashing, testing),
> and reviewed the results. We used no other LLM. Full disclosure and citation:
> [CREDITS.md](CREDITS.md).

## Screenshots

Running on an LM-G710ULM (2026-12-29 build):

<table>
<tr>
<td align="center"><img src="screenshots/01_home.png" width="300" alt="Home screen"><br><b>Home screen</b></td>
<td align="center"><img src="screenshots/02_android_version.png" width="300" alt="Android version"><br><b>Android version</b> — LineageOS <code>24.0-20261229-UNOFFICIAL-g710ulm</code>, Android 17</td>
<td align="center"><img src="screenshots/03_about_phone.png" width="300" alt="About phone"><br><b>About phone</b> — model <code>LM-G710ULM</code></td>
</tr>
<tr>
<td align="center"><img src="screenshots/04_storage_used.png" width="300" alt="Storage"><br><b>Storage</b></td>
<td align="center"><img src="screenshots/05_android_17_easter_egg.png" width="300" alt="Android 17 easter egg"><br><b>Android 17 easter egg</b></td>
<td></td>
</tr>
</table>

## Device

| Field | Value |
|---|---|
| Model | LG G7 ThinQ, **LM-G710ULM / LM-G710VMX** (codename `g710ulm`) |
| SoC | Qualcomm SDM845 (Snapdragon 845), arm64 |
| Layout | A/B partitions, no dedicated recovery partition (recovery lives in `boot`, flashed with `dd`) |
| Kernel | Linux 4.9 (`LineageOS/android_kernel_lge_sdm845`) |
| Bootloader | No official unlock method. Unofficial firehose/EDL methods exist (see XDA guide below) |

Sibling codenames (different builds, do not mix): `judyln` = G710AWM/EM/EMW + G7+ ThinQ, `g710n` = Korean G7.

## What works (tested on-device, 2026-12-29)

- Camera (photo + video)
- Audio
- Light sensor
- MTP file transfer (create/delete test file over USB)
- Wi-Fi
- 1080p YouTube playback in the web browser
- Phyphox experiment suite — phone sensors (accelerometer, gyroscope, magnetometer, barometer, …)

## Not yet tested

Fingerprint sensor, NFC, cellular/LTE + calls + IMS/VoLTE, Bluetooth, GPS location, modem audio
routing, FM radio, USB OTG. Expect the usual first-week-of-a-new-ROM surprises here. Results will be
added as they come in.

## Known issues / caveats

- **IMS/VoLTE** has a history of being flaky on this device even on official LineageOS builds — an
  official-device quirk, untested here so far.
- **Device Integrity / Play Integrity** will not pass. Expect this on any custom ROM.
  Some banking/streaming apps test device integrity and may misbehave.
- This is a **userdebug** build signed with the public AOSP test keys — fine for personal use,
  not an official signed release.
- **No GApps included.** If you want Google apps, sideload an Android 17 arm64 package (e.g.
  MindTheGapps) after flashing.

## Flashing instructions (verified procedure — worked on the first try)

Prerequisites:

- Unlocked bootloader. On this model there is **no official unlock method** — only unofficial ones
  (see XDA, e.g. https://xdaforums.com/t/guide-guide-to-unlock-bootloader-for-every-lg-sdm845-except-g710tm-with-photos.4168771/). You are responsible for that step. It is not covered here.
- A working LineageOS recovery already on the device (e.g. from an existing LineageOS install).
  We performed the procedure below, upgrading from official LOS 22.2.
- `adb` working on your PC, USB debugging enabled.
- The three artifacts below on your PC and phone reachable via adb.

Steps:

1. Boot into LineageOS recovery (the existing one). Power off. Hold **Vol Down + Power** until the
   LG logo appears. Release Power for a second, then press it again. Recovery comes up.
2. **Factory reset from recovery** (Factory Reset → Format data / factory reset. Answer the prompt
   when it appears). This wipes user data. A clean FBE key migration across major Android versions
   requires the wipe. Back up anything important first.
3. `adb push boot.img /sdcard/`
4. `adb push dtbo.img /sdcard/`
5. `adb shell` — the recovery's adb shell is already root. No su/Magisk needed.
6. `dd if=/sdcard/dtbo.img of=/dev/block/bootdevice/by-name/dtbo_a`
7. `dd if=/sdcard/dtbo.img of=/dev/block/bootdevice/by-name/dtbo_b`
8. `dd if=/sdcard/boot.img of=/dev/block/bootdevice/by-name/boot_a`
9. `dd if=/sdcard/boot.img of=/dev/block/bootdevice/by-name/boot_b`
10. Sideload the ROM zip from recovery (Apply update → Apply from ADB). On the PC:
    `adb sideload lineage-24.0-<YYYYMMDD>-UNOFFICIAL-g710ulm.zip` (your build's date)
11. When prompted **"Signature verification failed — continue?"**, answer **Yes**. Expect this
    prompt. It is not an error. The zip is signed with the public AOSP test keys, not
    LineageOS's official release key. That is why a recovery that does not carry the test keys
    flags it.
12. Reboot system. First boot takes about 3 minutes.

Why we write both slots: the G7 is an A/B device. It can boot from either slot. Writing both
guarantees the new kernel + recovery stays active no matter which slot the bootloader picks. (If you
instead restart into the *new* recovery right after step 9, step 10 verifies the zip cleanly with no
signature prompt. Either order works.)

## Artifacts and hashes

The GitHub Release of this repository publishes three artifacts: the ROM zip (~1 GB), boot.img,
and dtbo.img. Each entry carries its size and SHA-256. Verify both before flashing. We keep
testing builds, so the exact artifact names change over time. The release page is the source of
truth.

boot.img is 67,108,864 bytes and dtbo.img is 8,388,608 bytes — the same on-disk format the official
LOS 22.2 g710ulm images use. If you build your own copy, it will not hash-match the release (see
"reproducible" in BUILD.md). It must match those two image sizes exactly.

## Building from source

You can reproduce everything from this repository. The sync pins sources to the exact commits of
our tested build. The tree already carries every fix for the pitfalls we hit. The full guide is
**[BUILD.md](BUILD.md)**. In short — Linux host with podman or docker, ~350 GB free disk, 64 GB RAM
(verified on an old AMD FX-8120. It works, slowly):

    make image && make sync && make apply-patches \
      && make kernel && make rom

`sync` and `rom` are the long ones — run them under tmux/screen. The repo also carries a
doc-linting git submodule that building does not need (`git submodule update --init` fetches it).
For LAN-distributed builds (shared ccache over NFS) see
`historical/distributed-build-research.md`.

## Credits & disclosure

Full attribution (sonseh, LineageOS, upstream authors, AI model) lives in [CREDITS.md](CREDITS.md).
Two lines that matter most: this port stands on sonseh's V35 work — without it, this port does not
exist. And the coverage above is honest: single device, tested by the developer. "It boots and
these things work" is not "everything works."

## Why this exists

No official or unofficial LineageOS 23/24 exists for any G7 codename. The newest official build
is 22.2 (researched 2026-12-19). The full record with citations lives in `historical/REPORT.md`.
This repo is the self-port of sonseh's V35 work to the G7 ThinQ, with its complete research and
working log.

## Repository layout

- `LICENSE.md` — Apache License 2.0, the standard license for LineageOS
  device trees and ports.
- `BUILD.md` — build guide, from git clone to flashable artifacts.
- `CREDITS.md` — attribution + AI disclosure.
- `build/` + `Makefile` — containerized build pipeline (Dockerfile, pinned manifest, patch applier, all hosted patch series).
- `historical/` — dated research record: REPORT.md, PORTING_PLAN.md, patch-explainer.md,
  reference notes, and the four source receipts pinning all 1,254 projects of our tested build
  (see historical/source-receipts.md).
- `AGENTS.md` — working agreements for contributors.
- `screenshots/` — the on-device screenshots shown above.

## Key links

- sonseh's V35 LOS 24 port (the foundation): <https://github.com/sonseh/lg-v35-judyp-lineage>
- Official builds: <https://download.lineageos.org/devices/g710ulm>
- Wiki (device info / install / upgrade): <https://wiki.lineageos.org/devices/g710ulm/>
- XDA official G7 thread (judyln umbrella): <https://xdaforums.com/t/nightly-judyln-official-lineageos-for-the-lg-g7-and-g7-thinq.4684488/>
- XDA G7 ROMs forum: <https://xdaforums.com/f/lg-g7-thinq-roms-kernels-recoveries-other-de.7674/>
