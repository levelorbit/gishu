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
work=$(mktemp -d "${TMPDIR:-/tmp}/hellfire-inputs.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
cd "$root"
printf 'Results  %s\n' "$output"
./hellfire check tools/workloads.hellfire --std --strict
{
    ./hellfire --version
    sw_vers
    sysctl -n machdep.cpu.brand_string
    printf 'macOS SDK  %s\n' "$(xcrun --sdk macosx --show-sdk-version)"
    xcrun clang --version | sed -n '1p'
    xcrun ld -v 2>&1 | sed -n '1p'
    shasum -a 256 build/hellfirec build/hellfire-asm build/hellfire-engine build/hellfire-plan \
        hellfire tools/benchmark.sh tools/workloads.hellfire std/core.hellfire
} >"$output/toolchain.txt"

read_metric() {
    /usr/bin/plutil -extract "$1" raw -o - "$report"
}

measure() {
    name=$1
    n=$2
    expected=$3
    report="$output/$name.json"
    ./hellfire build --std tools/workloads.hellfire --entry "$name" -o "$work/application" >/dev/null
    actual=$("$work/application" "$n")
    [ "$actual" = "$expected" ] || { echo "$name returned $actual, expected $expected" >&2; exit 1; }
    printf '[[%s]]\n' "$n" >"$work/call.json"
    ./hellfire optimize --std tools/workloads.hellfire --entry "$name" --workloads "$work/call.json" --arg n=0..7 --json >"$report"
    [ "$(read_metric complete)" = true ] && [ "$(read_metric regressions_observed)" = 0 ] ||
        { echo "Incomplete or different results in $report" >&2; exit 1; }
    selected=$(read_metric selected)
    backend=$(read_metric "candidates.$selected.name")
    for row in 0 "$selected"; do
        column="workloads.0.candidates.$row"
        candidate=$(read_metric "candidates.$row.name")
        printf '%s,%s,%s,%s' "$name" "$n" "$actual" "$candidate"
        for metric in p50_ns p95_ns p99_ns allocations requested_bytes heap_allocations executable_bytes; do
            value=$(read_metric "$column.$metric")
            printf ',%s' "$value"
        done
        printf '\n'
        if [ "$selected" = 0 ]; then break; fi
    done >>"$output/summary.csv"
    printf '%-14s %s ns native median    selected %s\n' "$name" "$(read_metric workloads.0.candidates.0.p50_ns)" "$backend"
    ./hellfire size --std tools/workloads.hellfire --entry "$name" --json >"$output/$name-size.json"
}

echo 'workload,n,result,backend,p50_ns,p95_ns,p99_ns,allocations,requested_bytes,heap_allocations,executable_bytes' >"$output/summary.csv"
measure arithmetic 8192 2083107310
measure labels 128 141
measure ledger 80 85365
measure events 1024 176283650
measure revisions 2048 130176
measure orders 2048 304302

cat compiler/*.hellfire >"$work/compiler.hellfire"
build/hellfirec - main <"$work/compiler.hellfire" >"$work/self.s"
echo 'sample,wall_seconds,peak_rss_bytes' >"$output/self-host.csv"
for run in 1 2 3 4 5 6 7; do
    /usr/bin/time -lp build/hellfirec - main <"$work/compiler.hellfire" >"$work/again.s" 2>"$work/elapsed"
    cmp "$work/self.s" "$work/again.s"
    awk -v run="$run" '$1=="real" { t=$2 } /maximum resident set size/ { rss=$1 }
        END { if (!rss || t=="") exit 1; print run "," t "," rss }' "$work/elapsed" >>"$output/self-host.csv"
done
./hellfire size - --entry main --json <"$work/compiler.hellfire" >"$output/compiler-size.json"
printf 'Self-host      %s s median for source to assembly\n' "$(tail -n +2 "$output/self-host.csv" | cut -d, -f2 | sort -n | sed -n '4p')"
