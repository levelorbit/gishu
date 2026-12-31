#!/bin/sh
set -eu

export LC_ALL=C
root=$(dirname "$(dirname "$(realpath "$0")")")
[ "$#" -le 1 ] || { echo "Usage  tools/benchmark.sh [NEW_DIRECTORY]" >&2; exit 2; }
if [ "$#" -eq 1 ]; then
    mkdir "$1"
    output=$(realpath "$1")
else
    output=$(mktemp -d "${TMPDIR:-/tmp}/hellfire-bench.XXXXXXXX")
fi
cd "$root"
printf 'Results  %s\n' "$output"
set -- --source "$root" --candidate "$root/build/hellfire" --rebuilds 7 --function-rounds 3
if [ -n "${HELLFIRE_LINUX_METER:-}" ]; then set -- "$@" --linux-meter "$HELLFIRE_LINUX_METER"; fi
python3 tools/independence_bench.py "$@" --output "$output/measurements.json"
python3 - "$output" <<'PYTHON'
import csv
import json
from pathlib import Path
import sys

out = Path(sys.argv[1])
data = json.loads((out / 'measurements.json').read_text(encoding='utf-8'))
metrics = ['p50_ns', 'p95_ns', 'p99_ns', 'allocations', 'requested_bytes', 'heap_allocations', 'executable_bytes']
with (out / 'summary.csv').open('x', newline='') as stream:
    writer = csv.writer(stream)
    writer.writerow(['workload', 'n', 'backend', *metrics])
    for name, app in data['applications'].items():
        if 'function_trials' not in app:
            continue
        result = app['function_trials']['candidate']
        workload = result['workloads'][0]
        for i in dict.fromkeys((0, result['selected'])):
            if i is not None:
                row = workload['candidates'][i]
                writer.writerow([name, workload['inputs'][0], row['name'], *(row[key] for key in metrics)])
PYTHON
