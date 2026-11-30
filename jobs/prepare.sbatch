#!/usr/bin/env bash
#SBATCH --job-name=prepare
#SBATCH --partition=debug
#SBATCH --time=00:01:00
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --mem=64M
#SBATCH --output=prepare-%j.out

set -euo pipefail
mkdir -p "$HOME/chain/$SLURM_JOB_ID"
printf 'input from job %s\n' "$SLURM_JOB_ID" > "$HOME/chain/$SLURM_JOB_ID/input.txt"
