#!/usr/bin/env bash
set -euo pipefail
umask 077
: "${BACKUP_DATABASE_URL:?Missing production database URL}"
: "${BACKUP_AGE_RECIPIENT:?Missing owner-controlled age public recipient}"
: "${BACKUP_OUTPUT:?Missing encrypted backup output path}"
[[ "$BACKUP_AGE_RECIPIENT" == age1* ]] || { echo "Invalid age recipient"; exit 1; }
# Direct or session pooler TLS connection, not transaction pooler.
# Stream plaintext directly to encryption. Never write plaintext to disk or logs.
export PGCONNECT_TIMEOUT=10 PGSSLMODE=require
tmp="$(mktemp "${BACKUP_OUTPUT}.partial.XXXXXX")"
trap 'rm -f "$tmp"' EXIT
pg_dump --dbname="$BACKUP_DATABASE_URL" --format=custom --schema=public --schema=auth --schema=storage --no-owner --no-privileges | age -r "$BACKUP_AGE_RECIPIENT" > "$tmp"
test -s "$tmp"
mv "$tmp" "$BACKUP_OUTPUT"
sha256sum "$BACKUP_OUTPUT" > "$BACKUP_OUTPUT.sha256"
