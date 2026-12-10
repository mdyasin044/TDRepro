#!/bin/bash
# Sequential delay injection (GPT-2 top-10 methods) for the 29 tests, one array task per PROJECT.
# Tests of the same project share projects/<slug>, so they run one after another inside one task.
# See seq_groups/INDEX.txt for task -> tests.  Run from TDRepro/tdrepro:
#   sbatch --array=5 submit_seq.slurm        (try one small task first: underscore-java, test 21)
#   sbatch --array=0-4,6-16 submit_seq.slurm (then the rest)
#SBATCH -J tdrepro_seq
#SBATCH -A CCR26054
#SBATCH -p normal
#SBATCH -N 1 -n 1
#SBATCH -t 48:00:00
#SBATCH --array=0-16
#SBATCH -o slurm_seq_%A_%a.out
#SBATCH --mail-user=yasinbuet1996@gmail.com
#SBATCH --mail-type=BEGIN,END,FAIL

# ---- tools (edit the two JDK paths / python env to match your $WORK) ----
JDK8_HOME=$WORK/tools/jdk8u514-b01
JDK11_HOME=$WORK/tools/jdk-11            # only used by the rrd4j task (task 16)
MAVEN_BIN=$WORK/tools/apache-maven-3.9.6/bin
# source $WORK/venvs/tdrepro/bin/activate   # <- uncomment if you use a venv

use_jdk() { export JAVA_HOME=$1; export PATH=$JAVA_HOME/bin:$MAVEN_BIN:$BASE_PATH; }
BASE_PATH=$PATH
use_jdk "$JDK8_HOME"
unset JAVA_TOOL_OPTIONS
export MAVEN_OPTS="-Drat.skip=true -Ddependency-check.skip=true"
export PYTHONUNBUFFERED=1
# GPT/roberta model for log matching: download once on the login node (see instructions), then offline here
export HF_HOME=$WORK/hf_cache
export HF_HUB_OFFLINE=1 TRANSFORMERS_OFFLINE=1

cd "$SLURM_SUBMIT_DIR" || exit 1
W=wrapper_for_sequential_delay_injection_to_check_each_embedding_model.py
G=../data/seq_groups
task=$SLURM_ARRAY_TASK_ID
export SEQ_TAG="_task$(printf %02d "$task")"     # each task writes its own results CSV
echo "task=$task host=$(hostname) start=$(date)"

# remove any Thread.sleep left in a project by an earlier killed run
clean_java() { git -C "projects/$1" checkout -- '*.java' 2>/dev/null; }

if (( task == 16 )); then
    # ---- rrd4j: two commits in one clone -> strictly one after the other ----
    R=projects/rrd4j/rrd4j
    clean_java rrd4j/rrd4j
    git -C $R checkout -- . && git -C $R checkout 37c76d77c6f8e62b52ba47ca79f2958f2bc7bd67 || exit 2
    use_jdk "$JDK11_HOME"; java -version 2>&1 | head -1
    python3 $W $G/g17a.csv _37c76d7

    git -C $R checkout -- . && git -C $R checkout 5e0c9c7e138167388721a0620b95526e89fd6059 || exit 2
    use_jdk "$JDK8_HOME"; java -version 2>&1 | head -1
    python3 $W $G/g17b.csv
else
    f=$G/g$(printf %02d $(( task + 1 ))).csv
    [[ -f $f ]] || { echo "no group file $f"; exit 1; }
    # the project must already be at the test's commit (wrapper never checks out)
    tail -n +2 "$f" | cut -d, -f2,3 | sort -u | while IFS=, read -r slug sha; do
        clean_java "$slug"
        h=$(git -C "projects/$slug" rev-parse HEAD)
        [[ $h == "$sha" ]] || { echo "WRONG COMMIT in projects/$slug: $h (want $sha)"; exit 3; }
    done || exit 3
    python3 $W "$f"
fi
echo "task=$task end=$(date)"
