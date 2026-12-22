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
#   ./scripts/verify-repo.sh <GPG_KEY_ID>
# Example:
#   ./scripts/verify-repo.sh DFF38A9A74FD3A8F

set -euo pipefail

KEY_ID="${1:-}"
REPO_DIR="${REPO_DIR:-repo}"

if [ -z "$KEY_ID" ]; then
  echo "Usage: $0 <GPG_KEY_ID>" >&2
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
if grep -q "Found .* signature" <<<"$summary_output"; then
  echo "    OK: summary has a signature"
else
  echo "    ERROR: summary is unsigned" >&2
  failures=$((failures + 1))
fi

if grep -q "$KEY_ID" <<<"$summary_output"; then
  echo "    OK: summary signature uses key $KEY_ID"
else
  echo "    ERROR: summary signature was not made by key $KEY_ID" >&2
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
echo "Also test from a client: flatpak --user remote-ls flatstore-local"
