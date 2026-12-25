#!/usr/bin/env python3
"""Detect newly added Flatpak app manifests between two git refs.

Used by .github/workflows/publish.yml to decide whether flatpak-builder needs
to run before signing and publishing. An "added app" means a new manifest at
apps/<app-id>/<app-id>.(yml|yaml|json) with a valid reverse-DNS app ID.

Outputs to GITHUB_OUTPUT (when set):
  apps      JSON array of app IDs
  has_apps  "true" or "false"

Usage:
  python3 scripts/detect-added-apps.py [BASE_SHA] [HEAD_SHA]
"""

from __future__ import annotations

import json
import os
import re
import subprocess
import sys

APP_ID_RE = re.compile(r"^[A-Za-z0-9_]+(\.[A-Za-z0-9_]+){2,}$")
SHA_RE = re.compile(r"^[0-9a-fA-F]{40}$")
MANIFEST_RE = re.compile(r"^apps/([^/]+)/\1\.(yml|yaml|json)$")
EMPTY_TREE = "4b825dc642cb6eb9a060e54bf8d69288fbee4904"


def git(*args: str) -> str:
    result = subprocess.run(
        ["git", *args], check=False, capture_output=True, text=True
    )
    if result.returncode != 0:
        raise RuntimeError(result.stderr.strip() or " ".join(["git", *args]))
    return result.stdout.strip()


def resolve_base(base: str, head: str) -> str:
    if base and not SHA_RE.fullmatch(base):
        # Accept short SHAs and refs too, but reject anything that is not a commit.
        check = subprocess.run(
            ["git", "rev-parse", "--verify", "--quiet", f"{base}^{{commit}}"],
            check=False,
            capture_output=True,
        )
        return check.stdout.decode().strip() if check.returncode == 0 else ""
    if base:
        check = subprocess.run(
            ["git", "cat-file", "-e", f"{base}^{{commit}}"],
            check=False,
            capture_output=True,
        )
        if check.returncode == 0:
            return base

    # Force push, first push, or manual dispatch: fall back to the parent of
    # HEAD, or the empty tree for an initial commit.
    parents = git("rev-list", "--parents", "-n", "1", head).split()
    return parents[1] if len(parents) > 1 else EMPTY_TREE


def main() -> int:
    base = resolve_base(sys.argv[1] if len(sys.argv) > 1 else "", "HEAD")
    head = sys.argv[2] if len(sys.argv) > 2 else "HEAD"

    diff = git("diff", "--diff-filter=A", "--name-only", base, head, "--", "apps")
    app_ids = {
        match.group(1)
        for line in diff.splitlines()
        if (match := MANIFEST_RE.match(line.strip()))
        and APP_ID_RE.fullmatch(match.group(1))
    }

    # workflow_dispatch can force a rebuild of an existing app.
    forced = (os.environ.get("FORCE_APP_ID") or "").strip()
    if forced:
        if not APP_ID_RE.fullmatch(forced):
            raise ValueError(f"Invalid app ID: {forced}")
        app_ids.add(forced)

    apps = sorted(app_ids)

    apps_json = json.dumps(apps)
    print(f"base={base} head={head}")
    print(f"added apps ({len(apps)}): {apps_json}")

    output = os.environ.get("GITHUB_OUTPUT")
    if output:
        with open(output, "a", encoding="utf-8") as handle:
            handle.write(f"apps={apps_json}\n")
            handle.write(f"has_apps={'true' if apps else 'false'}\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
