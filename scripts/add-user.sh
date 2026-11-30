#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
if [[ $# != 2 || ! $1 =~ ^[a-z][a-z0-9_-]{0,30}$ || ! $2 =~ ^(2[1-9][0-9]{2})$ ]]; then
    printf 'Usage: add-user.sh name uid (2100 to 2999)\n' >&2
    exit 2
fi
name=$1
uid=$2
home="/shared/$name"
services=(login controller accounting compute1 compute2)
for service in "${services[@]}"; do
    docker compose exec -T "$service" bash -eu -c '
        current_uid=$(id -u "$1" 2>/dev/null || true)
        uid_owner=$(getent passwd "$2" | cut -d: -f1)
        if [[ ( -n $current_uid && $current_uid != "$2" ) ||
              ( -n $uid_owner && $uid_owner != "$1" ) ]]; then
            printf "User or UID already in use on %s\n" "$(hostname)" >&2
            exit 1
        fi
    ' bash "$name" "$uid"
done
for service in "${services[@]}"; do
    docker compose exec -T "$service" bash -eu -c '
        if ! id "$1" >/dev/null 2>&1; then
            useradd --uid "$2" --gid labusers --home-dir "$3" --shell /bin/bash "$1"
        fi
    ' bash "$name" "$uid" "$home"
done
docker compose exec -T login install -d -m 0750 -o "$name" -g labusers "$home"
if [[ -z $(docker compose exec -T login sacctmgr -nP show association where user="$name" account=qml format=User) ]]; then
    docker compose exec -T login sacctmgr -i add user "$name" Account=qml DefaultAccount=qml
fi
docker compose exec -T login sacctmgr show association where user="$name" account=qml format=Account,User,QOS
