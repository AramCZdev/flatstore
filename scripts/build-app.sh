#!/usr/bin/env bash
# Build a Flatpak app manifest into a local OSTree repository.
#
# This script RUNS the build commands defined in the manifest. Only use it on
# manifests you have reviewed and trust.
#
# It does NOT sign the repository. Signing is a separate step (see
# scripts/sign-repo.sh) so that build and trust operations stay separate.
#
# Usage:
#   ./scripts/build-app.sh apps/com.purplecontroller.helljump/com.purplecontroller.helljump.yml

set -euo pipefail

if [ "${1:-}" = "" ]; then
  echo "Usage: $0 <path-to-manifest>" >&2
  exit 2
fi

MANIFEST="$1"
REPO_DIR="${REPO_DIR:-repo}"
BUILD_DIR="${BUILD_DIR:-build-dir}"
STATE_DIR="${STATE_DIR:-.flatpak-builder}"
BRANCH="${BRANCH:-stable}"
BUILDER_JOBS="${FLATPAK_BUILDER_JOBS:-}"

if [ ! -f "$MANIFEST" ]; then
  echo "Manifest not found: $MANIFEST" >&2
  exit 2
fi

echo "==> Building manifest: $MANIFEST"
echo "==> OSTree repo:       $REPO_DIR"
echo "==> Build dir:         $BUILD_DIR"
echo "==> Branch:            $BRANCH"
if [ -n "$BUILDER_JOBS" ]; then
  if ! [[ "$BUILDER_JOBS" =~ ^[1-9][0-9]*$ ]]; then
    echo "FLATPAK_BUILDER_JOBS must be a positive integer" >&2
    exit 2
  fi
  echo "==> Build jobs:        $BUILDER_JOBS"
fi
echo
echo "NOTE: This executes build commands from the manifest."
echo "      Only build manifests you have reviewed."
echo "NOTE: This rewrites the app ref and repo summary, so any existing"
echo "      signatures are invalidated. Run scripts/sign-repo.sh after this."
echo

# Initialize the OSTree repo if it does not exist yet.
# mode=archive-z2 is the standard format for Flatpak repositories.
if [ ! -d "$REPO_DIR" ]; then
  echo "==> Initializing OSTree repo ($REPO_DIR)"
  ostree init --mode=archive-z2 --repo="$REPO_DIR"
fi

# --force-clean: start from a clean build dir (reproducible)
# --install-deps-from=flathub: fetch missing runtimes/SDKs from Flathub
# --repo: export the built app as an OSTree commit into this repo
# --default-branch: branch name inside the repo (stable is conventional)
# --ccache: speeds up rebuilds when compilation happens (harmless otherwise)
BUILDER_ARGS=(
  --force-clean
  --ccache
  --install-deps-from=flathub
  --repo="$REPO_DIR"
  --state-dir="$STATE_DIR"
  --default-branch="$BRANCH"
)
if [ "${FLATPAK_BUILDER_USER_INSTALL:-0}" = "1" ]; then
  # GitHub-hosted runners cannot deploy Flatpak runtimes to the system install.
  BUILDER_ARGS+=(--user)
fi
if [ -n "$BUILDER_JOBS" ]; then
  BUILDER_ARGS+=("--jobs=$BUILDER_JOBS")
fi
BUILDER_ARGS+=("$BUILD_DIR" "$MANIFEST")

flatpak-builder "${BUILDER_ARGS[@]}"

echo
echo "Build/export complete. Next steps:"
echo "  1. Sign the repo:   ./scripts/sign-repo.sh <GPG_KEY_ID>"
echo "  2. Generate repo file: ./scripts/generate-flatpakrepo.sh"
echo "  3. Serve locally:   ./scripts/serve-local.sh"
