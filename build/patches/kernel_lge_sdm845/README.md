# Kernel patch series — sonseh's 16-patch A17 adaptation for the SDM845 kernel

These 16 patches are sonseh's kernel series for the shared LG SDM845 family tree.
They live here so the build needs no external download. `make apply-patches` applies
them in filename order on top of the pinned official base commit:

    repo:   LineageOS/android_kernel_lge_sdm845, branch lineage-22.2
    base:   16c83a1f965b45dc6707a5d5afdb0904b419aff2
    result tree hash after applying all 16: 60ba438b4fe13f782ac5ee41584ab4cde1c94fa0

## Provenance

- Authorship: 14 patches by sonseh (https://github.com/sonseh), plus two upstream
  cherry-picks kept with their original authors. Patch 0008 is by kyasu. Patch 0009
  is by Thiébaud Weksteen (Google). Every file keeps its mail header with the author line.
- Original carrier: `sources-24.0-20261212-judyp.zip` from sonseh's release
  `24.0-20261212` of lg-v35-judyp-lineage (https://github.com/sonseh/lg-v35-judyp-lineage/releases/tag/24.0-20261212).
  Zip sha256: 1ad7bd504a06c64b74f569e2accbd222fba0c058b7fc9519810bfdfcc0ec78c.
- sonseh's own notes (patches/README.txt inside that zip) state: "kernel/lge/sdm845:
  16 patch(es) over 16c83a1f965b", applied with git am. The DEBUG-named commits are
  temporary diagnostics. The series reverts each one later. The net delta carries
  none of them.
- Extracted from the zip on 2026-12-25 and hosted here byte-for-byte unchanged.

## Equivalence proof (2026-12-25)

Applying these 16 patches to the base above reproduces sonseh's pre-patched kernel
snapshot byte-for-byte. The run shows zero fuzz and zero rejects. Content+mode diffs
stay clean across all files and symlinks. The snapshot is the tarball
`kernel-lge-sdm845-2b3880329-24.0-20261212.tar.xz` from the same release (sha256
7fbfa0f291ea05966816058914a4ab86964e6d32f9a503f9cda59b6ea60d8836). Full record:
historical/REPORT.md (entries of 2026-12-25 and 2026-12-26).

Note on tree hashes: a plain `git init` + `git add -A` of the snapshot yields tree
hash e5b1b63f51b63dfa180e8135f1a574fa70e2dfe3. The kernel's own .gitignore rules
(`.gitignore:.*`, `arch/sh/boot/.gitignore:vmlinux*`) keep five upstream-tracked
files out of a fresh index. The on-disk content is identical either way. The build
reads from disk.
