#!/bin/bash
# 23 array tasks (one per test). Each task = 1 node, P parallel workers x (10000/P) runs.
# Run from the kit directory:  sbatch --array=0-1 submit.slurm   (then 2-22)
#SBATCH -J flakesync
#SBATCH -A CCR26054
#SBATCH -p normal
#SBATCH -N 1 -n 1
#SBATCH -t 24:00:00
#SBATCH --array=0-22
#SBATCH -o slurm_%A_%a.out

# --- Java + Maven (manual install, Lonestar6 has no java/maven modules) ---
export JAVA_HOME=$WORK/tools/jdk8u514-b01
export PATH=$JAVA_HOME/bin:$WORK/tools/apache-maven-3.9.6/bin:$PATH
unset JAVA_TOOL_OPTIONS MAVEN_OPTS     # login-node heap limits must not apply to the test JVMs

# --- runs ---
P=${P:-3}                                    # workers per test (override: P=1 sbatch ...). any value works; the last worker gets the remainder so the total is exactly 10000
TOTAL=10000
PER=$(( (TOTAL + P - 1) / P ))             # runs per worker (rounded up); P=3 -> 3334, 3334, 3332
id=$(( SLURM_ARRAY_TASK_ID + 1 ))      # array 0..22 -> test id 1..23

cd "$SLURM_SUBMIT_DIR"
echo "test id=$id  workers=$P  runs/worker<=$PER  java=$(java -version 2>&1 | head -1)"
for c in $(seq 0 $((P-1))); do
  R=$(( TOTAL - c * PER )); [ "$R" -gt "$PER" ] && R=$PER; [ "$R" -lt 1 ] && continue
  bash run_chunk.sh "$id" "$c" "$R" "$PER" &
done
wait
bash finalize.sh "$id"
echo "done id=$id"
