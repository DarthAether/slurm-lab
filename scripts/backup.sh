#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
umask 077
mkdir -p backups
draft=$(mktemp -d backups/.draft.XXXXXX)
trap 'rm -f -- "$draft/slurm.conf" "$draft/slurm_acct.sql"; rmdir -- "$draft"' EXIT
docker compose exec -T controller cat /etc/slurm/slurm.conf > "$draft/slurm.conf"
docker compose exec -T db sh -eu -c '
    umask 077
    option=$(mktemp)
    trap "rm -f -- \"$option\"" EXIT
    printf "[client]\nuser=root\npassword=%s\n" "$(cat /credentials/root)" > "$option"
    mariadb-dump --defaults-extra-file="$option" --single-transaction --databases slurm_acct
' > "$draft/slurm_acct.sql"
test -s "$draft/slurm.conf"
test -s "$draft/slurm_acct.sql"
stamp=$(date -u +%Y%m%dT%H%M%SZ)
destination="backups/$stamp-$(basename "$draft" | cut -d. -f3)"
mv -- "$draft" "$destination"
trap - EXIT
printf 'Wrote %s\n' "$destination"
