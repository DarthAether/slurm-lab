#!/usr/bin/env bash
#SBATCH --job-name=consume
#SBATCH --partition=debug
#SBATCH --time=00:01:00
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --mem=64M
#SBATCH --output=consume-%j.out

set -euo pipefail
parent=$1
[[ $parent =~ ^[0-9]+$ ]]
printf 'consumer=%s read: ' "$SLURM_JOB_ID"
cat "$HOME/chain/$parent/input.txt"
