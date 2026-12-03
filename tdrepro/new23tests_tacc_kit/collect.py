# Merges all <id>/results/Re-run-Baseline-Result.csv into ONE file + a short summary.
# Usage (from anywhere): python3 collect.py   -> Re-run-Baseline-Result_all.csv, flakesync_10000_summary.csv
import csv,glob,os
base=os.path.expandvars(os.environ.get('FLAKE_BASE','$SCRATCH/flakesync'))+'/flakesync_artifacts_baseline_10k'
fa=open('Re-run-Baseline-Result_all.csv','w',newline=''); allw=csv.writer(fa)
allw.writerow(['Project-Name','SHA','Module','Test-Name','Failure-Found','Time'])
fs=open('flakesync_10000_summary.csv','w',newline=''); sw=csv.writer(fs)
sw.writerow(['id','Project-Name','Test-Name','runs','failing_runs','fail_rate_pct','no_tests_executed','broken_runs','Time'])
for d in sorted(glob.glob(base+'/*'),key=lambda p:int(os.path.basename(p)) if os.path.basename(p).isdigit() else 0):
    f=d+'/results/Re-run-Baseline-Result.csv'
    if not os.path.exists(f): continue
    r=list(csv.reader(open(f)))[1]; allw.writerow(r)
    vals=[int(x) for x in r[4].split(';') if x.strip()!='']
    runs=len(vals); bad=sum(1 for v in vals if v>0)
    ne=br=0
    dg=d+'/results/diagnostics.csv'
    if os.path.exists(dg):
        for x in csv.reader(open(dg)): ne+=int(x[6]); br+=int(x[7])
    sw.writerow([os.path.basename(d),r[0],r[3],runs,bad,round(100*bad/max(runs-ne-br,1),3),ne,br,r[5]])
fa.close(); fs.close()
print(open('flakesync_10000_summary.csv').read())
