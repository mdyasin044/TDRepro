#!/usr/bin/env python3
"""Merge the per-task result CSVs of submit_seq.slurm into one file and print a summary.
Run from TDRepro/tdrepro:  python3 merge_seq_results.py
"""
import csv
import glob

import pandas as pd

files = sorted(glob.glob("results/sequential_delay_injection_result_in_all_methods_ranked_by_gpt2_embedding_task*.csv"))
if not files:
    raise SystemExit("No task result files yet.")
d = pd.concat([pd.read_csv(f).assign(task_file=f.split("_task")[-1][:2]) for f in files], ignore_index=True)
d["reproduced"] = d["method_id"].astype(str) != "no_test_failure"
d["test"] = d["test"].str.replace("#", ".", regex=False)
out = "results/seq_gpt2_top10_29tests.csv"
d.to_csv(out, index=False)

expected = set()
for g in glob.glob("../data/seq_groups/g*.csv"):
    for r in csv.DictReader(open(g)):
        expected.add(r["test"].replace("#", "."))
missing = sorted(expected - set(d["test"]))

cols = ["task_file", "test", "reproduced", "method_id", "line_number", "class_name", "method_name",
        "iteration_count", "total_time_seconds"]
with pd.option_context("display.width", 250, "display.max_colwidth", 70, "display.max_rows", 100):
    print(d[cols].to_string(index=False))
print("------")
print(f"rows: {len(d)}   reproduced: {int(d.reproduced.sum())}   not reproduced: {int((~d.reproduced).sum())}")
print(f"tests without a result yet ({len(missing)}): {missing}")
print(f"saved: {out}")
