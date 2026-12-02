import csv,glob,os,collections
base=os.path.expandvars(os.environ.get('FLAKE_BASE','$SCRATCH/flakesync'))
agg=collections.OrderedDict()
for f in sorted(glob.glob(base+'/results/*/summary_chunks.csv')):
    for r in csv.reader(open(f)):
        id_,slug,test,chunk,R,fails,noexec,broken,secs=r
        a=agg.setdefault(int(id_),[slug,test,0,0,0,0,0]); a[2]+=int(R);a[3]+=int(fails);a[4]+=int(noexec);a[5]+=int(broken);a[6]+=int(secs)
w=csv.writer(open('flakesync_10000_summary.csv','w',newline=''))
w.writerow(['id','slug','test','runs','failures','no_tests_executed','broken_runs','fail_rate_pct','cpu_seconds'])
for k,(s,t,R,F,N,B,S) in sorted(agg.items()): w.writerow([k,s,t,R,F,N,B,round(100*F/max(R-N-B,1),3),S])
print(open('flakesync_10000_summary.csv').read())
