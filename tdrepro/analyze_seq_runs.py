#!/usr/bin/env python3
"""
Explain the sequential-delay-injection results test by test.  (Yasin)

For every test in ../data/seq_groups/g*.csv it looks at every delay-injection run log in
logs-to-reproduce-sequential-delay-injection/ and reports:
  runs            number of injected lines that were run
  compile_err     runs that did not compile (delay put in an illegal place)
  test_failed     runs where the test failed or errored
  max_score       best log-similarity score (same model + threshold 0.9 as TDRepro) of a failed run
  matched_runs    failed runs with score >= 0.9
  baseline_exc    exception in the original FlakeSync failure log
  new_exc         most common exception in the failed delay-injection runs
  verdict         MATCHED (a failed run matched the original failure, score >= 0.9; TDRepro itself
                  only calls it reproduced if 3 of 5 repeats match) / FAILED_DIFFERENT_ERROR /
                  FAILED_SAME_ERROR_LOW_SCORE / NEVER_FAILED / NO_RUNS
  wrapper_reproduced  TDRepro's own verdict from results/seq_gpt2_top10_29tests.csv

Run from TDRepro/tdrepro, inside a job (it loads the roberta model once):
  python3 analyze_seq_runs.py            -> results/seq_run_analysis.csv
Note: rrd4j has the same test names at two commits; the run logs of the commit that ran
second (5e0c9c7) overwrite those of 37c76d7, so the rrd4j rows describe 5e0c9c7 only.
"""
import csv
import glob
import os
import re
from collections import Counter

import pandas as pd

from log_similarity_init import extract_block
from get_similarity_score_stacktrace import semantic_similarity_score, sanitize_stacktrace

L = "logs-to-reproduce-sequential-delay-injection"
MAX_SCORED = 15           # score at most this many failed runs per test
HDR = re.compile(r"<<< (FAILURE|ERROR)!")
EXC = re.compile(r"^\s*(\[ERROR\]\s*)?([\w$.]+(Exception|Error|Failure|Throwable)[\w$]*)(:|\s|$)")


def first_exception(lines):
    """Exception class right after the first '<<< FAILURE!/ERROR!' line."""
    for i, ln in enumerate(lines):
        if HDR.search(ln):
            for nxt in lines[i + 1:i + 6]:
                m = EXC.match(nxt)
                if m:
                    return m.group(2).split(".")[-1]
            return "?"
    return ""


def baseline_path(r):
    if r["module"] == ".":
        return f"logs/{r['id']}_{r['slug'].split('/')[1]}_{r['test']}_stacktrace.csv"
    return f"logs/{r['id']}_{r['module'].replace('/', '.')}_{r['test']}_stacktrace.csv"


def read(p):
    with open(p, errors="replace") as f:
        return f.read().splitlines()


rows, seen = [], set()
for g in sorted(glob.glob("../data/seq_groups/g*.csv")):
    for r in csv.DictReader(open(g)):
        test = r["test"]
        if test in seen:              # rrd4j twice: logs are shared, report once
            continue
        seen.add(test)
        bpath = baseline_path(r)
        base = pd.read_csv(bpath)["Failure"].dropna().tolist()
        base_exc = first_exception(base[0].splitlines()) if base else ""
        files = sorted(glob.glob(f"{L}/{test}-con-after-changedCode-*.txt"))
        n = len(files)
        comp, failed = 0, []
        for f in files:
            txt = read(f)
            if any("COMPILATION ERROR" in t for t in txt):
                comp += 1
                continue
            if any(re.search(r"Tests run: \d+, Failures: [1-9]|Tests run: \d+, Failures: \d+, Errors: [1-9]", t) for t in txt):
                failed.append((f, txt))
        excs = Counter(first_exception(t) for _, t in failed)
        scores = []
        for f, _ in failed[:MAX_SCORED]:
            block, _c = extract_block(f, test)
            now = sanitize_stacktrace("\n".join(l for l in block if l.strip()))
            s = max(semantic_similarity_score(sanitize_stacktrace(b), now) for b in base) if base else 0.0
            scores.append((round(float(s), 3), os.path.basename(f)))
        best = max(scores) if scores else (None, "")
        matched = sum(1 for s, _ in scores if s >= 0.9)
        new_exc = excs.most_common(1)[0][0] if excs else ""
        if n == 0:
            verdict = "NO_RUNS"
        elif not failed:
            verdict = "NEVER_FAILED"
        elif matched:
            verdict = "MATCHED"
        elif new_exc and new_exc == base_exc:
            verdict = "FAILED_SAME_ERROR_LOW_SCORE"
        else:
            verdict = "FAILED_DIFFERENT_ERROR"
        rows.append({"id": r["id"], "test": test.replace("#", "."), "runs": n, "compile_err": comp,
                     "test_failed": len(failed), "max_score": best[0], "best_run": best[1],
                     "matched_runs": matched, "baseline_exc": base_exc,
                     "new_exc": "; ".join(f"{k} x{v}" for k, v in excs.most_common(3)),
                     "verdict": verdict})
        print(f"{r['id']:>5} {verdict:28s} runs={n:3d} failed={len(failed):3d} max={best[0]}  base={base_exc}  new={rows[-1]['new_exc']}", flush=True)

out = pd.DataFrame(rows)
mp = "results/seq_gpt2_top10_29tests.csv"
if os.path.isfile(mp):
    w = pd.read_csv(mp)
    w["test"] = w["test"].str.replace("#", ".", regex=False)
    rep = w.groupby("test")["reproduced"].max()
    out["wrapper_reproduced"] = out["test"].map(rep)
out.to_csv("results/seq_run_analysis.csv", index=False)
print("------")
print(out["verdict"].value_counts().to_string())
print("saved: results/seq_run_analysis.csv")
