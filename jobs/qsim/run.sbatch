#!/usr/bin/env bash
#SBATCH --job-name=qsim
#SBATCH --partition=batch
#SBATCH --array=10-24%2
#SBATCH --time=00:03:00
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=1
#SBATCH --mem=1200M
#SBATCH --acctg-freq=task=1
#SBATCH --output=qsim-%A_%a.out

set -euo pipefail
export OMP_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1
python /lab/jobs/qsim/simulate.py "$SLURM_ARRAY_TASK_ID" "$SLURM_ARRAY_JOB_ID"
