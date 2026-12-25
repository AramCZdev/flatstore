#!/usr/bin/env bash
# Upload the signed local repo/ contents to Cloudflare R2.
#
# Credentials come from GitHub Actions secrets (env vars) in CI, or from the
# gitignored .r2.env locally. NEVER commit .r2.env (it contains secrets).
#
# One-time local setup:
#   1) Install rclone (https://rclone.org/install/)
#   2) Copy .r2.env.example to .r2.env and fill in your values
#   3) Run: ./scripts/upload-r2.sh

set -euo pipefail

REPO_ROOT="$(git rev-parse --show-toplevel)"
cd "$REPO_ROOT"

REPO_DIR="${REPO_DIR:-repo}"

if [ ! -d "$REPO_DIR" ]; then
  echo "Repo not found: $REPO_DIR (build and sign first)" >&2
  exit 2
fi

# shellcheck disable=SC1091
source "$REPO_ROOT/scripts/r2-env.sh"

# Quick sanity check: don't upload an incomplete or unsigned repo by accident.
for file in summary summary.idx summary.sig summary.idx.sig; do
  if [ ! -s "$REPO_DIR/$file" ]; then
    echo "Refusing to upload: $REPO_DIR/$file is missing or empty." >&2
    if [[ "$file" == *.sig ]]; then
      echo "Run ./scripts/sign-repo.sh <GPG_KEY_ID> first." >&2
    else
      echo "Build/update the OSTree repository before uploading." >&2
    fi
    exit 1
  fi
done

# OSTree objects are content-addressed and never change: cache them for a year
# at Cloudflare's edge so app installs/downloads are fast. Set R2_REFRESH_HEADERS=1
# once to rewrite Cache-Control on objects uploaded before these headers existed.
REFRESH_FLAGS=()
if [ "${R2_REFRESH_HEADERS:-0}" = "1" ]; then
  REFRESH_FLAGS=(--ignore-times)
fi

if [ "${R2_SKIP_OBJECTS:-0}" != "1" ]; then
  echo "==> Uploading $REPO_DIR/objects/ to r2:$R2_BUCKET/objects/ (immutable, long cache)"
  rclone sync "$REPO_DIR/objects/" "r2:$R2_BUCKET/objects/" \
    --header "Cache-Control: public, max-age=31536000, immutable" \
    --progress --checksum --fast-list --transfers 16 --checkers 32 \
    "${REFRESH_FLAGS[@]}"
fi

echo "==> Uploading website + OSTree metadata to r2:$R2_BUCKET/ (short cache)"
rclone sync "$REPO_DIR/" "r2:$R2_BUCKET/" \
  --exclude "objects/**" \
  --header "Cache-Control: public, max-age=60, must-revalidate" \
  --progress --checksum --fast-list --transfers 16 --checkers 32 \
  "${REFRESH_FLAGS[@]}"

for file in summary summary.idx summary.sig summary.idx.sig; do
  if ! rclone lsf "r2:$R2_BUCKET/$file" >/dev/null 2>&1; then
    echo "Upload check failed: R2 is missing $file." >&2
    exit 1
  fi
done

echo
PUBLIC_URL="${R2_PUBLIC_URL:-https://<your-public-r2-url>}"
PUBLIC_URL="${PUBLIC_URL%/}"
case "$PUBLIC_URL" in
  http://*|https://*) ;;
  *) PUBLIC_URL="https://$PUBLIC_URL" ;;
esac

echo "Upload complete. Verify:"
echo "  curl -I $PUBLIC_URL/summary.idx"
