# Operator runbook

Run the host commands in Bash from the repository root. In Git Bash, set `export MSYS_NO_PATHCONV=1` first so Docker gets the original Linux paths. Start with `bash scripts/health.sh`. It reports the controller, node states and reasons, the queue, and how many distinct workers are accepting jobs.

## Node down or drained

```bash
docker compose ps -a
docker compose logs --tail 60 compute2
docker compose exec -T login scontrol show node compute2
docker compose exec -T login sinfo -R
```

Drain before planned work. Running jobs can finish and new jobs stay off the node. If the container stopped, start it after correcting the cause.

```bash
bash scripts/node.sh drain compute2 "check worker"
docker compose start compute2
bash scripts/node.sh resume compute2
bash scripts/health.sh
```

Expect the worker to register and return to idle when it has no jobs. If it returns to down, check the controller and worker logs for registration or Munge errors.

## Job stuck in the queue

```bash
job=12
docker compose exec -T login squeue -j "$job" -o '%i %u %P %T %R'
docker compose exec -T login scontrol show job "$job"
docker compose exec -T login sacct -j "$job" -o JobID,State,ExitCode,Elapsed,MaxRSS
```

Use the Slurm reason to decide what to check. For `Dependency`, read the parent job’s status in `sacct`. An `afterok` job cannot start after a failed parent. For `QOSMaxJobsPerUserLimit`, check which two jobs that user is already running. For `Resources`, compare the job’s requested memory, tasks and node count with the partition and the available nodes. Use `scancel` as the owner or lab administrator when a job should be withdrawn.

## Add a user

```bash
bash scripts/add-user.sh carol 2100
docker compose exec -w /shared/carol login runuser -u carol -- sbatch --wait /lab/jobs/hello.sbatch
docker compose exec -T login sacctmgr show association where account=qml user=carol
```

Use a free UID in 2100–2999. The script creates the Linux login on every Slurm service, creates its shared home and adds the Slurm account association. Record the username and UID. After a container recreation, rerun the script with the same pair to restore the Linux identity. The association and home directory live in volumes.

## Back up and restore accounting

`bash scripts/backup.sh` writes `slurm.conf` and `slurm_acct.sql` to a timestamped directory under `backups/` and prints the path. Copy that directory to operator-controlled storage. The SQL can contain job and user records.

For a restore into the existing lab, first let jobs finish and save a current backup. Compare the saved `slurm.conf` with `config/slurm.conf`. If you need the saved settings, copy them into the checkout, rebuild the image with `docker compose build login` and recreate the Slurm services together with `docker compose up -d --wait --wait-timeout 180` so they use the same image and Munge key. Keep the volumes.

Pass the path to the saved SQL dump to `bash scripts/restore-accounting.sh`. It stops the Slurm services while MariaDB stays up, loads the dump and restarts the cluster. Run the health check and query a known job ID from the backup with `sacct` to confirm that its record is present. The backup covers Slurm configuration and the accounting database. Shared home data and controller spool state need their own backups.
