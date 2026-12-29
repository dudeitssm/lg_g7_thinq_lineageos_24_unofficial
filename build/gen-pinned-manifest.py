#!/usr/bin/env python3
"""Generate build/pinned-manifest-g710ulm.xml from the current source tree.

The output is a fully-resolved snapshot manifest: every project pinned to the
exact commit the tested build used, so a fresh `repo sync` reproduces it. It is
the community-standard "pin what you synced" artifact (repo writes the
resolved form to .repo/build-manifest.xml. We ship an adjusted copy).

Why corrections? Three passes fix what a fresh sync could not download:

1. Base substitution. A few projects carry LOCAL-ONLY commits that exist on no
   remote (sonseh's git-am'd patch series, this port's device-tree and kernel
   commits from build/patches/). For each, the snapshot records the
   FETCHABLE BASE instead - the commit make sync must land on so
   `make apply-patches` can replay them on top:
     - if the project's upstream attribute is a full SHA, that is the base.
     - otherwise the base comes from build/local-manifest-g710ulm.xml (which
       pins every addition/override to a full SHA).
   Only the revision attribute changes. All other attributes stay verbatim.
   They encode the download source (e.g. remote="aosp" =
   android.googlesource.com). The original sync proved them fetchable.
   (Rebuilding lines from scratch once dropped remote="aosp" from DnsResolver,
   which 404'd on a fresh machine - 2026-12-23 retest.)

2. SHA-upstream normalization. The resolved snapshot records SHA-pinned
   projects (pinned by revision with no explicit branch) as upstream=<sha>.
   That is not fetchable on a fresh sync: repo builds a literal
   refs/heads/<sha> refspec from it and the ref exists on no remote
   (fatal, 2026-12-25). The generator rewrites such entries to the project's
   effective upstream ref (remote-level revision if set, else default
   revision) plus clone-depth="1". With a SHA revision and depth set, repo
   fetches the SHA directly from the remote (github + googlesource verified
   2026-12-25), so pins survive branch movement.

3. Live ref verification (network). Every remaining non-SHA upstream ref must
   still exist on its remote. A missing ref aborts generation. Never emit a
   manifest referencing a dead ref.

Usage (from the repo root, with ./source synced + patches applied):
    `python3 build/gen-pinned-manifest.py`
"""
import hashlib
import io
import re
import subprocess
import sys
import xml.etree.ElementTree as ET

ROOT = "."
BM = "source/.repo/build-manifest.xml"
LOCAL = "build/local-manifest-g710ulm.xml"
OUT = "build/pinned-manifest-g710ulm.xml"
SHA40 = re.compile(r"^[0-9a-f]{40}$")


def git(path, *args):
    return subprocess.run(
        ["git", "-C", f"{ROOT}/source/{path}", *args],
        capture_output=True, text=True, check=True,
    ).stdout.strip()


def main():
    # Fetchable bases from the local manifest (additions + overrides).
    bases = {}
    for el in ET.parse(f"{ROOT}/{LOCAL}").getroot():
        if el.tag == "project" and el.get("revision") and SHA40.match(el.get("revision")):
            bases[el.get("name")] = el.get("revision")
        elif el.tag == "extend-project" and el.get("revision") and SHA40.match(el.get("revision")):
            bases[el.get("name")] = el.get("revision")

    raw = open(f"{ROOT}/{BM}").read()
    tree = ET.parse(f"{ROOT}/{BM}")
    root = tree.getroot()

    lines = raw.splitlines(keepends=True)
    fixed, aborted = [], []
    for p in root.findall("project"):
        name, rev = p.get("name"), p.get("revision")
        path = p.get("path") or name
        ahead = git(path, "rev-list", "--count", "HEAD", "--not", "--remotes")
        if int(ahead) == 0:
            continue
        base = bases.get(name)
        if not base:
            aborted.append((path, rev[:12], f"{ahead} local-only commit(s), no base in {LOCAL}"))
            continue
        # Surgical edit: change ONLY the revision attribute to the fetchable
        # base; preserve every other attribute byte-for-byte (see docstring).
        replaced = False
        for i, l in enumerate(lines):
            if f'name="{name}"' in l and f'path="{path}"' in l and 'revision="' in l:
                if not l.rstrip().endswith("/>"):
                    aborted.append((path, rev[:12], f"multi-line entry, {ahead} ahead"))
                    break
                lines[i] = re.sub(r'revision="[^"]*"', f'revision="{base}"', l, count=1)
                fixed.append((path, rev[:12], base[:12]))
                replaced = True
                break
        if not replaced and not any(a[0] == path for a in aborted):
            aborted.append((path, rev[:12], "entry line not found"))

    # Pass 2: SHA-upstream normalization. The resolved form records
    # SHA-pinned projects as upstream=<sha>; a fresh sync cannot fetch that
    # (refs/heads/<sha> exists on no remote). Rewrite to the effective
    # upstream ref of the project's remote + clone-depth="1", so repo
    # fetches the pinned SHA directly from the remote (see docstring).
    base = ET.parse(f"{ROOT}/source/.repo/manifests/default.xml").getroot()
    default_rev = base.find("default").get("revision")
    remote_revs = {r.get("name"): r.get("revision") for r in base.findall("remote")}
    normalized = []
    for p in root.findall("project"):
        up = p.get("upstream")
        if not (up and SHA40.match(up)):
            continue
        name, path = p.get("name"), p.get("path") or p.get("name")
        eff = remote_revs.get(p.get("remote")) or default_rev
        for i, l in enumerate(lines):
            if f'name="{name}"' in l and f'path="{path}"' in l:
                nl = re.sub(r'upstream="[^"]*"', f'upstream="{eff}"', l)
                nl = re.sub(r'dest-branch="[^"]*"', f'dest-branch="{eff}"', nl)
                if 'clone-depth="' not in nl:
                    nl = nl.replace("/>", ' clone-depth="1"/>')
                lines[i] = nl
                normalized.append(path)
                break

    if aborted:
        print("ABORT - refusing to emit an unpinnable manifest:", file=sys.stderr)
        for path, rev, why in aborted:
            print(f"  {path}: HEAD={rev} - {why}", file=sys.stderr)
        sys.exit(1)

    header = [
        '<?xml version="1.0" encoding="UTF-8"?>',
        "<!--",
        "  PINNED MANIFEST - generated by build/gen-pinned-manifest.py, do not edit.",
        "  Resolved snapshot of the tested g710ulm build (tree state 2026-12-21):",
        "  every project pinned to the exact commit that was checked out. Source:",
        "  source/.repo/build-manifest.xml, with local-only commits replaced by",
        "  their fetchable bases (re-created by make apply-patches).",
        f"  {len(fixed)} base substitution(s): " + ", ".join(p for p, _, _ in fixed) + ".",
    ]
    if normalized:
        header.append(
            f"  {len(normalized)} SHA-upstream entr(y/ies) normalized to fetchable refs: "
            + ", ".join(normalized) + ".")
    header += [
        "  Used by `make sync` when PINNED=true (the default). After a deliberate",
        "  re-base: re-sync, then regenerate this file and commit it.",
        "-->",
    ]
    body = [l for l in lines if not l.startswith("<?xml")]

    # Pass 3: live ref verification (network), against the FINAL project lines.
    check = ET.parse(io.BytesIO(("\n".join(header) + "\n" + "".join(body)).encode()))
    remotes = {r.get("name"): r.get("fetch") for r in check.getroot().findall("remote")}

    def url_for(p):
        f = remotes[p.get("remote") or "github"]
        if f == "..":
            f = "https://github.com/"  # empirical resolution of the relative URL
        return f.rstrip("/") + "/" + p.get("name")

    checked, verified = set(), 0
    for p in check.getroot().findall("project"):
        up = p.get("upstream")
        if not (up and not SHA40.match(up)):
            continue
        ref = up if up.startswith("refs/") else "refs/heads/" + up
        key = (url_for(p), ref)
        if key in checked:
            continue
        checked.add(key)
        res = subprocess.run(
            ["git", "ls-remote", url_for(p),
             ref + ("^{}" if ref.startswith("refs/tags/") else "")],
            capture_output=True, text=True, timeout=60)
        if res.returncode != 0:
            print(f"ABORT - ls-remote failed for {url_for(p)} {ref}: {res.stderr.strip()}",
                  file=sys.stderr)
            sys.exit(1)
        if not res.stdout.strip():
            print(f"ABORT - upstream ref {ref} not found at {url_for(p)} "
                  f"(project {p.get('path') or p.get('name')})", file=sys.stderr)
            sys.exit(1)
        verified += 1
    header.insert(len(header) - 1, f"  {verified} upstream ref(s) verified live at generation.")

    out = "\n".join(header) + "\n" + "".join(body)

    # Final guard: every project revision in the output must be a full SHA.
    bad = [p.get("path") or p.get("name") for p in check.getroot().findall("project")
           if not SHA40.match(p.get("revision") or "")]
    if bad:
        print(f"ABORT - non-SHA revisions in output: {bad}", file=sys.stderr)
        sys.exit(1)

    with open(f"{ROOT}/{OUT}", "w") as f:
        f.write(out)
    digest = hashlib.sha256(out.encode()).hexdigest()
    print(f"wrote {OUT}: {len(root.findall('project'))} projects, "
          f"{len(fixed)} base substitutions, {len(normalized)} sha-upstream entries normalized, "
          f"{verified} refs verified")
    print(f"sha256: {digest}")


if __name__ == "__main__":
    main()
