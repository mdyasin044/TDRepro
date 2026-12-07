#!/usr/bin/env bash
# Builds the professor-format result file for one test:
#   <art>/<id>/results/Re-run-Baseline-Result.csv   header: Project-Name,SHA,Module,Test-Name,Failure-Found,Time
# Failure-Found = per-run counts "0;0;1;0;..." ; Time = wall-clock seconds (slowest worker)
# Usage: bash finalize.sh <id>
set -u
id="$1"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BASE="${FLAKE_BASE:-$SCRATCH/flakesync}"
line=$(awk -F, -v id="$id" 'NR>1 && $1==id {print; exit}' "$HERE/flakesync_23_tests.csv" | tr -d '\r')
IFS=, read -r _ slug sha module test _rest <<< "$line"
RES="$BASE/flakesync_artifacts_baseline_10k/$id/results"
OUT="$RES/Re-run-Baseline-Result.csv"
echo "Project-Name,SHA,Module,Test-Name,Failure-Found,Time" > "$OUT"
counts=""
for f in $(ls "$RES"/.counts_chunk* 2>/dev/null | sort -V); do counts+="$(tr '\n' ';' < "$f")"; done
t=$(cat "$RES"/.time_chunk* 2>/dev/null | awk 'BEGIN{m=0} {if($1>m)m=$1} END{printf "%.2f", m}')   # workers run in parallel -> wall time = slowest worker
echo "${slug},${sha},${module},${test},${counts},${t}" >> "$OUT"
echo "wrote $OUT"
