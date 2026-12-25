#!/usr/bin/env bash
# Check that a local Flatstore repo has the signatures Flatpak expects.
#
# This does not replace a real client test (`flatpak remote-ls` / install), but
# it catches the common mistakes we hit while building v0.1:
#   - missing summary.sig / summary.idx.sig
#   - unsigned or wrongly signed summary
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

# Normalize to the last 16 hex characters (the key ID), so both short key IDs
# and full 40-character fingerprints work.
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

# OSTree stores detached GPG signatures in an "ostree.gpgsigs" metadata
# container (16-byte magic header followed by the OpenPGP signature bytes).
# `ostree summary -v` only prints signature details on newer libostree, so
# check the actual detached signatures with gpg instead of relying on it.
verify_sig() {
  local sig="$1" data="$2" label="$3"
  local tmp
  tmp="$(mktemp)"
  tail -c +17 "$sig" > "$tmp"
  local out
  out="$(gpg --batch --verify "$tmp" "$data" 2>&1 || true)"
  rm -f "$tmp"
  if grep -q "Good signature" <<<"$out" && grep -q "$KEY_SHORT" <<<"$out"; then
    echo "    OK: $label signed by $KEY_SHORT"
  else
    echo "    ERROR: $label is not validly signed by $KEY_SHORT" >&2
    tail -5 <<<"$out" >&2 || true
    failures=$((failures + 1))
  fi
}

echo "==> Checking summary signatures"
for file in summary.sig summary.idx.sig; do
  if [ -f "$REPO_DIR/$file" ]; then
    verify_sig "$REPO_DIR/$file" "$REPO_DIR/${file%.sig}" "$file"
  else
    echo "    ERROR: $file is missing" >&2
    failures=$((failures + 1))
  fi
done

summary_output="$(ostree --repo="$REPO_DIR" summary -v 2>&1 || true)"
summary_sigs="$(grep -E "Found .* signature" <<<"$summary_output" || true)"
if [ -n "$summary_sigs" ]; then
  echo "    $summary_sigs"
  if ! grep -q "$KEY_SHORT" <<<"$summary_output"; then
    echo "    ERROR: summary signature was not made by key $KEY_SHORT" >&2
    failures=$((failures + 1))
  fi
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
