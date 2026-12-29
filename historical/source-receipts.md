# Source receipts — verify that your tree matches ours

(Moved from BUILD.md on 2026-12-23 so the build guide stays short. The content below is
unchanged.)

You do not need this step. It proves that your tree is the same as the one we
tested. The real test of a build is flashing it. This step verifies the inputs.

The source tree contains 1,254 separate code repositories (the manifest calls
them "projects"). Every saved state of a repository has a version ID: a long
string called a SHA. A SHA works like a fingerprint. Two copies with the same
SHA contain the same files.

This repository ships four receipts under `historical/`:

- `reference-tree-state-20261221.txt` — one line per project: the name of the
  project and the exact version our tested build used. This is the receipt
  for the build we flashed and verified on-device.
- `fresh-tree-state-20261224.txt` — the same list, produced on a second
  machine that built from this repository alone. The two receipts differ in
  exactly 13 lines, and we explain every difference below. This pair is the
  proof that the recipe works on a clean machine.
- `reference-tree-hashes-20261221.txt` — content fingerprints for the 13
  special projects listed below.
- `reference-resolved-manifest-20261221.xml` — the same receipt in XML form,
  with download details. The build tooling uses it. You do not need it.

To verify your own tree, run this after `make apply-patches`:

    cd source
    for p in $(cat .repo/project.list); do
      printf '%s\t%s\n' "$p" "$(git -C "$p" rev-parse HEAD)"
    done > ../my-tree-state.txt
    cd ..
    diff <(sort my-tree-state.txt) <(sort historical/reference-tree-state-20261221.txt)

Expected result: exactly 13 project lines differ, and only these: build/soong,
device/lge/g710ulm, device/lge/sdm845-common, packages/modules/Connectivity,
packages/modules/DnsResolver, system/core, system/libhidl, system/netd,
system/vold, system/zygote, vendor/lge/sdm845-common, vendor/lineage, and
kernel/lge/sdm845.

Why 13? These projects carry local changes on top of the base version.
make apply-patches replays all of them: our port patches plus sonseh's
16-patch kernel series. The
replay stamps the date it runs. So their version IDs differ from machine to
machine even when the content is identical. The other 1,241 lines must match
exactly. If a line outside these 13 differs, your tree is not in the state
`make apply-patches` leaves it in: run `make sync`, then
`make apply-patches`, and verify again.

To compare content instead of version IDs for those 13 projects, replace
`rev-parse HEAD` with `rev-parse 'HEAD^{tree}'` in the loop above and compare
against `historical/reference-tree-hashes-20261221.txt`. The 12 non-kernel
lines must match the file. The kernel line now expects
60ba438b4fe13f782ac5ee41584ab4cde1c94fa0 (org base + sonseh's 16 patches), not
the file's dated value e5b1b63f51b63dfa180e8135f1a574fa70e2dfe3. That legacy
value came from a git-init'd snapshot whose fresh index dropped five
.gitignore-ignored files.
