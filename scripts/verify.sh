#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
mkdir -p runs
exec > >(tee runs/cluster.txt) 2>&1

login() {
    docker compose exec -T login "$@"
}
as_user() {
    local user=$1
    shift
    docker compose exec -T -w "/shared/$user" login runuser -u "$user" -- "$@"
}
await_idle() {
    local idle
    for _ in {1..30}; do
        idle=$(login sinfo -h -N -t idle -o '%N' | sort -u)
        if [[ $idle == $'compute1\ncompute2' ]]; then
            return
        fi
        sleep 2
    done
    login scontrol show node
    return 1
}

await_idle
printf '\nCluster and user associations\n'
bash scripts/health.sh
login sacctmgr show association where account=qml format=Cluster,Account,User,DefaultQOS,QOS
login sacctmgr show qos where name=qml-limit format=Name,MaxJobsPU

printf '\nPer-user job limit\n'
active_a=$(as_user alice sbatch --parsable -p debug -t 00:02:30 --wrap='sleep 120')
active_b=$(as_user alice sbatch --parsable -p debug -t 00:02:30 --wrap='sleep 120')
pending=$(as_user alice sbatch --parsable -p batch -t 00:02:30 --wrap='sleep 120')
reason=
for _ in {1..25}; do
    reason=$(login squeue -h -j "$pending" -o '%r')
    if [[ $reason == QOSMaxJobsPerUserLimit ]]; then
        break
    fi
    sleep 2
done
login squeue -j "$active_a,$active_b,$pending" -o '%i %u %P %T %R'
login scancel "$active_a" "$active_b" "$pending"
[[ $reason == QOSMaxJobsPerUserLimit ]]
await_idle

printf '\nJobs as Alice and Bob\n'
hello=$(as_user alice sbatch --parsable --wait /lab/jobs/hello.sbatch)
bob=$(as_user bob sbatch --parsable --wait /lab/jobs/hello.sbatch)
as_user alice cat "hello-$hello.out" | grep -Fx "user=alice node=compute1 job=$hello partition=debug"
as_user bob cat "hello-$bob.out" | grep -Fx "user=bob node=compute1 job=$bob partition=debug"

printf '\nJob array\n'
array=$(as_user alice sbatch --parsable --wait /lab/jobs/array.sbatch)
for task in {1..4}; do
    as_user alice cat "array-${array}_$task.out" | grep -F "array=$array task=$task node="
done

printf '\nDependency chain\n'
parent=$(as_user alice sbatch --parsable /lab/jobs/prepare.sbatch)
child=$(as_user alice sbatch --parsable --wait --dependency="afterok:$parent" /lab/jobs/consume.sbatch "$parent")
as_user alice cat "consume-$child.out" | grep -Fx "consumer=$child read: input from job $parent"

printf '\nMPI ranks\n'
mpi=$(as_user alice sbatch --parsable --wait /lab/jobs/mpi.sbatch)
mpi_output=$(as_user alice cat "mpi-$mpi.out")
printf '%s\n' "$mpi_output"
grep -q -w compute1 <<< "$mpi_output"
grep -q -w compute2 <<< "$mpi_output"

printf '\nStatevector array\n'
quantum=$(as_user alice sbatch --parsable --wait /lab/jobs/qsim/run.sbatch)
for attempt in {1..15}; do
    if as_user alice python /lab/jobs/qsim/collect.py "$quantum"; then
        break
    fi
    if (( attempt == 15 )); then
        login sacct -j "$quantum" -o JobID,User,State,Elapsed,MaxRSS
        exit 1
    fi
    sleep 2
done
as_user alice python /lab/jobs/qsim/plot.py "qsim/$quantum/qsim.csv"
docker compose cp "login:/shared/alice/qsim/$quantum/qsim.csv" runs/qsim.csv
docker compose cp "login:/shared/alice/qsim/$quantum/qsim.png" runs/qsim.png
login sacct -j "$quantum" -o JobID,User,State,Elapsed,MaxRSS
cat runs/qsim.csv

printf '\nDrain and resume\n'
bash scripts/node.sh drain compute2 'verification maintenance'
login sinfo -h -n compute2 -N -o '%T' | grep -x drained
bash scripts/node.sh resume compute2
await_idle

printf '\nAdd a user\n'
bash scripts/add-user.sh carol 2100
bash scripts/add-user.sh carol 2100
carol=$(as_user carol sbatch --parsable --wait /lab/jobs/hello.sbatch)
as_user carol cat "hello-$carol.out" | grep -Fx "user=carol node=compute1 job=$carol partition=debug"

printf '\nBackup and accounting restore\n'
backup=$(bash scripts/backup.sh)
printf '%s\n' "$backup"
backup_dir=$(cut -d' ' -f2 <<< "$backup")
diff -u config/slurm.conf "$backup_dir/slurm.conf"
test -s "$backup_dir/slurm_acct.sql"
for attempt in {1..15}; do
    record=$(login sacct -nP -X -j "$carol" -o JobID,User,State)
    if [[ $record == "$carol|carol|COMPLETED" ]]; then
        break
    fi
    sleep 2
done
[[ $record == "$carol|carol|COMPLETED" ]]
backup=$(bash scripts/backup.sh)
backup_dir=$(cut -d' ' -f2 <<< "$backup")
bash scripts/restore-accounting.sh "$backup_dir/slurm_acct.sql"
await_idle
login sacct -nP -X -j "$carol" -o JobID,User,State | grep -Fx "$record"
bash scripts/health.sh
