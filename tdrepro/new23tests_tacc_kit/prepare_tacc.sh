#!/usr/bin/env bash
# RUN ON THE LOGIN NODE (compute nodes have no internet).
# 1) mvn install -DskipTests (as the professor's script)  -- if it fails (e.g. jar OOM on login node) we continue
# 2) warm-up `mvn test -Dtest=<test>` caches surefire + dependencies and validates the test name.
# Usage: bash prepare_tacc.sh [ids=all]       e.g. bash prepare_tacc.sh 1,2,3
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CSV="$HERE/flakesync_23_tests.csv"
BASE="${FLAKE_BASE:-$SCRATCH/flakesync}"; mkdir -p "$BASE/src" "$BASE/prep_logs"
IDS="${1:-all}"; EXTRA="${EXTRA_MVN:-}"
DEF_JH="${JAVA_HOME:-}"; DEF_PATH="$PATH"
tail -n +2 "$CSV" | tr -d '\r' | while IFS=, read -r id slug sha module test _rest; do
  [ "$IDS" != all ] && [[ ",$IDS," != *",$id,"* ]] && continue
  # optional per-test JDK: jdk_map.csv lines "id,/path/to/jdk"
  export JAVA_HOME="$DEF_JH"; export PATH="$DEF_PATH"
  jh=$(awk -F, -v id="$id" '$1==id{print $2}' "$HERE/jdk_map.csv" 2>/dev/null | tr -d '\r')
  if [ -n "$jh" ]; then jh=$(eval echo "$jh"); export JAVA_HOME="$jh"; export PATH="$jh/bin:$PATH"; fi
  dir="$BASE/src/${id}"
  [ -d "$dir/.git" ] || git clone -q "https://github.com/$slug" "$dir"
  ( cd "$dir" && git checkout -q "$sha" ) || { echo "[$id] checkout FAILED"; continue; }
  log="$BASE/prep_logs/$id.txt"
  note=""
  ( cd "$dir" && mvn -B install -pl "$module" -am -DskipTests $EXTRA > "$log" 2>&1 ) || note=" (install failed, continuing)"
  ( cd "$dir" && mvn -B test -pl "$module" -Dtest="$test" $EXTRA >> "$log" 2>&1 )
  if grep -qE 'Tests run: [1-9]' "$log"; then echo "[$id] $slug OK (test executed, java=$(basename "$JAVA_HOME"))$note"
  else echo "[$id] $slug FAILED - test did not execute, see $log"; fi
done
