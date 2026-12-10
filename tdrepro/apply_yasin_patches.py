#!/usr/bin/env python3
"""
Apply all of Yasin's changes needed to run the sequential delay injection (GPT-2 top-10)
on the 29 tests, including in parallel on TACC.  Every changed line is marked "(Yasin)".

Run from TDRepro/tdrepro:   python3 apply_yasin_patches.py
Safe to run more than once. Each changed file gets a one-time backup <file>.orig_yasin.

Files changed
  wrapper_for_sequential_delay_injection_to_check_each_embedding_model.py
    1. top-10 methods only (was 11: `> 10` -> `>= 10`)
    2. every test gets a result row (a `reproduced` flag replaces `failure_count == 0`)
    3. optional 2nd argument = embedding file suffix (e.g. _37c76d7 for the renamed rrd4j files)
    4. results file name gets $SEQ_TAG, so parallel TACC tasks never write the same CSV
  log_similarity_init.py
    5. temp log file name includes the process id (parallel tasks used to share tmp-rq2-log.csv)
  run_test.sh
    6. only Windows line endings removed (no logic change)
"""
import os
import shutil
import sys

WRAPPER = "wrapper_for_sequential_delay_injection_to_check_each_embedding_model.py"
LOGSIM = "log_similarity_init.py"
RUNTEST = "run_test.sh"

# (description, original text, new text, [older variants already applied by patch_wrapper.py])
WRAPPER_EDITS = [
    ("top-10 only",
     "                if method_count > 10:\n",
     "                if method_count >= 10:  # top-10 only (Yasin)\n",
     []),
    ("reproduced flag init",
     "        failure_detected = 0 \n",
     "        failure_detected = 0 \n        reproduced = False  # (Yasin)\n",
     []),
    ("reproduced flag set",
     "                                    if failure_count >= 3:\n",
     "                                    if failure_count >= 3:\n"
     "                                        reproduced = True  # (Yasin)\n",
     []),
    ("no_test_failure row",
     "        if failure_count == 0: #not reproduced\n",
     "        if not reproduced: #not reproduced (Yasin)\n",
     []),
    ("embedding suffix argument",
     'model_name = "gpt2"',
     'emb_suffix = sys.argv[2] if len(sys.argv) > 2 else ""  # e.g. "_37c76d7" (Yasin)\nmodel_name = "gpt2"',
     []),
    ("embedding suffix in path",
     'csv_file = "metadata/embedings/" + test_with_dot +"_"+model_name+ "_embeddings.csv"\n',
     'csv_file = "metadata/embedings/" + test_with_dot + emb_suffix + "_"+model_name+ "_embeddings.csv"  # (Yasin)\n',
     ['csv_file = "metadata/embedings/" + test_with_dot + emb_suffix + "_"+model_name+ "_embeddings.csv"\n']),
    ("per-task results file",
     'output_csv = "results/sequential_delay_injection_result_in_all_methods_ranked_by_"+model_name+"_embedding.csv"\n',
     'output_csv = "results/sequential_delay_injection_result_in_all_methods_ranked_by_"+model_name+"_embedding" + os.environ.get("SEQ_TAG", "") + ".csv"  # (Yasin)\n',
     []),
]

LOGSIM_EDITS = [
    ("import os",
     "import sys\n",
     "import sys\nimport os  # (Yasin)\n",
     []),
    ("tmp file per process (write)",
     '    fail_log_csv="tmp-rq2-log.csv"\n',
     '    fail_log_csv=f"tmp-rq2-log-{os.getpid()}.csv"  # (Yasin) unique per process for parallel runs\n',
     []),
    ("tmp file per process (read)",
     '    baseline_failures, mvn_log_now = read_panda(baseline_log, "tmp-rq2-log.csv")\n',
     '    baseline_failures, mvn_log_now = read_panda(baseline_log, f"tmp-rq2-log-{os.getpid()}.csv")  # (Yasin)\n',
     []),
]


def patch(path, edits):
    if not os.path.isfile(path):
        sys.exit(f"ERROR: {path} not found. Run this from TDRepro/tdrepro.")
    raw = open(path, encoding="utf-8").read()
    src = raw.replace("\r\n", "\n")
    status = []
    for desc, old, new, legacy in edits:
        if new in src:
            status.append(f"  = {desc} (already done)")
            continue
        hit = next((v for v in [old] + legacy if src.count(v) == 1), None)
        if hit is None:
            counts = {v[:50]: src.count(v) for v in [old] + legacy}
            sys.exit(f"ERROR in {path}: cannot find the text for '{desc}' exactly once: {counts}\n"
                     f"Send this message to Claude; nothing was written for {path}.")
        src = src.replace(hit, new)
        status.append(f"  + {desc}")
    if src != raw:
        if not os.path.exists(path + ".orig_yasin"):
            shutil.copy(path, path + ".orig_yasin")
        open(path, "w", encoding="utf-8", newline="\n").write(src)
    print(path)
    print("\n".join(status))


def strip_crlf(path):
    raw = open(path, "rb").read()
    if b"\r\n" in raw:
        if not os.path.exists(path + ".orig_yasin"):
            shutil.copy(path, path + ".orig_yasin")
        open(path, "wb").write(raw.replace(b"\r\n", b"\n"))
        print(f"{path}\n  + Windows line endings removed")
    else:
        print(f"{path}\n  = line endings already OK")


patch(WRAPPER, WRAPPER_EDITS)
patch(LOGSIM, LOGSIM_EDITS)
strip_crlf(RUNTEST)
print("\nAll patches applied. Check with:  grep -n '(Yasin)' " + WRAPPER + " " + LOGSIM)
