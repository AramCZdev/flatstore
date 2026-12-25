#!/usr/bin/env bash
# Restore the local OSTree repo/ state from Cloudflare R2.
#
# repo/ is gitignored, so a fresh GitHub Actions runner has no signed repo to
# build into or re-sign. R2 is the source of truth: this script copies the whole
# bucket (website + signed OSTree metadata + objects) into ./repo before
# building/signing, so upload-r2.sh can safely sync back afterwards.
#
# Credentials come from GitHub Actions secrets (env vars) or .r2.env.
#
# Usage:
#   ./scripts/sync-repo-from-r2.sh

set -euo pipefail

REPO_ROOT="$(git rev-parse --show-toplevel)"
cd "$REPO_ROOT"

# shellcheck disable=SC1091
source "$REPO_ROOT/scripts/r2-env.sh"

REPO_DIR="${REPO_DIR:-repo}"
mkdir -p "$REPO_DIR"

# R2/S3 does not store empty directories, but OSTree expects these to exist
# (otherwise `ostree refs` fails with "opendir(refs/remotes): No such file").
mkdir -p \
  "$REPO_DIR/refs/heads" \
  "$REPO_DIR/refs/remotes" \
  "$REPO_DIR/refs/mirrors" \
  "$REPO_DIR/objects" \
  "$REPO_DIR/state" \
  "$REPO_DIR/tmp/cache" \
  "$REPO_DIR/extensions" \
  "$REPO_DIR/summaries"

echo "==> Restoring $REPO_DIR/ from r2:$R2_BUCKET/"
rclone copy "r2:$R2_BUCKET/" "$REPO_DIR/" \
  --checksum --fast-list --transfers 16 --checkers 32

for file in config summary summary.idx summary.sig summary.idx.sig; do
  if [ ! -s "$REPO_DIR/$file" ]; then
    echo "Restore failed: $REPO_DIR/$file is missing or empty." >&2
    exit 1
  fi
done

echo "Restored signed repository from R2."
