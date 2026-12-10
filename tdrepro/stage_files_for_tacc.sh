#!/usr/bin/env bash
# LAPTOP side. Stage exactly the files the TACC run needs (nothing else), then you commit + push.
# Run from TDRepro/tdrepro with the bundle files already in this folder:
#   bash stage_files_for_tacc.sh
set -u
cd "$(dirname "$0")"
[[ -f wrapper_for_sequential_delay_injection_to_check_each_embedding_model.py ]] || { echo "Run me from TDRepro/tdrepro"; exit 1; }

# remove Windows leftovers first
find . ../data -name "*Zone.Identifier" -type f -delete 2>/dev/null

# 1. input groups -> ../data/seq_groups
mkdir -p ../data/seq_groups
[[ -f seq_groups.zip ]] && unzip -o -q seq_groups.zip -d ../data/seq_groups
sed -i 's/\r$//' ../data/seq_groups/*.csv apply_yasin_patches.py submit_seq.slurm setup_tacc_seq.sh \
       prepare_tacc_projects.sh merge_seq_results.py stage_files_for_tacc.sh 2>/dev/null

# 2. rrd4j testWaitEmpty copy with the _37c76d7 suffix
E=metadata/embedings/org.rrd4j.core.RrdDbPoolTest.testWaitEmpty
[[ -f ${E}_37c76d7_gpt2_embeddings.csv ]] || cp ${E}_gpt2_embeddings.csv ${E}_37c76d7_gpt2_embeddings.csv

# 3. stage scripts + groups
git add -f apply_yasin_patches.py submit_seq.slurm setup_tacc_seq.sh prepare_tacc_projects.sh \
           merge_seq_results.py stage_files_for_tacc.sh ../data/seq_groups/*.csv ../data/seq_groups/INDEX.txt

# 4. stage per-test embedding + failure log (only the 29 tests)
miss=0
for g in ../data/seq_groups/g*.csv; do
  suf=""; [[ $g == *g17a.csv ]] && suf="_37c76d7"
  while IFS=, read -r id slug sha mod test; do
    [[ $id == id || -z $id ]] && continue
    emb="metadata/embedings/${test//#/.}${suf}_gpt2_embeddings.csv"
    if [[ $mod == "." ]]; then lg="logs/${id}_${slug#*/}_${test}_stacktrace.csv"; else lg="logs/${id}_${mod//\//.}_${test}_stacktrace.csv"; fi
    for f in "$emb" "$lg"; do
      if [[ -f $f ]]; then git add -f -- "$f"; else echo "MISSING: $f"; miss=$((miss+1)); fi
    done
  done < "$g"
done

echo "------ staged files:"
git diff --cached --name-only | sed "s/^/  /" | head -100
echo "------ $(git diff --cached --name-only | wc -l) files staged, $miss missing"
echo "Next:  git commit -m \"Yasin: inputs for sequential delay injection on TACC (29 tests)\" && git push"
