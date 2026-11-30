#!/usr/bin/env bash
#SBATCH --job-name=mpi-hello
#SBATCH --partition=batch
#SBATCH --time=00:03:00
#SBATCH --nodes=2
#SBATCH --ntasks-per-node=1
#SBATCH --mem=128M
#SBATCH --output=mpi-%j.out

set -euo pipefail
srun --mpi=pmix /usr/local/bin/lab-mpi
