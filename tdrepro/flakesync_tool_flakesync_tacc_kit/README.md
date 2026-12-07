# FlakeSync tool (concurrentfind + delaylocs) on the 23 tests — TACC Lonestar6

Runs the two FlakeSync Maven goals on the 23 tests in `flakesync_23_tests.csv`:

| Goal | What it does | Output (per test) |
|---|---|---|
| `concurrentfind` | runs the test and finds the methods that execute concurrently | `<test>-ResultMethods.txt` |
| `delaylocs` | injects delays at those methods and keeps the locations that make the test fail | `<test>-Locations.txt` |

Plugin: `edu.utexas.ece:flakesync-maven-plugin:1.0-SNAPSHOT` (built from https://github.com/UT-SE-Research/FlakeSync).

## What you need first

- The 10k-runs kit has already been run, so these exist: `$SCRATCH/flakesync/src/<id>` (project sources, built with `prepare_tacc.sh`), the cached Maven dependencies in `~/.m2`, and the JDKs/Maven in `$WORK/tools` (`jdk8u514-b01`, `jdk11`, `apache-maven-3.9.6`).
- `jdk_map.csv` lists the tests that need JDK 11 instead of the default JDK 8.
- Compute nodes have no internet. Every Maven call on a compute node uses `mvn -o` (offline), so the plugin and all its dependencies must be in `~/.m2` before you submit. Steps 2 and 3 do exactly that, on the login node.

## Commands, in order

### 0. Get the kit

```bash
cd $SCRATCH/TDRepro/tdrepro/flakesync_tool_flakesync_tacc_kit
git pull
```

Goes to the kit folder in the repo and updates it. Every command below runs from this folder.

### 1. Build and install the plugin (login node, once)

```bash
bash setup_flakesync_tool.sh
```

Clones FlakeSync into `$WORK/tools/FlakeSync`, runs `mvn install -DskipTests`, and installs the plugin into `~/.m2`. It ends with `plugin installed`. The script already sets `MAVEN_OPTS="-Xmx1500m -XX:+UseSerialGC"` because the login node has a memory limit.

### 2. Warm up on test 1 (login node)

```bash
export JAVA_TOOL_OPTIONS="-Xmx1500m -XX:+UseSerialGC"
bash warmup_tool.sh 1
unset JAVA_TOOL_OPTIONS
```

Runs both goals once, online, on a throw-away copy of test 1 so the plugin's own dependencies get downloaded into `~/.m2`.

The `JAVA_TOOL_OPTIONS` line is needed on the login node only. The test JVM that Maven forks tries to allocate a 4 GB heap, and the login node refuses (the warm-up fails with an out-of-memory error). `MAVEN_OPTS` does not reach that forked JVM, `JAVA_TOOL_OPTIONS` does. Unset it afterwards. `submit_tool.slurm` already unsets it for the compute nodes.

Expected last line: `[1] warm-up OK (5 concurrent methods)`. If it says `FAILED`, read `$SCRATCH/flakesync/fs_prep_logs/1.txt`.

### 3. Warm up the other tests (login node)

```bash
export JAVA_TOOL_OPTIONS="-Xmx1500m -XX:+UseSerialGC"
bash warmup_tool.sh            # all 23 tests (or: bash warmup_tool.sh 2,3,4)
unset JAVA_TOOL_OPTIONS
```

Each test can need extra dependencies (different modules, JDK 11 tests), so the plugin has to run once online for each of them. It takes a few minutes per test. Check the `warm-up OK` / `FAILED` line for every id and fix the failed ones before submitting them.

### 4. Submit test 1 first

```bash
sbatch --array=0 submit_tool.slurm
squeue -u $USER
```

Array index = id − 1, so `--array=0` is test id 1. Wait until it finishes, then check:

```bash
cat $SCRATCH/flakesync/flakesync_tool_results/1/status.csv
```

Columns: `concurrentfind_rc`/`delaylocs_rc` are the exit codes (0 = ok, 124 = phase timeout), `*_seconds` are the phase times, `n_concurrent_methods` and `n_delay_locations` are the line counts of `ResultMethods.txt` and `Locations.txt`.

### 5. Submit the rest

```bash
sbatch --array=1-19 submit_tool.slurm      # ids 2–20
sbatch --array=20-22 submit_tool.slurm     # ids 21–23, after some of the first batch finish
```

The QOS allows 20 running jobs at the same time, so submit ids 2–20 first and the last three later. One job = one test, 1 node, 24 h wall limit.

Each phase (concurrentfind, delaylocs) has its own timeout, `PHASE_TIMEOUT`, default 40000 s (about 11 h), so both phases fit inside the 24 h limit. To change it:

```bash
PHASE_TIMEOUT=20000 sbatch --array=1-19 submit_tool.slurm
```

To rerun only failed tests, use their ids − 1, for example `sbatch --array=4,9 submit_tool.slurm`.

### 6. Monitor

```bash
squeue -u $USER                                   # running / pending jobs
sacct -X -S today --format=JobID%20,JobName,State,Elapsed    # finished jobs
tail -n 20 slurm_tool_<jobid>_<index>.out         # stdout of one job
ls $SCRATCH/flakesync/flakesync_tool_results/     # one folder per finished test
```

### 7. Collect the results

```bash
cd $SCRATCH/flakesync
FLAKE_BASE=$SCRATCH/flakesync python3 $SCRATCH/TDRepro/tdrepro/flakesync_tool_flakesync_tacc_kit/collect_tool.py
```

Writes two files in the current folder:

- `flakesync_tool_summary.csv`: one row per test (return codes, seconds, number of concurrent methods, number of delay locations).
- `flakesync_tool_delay_locations.csv`: `id,test,location`, every delay location found.

Download these two files plus the per-test folders if you want the raw logs:

```bash
cd $SCRATCH/flakesync
tar czf flakesync_tool_results.tar.gz flakesync_tool_results flakesync_tool_summary.csv flakesync_tool_delay_locations.csv
```

## Results per test

`$SCRATCH/flakesync/flakesync_tool_results/<id>/`

| File | Content |
|---|---|
| `status.csv` | return codes, phase seconds, counts |
| `concurrentfind.log`, `delaylocs.log` | full Maven output of each phase |
| `flakesync_dir/<test>-ResultMethods.txt` | concurrent methods (output of `concurrentfind`) |
| `flakesync_dir/<test>-Locations.txt` | delay locations that make the test fail (output of `delaylocs`) |

## How the scripts work

- `setup_flakesync_tool.sh`: builds and installs the plugin (step 1).
- `warmup_tool.sh [ids]`: online run on a copy in `$SCRATCH/flakesync/fs_warm/<id>` to cache dependencies (steps 2–3). Logs in `$SCRATCH/flakesync/fs_prep_logs/<id>.txt`.
- `submit_tool.slurm`: Slurm array job, one task per test, calls `run_flakesync_test.sh <id>` (steps 4–5).
- `run_flakesync_test.sh <id>`: on the compute node it copies `src/<id>` to `$TMPDIR` (the 10k-runs sources are never modified), picks the JDK from `jdk_map.csv`, runs `concurrentfind` then `delaylocs` with `mvn -o -pl <module> -Dflakesync.testName=<test>`, copies `<module>/.flakesync/` into the results folder and writes `status.csv`. `KEEP=1` keeps the `$TMPDIR` copy for debugging.
- `collect_tool.py`: builds the two summary CSVs (step 7).

## Troubleshooting

| Symptom | Cause / fix |
|---|---|
| Warm-up fails, log shows `Could not reserve enough space` / out of memory | login-node memory limit: use the `JAVA_TOOL_OPTIONS` export in step 2 |
| Job fails with a missing artifact / `Cannot access central in offline mode` | that test's dependencies were not cached: rerun `bash warmup_tool.sh <id>` on the login node, then resubmit it |
| `concurrentfind_rc=124` or `delaylocs_rc=124` | phase timeout: resubmit with a larger `PHASE_TIMEOUT` (the sum of both phases must stay under 24 h) |
| `n_concurrent_methods=0` | `concurrentfind` found nothing; read `concurrentfind.log` |
| `n_delay_locations=0` | `delaylocs` found no failing delay location; read `delaylocs.log` |
| `sbatch` rejects with QOS limit | at most 20 jobs run at once; submit the remaining ids later |
| `collect_tool.py: No such file` | give the full path to the kit folder (step 7) |

Always start with test id 1 before submitting the rest.
