#!/usr/bin/env bash
# Generate the .flatpakrepo file for Flatstore.
#
# A .flatpakrepo file is a small INI config that tells Flatpak where the repo
# is and which GPG public key to trust. Users add it with one URL:
#   flatpak remote-add --if-not-exists flatstore https://flatstore.purplecontroller.com/flatstore.flatpakrepo
#
# This script embeds the PUBLIC key only (base64). Never embed a private key.
#
# Usage:
#   ./scripts/generate-flatpakrepo.sh <GPG_KEY_ID> [BASE_URL]

set -euo pipefail

KEY_ID="${1:-}"
BASE_URL="${2:-${BASE_URL:-https://flatstore.purplecontroller.com}}"
REPO_DIR="${REPO_DIR:-repo}"
TITLE="${TITLE:-Flatstore}"
HOMEPAGE="${HOMEPAGE:-https://flatstore.purplecontroller.com}"
COMMENT="${COMMENT:-Independent Flatpak repository by Purple Controller / AramCZ}"
BRANCH="${BRANCH:-stable}"
OUT_FILE="${REPO_DIR}/flatstore.flatpakrepo"

if [ -z "$KEY_ID" ]; then
  echo "Usage: $0 <GPG_KEY_ID> [BASE_URL]" >&2
  exit 2
fi

mkdir -p "$REPO_DIR"

# Export the PUBLIC key and base64-encode it in a single line.
GPG_KEY_B64="$(gpg --export "$KEY_ID" | base64 | tr -d '\n')"
if [ -z "$GPG_KEY_B64" ]; then
  echo "Failed to export GPG public key for '$KEY_ID'" >&2
  exit 1
fi

cat > "$OUT_FILE" <<EOF
[Flatpak Repo]
Title=${TITLE}
Url=${BASE_URL}
Homepage=${HOMEPAGE}
Comment=${COMMENT}
Description=${COMMENT}
DefaultBranch=${BRANCH}
GPGKey=${GPG_KEY_B64}
EOF

# Keep the website copy in sync (site/ is staged into repo/ for upload).
SITE_DIR="${SITE_DIR:-site}"
if [ -d "$SITE_DIR" ]; then
  cp "$OUT_FILE" "$SITE_DIR/flatstore.flatpakrepo"
  echo "Wrote $SITE_DIR/flatstore.flatpakrepo"
fi

echo "Wrote $OUT_FILE"
echo "  Url: $BASE_URL"
echo "  Key: $KEY_ID (public key embedded)"
