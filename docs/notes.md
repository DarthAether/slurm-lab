# Build notes

## Accounting startup

In the first Linux runner build, MariaDB started and `slurmdbd` logged that it was running, but Compose kept marking accounting unhealthy. A listener check on port 6819 let the controller start its bootstrap. Its logs then showed that Slurm 22.05 rejected the partition setting `DefaultMemPerCPU`. The valid spelling is `DefMemPerCPU`. The bad setting affected clients such as `sacctmgr` too. [First run](https://github.com/DarthAether/slurm-lab/actions/runs/46524194137), [controller log](https://github.com/DarthAether/slurm-lab/actions/runs/46525267284)

The runner also flagged the way the verification script joined quoted pieces of an array output filename. One quoted string with braces around the array ID fixed it. [Lint run](https://github.com/DarthAether/slurm-lab/actions/runs/46525685744)

## Worker startup

The controller initially tried to resolve the worker hostnames before Compose had started their containers. The workers then exited while initializing cgroup v2 inside Docker. The lab moved to Debian trixie and its Slurm 24.11 packages. The worker containers start before the controller so their names resolve, and the worker entrypoint briefly waits for the controller name. Slurm's cgroup plugin is explicitly disabled, with process tracking and accounting handled by the Linux plugins. [Worker startup log](https://github.com/DarthAether/slurm-lab/actions/runs/46525920746), [Debian Slurm cgroup options](https://dyn.manpages.debian.org/trixie/slurm-client/cgroup.conf.5.en.html)

## Missing memory data

The first Aer array ran to completion with empty MaxRSS fields. Slurm's Linux accounting plugin reads process I/O statistics in `/proc`, which Linux restricts across user IDs. The worker containers add `SYS_PTRACE` so Slurm can read job process statistics in their own PID namespaces. [Run with empty MaxRSS](https://github.com/DarthAether/slurm-lab/actions/runs/46526367708), [Slurm accounting source](https://github.com/SchedMD/slurm/blob/slurm-24-11-5-1/src/plugins/jobacct_gather/common/common_jag.c), [Docker capabilities](https://docs.docker.com/engine/containers/run/#runtime-privilege-and-linux-capabilities)

## What I would change on a real cluster

- Use a shared filesystem accessible from login and compute nodes, with independent backups and quotas.
- Use LDAP or another identity directory for consistent UIDs and GIDs, and SSO where users sign in. Limit who can read the Munge key and plan its rotation.
- Configure GPU GRES on nodes with accelerators and test the device isolation settings.
- Decide how accounts share resources and tune Slurm fairshare with actual workloads.
- Manage packages, Slurm configuration and rollouts through Ansible. Track node inventory and test changes before restarting services.
- Validate cgroup-based job isolation and accounting. This lab uses Linux process tracking and samples job memory once per second.
