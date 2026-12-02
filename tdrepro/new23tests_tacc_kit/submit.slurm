#!/bin/bash
# 23 array tasks (one per test). Each task = 1 node, runs the test 10000 times.
# Run from the kit directory:  sbatch --array=0-1 submit.slurm   (then 2-22)
#SBATCH -J flakesync
#SBATCH -A CCR26054
#SBATCH -p normal
#SBATCH -N 1 -n 1
#SBATCH -t 48:00:00
#SBATCH --array=0-22
#SBATCH -o slurm_%A_%a.out

# --- Java + Maven (manual install, Lonestar6 has no java/maven modules) ---
export JAVA_HOME=$WORK/tools/jdk8u514-b01
export PATH=$JAVA_HOME/bin:$WORK/tools/apache-maven-3.9.6/bin:$PATH
unset JAVA_TOOL_OPTIONS MAVEN_OPTS     # login-node heap limits must not apply to the test JVMs

# --- runs ---
P=1                                    # parallel workers per test. 1 = sequential like the professor's runs
TOTAL=10000
PER=$(( TOTAL / P ))
id=$(( SLURM_ARRAY_TASK_ID + 1 ))      # array 0..22 -> test id 1..23

cd "$SLURM_SUBMIT_DIR"
echo "test id=$id  workers=$P  runs/worker=$PER  java=$(java -version 2>&1 | head -1)"
for c in $(seq 0 $((P-1))); do
  bash run_chunk.sh "$id" "$c" "$PER" &
done
wait
bash finalize.sh "$id"
echo "done id=$id"
