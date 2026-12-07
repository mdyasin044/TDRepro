#!/bin/bash
# One array task per test (id = task+1).  Run from this folder:  sbatch --array=0 submit_tool.slurm   (test id 1 first), then the rest.
#SBATCH -J flakesync_tool
#SBATCH -A CCR26054
#SBATCH -p normal
#SBATCH -N 1 -n 1
#SBATCH -t 24:00:00
#SBATCH --array=0-22
#SBATCH -o slurm_tool_%A_%a.out
export JAVA_HOME=$WORK/tools/jdk8u514-b01
export PATH=$JAVA_HOME/bin:$WORK/tools/apache-maven-3.9.6/bin:$PATH
unset JAVA_TOOL_OPTIONS MAVEN_OPTS
cd "$SLURM_SUBMIT_DIR"
id=$(( SLURM_ARRAY_TASK_ID + 1 ))
PHASE_TIMEOUT=${PHASE_TIMEOUT:-40000} bash run_flakesync_test.sh "$id"
