"""Measure the local Rust worker with a temporary, non-persistent session."""
import json
from pathlib import Path
import statistics
import subprocess
import sys
import time

binary=str(Path(sys.argv[1]).resolve())
process=subprocess.Popen([binary],stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True)
json.loads(process.stdout.readline())
def command(data):
    start=time.perf_counter_ns()
    process.stdin.write(json.dumps(data)+"\n")
    process.stdin.flush()
    response=json.loads(process.stdout.readline())
    elapsed=(time.perf_counter_ns()-start)/1e6
    if response["error"]:raise RuntimeError(response["error"])
    return elapsed,response
for index in range(200):command({"type":"new_tab","input":f"https://example.com/{index}"})
measurements=[]
for index in range(100):
    elapsed,response=command({"type":"query","text":f"example.com/{index}"})
    measurements.append(elapsed)
process.communicate(timeout=5)
print(json.dumps({"tabs":201,"samples":len(measurements),"ipc_query_ms_median":round(statistics.median(measurements),3),"ipc_query_ms_p95":round(sorted(measurements)[94],3),"note":"Includes JSON serialization, process IPC and Python parsing; excludes rendering and engine."},indent=2))
