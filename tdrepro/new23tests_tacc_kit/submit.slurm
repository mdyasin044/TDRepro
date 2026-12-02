#!/bin/bash
# 23 array tasks (one per test). Each task takes ONE node and runs P parallel workers,
# each worker does 10000/P runs in its own private copy of the repo.
# EDIT: -A (allocation), -p (partition), and the module line. Keep P small (4-8) so
# timing-dependent tests are not distorted by CPU overload / port clashes.
#SBATCH -J flakesync
#SBATCH -A YOUR_ALLOCATION
#SBATCH -p normal
#SBATCH -N 1 -n 1
#SBATCH -t 48:00:00
#SBATCH --array=0-22
#SBATCH -o slurm_%A_%a.out
P=1; TOTAL=10000; PER=$(( TOTAL / P ))      # P=1: sequential like the professor (raise to 2-4 only for tests that use no network ports)
id=$(( SLURM_ARRAY_TASK_ID + 1 ))
# module load java maven   # <- adjust to `module avail java maven`
cd "$SLURM_SUBMIT_DIR"
for c in $(seq 0 $((P-1))); do
  bash run_chunk.sh "$id" "$c" "$PER" &
done
wait
