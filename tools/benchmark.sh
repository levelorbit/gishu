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
python3 -B - "$output" <<'PYTHON'
from collections import defaultdict
import csv
import json
from pathlib import Path
import subprocess
import sys

sys.path.insert(0, 'tools')
from independence_bench import describe, digest
from independence_gate import first_function_trial

out = Path(sys.argv[1])
data = json.loads((out / 'measurements.json').read_text(encoding='utf-8'))
manifest = Path('tools/independence_bench.json')
cli = Path('build/hellfire')
candidate = data['tools']['candidate']
if (data['status'] != 'PASS' or data['harness'] != describe(manifest.with_suffix('.py'))
        or data['cases'] != describe(manifest) or data['std'] != describe(Path('std/core.hellfire'))
        or describe(cli) != {k: candidate[k] for k in ('bytes', 'sha256')}):
    raise SystemExit('Stale benchmark report')
cases = {c['name']: c for c in json.loads(manifest.read_text(encoding='utf-8')) if c['small']}
observed = defaultdict(list, manifest=sorted(cases))
metrics = ['p50_ns', 'p95_ns', 'p99_ns', 'allocations', 'requested_bytes', 'heap_allocations', 'executable_bytes']
with (out / 'summary.csv').open('x', newline='') as stream:
    writer = csv.writer(stream)
    writer.writerow(['workload', 'n', 'backend', *metrics])
    for name, app in data['applications'].items():
        if 'function_trials' not in app:
            continue
        try:
            result, workload = first_function_trial(app, 'candidate')
        except ValueError as error:
            raise SystemExit(f'{name}: {error}')
        case = cases[name]
        native = workload['candidates'][0]
        if (app['source'] != describe(Path(case['source'])) or result['function'] != case['entry']
                or workload['requested_rounds'] != data['plan']['function_rounds']
                or native['executable_id'] != 'sha256:' + app['executables']['candidate']['sha256']):
            raise SystemExit(f'Stale measurement for {name}')
        observed['measured'].append(name)
        observed['requested'].append(case['small'][0])
        observed['inputs'].append(workload['inputs'])
        observed['completed'].append([result['complete'], workload['complete']])
        observed['native_bytes'].append(app['executables']['candidate']['bytes'])
        observed['regressions'].append([result['regressions_observed'], workload['regressions_observed']])
        choices = (result['selected'], workload['selected'])
        if any(i is not None and (type(i) is not int or i not in range(len(workload['candidates']))) for i in choices):
            raise SystemExit(f'Invalid candidate index for {name}')
        observed['selections'].append([-1 if value is None else value for value in choices])
        observed['first_row'].append(len(observed['labels']))
        observed['exported'].append([])
        for i in dict.fromkeys((0, result['selected'])):
            if i is not None:
                row = workload['candidates'][i]
                observed['exported'][-1].append(row['id'])
                observed['labels'].append([name, str(workload['inputs'][0]), row['name']])
                observed['metrics'].append([row[key] for key in metrics])
                observed['counts'].append(row['samples'])
                observed['sorted_ns'].append(sorted(row['raw_ns']))
                observed['batch_sizes'].append(row['batch_size'])
                writer.writerow([name, workload['inputs'][0], row['name'], *(row[key] for key in metrics)])

observed['measured'].sort()
with (out / 'summary.csv').open(newline='') as stream:
    header, *rows = csv.reader(stream)
observed.update(header=header, csv_labels=[r[:3] for r in rows], csv_metrics=[list(map(int, r[3:])) for r in rows])
source = ''.join(f'{key} = {json.dumps(value)}\n' for key, value in observed.items())
source += Path('tests/simulation/summary/model.hellfire').read_text(encoding='utf-8')
checks = [subprocess.run([cli, 'verify', '-', '--backend', backend, '--json'],
                         input=source, text=True, stdout=subprocess.PIPE)
          for backend in ('interpreter', 'bytecode')]
if any(run.returncode for run in checks) or checks[0].stdout != checks[1].stdout:
    model = out / 'summary.hellfire'
    with model.open('x', encoding='utf-8') as stream:
        stream.write(source)
    raise SystemExit(f'Benchmark verification failed. Check "{model}" with {cli} verify on both backends.')
report = json.loads(checks[0].stdout)
if (report['program_id'] != 'sha256:' + digest(source.encode()) or report['status'] != 'PASS'
        or not report['complete'] or not (report['total'] == report['covered'] == report['passed'] == 7)):
    raise SystemExit('Incomplete benchmark verification')
PYTHON
