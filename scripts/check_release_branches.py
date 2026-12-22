#!/usr/bin/env python3
"""Check that fixes and SQL patches are in every release line.

frozen BASE HEAD   Fail when BASE..HEAD touches updates/M/m/p of a published
                   version (tag vM.m.p exists). Upgrades skip that folder.
sync BRANCH...     Branches from oldest to newest, e.g.
                   sync origin/release/4.17 origin/release/4.18 origin/main
                   Fail when an unreleased commit of one branch is missing in a
                   newer one, or when their pending patch folders differ.
"""

from __future__ import annotations

import argparse
import re
import subprocess
import sys

UPDATES = re.compile(r"^dbmodel/schemas/.+/updates/(\d+)/(\d+)/(\d+)/")
PICKED = re.compile(r"\(cherry picked from commit ([0-9a-f]{40})\)")
SKIP = re.compile(r"^(chore|docs|test|ci)(\(.*\))?:|^Merge ")


def git(*args: str, stdin: str | None = None) -> str:
    """Run git and return stdout."""
    return subprocess.run(
        ["git", *args], input=stdin, stdout=subprocess.PIPE, check=True,
        encoding="utf-8", errors="replace",
    ).stdout


def check_frozen(base: str, head: str) -> list[str]:
    """Return changed files that belong to an already published version."""
    tags = set(git("tag", "--list", "v*").split())
    changed = git("diff", "--name-only", "--no-renames", f"{base}...{head}").splitlines()
    errors = []
    for path in changed:
        match = UPDATES.match(path)
        if match and "v" + ".".join(match.groups()) in tags:
            errors.append(f"{path}: v{'.'.join(match.groups())} is published, use a pending version folder")
    return errors


def commits(rev_range: str) -> list[dict]:
    """List non-merge commits with patch-id and cherry-pick origin."""
    patches = git("log", "-p", "--no-merges", "--format=commit %H", rev_range)
    ids = dict(reversed(line.split()) for line in git("patch-id", "--stable", stdin=patches).splitlines())
    result = []
    for entry in git("log", "--no-merges", "--format=%H%x1f%s%x1f%b%x1e", rev_range).split("\x1e"):
        if not entry.strip():
            continue
        sha, subject, body = entry.strip("\n").split("\x1f")
        result.append({"sha": sha, "subject": subject, "patch": ids.get(sha), "picked": set(PICKED.findall(body))})
    return result


def check_commits(old: str, new: str, ignore: list[str]) -> list[str]:
    """Return commits unreleased in old that have no counterpart in new."""
    last_tag = git("describe", "--tags", "--abbrev=0", "--match", "v*", old).strip()
    target = commits(f"{git('merge-base', old, new).strip()}..{new}")
    known = {c["sha"] for c in target} | {sha for c in target for sha in c["picked"]}
    patches = {c["patch"] for c in target if c["patch"]}
    subjects = {c["subject"].lower() for c in target}
    errors = []
    for commit in commits(f"{last_tag}..{old}"):
        if SKIP.match(commit["subject"]) or any(commit["sha"].startswith(sha) for sha in ignore):
            continue
        if ({commit["sha"]} | commit["picked"]) & known:
            continue
        if commit["patch"] in patches or commit["subject"].lower() in subjects:
            continue
        errors.append(f"{old} -> {new}: missing {commit['sha'][:10]} {commit['subject']}")
    return errors


def pending_folders(branch: str) -> tuple[str, dict[str, str]]:
    """Return the version in metadata.txt and the blobs of its patch folders."""
    version = re.search(r"^version=(\S+)", git("show", f"{branch}:metadata.txt"), re.M).group(1)
    return version, folder_blobs(branch, version)


def folder_blobs(branch: str, version: str) -> dict[str, str]:
    """Map every file under updates/<version> to its blob id."""
    blobs = {}
    for line in git("ls-tree", "-r", branch, "dbmodel/schemas").splitlines():
        meta, path = line.split("\t")
        match = UPDATES.match(path)
        if match and ".".join(match.groups()) == version:
            blobs[path] = meta.split()[2]
    return blobs


def check_sync(branches: list[str], ignore: list[str]) -> list[str]:
    """Compare each branch with every newer one."""
    errors = []
    for i, old in enumerate(branches):
        for new in branches[i + 1:]:
            errors += check_commits(old, new, ignore)
            version, ours = pending_folders(old)
            theirs = folder_blobs(new, version)
            errors += [
                f"{old} <> {new}: {path} differs"
                for path in sorted(set(ours) | set(theirs)) if ours.get(path) != theirs.get(path)
            ]
    return errors


def main() -> int:
    """Run the selected check."""
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = parser.add_subparsers(dest="mode", required=True)
    frozen = sub.add_parser("frozen")
    frozen.add_argument("base")
    frozen.add_argument("head")
    sync = sub.add_parser("sync")
    sync.add_argument("branches", nargs="+")
    sync.add_argument("--ignore", action="append", default=[], metavar="SHA", help="commit reviewed as not needed")
    args = parser.parse_args()

    if args.mode == "frozen":
        errors = check_frozen(args.base, args.head)
    else:
        errors = check_sync(args.branches, args.ignore)
    for error in errors:
        print(f"ERROR: {error}")
    print("OK" if not errors else f"{len(errors)} problem(s)")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
