#!/usr/bin/env bash
# Shared Cloudflare R2 environment setup.
#
# In GitHub Actions the credentials come from repository secrets (env vars).
# Locally they come from the gitignored .r2.env file. Environment variables
# always take precedence over .r2.env.
#
# Usage (source from another script):
#   # shellcheck disable=SC1091
#   source "$(dirname "$0")/r2-env.sh"

set -euo pipefail

REPO_ROOT="$(git rev-parse --show-toplevel)"
ENV_FILE="${R2_ENV_FILE:-$REPO_ROOT/.r2.env}"

if [ -f "$ENV_FILE" ]; then
  while IFS= read -r line || [ -n "$line" ]; do
    line="${line%$'\r'}"
    [[ "$line" =~ ^[[:space:]]*(#|$) ]] && continue
    [[ "$line" == *=* ]] || continue
    key="${line%%=*}"
    key="${key#"${key%%[![:space:]]*}"}"
    key="${key%"${key##*[![:space:]]}"}"
    [[ "$key" =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]] || continue
    value="${line#*=}"
    if [[ "$value" == \"*\" && ${#value} -ge 2 ]]; then
      value="${value:1:${#value}-2}"
    elif [[ "$value" == \'*\' && ${#value} -ge 2 ]]; then
      value="${value:1:${#value}-2}"
    fi
    if [ -z "${!key:-}" ]; then
      export "$key=$value"
    fi
  done < "$ENV_FILE"
fi

: "${R2_ACCOUNT_ID:?Set R2_ACCOUNT_ID (GitHub secret or .r2.env)}"
: "${R2_ACCESS_KEY_ID:?Set R2_ACCESS_KEY_ID (GitHub secret or .r2.env)}"
: "${R2_SECRET_ACCESS_KEY:?Set R2_SECRET_ACCESS_KEY (GitHub secret or .r2.env)}"
: "${R2_BUCKET:?Set R2_BUCKET (GitHub secret or .r2.env)}"

if ! command -v rclone >/dev/null 2>&1; then
  echo "rclone is not installed. Install it: https://rclone.org/install/" >&2
  exit 2
fi

# Ephemeral rclone remote from env vars; no `rclone config` needed.
export RCLONE_CONFIG_R2_TYPE=s3
export RCLONE_CONFIG_R2_PROVIDER=Cloudflare
export RCLONE_CONFIG_R2_ACCESS_KEY_ID="$R2_ACCESS_KEY_ID"
export RCLONE_CONFIG_R2_SECRET_ACCESS_KEY="$R2_SECRET_ACCESS_KEY"
export RCLONE_CONFIG_R2_ENDPOINT="https://${R2_ACCOUNT_ID}.r2.cloudflarestorage.com"
