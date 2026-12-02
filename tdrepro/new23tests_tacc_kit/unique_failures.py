# Groups failing logs by first "Exception:/Error:" line (same signature rule as the professor's extract_uniq_failures.py).
# Usage: python3 unique_failures.py   -> unique_failures_per_test.csv
import csv,glob,os,re,collections
base=os.path.expandvars(os.environ.get('FLAKE_BASE','$SCRATCH/flakesync'))
ansi=re.compile(r"\x1B\[[0-?]*[ -/]*[@-~]")
def sig(text):
    text=ansi.sub("",text); i=text.find("BUILD FAILURE"); text=text[:i] if i!=-1 else text
    j=text.rfind("Running "); text=text[j:] if j!=-1 else text
    lines=[l.strip() for l in text.splitlines()]
    for l in lines:
        if re.search(r"(Exception|Error):",l): return l
    for l in lines:
        if l and not l.startswith(("[INFO]","[ERROR]")): return l
    return text.strip()[:200]
cnt=collections.defaultdict(collections.Counter); ex={}
for f in glob.glob(base+'/results/*/logs/chunk*_run*.txt'):
    tid=f.split('/results/')[1].split('/')[0]
    s=sig(open(f,errors='ignore').read()); cnt[tid][s]+=1; ex.setdefault((tid,s),f)
w=csv.writer(open('unique_failures_per_test.csv','w',newline=''))
w.writerow(['test_id','unique_failures','count','failure_signature','example_file'])
for tid in sorted(cnt,key=int):
    for s,c in cnt[tid].most_common(): w.writerow([tid,len(cnt[tid]),c,s,ex[(tid,s)]])
print(open('unique_failures_per_test.csv').read())
