#!/usr/bin/env bash
# RUN ON THE LOGIN NODE (compute nodes have no internet). Needs the sources/dependencies from the 10k kit
# ($SCRATCH/flakesync/src/<id>, already built with prepare_tacc.sh).
# Runs the FlakeSync goals once (online) on a throw-away copy so the plugin's own dependencies get cached in ~/.m2.
# Usage: bash warmup_tool.sh [ids=all]      e.g. bash warmup_tool.sh 1      (try id 1 first!)
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BASE="${FLAKE_BASE:-$SCRATCH/flakesync}"; IDS="${1:-all}"
export MAVEN_OPTS="-Xmx1500m -XX:+UseSerialGC"
DEF_JH="${JAVA_HOME:-$WORK/tools/jdk8u514-b01}"; export PATH="$WORK/tools/apache-maven-3.9.6/bin:$PATH"
PLUGIN=edu.utexas.ece:flakesync-maven-plugin:1.0-SNAPSHOT
mkdir -p "$BASE/fs_prep_logs"
tail -n +2 "$HERE/flakesync_23_tests.csv" | tr -d '\r' | while IFS=, read -r id slug sha module test _rest; do
  [ "$IDS" != all ] && [[ ",$IDS," != *",$id,"* ]] && continue
  jh=$(awk -F, -v id="$id" '$1==id{print $2}' "$HERE/jdk_map.csv" | tr -d '\r'); [ -n "$jh" ] && jh=$(eval echo "$jh") || jh="$DEF_JH"
  export JAVA_HOME="$jh"; export PATH="$jh/bin:$PATH"
  W="$BASE/fs_warm/$id"; rm -rf "$W"; mkdir -p "$BASE/fs_warm"; cp -r "$BASE/src/$id" "$W" && cd "$W" || { echo "[$id] no source"; continue; }
  log="$BASE/fs_prep_logs/$id.txt"
  timeout 1800 mvn -B $PLUGIN:concurrentfind -Dflakesync.testName="$test" -pl "$module" > "$log" 2>&1
  timeout 600  mvn -B $PLUGIN:delaylocs      -Dflakesync.testName="$test" -pl "$module" >> "$log" 2>&1   # short: only to cache dependencies
  f=$(find . -name '*-ResultMethods.txt' | head -1)
  if [ -n "$f" ]; then echo "[$id] warm-up OK ($(wc -l < "$f") concurrent methods)"; else echo "[$id] warm-up FAILED - see $log"; fi
  cd /; rm -rf "$W"
done
