#!/usr/bin/env bash
#SBATCH --job-name=hello
#SBATCH --partition=debug
#SBATCH --time=00:01:00
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --mem=64M
#SBATCH --output=hello-%j.out

set -euo pipefail
printf 'user=%s node=%s job=%s partition=%s\n' "$(id -un)" "$(hostname)" "$SLURM_JOB_ID" "$SLURM_JOB_PARTITION"
