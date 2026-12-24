#!/usr/bin/env bash
# Upload the signed local repo/ contents to Cloudflare R2.
#
# One-time setup:
#   1) Install rclone (https://rclone.org/install/)
#   2) Copy .r2.env.example to .r2.env and fill in your values
#   3) Run: ./scripts/upload-r2.sh
#
# NEVER commit .r2.env (it contains secrets).

set -euo pipefail

REPO_ROOT="$(git rev-parse --show-toplevel)"
cd "$REPO_ROOT"

REPO_DIR="${REPO_DIR:-repo}"
ENV_FILE="${R2_ENV_FILE:-$REPO_ROOT/.r2.env}"

if [ ! -d "$REPO_DIR" ]; then
  echo "Repo not found: $REPO_DIR (build and sign first)" >&2
  exit 2
fi

if [ ! -f "$ENV_FILE" ]; then
  echo "Missing $ENV_FILE" >&2
  echo "Copy .r2.env.example to .r2.env and fill in your R2 credentials." >&2
  exit 2
fi

# Load local credentials (kept out of git).
set -a
# shellcheck disable=SC1090
. "$ENV_FILE"
set +a

: "${R2_ACCOUNT_ID:?Set R2_ACCOUNT_ID in $ENV_FILE}"
: "${R2_ACCESS_KEY_ID:?Set R2_ACCESS_KEY_ID in $ENV_FILE}"
: "${R2_SECRET_ACCESS_KEY:?Set R2_SECRET_ACCESS_KEY in $ENV_FILE}"
: "${R2_BUCKET:?Set R2_BUCKET in $ENV_FILE}"

if ! command -v rclone >/dev/null 2>&1; then
  echo "rclone is not installed. Install it: https://rclone.org/install/" >&2
  exit 2
fi

# Build an ephemeral rclone remote from env vars so you don't need to run
# `rclone config` or export vars every time.
export RCLONE_CONFIG_R2_TYPE=s3
export RCLONE_CONFIG_R2_PROVIDER=Cloudflare
export RCLONE_CONFIG_R2_ACCESS_KEY_ID="$R2_ACCESS_KEY_ID"
export RCLONE_CONFIG_R2_SECRET_ACCESS_KEY="$R2_SECRET_ACCESS_KEY"
export RCLONE_CONFIG_R2_ENDPOINT="https://${R2_ACCOUNT_ID}.r2.cloudflarestorage.com"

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
