#!/usr/bin/env bash
# Runs FlakeSync concurrentfind + delaylocs on ONE test (offline, compute node).  Usage: bash run_flakesync_test.sh <id>
set -u
id="$1"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BASE="${FLAKE_BASE:-$SCRATCH/flakesync}"; PT="${PHASE_TIMEOUT:-40000}"       # seconds per phase (default ~11 h)
line=$(awk -F, -v id="$id" 'NR>1 && $1==id {print; exit}' "$HERE/flakesync_23_tests.csv" | tr -d '\r')
IFS=, read -r _ slug sha module test _rest <<< "$line"
jh=$(awk -F, -v id="$id" '$1==id{print $2}' "$HERE/jdk_map.csv" 2>/dev/null | tr -d '\r')
if [ -n "$jh" ]; then jh=$(eval echo "$jh"); export JAVA_HOME="$jh"; export PATH="$jh/bin:$PATH"; fi
PLUGIN=edu.utexas.ece:flakesync-maven-plugin:1.0-SNAPSHOT
OUT="$BASE/flakesync_tool_results/$id"; mkdir -p "$OUT"
W="${TMPDIR:-/tmp}/fs_tool_${id}_$$"; rm -rf "$W"; cp -r "$BASE/src/$id" "$W" && cd "$W" || { echo "no source for $id"; exit 1; }
echo "id=$id $slug $test module=$module java=$(java -version 2>&1 | head -1)"
t=$(date +%s); timeout "$PT" mvn -o -B $PLUGIN:concurrentfind -Dflakesync.testName="$test" -pl "$module" > "$OUT/concurrentfind.log" 2>&1; rc1=$?; s1=$(( $(date +%s) - t ))
t=$(date +%s); timeout "$PT" mvn -o -B $PLUGIN:delaylocs      -Dflakesync.testName="$test" -pl "$module" > "$OUT/delaylocs.log" 2>&1;      rc2=$?; s2=$(( $(date +%s) - t ))
rm -rf "$OUT/flakesync_dir"; mkdir -p "$OUT/flakesync_dir"
[ -d "$module/.flakesync" ] && cp -r "$module/.flakesync/." "$OUT/flakesync_dir/"
n1=$(cat "$OUT"/flakesync_dir/*-ResultMethods.txt 2>/dev/null | grep -c .)
n2=$(cat "$OUT"/flakesync_dir/*-Locations.txt 2>/dev/null | grep -c .)
echo "id,slug,test,concurrentfind_rc,concurrentfind_seconds,delaylocs_rc,delaylocs_seconds,n_concurrent_methods,n_delay_locations" > "$OUT/status.csv"
echo "$id,$slug,$test,$rc1,$s1,$rc2,$s2,$n1,$n2" >> "$OUT/status.csv"
cat "$OUT/status.csv"; cd /; [ "${KEEP:-0}" = 1 ] || rm -rf "$W"
