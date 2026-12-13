#!/usr/bin/env python3
"""Run on TACC or PC:  FLAKE_BASE=<folder with flakesync_tool_results/> python3 collect_tool.py
Writes flakesync_tool_summary.csv (one row per test) and flakesync_tool_delay_locations.csv (id,test,location)."""
import csv, glob, os
base = os.environ.get('FLAKE_BASE', os.path.join(os.environ.get('SCRATCH', '.'), 'flakesync'))
res = os.path.join(base, 'flakesync_tool_results')
rows, locs = [], []
for d in sorted(glob.glob(res + '/*'), key=lambda p: int(os.path.basename(p)) if os.path.basename(p).isdigit() else 0):
    f = os.path.join(d, 'status.csv')
    if not os.path.exists(f): continue
    r = list(csv.DictReader(open(f)))[0]; rows.append(r)
    for lf in glob.glob(os.path.join(d, 'flakesync_dir', '*-Locations.txt')):
        for l in open(lf, errors='ignore'):
            if l.strip(): locs.append((r['id'], r['test'], l.strip()))
if rows:
    w = csv.DictWriter(open('flakesync_tool_summary.csv', 'w', newline=''), fieldnames=list(rows[0])); w.writeheader(); w.writerows(rows)
csv.writer(open('flakesync_tool_delay_locations.csv', 'w', newline='')).writerows([('id', 'test', 'location')] + locs)
print(len(rows), 'tests,', len(locs), 'delay locations')
for r in rows: print(r['id'], 'concurrent=%s locations=%s rc=%s/%s' % (r['n_concurrent_methods'], r['n_delay_locations'], r['concurrentfind_rc'], r['delaylocs_rc']))
