# Interview notes

## Two minutes

This lab follows a job from submission to its accounting record. Alice and Bob submit from a login container. Munge lets Slurm verify their Linux identities across the services. A Compose volume gives the login node and workers the same home directories.

The controller schedules the jobs. The debug partition is short and uses one worker. The batch partition can use both workers. The QOS caps running jobs at two per user. I can show an Alice job waiting at that limit while another node still has room. The accounting daemon writes job records to MariaDB, so I can look at the queue with `squeue` and look back at finished jobs with `sacct`.

I use a job array to run 15 small statevector simulations. The vector doubles in size with one more qubit. The plot compares the vector size with Slurm’s sampled memory so I can explain why I would leave headroom and cap concurrency for simulation jobs.

The verification runs on a GitHub-hosted Linux runner. I can show the transcript, CSV and plot from that run. To finish the demo I’d drain a worker, resume it after maintenance, and show that a finished job’s accounting record survives a backup and restore.

## Five questions

1. **What does Munge prove?** It provides a signed credential for a local UID and GID. Each Slurm service trusts the same key. The services still need a consistent mapping from usernames to numeric IDs.
2. **How do partitions and QOS differ?** A partition defines where jobs can run and sets defaults and limits such as wall time. The QOS here limits the number of running jobs per user. Alice and Bob get it through their `qml` account.
3. **Why are there two lines on the memory plot?** The saved vector has a known size. Slurm samples the memory of the running batch step, which includes Python and work space and may miss a short-lived peak.
4. **How would you take a node out for maintenance?** Drain it with a reason, check which jobs are still running, then wait for those jobs to finish. Fix the issue, resume it and confirm the worker registers.
5. **What would you change on a real cluster?** Use a cluster filesystem and centrally managed identities, configure GPU GRES where needed, review fairshare and accounting policy, and manage rollout and config changes with Ansible.
