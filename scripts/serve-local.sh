#!/usr/bin/env bash
# Serve the local OSTree repo over HTTP for localhost testing.
#
# Flatpak can add a remote pointing at a .flatpakrepo URL. Serving the repo
# directory makes that URL available on your machine.
#
# Usage:
#   ./scripts/serve-local.sh [port]

set -euo pipefail

PORT="${1:-8000}"
REPO_DIR="${REPO_DIR:-repo}"

if [ ! -d "$REPO_DIR" ]; then
  echo "Repo not found: $REPO_DIR" >&2
  exit 2
fi

echo "Serving $REPO_DIR at http://localhost:${PORT}/"
echo "Add remote with:"
echo "  flatpak remote-add --user --if-not-exists flatstore-local http://localhost:${PORT}/flatstore.flatpakrepo"
echo
exec python3 -m http.server --directory "$REPO_DIR" "$PORT"
