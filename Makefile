# g710ulm LineageOS 24 port — containerized build pipeline.
#
# Every target runs inside a container (podman or docker). The host needs git. Full
# prerequisites and expected sizes: see BUILD.md.
#
# We built and tested the pipeline on Linux only. macOS users should not hit
# problems. Windows users need WSL (Windows Subsystem for Linux) and might hit
# issues there. We did not use macOS or Windows for any build.
#
# Typical flow (run in this order):
#   make image sync apply-patches kernel rom
#
# `sync` and `rom` are long — run them under tmux/screen.
# Re-running any target is safe. Each target resumes where the previous run stopped.

# Container runtime. We recommend podman. Switch with make CONTAINER_TOOL=docker.
CONTAINER_TOOL ?= podman
IMAGE          ?= g7los24-build:latest
# Keep these paths inside the repo directory. All build state (source tree, ccache)
# lives with the repo, so you can stop at any step and resume later, even on another
# machine. See AGENTS.md §Environment & persistence.
SRC            ?= $(CURDIR)/source
CCACHE         ?= $(CURDIR)/ccache
# repo sync parallelism. Do not raise above 8: googlesource answers bursts with HTTP 429
# (RESOURCE_EXHAUSTED). We hit this under -j16.
JOBS           ?= 8
# Fetch retries for transient errors (googlesource returns HTTP 429 under load).
RETRIES        ?= 15
LUNCH          ?= lineage_g710ulm-cp2a-userdebug
# Extra container -e overrides for one run. Example: make rom ENV_EXTRA='-e USE_CCACHE=false'
ENV_EXTRA      ?=
# Reproducibility (see BUILD.md, "What reproducible means here"): with PINNED=true
# (the default) the sync reproduces the exact source state of the tested build.
# The base manifest repo sits at MANIFEST_REV. The snapshot pins every project to
# its exact commit ($(PINNED_MANIFEST), a resolved snapshot). The local-only
# commits, including the kernel series, are re-created by make apply-patches.
# PINNED=false instead tracks
# the live lineage-24.0 branch with build/local-manifest-g710ulm.xml: for following
# development, NOT reproducible.
PINNED         ?= true
MANIFEST_REV   ?= 8f999e214b9134cad51f34ff78ac62cb9c1db8a1
PINNED_MANIFEST = build/pinned-manifest-g710ulm.xml
# sync refuses to run if the pinned manifest carries a hand edit. After a deliberate
# re-base regenerate it (python3 build/gen-pinned-manifest.py) and update this hash.
PINNED_SHA     ?= 092651b060d754174099ae3ea95f571403a8c1f777ee116d627758fa0fb86406
# Compile parallelism for the inner AOSP build. Leave it empty to use all CPU cores
# (the build system runs cores + 2 jobs by default). Lower it on machines with less
# RAM, e.g. make kernel MAKE_JOBS=4. If a job dies from out-of-memory, re-run the
# target with a smaller value.
MAKE_JOBS      ?=

ifeq ($(strip $(MAKE_JOBS)),)
MJOBS =
else
MJOBS = -j$(MAKE_JOBS)
endif

# Run the container non-interactively (no TTY needed). Works in foreground and background.
RUN = $(CONTAINER_TOOL) run --rm $(ENV_EXTRA) \
	-v $(SRC):/src:z -v $(CCACHE):/srv/ccache:z -v $(CURDIR):/proj:ro,z $(IMAGE)
# Interactive variant (with a TTY) for manual shells.
RUN_TTY = $(CONTAINER_TOOL) run --rm -it \
	-v $(SRC):/src:z -v $(CCACHE):/srv/ccache:z -v $(CURDIR):/proj:ro,z $(IMAGE)

.PHONY: image sync apply-patches gen-keys kernel kernel-user rom rom-user shell clean-src clean-container-toolkit

## Build the container image (Ubuntu 24.04 + AOSP toolchain dependencies + ccache).
## A few minutes. Re-run only if you change build/Dockerfile.
image:
	$(CONTAINER_TOOL) build -t $(IMAGE) -f build/Dockerfile .

## Full repo init + sync. With PINNED=true (default) the base manifest repo sits at
## MANIFEST_REV and our pinned snapshot ($(PINNED_MANIFEST)) becomes the effective
## manifest. All 1254 projects land on the exact commits of the tested build, even if
## the lineage-24.0 branch moved after the test. With PINNED=false
## it tracks the live branch instead (build/local-manifest-g710ulm.xml adds the 13
## LG/CAF trees and overrides 9 shared projects to sonseh's patch bases). The first
## run downloads ~203 GB and takes hours — run it under tmux/screen. Re-running
## resumes where the previous run stopped. Note: sync removes any foreign kernel
## checkout left in source/kernel/lge/sdm845 (a legacy make kernel-import snapshot
## is a plain .git dir, which repo cannot migrate: "unsupported checkout state").
## After any sync, re-run make apply-patches to restore the local commits.
ifeq ($(PINNED),true)
sync:
	mkdir -p $(SRC) $(CCACHE)
	$(RUN) sh -c 'set -eu; cd /src; \
		if [ -d kernel/lge/sdm845/.git ] && [ ! -L kernel/lge/sdm845/.git ]; then echo "sync: removing legacy foreign kernel checkout (pre-rearchitecture kernel-import snapshot); repo will re-clone the pinned base"; rm -rf kernel/lge/sdm845; fi; \
		find .repo/projects -name "*.lock" -delete 2>/dev/null || true; \
		echo "$(PINNED_SHA)  /proj/$(PINNED_MANIFEST)" | sha256sum -c; \
		repo init -u https://github.com/LineageOS/android.git -b $(MANIFEST_REV) --git-lfs --no-tags; \
		cp /proj/$(PINNED_MANIFEST) .repo/manifests/g710ulm-pinned.xml; \
		mkdir -p .repo/local_manifests; rm -f .repo/local_manifests/*.xml; \
		repo init -m g710ulm-pinned.xml; \
		repo sync -c --no-clone-bundle -j$(JOBS) --retry-fetches=$(RETRIES) --fail-fast'
else
sync:
	mkdir -p $(SRC) $(CCACHE)
	$(RUN) sh -c 'set -eu; cd /src; \
		if [ -d kernel/lge/sdm845/.git ] && [ ! -L kernel/lge/sdm845/.git ]; then echo "sync: removing legacy foreign kernel checkout (pre-rearchitecture kernel-import snapshot); repo will re-clone the pinned base"; rm -rf kernel/lge/sdm845; fi; \
		find .repo/projects -name "*.lock" -delete 2>/dev/null || true; \
		repo init -u https://github.com/LineageOS/android.git -b lineage-24.0 --git-lfs --no-tags; \
		mkdir -p .repo/local_manifests; rm -f .repo/local_manifests/*.xml; \
		cp /proj/build/local-manifest-g710ulm.xml .repo/local_manifests/g710ulm.xml; \
		repo sync -c --no-clone-bundle -j$(JOBS) --retry-fetches=$(RETRIES) --fail-fast'
endif

## Re-create the local commits (69 format-patch files in build/patches/<project>/)
## on top of their pinned base commits, across 13 projects. The 13th is the
## kernel: sonseh's 16-patch series on the official lineage-22.2 base (see
## build/patches/kernel_lge_sdm845/README.md). Idempotent: each project is reset
## to its pinned base first, so it can be re-run without a sync in between.
## Expect one "applied N patch(es) to ..." line per project, then DONE. A failure
## means the tree is not in sync state — run make sync again.
apply-patches:
	mkdir -p $(SRC) $(CCACHE)
	$(RUN) sh -c 'git config --global user.name "g7los24-build"; git config --global user.email g7los24@localhost.invalid; sh /proj/build/apply-patches.sh'

## One-time generation of your own signing keys (LineageOS lineage-priv template) into
## source/vendor/lineage-priv/keys/. After this, builds on this machine are signed with
## those keys instead of the public AOSP test keys (fingerprint tag becomes release-keys).
## Takes a few minutes. Idempotent: it refuses to overwrite existing keys — the key set is
## your trust anchor, and devices running a build signed by it only accept updates signed
## by the same set. The keys are private: they live under source/ (gitignored), are never
## committed, and must be backed up off-machine. See historical/signing-investigation.md.
## Note: keys.sh always exits 1 (its make_key helper's EXIT trap forces it), so the target
## verifies the generated key files instead of trusting the exit code.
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

## Build the kernel images (boot.img + dtbo.img). This is the first real signal that
## the port works. ~57 min on an FX-8120, less on modern hardware. Success: boot.img
## is 67,108,864 bytes and dtbo.img is 8,388,608 bytes (exact).
kernel:
	mkdir -p $(SRC) $(CCACHE)
	$(RUN) bash -c '. build/envsetup.sh && lunch $(LUNCH) && m $(MJOBS) bootimage dtboimage'

## Build the full ROM. Output: source/out/target/product/g710ulm/lineage-24.0-<YYYYMMDD>-UNOFFICIAL-g710ulm.zip
## (~1 GB). ~22 h cold on an FX-8120 (expect 17 to 26 h). Run it under tmux/screen. ccache (./ccache) makes
## later rebuilds much faster.
rom:
	mkdir -p $(SRC) $(CCACHE)
	$(RUN) bash -c '. build/envsetup.sh && lunch $(LUNCH) && m $(MJOBS) bacon'

## Optional `user`-variant versions of kernel/rom (lunched with -user). We keep userdebug
## as the default — it is what official LineageOS builds ship, and adb behavior is identical
## (ro.debuggable=0 + per-PC authorization in both variants). Use a `user` build only if you
## want recovery to hard-abort on a failed update signature instead of prompting, or for apps
## that reject userdebug (Build.TYPE check). Run BOTH or NEITHER so boot.img matches the ROM.
## See BUILD.md ("sign your builds") and historical/signing-investigation.md.
kernel-user:
	$(MAKE) kernel LUNCH=lineage_g710ulm-cp2a-user

rom-user:
	$(MAKE) rom LUNCH=lineage_g710ulm-cp2a-user

## Open an interactive bash inside the container, with the tree at /src. Use it to
## rebuild individual targets by hand (run . build/envsetup.sh and lunch there first).
shell:
	mkdir -p $(SRC) $(CCACHE)
	$(RUN_TTY) bash

## Wipe local state in every source project (force checkout + clean) and remove out/.
## Use before a from-scratch re-sync. The vendor files and this repo survive.
clean-src:
	-$(CONTAINER_TOOL) run --rm -v $(SRC):/src:z $(IMAGE) sh -c 'cd /src && repo forall -c "git checkout -f && git clean -fdx" && rm -rf out'
## Remove the build container image ($(IMAGE)) from the container runtime.
## Frees its disk space. Re-run `make image` to rebuild it.
clean-container-toolkit:
	-$(CONTAINER_TOOL) rmi $(IMAGE)
