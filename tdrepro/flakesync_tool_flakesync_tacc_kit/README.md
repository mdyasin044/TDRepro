# FlakeSync tool (concurrentfind + delaylocs) on the 23 tests, TACC Lonestar6
Reuses the sources and cached dependencies of the 10k-runs kit ($SCRATCH/flakesync/src/<id>, prepared with prepare_tacc.sh), the same JDKs (jdk_map.csv) and the same test list.
NOT TESTED on TACC when written (the build sandbox had no access to Maven Central) - always start with test id 1.

1. Login node, once:           bash setup_flakesync_tool.sh        # builds + installs the plugin into ~/.m2
2. Login node, per test:       bash warmup_tool.sh 1               # online run to cache the plugin's dependencies; then `bash warmup_tool.sh` (all)
3. Submit id 1 first:          sbatch --array=0 submit_tool.slurm
   If it works:                sbatch --array=1-19 submit_tool.slurm   (QOS: max 20 running jobs; add the rest later: --array=20-22)
4. Results per test:           $SCRATCH/flakesync/flakesync_tool_results/<id>/{status.csv, concurrentfind.log, delaylocs.log, flakesync_dir/}
   flakesync_dir/ has <test>-ResultMethods.txt (concurrent methods) and <test>-Locations.txt (delay locations that make the test fail)
5. Summary:                    cd $SCRATCH/flakesync && FLAKE_BASE=$SCRATCH/flakesync python3 <kit>/collect_tool.py
Each phase has a timeout (PHASE_TIMEOUT, default 40000 s ~ 11 h; override: PHASE_TIMEOUT=20000 sbatch ...). The job limit is 24 h.
Sources are copied to $TMPDIR per run, so the 10k-runs sources are never modified.
