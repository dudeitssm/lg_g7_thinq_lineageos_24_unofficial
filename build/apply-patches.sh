#!/bin/sh
# Re-create the local porting commits on top of the pinned base commits.
# Run inside the build container with the tree at /src and this project at /proj:
#   `... g7los24-build sh -c 'git config --global user.name "g7los24-build"; git config --global user.email g7los24@localhost.invalid; sh /proj/build/apply-patches.sh'`
#
# The patches under /proj/build/patches/<project>/ are `git format-patch` output
# of the reference dev tree's local commits.
# The kernel series (build/patches/kernel_lge_sdm845/) is sonseh's 16 patches,
# hosted verbatim from his release zip; see that dir's README.md for provenance.
# Each series applies cleanly to exactly one pinned base commit, and apply()
# resets the project to that base first, so this script is idempotent: re-run
# it any number of times without a sync in between.
set -eu

apply() { # $1 = project path, $2 = pinned base SHA, $3 = patch dir under /proj/build/patches.
    local proj="$1" base="$2" dir="$3" n=0 f
    cd "/src/$proj"
    # Clear any half-finished am from a prior failed run.
    git am --abort >/dev/null 2>&1 || true
    git checkout -B g710ulm-24.0 "$base"
    for f in "/proj/build/patches/$dir"/*.patch; do
        git am "$f"
        n=$((n + 1))
    done
    echo "applied $n patch(es) to $proj (branch g710ulm-24.0, base $(echo "$base" | cut -c1-8))"
}

apply build/soong e25cd8c9937ec7a739a209a310986064d4785dce build_soong
apply device/lge/g710ulm ea06a35f8b1f5f490a55f4abff93ce8149201239 device_lge_g710ulm
apply device/lge/sdm845-common 31815e4878a228df0ee486b38f3dc755a23d42fc device_lge_sdm845-common
apply kernel/lge/sdm845 16c83a1f965b45dc6707a5d5afdb0904b419aff2 kernel_lge_sdm845
apply packages/modules/Connectivity 7c04d866538e6f689823b769fb5c1e614ca0e295 packages_modules_Connectivity
apply packages/modules/DnsResolver 0aeaf9d222ec761b9e0443a01c7a06590b9d1b4f packages_modules_DnsResolver
apply system/core 65d661b1a536701e8b118be4e9728d7b5ca727c9 system_core
apply system/libhidl 061055fc4dad78e5d25a77d9217001794656f16b system_libhidl
apply system/netd fb7e47052620fd1139522e2b3d1343c8680f7c0f system_netd
apply system/vold 98ced3cebfbd68ac216f0ed2a13e450fe237363c system_vold
apply system/zygote 166764c54adc90f0f375da0e8a692042b28604b6 system_zygote
apply vendor/lge/sdm845-common 4819fd7edffe796b2e89e7d75e328cb1e0efc13f vendor_lge_sdm845-common
apply vendor/lineage a0465dc2d15a12d6aa39242cf5ff33a977cf27cc vendor_lineage

echo
echo "DONE."
echo "Next: make kernel   (Milestone 1: boot.img + dtbo.img), then make rom."
