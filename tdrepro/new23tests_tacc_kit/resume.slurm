#!/bin/bash
# Resume one timed-out test.   Usage:  ID=17 sbatch resume.slurm      (P=3 default, same as the original run)
#SBATCH -J flakeresume
#SBATCH -A CCR26054
#SBATCH -p normal
#SBATCH -N 1 -n 1
#SBATCH -t 24:00:00
#SBATCH -o resume_%j.out
export JAVA_HOME=$WORK/tools/jdk8u514-b01
export PATH=$JAVA_HOME/bin:$WORK/tools/apache-maven-3.9.6/bin:$PATH
unset JAVA_TOOL_OPTIONS MAVEN_OPTS
cd "$SLURM_SUBMIT_DIR"
bash resume.sh "${ID:?set ID=<test id>}" "${P:-3}"
