#!/usr/bin/env bash
set -euo pipefail

# Pinned playbook revision: 2.6.0 (2026-12-23).
default_ref="c952ae55e4c284e7f04523d6f672d53365207d9f"
repo_url="https://github.com/mjmirza/app-store-compliance.git"

project="${1:-$(cd "$(dirname "$0")/.." && pwd)}"
checkout="${APP_STORE_COMPLIANCE_DIR:-$HOME/repositories/app-store-compliance}"
ref="${APP_STORE_COMPLIANCE_REF:-$default_ref}"

if [ ! -d "$checkout/.git" ]; then
  mkdir -p "$(dirname "$checkout")"
  git clone --filter=blob:none "$repo_url" "$checkout"
fi

git -C "$checkout" fetch --depth=1 origin "$ref"
git -C "$checkout" checkout --detach FETCH_HEAD

exec bash "$checkout/agent-os/hooks/app-store-compliance-guard.sh" "$project"
