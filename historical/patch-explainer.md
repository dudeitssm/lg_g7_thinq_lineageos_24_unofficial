# Why the G7 needs sonseh's patches to run LineageOS 24

Audience: someone with little or no kernel/ROM-development background. For the
technical line-by-line reference, see `historical/phase3-judyp-reference.md`.

## Background in one paragraph

A custom ROM like LineageOS replaces the software your phone ships with. A "port"
means taking a ROM built for modern phones and adapting it so it also runs on an
older device. Here, that device is the LG G7 ThinQ (2018). LineageOS 22 (Android 15) still had
enough legacy support left in it that this phone class could work with modest
changes. LineageOS 24 (Android 17) removed most of that legacy support and assumes
newer hardware throughout. The gap between "what the G7 actually has" and "what
Android 17 expects" is exactly what the patch series fills in.

## Who made the patches and why we use them

sonseh maintains a working LineageOS 24 port for the LG V35 (codename "judyp") —
the G7's sibling: same chip family, same board design. A port only proves itself
when someone actually runs it daily, and his does. His patches are also pinned to
the exact source revisions our build checks out, so they apply cleanly without
modification (verified: zero conflicts when applied).

## The three big gaps, in plain terms

### 1. Old phone "plugs", new Android "sockets" (HIDL → AIDL)

Android talks to hardware (cellular radio, fingerprint sensor, sound features)
through standardized interfaces — think of them as plugs and sockets. The old standard is HIDL. The new one is AIDL. Android 17 mostly stopped accepting
the old plugs. The G7's phone manufacturer wrote that software for the old plugs.
So the port adds a translation layer. The new Android asks in the new language, and
the patch-built bridge answers in the old language to the existing hardware code.
Without this, the phone would boot but have no cellular radio and several dead
features.

### 2. A 2018 kernel under an Android 17 userspace

The G7 runs Linux kernel 4.9 (2018). Android 17's software freely uses kernel
features that didn't exist or weren't usable then. The most notable is eBPF, a system
that lets the OS install custom network filters in the kernel. The patches teach
the Android 17 software to work around the missing pieces:
- use a different network filtering path,
- skip self-tests that would fail without eBPF,
- wait for the random number generator device to be ready before using it,
- and so on. This is the group
that most directly answers "how can 2026 Android run on a 2018 kernel at all".

### 3. The security guard got stricter (SELinux)

Android's mandatory access control system (SELinux) decides which program may
touch which hardware setting — like a building security guard with a rules list.
Each Android release rewrites parts of that rules list. When the G7's hardware
code tries to do something the new rules list doesn't mention, the guard blocks it
and logs a "denial". sonseh boot-tested his port and collected every denial this
hardware produces. He then added one precise rule per case (e.g. "allow the camera
focus sensor to read its calibration file"). Each of those ~10 SELinux patches is
one such unblock, all verified against a working build.

## The patch groups at a glance

| Group | What it does, plainly |
|---|---|
| AIDL radio/health/sound-bridge (sdm845-common) | Translation layer so the old cellular and sensor software speaks to new Android |
| VINTF target level 7 (sdm845-common) | Updates the phone's "certificate of compatibility" that Android checks at boot |
| Kernel 4.9 workarounds (sdm845-common + netd) | Lets Android 17 software tolerate the older kernel (no eBPF, etc.) |
| SELinux rules (~10 patches) | One precise unblock per hardware operation the new policy didn't list |
| Graphics: Gralloc2 (sdm845-common) | Switches the display pipeline to Android 17's newer graphics API |
| Touch gesture map (judyp → our G7 equivalent) | Tells the new touch service which finger swipes do what on this phone's driver |
| Uncompressed APEX packages (judyp → our G7 equivalent) | Ships system components uncompressed, because the old kernel can't read the compressed format safely |
| Build tooling (soong, vendor/lineage, small system patches) | Fixes to the build system itself so the whole thing compiles on this hardware class |

Two special cases. Our pipeline applies the 16 *kernel* patches onto the official
LineageOS kernel base. They sit in `build/patches/kernel_lge_sdm845/`, and `make apply-patches`
replays them, so the shipped kernel is a widely-reviewed upstream base plus his published
series. We used the 24 V35-specific patches only as a *reference*. They don't apply to the
G7 (different gesture map, different device files). We wrote G7 equivalents for the few that
matter. That work is done and committed.

## What this means for you

None of these patches are optional extras. Each one unblocks a specific boot or
runtime failure on this hardware class. Every one comes from a port someone actually
uses daily. The end goal is unchanged: a LineageOS 24 ROM zip you can flash to the G7. The
acceptance bar is the feature checklist from sonseh's release notes (his release README:
https://github.com/sonseh/lg-v35-judyp-lineage).
