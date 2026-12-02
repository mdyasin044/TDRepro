# 23 tests - 10,000 plain reruns on TACC

Reruns each test 10,000 times with **no code change** and records how often it fails.
Based on the `baseline_rerun` scripts (`re-run_baseline.sh`, `hbase_10k_runs.sh`, ...),
adapted for TACC (no Docker -> Slurm + native Java/Maven).

## What it does (per test)
`mvn test -pl <module> -Dtest=<pkg.Class#method>` x 10,000, sequentially, one test per Slurm job (one node).
A run counts as a failure when `grep -ic -E 'Errors: 1|Failures: 1'` on its Maven log is > 0.

## Files
| File | Purpose |
|---|---|
| `flakesync_23_tests.csv` | the 23 tests (`id,slug,commit,module,test,...`). `module` is `.` |
| `jdk_map.csv` | tests that need another JDK than the default (`id,jdk_home`): rrd4j (6-12) and spoon (20) use Java 11 |
| `prepare_tacc.sh` | login node: clone, checkout SHA, `mvn install -DskipTests`, then one warm-up `mvn test` (caches plugins, checks the test really runs) |
| `run_chunk.sh` | runs one test N times with `mvn -o test`, saves failing logs, per-run counts |
| `submit.slurm` | Slurm array, 23 tasks (id = array index + 1), `P=1` worker per task, 48 h limit |
| `finalize.sh` | builds `Re-run-Baseline-Result.csv` for one test (called at the end of each job) |
| `collect.py` | merges all tests into `Re-run-Baseline-Result_all.csv` + `flakesync_10000_summary.csv` |
| `parse_error_to_get_uniq_failures.py`, `extract_uniq_failures.py`, `uniq_failures_per_dir.py`, `runAll.sh` | Analysis scripts (only the folder name changed; the parse step also matches `Failures: 1`) |

## One-time setup (login node)
Lonestar6 has no java/maven modules, so install them in `$WORK`:
```
mkdir -p $WORK/tools && cd $WORK/tools
wget https://archive.apache.org/dist/maven/maven-3/3.9.6/binaries/apache-maven-3.9.6-bin.tar.gz && tar xzf apache-maven-3.9.6-bin.tar.gz
wget -O jdk8.tar.gz  "https://api.adoptium.net/v3/binary/latest/8/ga/linux/x64/jdk/hotspot/normal/eclipse"  && tar xzf jdk8.tar.gz
wget -O jdk11.tar.gz "https://api.adoptium.net/v3/binary/latest/11/ga/linux/x64/jdk/hotspot/normal/eclipse" && tar xzf jdk11.tar.gz
ln -s $WORK/tools/$(ls -d jdk-11* | head -1) $WORK/tools/jdk11
echo 'export JAVA_HOME=$WORK/tools/jdk8u514-b01' >> ~/.bashrc     
echo 'export PATH=$JAVA_HOME/bin:$WORK/tools/apache-maven-3.9.6/bin:$PATH' >> ~/.bashrc
```
`submit.slurm` has the same `JAVA_HOME`/`PATH` lines - edit them if your folder names differ.

## Step by step
```
cd <this folder>

# 1) build everything on the LOGIN node (needs internet). Heap limit only for the login node:
export JAVA_TOOL_OPTIONS="-Xmx1500m -XX:+UseSerialGC"
export MAVEN_OPTS="-Xmx1500m -XX:+UseSerialGC"
export EXTRA_MVN="-Dmaven.javadoc.skip=true -Dgpg.skip=true"
bash prepare_tacc.sh                 # or a few ids: bash prepare_tacc.sh 1,2,3
#   every line should say "OK (test executed ...)"

# 2) time check (20 runs) - seconds / 20 = seconds per run; 10,000 runs must fit in 48 h (< ~17 s/run)
bash run_chunk.sh 5 0 20 && bash finalize.sh 5
cat $SCRATCH/flakesync/flakesync_artifacts_baseline_10k/5/results/Re-run-Baseline-Result.csv

# 3) submit everything
sbatch --array=0-22 submit.slurm
squeue -u $USER
cat $SCRATCH/flakesync/flakesync_artifacts_baseline_10k/*/results/.progress_chunk*   # id,chunk,runs_done,fails,noexec,broken
```
Always run `sbatch` from this folder (the job does `cd $SLURM_SUBMIT_DIR`).

## Results (same layout as the `hbase_artifacts_baseline_10k`)
```
$SCRATCH/flakesync/flakesync_artifacts_baseline_10k/<id>/
    logs/           failing runs only:  <id>-<pkg.Class#method>-<run#>.txt
    results/        Re-run-Baseline-Result.csv   Project-Name,SHA,Module,Test-Name,Failure-Found,Time
                    diagnostics.csv              id,slug,test,chunk,runs,failures,no_tests_executed,broken_runs,seconds
    broken_logs/    runs where Maven itself broke (not a test failure), max 5
```
`Failure-Found` = per-run counts `0;0;1;0;...;` . Merge and summarize:
```
cd $SCRATCH/flakesync
python3 <kit>/collect.py            # Re-run-Baseline-Result_all.csv + flakesync_10000_summary.csv
```
Unique failure types (professor's pipeline, run from `$SCRATCH/flakesync`):
```
python3 <kit>/parse_error_to_get_uniq_failures.py extracted_failures.csv
python3 <kit>/extract_uniq_failures.py extracted_failures.csv        # -> unique_failures.csv
python3 <kit>/uniq_failures_per_dir.py extracted_failures.csv > l    # -> unique_failures_per_directory.csv
```
Check `no_tests_executed` and `broken_runs` in the summary are 0, otherwise the numbers are not trustworthy.
**Copy `results/` out of `$SCRATCH` when done** (`cp -r $SCRATCH/flakesync/flakesync_artifacts_baseline_10k $WORK/`); scratch can be purged.

## Differences from the professor's setup
- No Docker (TACC uses Apptainer): `hbase_10k_runs.sh` -> `submit.slurm`; each test gets a whole node, runs sequentially (`P=1`).
- `mvn -o` (offline, compute nodes have no internet) - dependencies are cached by `prepare_tacc.sh`.
- Only failing logs are kept (professor keeps every run's log).
- No project-specific `pom.xml` patches (Achilles, dubbo, httpcore, hbase) - none of these 23 tests are in those projects.
- Time column with `P>1` is the sum over workers, not wall time (with `P=1` it is the wall time).

