#!/usr/bin/env bash
set -euo pipefail

if [[ $1 == init ]]; then
    umask 077
    for name in root slurm; do
        if [[ ! -s /credentials/$name ]]; then
            head -c 24 /dev/urandom | od -An -v -tx1 | tr -d ' \n' > "/credentials/$name.tmp"
            mv "/credentials/$name.tmp" "/credentials/$name"
        fi
    done
    install -d -m 0755 /shared
    for name in alice bob; do
        install -d -m 0750 -o "$name" -g labusers "/shared/$name"
    done
    exit 0
fi

install -d -m 0755 -o munge -g munge /run/munge
runuser -u munge -- munged

case "$1" in
    accounting)
        install -d -o slurm -g slurm -m 0755 /var/spool/slurmdbd
        install -o slurm -g slurm -m 0600 /dev/null /etc/slurm/slurmdbd.conf
        cat > /etc/slurm/slurmdbd.conf <<EOF
AuthType=auth/munge
DbdHost=accounting
SlurmUser=slurm
PidFile=/var/spool/slurmdbd/slurmdbd.pid
StorageType=accounting_storage/mysql
StorageHost=db
StorageUser=slurm
StorageLoc=slurm_acct
StoragePass=$(cat /credentials/slurm)
EOF
        exec slurmdbd -D
        ;;
    controller)
        install -d -o slurm -g slurm -m 0755 /var/spool/slurmctld
        if [[ -z $(sacctmgr -nP show cluster where name=slurm-lab format=Cluster) ]]; then
            sacctmgr -i add cluster slurm-lab
        fi
        if [[ -z $(sacctmgr -nP show qos where name=qml-limit format=Name) ]]; then
            sacctmgr -i add qos qml-limit MaxJobsPU=2
        fi
        if [[ -z $(sacctmgr -nP show account where name=qml format=Account) ]]; then
            sacctmgr -i add account qml Description='Lab jobs' Organization=lab QoS=qml-limit DefaultQOS=qml-limit
        fi
        for name in alice bob; do
            if [[ -z $(sacctmgr -nP show association where user="$name" account=qml format=User) ]]; then
                sacctmgr -i add user "$name" Account=qml DefaultAccount=qml
            fi
        done
        exec slurmctld -D
        ;;
    compute)
        install -d -m 0755 /var/spool/slurmd
        timeout 90 bash -c 'until getent hosts controller >/dev/null; do sleep 1; done'
        exec slurmd -D -N "$(hostname)"
        ;;
    login)
        exec sleep infinity
        ;;
    exporter)
        exec runuser -u slurm -- python /lab/monitoring/export.py
        ;;
    *)
        printf 'Unknown service: %s\n' "$1" >&2
        exit 2
        ;;
esac
