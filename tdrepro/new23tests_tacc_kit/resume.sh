#!/usr/bin/env bash
# Resume ONE test whose job hit the time limit. Finishes only the missing runs, then builds the result CSV.
# Works from the per-run counts already on disk (one line per finished run), so nothing is repeated.
# Usage (inside a Slurm job or idev):  bash resume.sh <id> [P=3]      (P must equal the P used originally)
set -u
id="$1"; P="${2:-3}"; TOTAL=10000
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BASE="${FLAKE_BASE:-$SCRATCH/flakesync}"
RES="$BASE/flakesync_artifacts_baseline_10k/$id/results"
PER=$(( (TOTAL + P - 1) / P ))
for c in $(seq 0 $((P-1))); do
  R=$(( TOTAL - c * PER )); [ "$R" -gt "$PER" ] && R=$PER; [ "$R" -lt 1 ] && continue
  f="$RES/.counts_chunk$c"; done_n=$( [ -f "$f" ] && wc -l < "$f" || echo 0 )
  if [ "$done_n" -ge "$R" ]; then echo "chunk $c already complete ($done_n/$R)"; continue; fi
  # drop the last recorded run and redo it (its log may be half written when the job was killed)
  keep=$(( done_n > 0 ? done_n - 1 : 0 )); head -n "$keep" "$f" > "$f.tmp" 2>/dev/null; mv "$f.tmp" "$f" 2>/dev/null || : > "$f"
  start=$(( keep + 1 ))
  echo "chunk $c: runs $start..$R"
  bash "$HERE/run_chunk.sh" "$id" "$c" "$R" "$PER" "$start" &
done
wait
bash "$HERE/finalize.sh" "$id"
