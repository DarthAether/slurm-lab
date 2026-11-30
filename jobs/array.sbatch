#!/usr/bin/env bash
#SBATCH --job-name=small-array
#SBATCH --partition=batch
#SBATCH --time=00:01:00
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --mem=64M
#SBATCH --array=1-4%2
#SBATCH --output=array-%A_%a.out

set -euo pipefail
printf 'array=%s task=%s node=%s\n' "$SLURM_ARRAY_JOB_ID" "$SLURM_ARRAY_TASK_ID" "$(hostname)"
