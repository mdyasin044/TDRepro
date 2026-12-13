#!/usr/bin/env bash
# Plain reruns of ONE test (no code change). Same command + failure check as the professor's re-run_baseline.sh:
#     mvn test -pl <module> -Dtest=<pkg.Class#method>      failure count = grep -ic -E 'Errors: 1|Failures: 1'
# Differences: `-o` (offline). ALL run logs are kept (pass + fail), like the professor's setup.
# Output (professor's layout):  $BASE/flakesync_artifacts_baseline_10k/<id>/logs/<id>-<test>-<run#>.txt   (every run)
#                               $BASE/flakesync_artifacts_baseline_10k/<id>/results/Re-run-Baseline-Result.csv  (made by finalize.sh)
# Usage: bash run_chunk.sh <id> <chunk> <runs_in_chunk> [stride=runs_in_chunk] [start=1]   (start>1 = resume: runs start..runs_in_chunk only)   (stride = runs per full chunk, for global run numbering)
set -u
id="$1"; chunk="$2"; R="$3"; STRIDE="${4:-$R}"; START="${5:-1}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BASE="${FLAKE_BASE:-$SCRATCH/flakesync}"; EXTRA="${EXTRA_MVN:-}"
line=$(awk -F, -v id="$id" 'NR>1 && $1==id {print; exit}' "$HERE/flakesync_23_tests.csv" | tr -d '\r')
IFS=, read -r _ slug sha module test _rest <<< "$line"
jh=$(awk -F, -v id="$id" '$1==id{print $2}' "$HERE/jdk_map.csv" 2>/dev/null | tr -d '\r')
if [ -n "$jh" ]; then jh=$(eval echo "$jh"); export JAVA_HOME="$jh"; export PATH="$jh/bin:$PATH"; fi   # per-test JDK
ART="$BASE/flakesync_artifacts_baseline_10k/$id"
mkdir -p "$ART/logs" "$ART/results" "$ART/broken_logs"
CNT="$ART/results/.counts_chunk${chunk}"; [ "$START" -le 1 ] && : > "$CNT"          # resume (START>1): keep the counts already recorded
WORK="${TMPDIR:-/tmp}/fs_${id}_${chunk}_$$"; cp -r "$BASE/src/$id" "$WORK" && cd "$WORK" || exit 1
fails=0; noexec=0; broken=0; t0=$(date +%s.%N)
for i in $(seq "$START" "$R"); do
  n=$(( chunk * STRIDE + i ))                       # global run number (1..10000)
  log="$WORK/run.txt"
  timeout 900 mvn -o -B test -pl "$module" -Dtest="$test" $EXTRA > "$log" 2>&1
  rc=$?
  bug=$(grep -ic -E 'Errors: 1|Failures: 1' "$log")      # professor's criterion
  echo "$bug" >> "$CNT"
  cp "$log" "$ART/logs/${id}-${test}-${n}.txt"                 # ALL logs are kept (pass + fail)
  if [ "$bug" -gt 0 ]; then
    fails=$((fails+1))
  elif grep -qE 'Tests run: 0,|No tests (were executed|matching)' "$log"; then noexec=$((noexec+1))
  elif [ $rc -ne 0 ] && ! grep -qE 'Tests run: [1-9]' "$log"; then      # build/timeout problem, NOT a test failure
    broken=$((broken+1)); [ $broken -le 5 ] && cp "$log" "$ART/broken_logs/chunk${chunk}_run${n}.txt"
  fi
  [ $((i % 100)) -eq 0 ] && echo "$id,$chunk,$i,$fails,$noexec,$broken" > "$ART/results/.progress_chunk${chunk}"
done
secs=$(awk -v a="$(date +%s.%N)" -v b="$t0" 'BEGIN{printf "%.2f", a-b}')
echo "$secs" > "$ART/results/.time_chunk${chunk}"
echo "$id,$slug,$test,$chunk,$R,$fails,$noexec,$broken,$secs" >> "$ART/results/diagnostics.csv"
rm -rf "$WORK"
