#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
usage='Usage: node.sh drain compute1|compute2 "reason" | node.sh resume compute1|compute2'
if [[ $# -lt 2 || ! $2 =~ ^compute[12]$ ]]; then
    printf '%s\n' "$usage" >&2
    exit 2
fi
case "$1" in
    drain)
        [[ $# == 3 && -n $3 ]] || { printf '%s\n' "$usage" >&2; exit 2; }
        docker compose exec -T login scontrol update "NodeName=$2" State=DRAIN "Reason=$3"
        ;;
    resume)
        [[ $# == 2 ]] || { printf '%s\n' "$usage" >&2; exit 2; }
        docker compose exec -T login scontrol update "NodeName=$2" State=RESUME
        ;;
    *)
        printf '%s\n' "$usage" >&2
        exit 2
        ;;
esac
docker compose exec -T login sinfo -n "$2" -N -o '%N %P %T %E'
