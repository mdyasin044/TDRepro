#!/usr/bin/env bash
# Plain reruns of ONE test, no code change -- same command and same failure check as the
# professor's re-run_baseline.sh:
#     mvn test -pl <module> -Dtest=<pkg.Class#method>      failure = grep -ic -E 'Errors: 1|Failures: 1'
# Only difference: `-o` (offline, compute nodes have no internet) and only FAILING logs are kept.
# Usage: bash run_chunk.sh <id> <chunk> <runs_in_chunk>
set -u
id="$1"; chunk="$2"; R="$3"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BASE="${FLAKE_BASE:-$SCRATCH/flakesync}"; EXTRA="${EXTRA_MVN:-}"
line=$(awk -F, -v id="$id" 'NR>1 && $1==id {print; exit}' "$HERE/flakesync_23_tests.csv" | tr -d '\r')
IFS=, read -r _ slug sha module test _rest <<< "$line"
jh=$(awk -F, -v id="$id" '$1==id{print $2}' "$HERE/jdk_map.csv" 2>/dev/null | tr -d '\r')
if [ -n "$jh" ]; then jh=$(eval echo "$jh"); export JAVA_HOME="$jh"; export PATH="$jh/bin:$PATH"; fi   # per-test JDK
OUT="$BASE/results/$id"; mkdir -p "$OUT/logs"
WORK="${TMPDIR:-/tmp}/fs_${id}_${chunk}_$$"; cp -r "$BASE/src/$id" "$WORK" && cd "$WORK" || exit 1
fails=0; noexec=0; broken=0; t0=$(date +%s)
for i in $(seq 1 "$R"); do
  log="$WORK/run.txt"
  timeout 900 mvn -o -B test -pl "$module" -Dtest="$test" $EXTRA > "$log" 2>&1
  rc=$?
  if [ "$(grep -icE 'Errors: 1|Failures: 1' "$log")" -gt 0 ]; then       # professor's criterion
    fails=$((fails+1)); cp "$log" "$OUT/logs/chunk${chunk}_run${i}.txt"
  elif grep -qE 'Tests run: 0,|No tests (were executed|matching)' "$log"; then noexec=$((noexec+1))
  elif [ $rc -ne 0 ] && ! grep -qE 'Tests run: [1-9]' "$log"; then        # build/timeout problem, NOT a test failure
    broken=$((broken+1)); [ $broken -le 5 ] && cp "$log" "$OUT/logs/BROKEN_chunk${chunk}_run${i}.txt"
  fi
  [ $((i % 100)) -eq 0 ] && echo "$id,$chunk,$i,$fails,$noexec,$broken" > "$OUT/progress_chunk${chunk}.txt"
done
echo "$id,$slug,$test,$chunk,$R,$fails,$noexec,$broken,$(( $(date +%s)-t0 ))" >> "$OUT/summary_chunks.csv"
rm -rf "$WORK"
