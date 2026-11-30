# slurm-lab

A local Slurm cluster for practicing job scheduling, accounting and node maintenance. It runs in Docker Compose on one machine. The two compute nodes are containers on the same host.

```mermaid
flowchart LR
    L["login · alice and bob"] --> C["controller · slurmctld"]
    C --> W1["compute1 · slurmd"]
    C --> W2["compute2 · slurmd"]
    C --> A["accounting · slurmdbd"]
    A --> D[("MariaDB")]
    L --- H[("Shared home volume")]
    W1 --- H
    W2 --- H
```

Munge runs inside each Slurm service and signs credentials with a key generated in the shared image build. The login node and both workers use the same numeric user IDs and home directories. MariaDB credentials are generated into a dedicated volume on first startup. The core services publish no host ports.

`compose.yaml` connects the services and volumes. `Dockerfile` builds the common Slurm and job image. `compose-entrypoint.sh` starts the service for each container and creates the initial Slurm account and two user associations. `config/slurm.conf` defines the scheduler, workers and accounting connection. `config/cgroup.conf` disables the Slurm cgroup plugin for the container lab.

| Partition | Nodes | Maximum time |
| --- | --- | --- |
| `debug` | `compute1` | 5 minutes |
| `batch` | `compute1` and `compute2` | 1 hour |

Both users belong to the `qml` account with the `qml-limit` QOS. It allows each user two running jobs at a time. Arrays can queue more tasks. Their `%2` suffix also caps concurrency within that array.

## Start the cluster

Use Docker Compose with a Linux engine. On Windows this requires Docker Desktop in Linux container mode with its WSL2 backend available. Open a shell at the repository root.

```console
docker compose build login
docker compose up -d --wait --wait-timeout 180
docker compose exec login sinfo
docker compose exec login squeue
docker compose exec login sacctmgr show association where account=qml format=Account,User,DefaultQOS
```

`docker compose down` stops the lab and retains its volumes. Add `-v` only to reset a disposable lab, because that also deletes job files, credentials and accounting data.

## Submit jobs

Start a shell as Alice. Run the Bash commands below inside that shell.

```console
docker compose exec -w /shared/alice login runuser -u alice -- bash
```

```bash
hello=$(sbatch --parsable --wait /lab/jobs/hello.sbatch)
cat "hello-$hello.out"

array=$(sbatch --parsable --wait /lab/jobs/array.sbatch)
cat "array-${array}_"*.out

parent=$(sbatch --parsable /lab/jobs/prepare.sbatch)
child=$(sbatch --parsable --wait --dependency="afterok:$parent" /lab/jobs/consume.sbatch "$parent")
cat "consume-$child.out"

mpi=$(sbatch --parsable --wait /lab/jobs/mpi.sbatch)
cat "mpi-$mpi.out"

sacct -j "$hello,$array,$parent,$child,$mpi" -o JobID,User,Partition,State,Elapsed,MaxRSS
```

Bob can run the same hello job from `docker compose exec -w /shared/bob login runuser -u bob -- bash`. To see jobs in the queue while they run, use `docker compose exec login squeue` in a second terminal.

## Run the statevector array

```bash
quantum=$(sbatch --parsable --wait /lab/jobs/qsim/run.sbatch)
python /lab/jobs/qsim/collect.py "$quantum"
python /lab/jobs/qsim/plot.py "qsim/$quantum/qsim.csv"
sacct -j "$quantum" -o JobID,State,Elapsed,MaxRSS
```

The array runs a GHZ circuit in Qiskit Aer from 10 to 24 qubits, with two tasks at a time and 1,200 MiB requested per task. Each task records the time to run Aer and retrieve the statevector. The collector reads elapsed time and MaxRSS from Slurm's accounting database for each batch step. If the accounting records are still arriving, rerun the collector after a few seconds. The CSV and plot land in Alice’s `qsim/<array-id>` directory.

A double-precision complex statevector uses 16 bytes per amplitude and has `2^n` amplitudes, so the statevector itself doubles with each additional qubit. Slurm's MaxRSS is sampled process memory and includes the runtime and simulator workspace. A scheduler needs headroom for those costs when admitting several simulations on one node. The lab uses Slurm's polling-based `OverMemoryKill`. A dedicated cluster can enforce memory through cgroups.

## Output from a clean Linux run

GitHub Actions captured this output on 30 November 2026 after starting with empty Compose volumes. [Run and full transcript](https://github.com/DarthAether/slurm-lab/actions/runs/46527026657)

```text
NODELIST PARTITION STATE REASON
compute1 batch idle none
compute1 debug* idle none
compute2 batch idle none

JOBID USER PARTITION STATE NODELIST(REASON)
3 alice batch PENDING (QOSMaxJobsPerUserLimit)
1 alice debug RUNNING compute1
2 alice debug RUNNING compute1

user=alice node=compute1 job=4 partition=debug
user=bob node=compute1 job=5 partition=debug
consumer=11 read: input from job 10
rank 0 of 2 on compute1
rank 1 of 2 on compute2
```

In the `sacct` output, read MaxRSS on the `.batch` line because the batch step ran the simulation.

```text
JobID             User      State    Elapsed     MaxRSS
13_10.batch             COMPLETED   00:00:02    112328K
13_24.batch             COMPLETED   00:00:05    374332K
```

The 24-qubit statevector occupied 256 MiB. Slurm sampled about 366 MiB for the batch step. Aer ran and returned the statevector in 2.26 seconds. The five-second Slurm elapsed time also includes Python startup and a short pause to let the sampler observe the state. [CSV for all 15 tasks](docs/evidence/qsim.csv)

![Measured Slurm MaxRSS and saved statevector size for 10 to 24 qubits](docs/evidence/qsim.png)

The same run drained and resumed `compute2`, added Carol, submitted her first job and queried its record after restoring the accounting database.

## Run from a browser

Open the workflow, select **Run workflow**, choose `main` and start it. The runner builds the image, resets its disposable volumes, submits the jobs and exercises the operator scripts. Open **Run jobs and operator checks** for the transcript. The **slurm-lab-evidence** artifact on the run page includes the transcript, CSV and plot. [Slurm lab workflow](https://github.com/DarthAether/slurm-lab/actions/workflows/lab.yml)

## Operator commands

From the repository root, use Bash on the host. If you use Git Bash on Windows, first run `export MSYS_NO_PATHCONV=1` so container paths reach Docker unchanged.

```bash
bash scripts/health.sh
bash scripts/node.sh drain compute2 "maintenance"
bash scripts/node.sh resume compute2
bash scripts/add-user.sh carol 2100
bash scripts/backup.sh
```

See the [operator runbook](docs/runbook.md) for node and job checks and for restoring a database dump. [Build notes](docs/notes.md) cover the problems encountered and what would change on a real cluster.

## Monitoring

Start the optional profile after building the lab image.

```console
docker compose --profile monitoring up -d --wait --wait-timeout 90
```

The exporter reads nodes from `sinfo`, the live queue from `squeue` and today's job states from `sacct`. Prometheus scrapes it every five seconds. Grafana serves one read-only dashboard on the local loopback address, with panels for nodes by state, jobs in the queue, and today's jobs by state. [Local Grafana dashboard](http://127.0.0.1:3000/d/slurm-lab/slurm-lab)

The Linux runner loaded the provisioned dashboard and queried all three metrics through Grafana. At the end of the run it saw two nodes, an empty queue, 25 completed jobs and three cancelled jobs from the QOS check. [Monitoring run and metric responses](https://github.com/DarthAether/slurm-lab/actions/runs/46527872157)

Use `docker compose --profile monitoring down` to stop the cluster and monitoring together.

Open OnDemand was omitted. The upstream demo needs a privileged container, and integrating it with this lab would require a separate Apache and sign-in setup. [Open OnDemand demo](https://github.com/OSC/ood-demo), [installation guide](https://osc.github.io/ood-documentation/latest/installation/install-software.html)

## References

- Slurm partition settings, memory requests and QOS limits. [Slurm configuration](https://slurm.schedmd.com/slurm.conf.html), [resource limits](https://slurm.schedmd.com/resource_limits.html)
- Conditional service startup and credentials read from files. [Compose services](https://docs.docker.com/reference/compose-file/services/), [MariaDB image environment variables](https://mariadb.com/docs/server/server-management/automated-mariadb-deployment-and-administration/docker-and-mariadb/mariadb-server-docker-official-image-environment-variables)
- Aer’s statevector method and precision option. [AerSimulator](https://qiskit.github.io/qiskit-aer/stubs/qiskit_aer.AerSimulator.html)
- Prometheus scrape configuration and Grafana provisioning. [Prometheus configuration](https://prometheus.io/docs/prometheus/latest/configuration/configuration/), [Grafana provisioning](https://grafana.com/docs/grafana/latest/administration/provisioning/)
