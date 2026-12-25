#!/usr/bin/env bash
# Check that a local Flatstore repo has the signatures Flatpak expects.
#
# This does not replace a real client test (`flatpak remote-ls` / install), but
# it catches the common mistakes we hit while building v0.1:
#   - missing summary.sig / summary.idx.sig
#   - unsigned summary
#   - missing commit signatures (*.commitmeta) for app/appstream refs
#
# Usage:
#   ./scripts/verify-repo.sh <GPG_KEY_ID_OR_FINGERPRINT>
# Examples:
#   ./scripts/verify-repo.sh DFF38A9A74FD3A8F
#   ./scripts/verify-repo.sh DE129A87B03AD5372FF6BEC5DFF38A9A74FD3A8F

set -euo pipefail

KEY_ID="${1:-}"
REPO_DIR="${REPO_DIR:-repo}"

if [ -z "$KEY_ID" ]; then
  echo "Usage: $0 <GPG_KEY_ID_OR_FINGERPRINT>" >&2
  exit 2
fi

# `ostree summary -v` prints only the 16-character key ID, so accept either a
# short key ID or a full 40-character fingerprint by normalizing to the last 16
# hex characters (the key ID).
KEY_HEX="$(printf '%s' "$KEY_ID" | tr -cd '[:xdigit:]' | tr '[:lower:]' '[:upper:]')"
KEY_SHORT="${KEY_HEX: -16}"
if [ "${#KEY_SHORT}" -ne 16 ]; then
  echo "ERROR: invalid GPG key ID or fingerprint: $KEY_ID" >&2
  exit 2
fi

if [ ! -d "$REPO_DIR" ]; then
  echo "Repo not found: $REPO_DIR" >&2
  exit 2
fi

failures=0

echo "==> Checking summary signatures"
for file in summary.sig summary.idx.sig; do
  if [ -f "$REPO_DIR/$file" ]; then
    echo "    OK: $file exists"
  else
    echo "    ERROR: $file is missing" >&2
    failures=$((failures + 1))
  fi
done

summary_output="$(ostree --repo="$REPO_DIR" summary -v 2>&1 || true)"
if ! grep -q "Found .* signature" <<<"$summary_output"; then
  echo "==> ostree summary -v signature lines:" >&2
  grep -iE 'signature|found|error|warning|gpg' <<<"$summary_output" | tail -12 >&2 || true
fi
if grep -q "Found .* signature" <<<"$summary_output"; then
  echo "    OK: summary has a signature"
else
  echo "    ERROR: summary is unsigned" >&2
  failures=$((failures + 1))
fi

if grep -q "$KEY_SHORT" <<<"$summary_output"; then
  echo "    OK: summary signature uses key $KEY_SHORT"
else
  echo "    ERROR: summary signature was not made by key $KEY_SHORT" >&2
  failures=$((failures + 1))
fi

echo "==> Checking commit signatures for every ref"
ref_count=0
while IFS= read -r ref; do
  [ -n "$ref" ] || continue
  ref_count=$((ref_count + 1))
  commit="$(ostree --repo="$REPO_DIR" rev-parse "$ref")"
  commitmeta="$REPO_DIR/objects/${commit:0:2}/${commit:2}.commitmeta"
  if [ -f "$commitmeta" ]; then
    echo "    OK: $ref"
  else
    echo "    ERROR: $ref has no commit signature ($commitmeta missing)" >&2
    failures=$((failures + 1))
  fi
done < <(ostree --repo="$REPO_DIR" refs)

if [ "$ref_count" -eq 0 ]; then
  echo "    ERROR: repo has no refs; build an app first" >&2
  failures=$((failures + 1))
fi

if [ "$failures" -ne 0 ]; then
  echo "Verification failed: $failures problem(s)." >&2
  exit 1
fi

echo "Repository signature check passed ($ref_count ref(s))."
echo "Also test from a client: flatpak --user remote-ls flatstore"
