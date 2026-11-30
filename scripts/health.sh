#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
docker compose exec -T login scontrol ping
docker compose exec -T login sinfo -N -o '%N %P %T %E'
docker compose exec -T login squeue
ready=$(docker compose exec -T login sinfo -h -N -o '%N %T' |
    awk '$2 ~ /^(idle|mixed|allocated)$/ { print $1 }' | sort -u | wc -l)
printf 'Compute nodes accepting work: %d of 2\n' "$ready"
(( ready == 2 ))
