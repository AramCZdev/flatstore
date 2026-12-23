#!/usr/bin/env bash
# Copy the generated static website into the repo directory for local serving.
#
# Flatpak expects repository files at the root of the served directory.
# The website can be staged at the same root without changing Flatpak.
#
# Usage:
#   ./scripts/stage-site.sh

set -euo pipefail

REPO_DIR="${REPO_DIR:-repo}"
SITE_DIR="${SITE_DIR:-site}"

if [ ! -d "$REPO_DIR" ]; then
  echo "Repo not found: $REPO_DIR" >&2
  exit 2
fi

if [ ! -f "$SITE_DIR/catalog.json" ]; then
  echo "Catalog not found: $SITE_DIR/catalog.json" >&2
  echo "Run: python3 scripts/generate-catalog.py" >&2
  exit 2
fi

echo "==> Staging website files into $REPO_DIR"

# Replace only website assets owned by Flatstore. Never touch OSTree files.
rm -rf "$REPO_DIR/icons" "$REPO_DIR/metadata"

for file in index.html styles.css app.js catalog.json apps-meta.json stats.json privacy.html flatstore.flatpakrepo; do
  if [ -f "$SITE_DIR/$file" ]; then
    cp "$SITE_DIR/$file" "$REPO_DIR/$file"
  fi
done

cp -R "$SITE_DIR/icons" "$REPO_DIR/icons"
cp -R "$SITE_DIR/metadata" "$REPO_DIR/metadata"

echo "Staged website. Open http://localhost:8000/ after starting scripts/serve-local.sh"
