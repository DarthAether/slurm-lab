#!/usr/bin/env bash
set -euo pipefail

if [[ $# != 1 || ! -s $1 ]]; then
    printf 'Usage: restore-accounting.sh path/to/slurm_acct.sql\n' >&2
    exit 2
fi
dump=$(realpath -- "$1")
cd "$(dirname "$0")/.."
docker compose stop login compute1 compute2 controller accounting
docker compose exec -T db sh -eu -c '
    umask 077
    option=$(mktemp)
    trap "rm -f -- \"$option\"" EXIT
    printf "[client]\nuser=root\npassword=%s\n" "$(cat /credentials/root)" > "$option"
    mariadb --defaults-extra-file="$option"
' < "$dump"
docker compose up -d --wait --wait-timeout 180
