#!/usr/bin/env bash
# Check every app submodule under apps/ for new commits on its upstream default
# branch and move the recorded submodule pointer to the latest commit.
#
# This script does NOT commit, push, build, or sign anything. The daily GitHub
# Action runs it and commits/pushes the pointer changes directly to main.
# Building, signing, and publishing still require a separate manual step.
#
# Usage:
#   ./scripts/update-submodules.sh

set -euo pipefail

REPO_ROOT="$(git rev-parse --show-toplevel)"
cd "$REPO_ROOT"

GITMODULES=".gitmodules"
if [ ! -f "$GITMODULES" ]; then
  echo "No .gitmodules file; nothing to update."
  if [ -n "${GITHUB_OUTPUT:-}" ]; then
    echo "changed=no" >> "$GITHUB_OUTPUT"
  fi
  exit 0
fi

changed=0

while IFS= read -r line; do
  path="${line#* }"
  case "$path" in
    apps/*) ;;
    *) continue ;;
  esac

  echo "==> Checking submodule: $path"
  if [ ! -d "$path/.git" ]; then
    git submodule update --init -- "$path"
  fi

  remote_name="origin"
  branch="$(git -C "$path" symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null || true)"
  if [ -n "$branch" ]; then
    branch="${branch#origin/}"
  else
    branch="$(git -C "$path" ls-remote --symref "$remote_name" HEAD \
      | awk '$1 == "ref:" { sub("^refs/heads/", "", $2); print $2; exit }')"
  fi
  if [ -z "$branch" ]; then
    branch="main"
  fi

  git -C "$path" fetch --prune "$remote_name" "$branch"
  target="$(git -C "$path" rev-parse "FETCH_HEAD^{commit}")"
  current="$(git -C "$path" rev-parse HEAD)"

  if [ "$current" != "$target" ]; then
    git -C "$path" checkout --detach "$target"
    git add "$path"
    changed=1
    echo "    Updated $path: ${current:0:12} -> ${target:0:12} (${remote_name}/${branch})"
  else
    echo "    Already up to date (${current:0:12})"
  fi

  # Keep nested submodules, if any, consistent with the checked-out commit.
  git submodule update --init --recursive -- "$path"
done < <(git config --file "$GITMODULES" --get-regexp '^submodule\..*\.path$' || true)

if [ "$changed" -eq 1 ]; then
  echo "Submodule pointers updated (not committed)."
  if [ -n "${GITHUB_OUTPUT:-}" ]; then
    echo "changed=yes" >> "$GITHUB_OUTPUT"
  fi
else
  echo "All app submodules are up to date."
  if [ -n "${GITHUB_OUTPUT:-}" ]; then
    echo "changed=no" >> "$GITHUB_OUTPUT"
  fi
fi
