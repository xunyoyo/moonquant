#!/usr/bin/env python3
"""Compile and run every MoonBit code block in README.md, one block at a time.

Conventions the README has to follow (all fences are plain Markdown):

  ```moonbit   (or ```mbt)   a complete program with `fn main { ... }`
  ```moonpkg                 the `import { ... }` list used as moon.pkg for
                             every moonbit block (the script adds the
                             executable-package option itself)
  ```output                  optional; if it directly follows a moonbit block,
                             the block's stdout must match it. Numbers are
                             compared with a relative tolerance of 1e-12, all
                             other tokens exactly.

How it works: a throw-away workspace is created in a temporary directory,
outside the repository.

  <work>/moon.work            members = [<repo root>, "./check"]
  <work>/check/moon.mod       depends on xunyoyo/moonquant at the repo version
  <work>/check/bNN/           one executable package per README block

so the blocks see the module the way a user's project would, and the
repository itself is never written to. Each block is run with
`moon run bNN --target <t>` for every requested backend. The exit status is
non-zero if any block fails to build, exits non-zero, or prints something
different from its `output` block, or if the README has no moonbit block.

Example (on the build host):

  python3 scripts/check_readme.py --moon ~/.moon-moonquant/bin/moon

The script lives in scripts/ rather than under ql/ or a package directory so
that it is not part of any MoonBit package; it is listed in .moonignore and is
not shipped to mooncakes.
"""

import argparse
import math
import os
import re
import shutil
import subprocess
import sys
import tempfile

FENCE = re.compile(r"^(\s*)(`{3,})\s*([A-Za-z0-9_+-]*)")
CODE_LANGS = {"mbt", "moonbit"}


def parse_fences(text):
    """Return a list of (lang, body, start_line) for every fenced block."""
    blocks = []
    lines = text.splitlines()
    i = 0
    while i < len(lines):
        m = FENCE.match(lines[i])
        if not m:
            i += 1
            continue
        indent, ticks, lang = m.group(1), m.group(2), m.group(3).lower()
        start = i + 1
        body = []
        i += 1
        while i < len(lines):
            close = re.match(r"^\s*(`{%d,})\s*$" % len(ticks), lines[i])
            if close:
                break
            body.append(lines[i][len(indent):] if lines[i].startswith(indent) else lines[i])
            i += 1
        blocks.append((lang, "\n".join(body) + "\n", start))
        i += 1
    return blocks


def numbers_close(a, b, rel=1e-12):
    return math.isclose(a, b, rel_tol=rel, abs_tol=0.0) or a == b


def same_output(actual, expected):
    a_lines = [l.rstrip() for l in actual.strip().splitlines()]
    e_lines = [l.rstrip() for l in expected.strip().splitlines()]
    if len(a_lines) != len(e_lines):
        return False
    for a_line, e_line in zip(a_lines, e_lines):
        a_tok, e_tok = a_line.split(), e_line.split()
        if len(a_tok) != len(e_tok):
            return False
        for a, e in zip(a_tok, e_tok):
            if a == e:
                continue
            try:
                if not numbers_close(float(a), float(e)):
                    return False
            except ValueError:
                return False
    return True


def read_version(repo):
    with open(os.path.join(repo, "moon.mod"), encoding="utf-8") as f:
        m = re.search(r'^version\s*=\s*"([^"]+)"', f.read(), re.M)
    if not m:
        sys.exit("cannot find version in moon.mod")
    return m.group(1)


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    here = os.path.dirname(os.path.abspath(__file__))
    repo_default = os.path.dirname(here)
    ap.add_argument("--repo", default=repo_default, help="module root (default: parent of scripts/)")
    ap.add_argument("--readme", default=None, help="default: <repo>/README.md")
    ap.add_argument("--moon", default=os.environ.get("MOON", "moon"), help="moon executable")
    ap.add_argument("--targets", default="native,wasm-gc", help="comma separated backends")
    ap.add_argument("--work", default=None, help="work directory (default: a fresh temp dir)")
    ap.add_argument("--keep", action="store_true", help="keep the work directory")
    ap.add_argument("--jobs", default="8")
    ap.add_argument("--timeout", type=int, default=1800, help="seconds per moon run")
    args = ap.parse_args()

    repo = os.path.abspath(args.repo)
    readme = args.readme or os.path.join(repo, "README.md")
    with open(readme, encoding="utf-8") as f:
        fences = parse_fences(f.read())

    pkg_blocks = [b for b in fences if b[0] == "moonpkg"]
    if len(pkg_blocks) != 1:
        sys.exit("README needs exactly one ```moonpkg block, found %d" % len(pkg_blocks))
    imports = pkg_blocks[0][1].rstrip() + "\n"

    code = []  # (index into fences)
    for idx, (lang, _, _) in enumerate(fences):
        if lang in CODE_LANGS:
            code.append(idx)
    if not code:
        sys.exit("no ```moonbit / ```mbt blocks found in %s" % readme)

    work = args.work or tempfile.mkdtemp(prefix="readme-check-")
    check = os.path.join(work, "check")
    os.makedirs(check, exist_ok=True)
    with open(os.path.join(work, "moon.work"), "w", encoding="utf-8") as f:
        f.write('members = [\n  "%s",\n  "./check",\n]\n' % repo)
    with open(os.path.join(check, "moon.mod"), "w", encoding="utf-8") as f:
        f.write('name = "readme/check"\n\nversion = "0.0.0"\n\nimport {\n  "xunyoyo/moonquant@%s",\n}\n' % read_version(repo))

    targets = [t for t in args.targets.split(",") if t]
    failures = 0
    print("README: %s" % readme)
    print("moon:   %s" % args.moon)
    print("work:   %s" % work)
    print("blocks: %d, targets: %s" % (len(code), ", ".join(targets)))
    for n, idx in enumerate(code, 1):
        lang, body, line = fences[idx]
        name = "b%02d" % n
        if "fn main" not in body:
            print("[FAIL] %s (README line %d): block has no `fn main`" % (name, line))
            failures += 1
            continue
        expected = None
        if idx + 1 < len(fences) and fences[idx + 1][0] == "output":
            expected = fences[idx + 1][1]
        pkg_dir = os.path.join(check, name)
        os.makedirs(pkg_dir, exist_ok=True)
        with open(os.path.join(pkg_dir, "main.mbt"), "w", encoding="utf-8") as f:
            f.write(body)
        with open(os.path.join(pkg_dir, "moon.pkg"), "w", encoding="utf-8") as f:
            f.write(imports + '\npkgtype(kind: "executable")\n')
        for target in targets:
            cmd = [args.moon, "run", name, "--target", target, "-j", args.jobs]
            try:
                p = subprocess.run(cmd, cwd=check, capture_output=True, text=True, timeout=args.timeout)
            except subprocess.TimeoutExpired:
                print("[FAIL] %s %s (README line %d): timeout" % (name, target, line))
                failures += 1
                continue
            status = "ok"
            if p.returncode != 0:
                status = "exit code %d" % p.returncode
            elif expected is not None and not same_output(p.stdout, expected):
                status = "stdout differs from the ```output block"
            if status == "ok":
                print("[PASS] %s %s (README line %d)" % (name, target, line))
            else:
                failures += 1
                print("[FAIL] %s %s (README line %d): %s" % (name, target, line, status))
                print("--- stderr (errors only) ---")
                err = [l for l in p.stderr.splitlines() if "Warning" not in l and ("rror" in l or "failed" in l)]
                print("\n".join(err[:20]) or p.stderr[-2000:])
                if expected is not None:
                    print("--- expected ---\n" + expected)
            print("".join("    | " + l + "\n" for l in p.stdout.splitlines()), end="")

    if not args.keep and not args.work:
        shutil.rmtree(work, ignore_errors=True)
    print("%d block(s), %d target(s): %s" % (len(code), len(targets), "FAILED" if failures else "all passed"))
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
