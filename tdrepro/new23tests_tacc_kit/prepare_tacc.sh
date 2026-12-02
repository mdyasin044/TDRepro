#!/usr/bin/env bash
# RUN ON THE LOGIN NODE (compute nodes usually have no internet).
# Same build step as the professor's re-run_baseline.sh:  mvn install -pl <module> -am -DskipTests
# then ONE warm-up `mvn test -Dtest=<test>` so every plugin/provider jar is cached for offline runs.
# Usage: bash prepare_tacc.sh [ids=all]    e.g. bash prepare_tacc.sh 1,2,3
# Optional: EXTRA_MVN="-Dcheckstyle.skip=true -Dgpg.skip=true" bash prepare_tacc.sh   (only if a build needs it)
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CSV="$HERE/flakesync_23_tests.csv"
BASE="${FLAKE_BASE:-$SCRATCH/flakesync}"; mkdir -p "$BASE/src" "$BASE/prep_logs"
IDS="${1:-all}"; EXTRA="${EXTRA_MVN:-}"
tail -n +2 "$CSV" | tr -d '\r' | while IFS=, read -r id slug sha module test _rest; do
  [ "$IDS" != all ] && [[ ",$IDS," != *",$id,"* ]] && continue
  dir="$BASE/src/${id}"
  [ -d "$dir/.git" ] || git clone -q "https://github.com/$slug" "$dir"
  ( cd "$dir" && git checkout -q "$sha" ) || { echo "[$id] checkout FAILED"; continue; }
  log="$BASE/prep_logs/$id.txt"
  ( cd "$dir" && mvn -B install -pl "$module" -am -DskipTests $EXTRA > "$log" 2>&1 ) \
    || { echo "[$id] $slug BUILD FAILED (see $log)"; continue; }
  # warm-up run: downloads surefire + provider jars; also validates the test name
  ( cd "$dir" && mvn -B test -pl "$module" -Dtest="$test" $EXTRA >> "$log" 2>&1 )
  if grep -qE 'Tests run: [1-9]' "$log"; then echo "[$id] $slug OK (test executed)"
  else echo "[$id] $slug built, but test did NOT execute - check module/test name in $log"; fi
done
