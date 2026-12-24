#!/usr/bin/env bash
# Sign the local Flatstore repository with a GPG key.
#
# WHY A SEPARATE STEP:
# Building can execute third-party build commands. Signing is the act of saying
# "this repository is trusted by Flatstore". Keeping them separate means you can
# review the build output before signing, and build jobs don't need the private
# key.
#
# NEVER commit your private GPG key.
#
# There are two different signatures to create:
#   1. Commit signatures: one for every OSTree ref tip (app + appstream refs).
#      Flatpak checks these with gpg-verify=true (the default).
#   2. Summary signatures: summary.sig and summary.idx.sig.
#      Flatpak checks these with gpg-verify-summary=true.
#
# Using `ostree summary --gpg-sign` alone is not enough for modern Flatpak:
# Flatpak also expects summary.idx.sig and signed commit objects.
#
# Usage:
#   ./scripts/sign-repo.sh <GPG_KEY_ID>
# Example:
#   ./scripts/sign-repo.sh DFF38A9A74FD3A8F

set -euo pipefail

KEY_ID="${1:-}"
REPO_DIR="${REPO_DIR:-repo}"
TITLE="${TITLE:-Flatstore}"
HOMEPAGE="${HOMEPAGE:-https://flatstore.purplecontroller.com}"
COMMENT="${COMMENT:-Independent Flatpak repository by Purple Controller / AramCZ}"
BRANCH="${BRANCH:-stable}"

if [ -z "$KEY_ID" ]; then
  echo "Usage: $0 <GPG_KEY_ID>" >&2
  echo "Tip: list keys with: gpg --list-secret-keys --keyid-format LONG" >&2
  exit 2
fi

if [ ! -d "$REPO_DIR" ]; then
  echo "Repo not found: $REPO_DIR (build an app first)" >&2
  exit 2
fi

# 1) Make sure appstream refs exist before we sign all ref tips.
# --no-update-summary avoids creating an unsigned summary at this stage.
echo "==> Updating appstream metadata in '$REPO_DIR'"
flatpak build-update-repo --no-update-summary "$REPO_DIR"

# 2) Sign every ref tip. This creates *.commitmeta files in repo/objects.
# Sign appstream too: Flatpak pulls appstream/appstream2 refs by default.
echo "==> Signing commit tips with key '$KEY_ID'"
while IFS= read -r ref; do
  [ -n "$ref" ] || continue
  echo "    $ref"
  ostree --repo="$REPO_DIR" gpg-sign "$ref" "$KEY_ID"
done < <(ostree --repo="$REPO_DIR" refs)

# 3) Update and sign summary + summary index.
# --no-update-appstream prevents appstream refs moving after we signed them.
echo "==> Updating and signing summary + summary.idx"
flatpak build-update-repo \
  --no-update-appstream \
  --gpg-sign="$KEY_ID" \
  --title="$TITLE" \
  --comment="$COMMENT" \
  --description="$COMMENT" \
  --homepage="$HOMEPAGE" \
  --default-branch="$BRANCH" \
  "$REPO_DIR"

echo "Signed commits and summary. Run ./scripts/verify-repo.sh $KEY_ID to check."
