#!/usr/bin/env bash
# One-time setup + checks for the sequential delay injection run (29 tests).
# Run on the TACC LOGIN node from TDRepro/tdrepro, with the bundle files in this folder:
#   bash setup_tacc_seq.sh
set -u
cd "$(dirname "$0")"
[[ -f wrapper_for_sequential_delay_injection_to_check_each_embedding_model.py ]] || { echo "Run me from TDRepro/tdrepro"; exit 1; }

echo "== 1. line endings"
for f in submit_seq.slurm run_test.sh setup_tacc_seq.sh prepare_tacc_projects.sh; do [[ -f $f ]] && sed -i 's/\r$//' "$f"; done

echo "== 2. input groups in ../data/seq_groups"
mkdir -p ../data/seq_groups
[[ -f ../data/seq_groups/g01.csv ]] || { [[ -f seq_groups.zip ]] && unzip -o -q seq_groups.zip -d ../data/seq_groups; }
[[ -f ../data/seq_groups/g01.csv ]] || { echo "  ../data/seq_groups/g*.csv missing"; exit 1; }
sed -i 's/\r$//' ../data/seq_groups/*.csv
ls ../data/seq_groups | tr '\n' ' '; echo

echo "== 3. patches"
python3 apply_yasin_patches.py || exit 1

echo "== 4. rrd4j testWaitEmpty copy with the _37c76d7 suffix (used by task 16)"
E=metadata/embedings/org.rrd4j.core.RrdDbPoolTest.testWaitEmpty
[[ -f ${E}_37c76d7_gpt2_embeddings.csv ]] || cp -v ${E}_gpt2_embeddings.csv ${E}_37c76d7_gpt2_embeddings.csv

echo "== 5. per-test inputs (embedding, failure log, project)"
bad=0
for g in ../data/seq_groups/g*.csv; do
  suf=""; [[ $g == *g17a.csv ]] && suf="_37c76d7"
  while IFS=, read -r id slug sha mod test; do
    [[ $id == id || -z $id ]] && continue
    t=${test//#/.}
    emb="metadata/embedings/${t}${suf}_gpt2_embeddings.csv"
    if [[ $mod == "." ]]; then lg="logs/${id}_${slug#*/}_${test}_stacktrace.csv"; else lg="logs/${id}_${mod//\//.}_${test}_stacktrace.csv"; fi
    msg=""
    [[ -f $emb ]] || msg+=" NO_EMBEDDING"
    [[ -f $lg ]]  || msg+=" NO_FAILURE_LOG"
    [[ -d projects/$slug/.git ]] || msg+=" NO_PROJECT(run prepare_tacc_projects.sh)"
    if [[ -z $msg && $slug != rrd4j/rrd4j ]]; then
      h=$(git -C projects/$slug rev-parse HEAD 2>/dev/null); [[ $h == "$sha" ]] || msg+=" WRONG_COMMIT($h)"
    fi
    if [[ -n $msg ]]; then echo "  $(basename $g) id=$id$msg"; bad=$((bad+1)); fi
  done < "$g"
done
[[ $bad -eq 0 ]] && echo "  all 29 tests OK" || echo "  $bad problem(s) above - fix before sbatch"

echo "== 6. python packages"
python3 - <<'EOF'
import importlib
for m in ["pandas","torch","transformers","sentence_transformers","nltk","tree_sitter"]:
    try:
        mod=importlib.import_module(m); print(f"  OK  {m} {getattr(mod,'__version__','')}")
    except Exception as e:
        print(f"  MISSING {m}: {e.__class__.__name__}")
EOF

echo "== 7. log-matching model in \$WORK/hf_cache"
if ls $WORK/hf_cache/hub 2>/dev/null | grep -q stsb-roberta-large; then echo "  OK"; else echo "  NOT downloaded yet (see instructions step 3)"; fi
