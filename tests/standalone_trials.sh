#!/bin/sh
set -eu
root=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
cli=$1
case "$cli" in /*) ;; *) cli="$PWD/$cli" ;; esac
box=$(mktemp -d "${TMPDIR:-/tmp}/hellfire-trials.XXXXXXXX")
trap 'rm -rf "$box"' EXIT
cd "$box"
export TMPDIR="$PWD/private trials"
mkdir "$TMPDIR" empty
failed() {
    head -c 1000 report >&2
    cat errors >&2
    printf '\nFAIL  %s\n' "$*" >&2
    exit 1
}
trial() {
    expected=$1
    shift
    status=0
    PATH="$PWD/empty" "$cli" "$@" --json >report 2>errors || status=$?
    [ "$status" = "$expected" ] || failed "Expected exit $expected from $*, got $status"
    [ ! -s errors ] || failed "Unexpected standard error from $*"
    [ -z "$(find "$TMPDIR" -mindepth 1)" ] || failed "Leaked temporary files after $*"
}
has() {
    grep -Fq "$1" report || failed "Expected $1"
}
cp "$root/examples/add.hellfire" add.hellfire
trial 0 optimize add.hellfire --entry add --inputs 1,2 --candidate add.hellfire --save-builds builds
has '"status":"MEASURED"'
has '"samples":1000'
has '"samples":0'
has '"duplicate_of":0'
has '"round_order":[[0]]'
cmp report builds/report.json
trial 0 build add.hellfire --entry add -o plain
cmp plain builds/candidate-0
trial 0 compare add.hellfire --against add.hellfire --entry add --inputs 1,2 --max-slowdown-percent 1
has '"status":"MATCH"'
has '"first":"shared"'
trial 2 optimize add.hellfire --entry add --inputs 1,2 --specialize
has '"code":"Arguments"'
trial 2 optimize add.hellfire --entry add --candidate missing.hellfire --inputs 1,2
has '"code":"FileError"'
trial 3 optimize add.hellfire --entry add --inputs 1,2 --timeout 0ms
has '"stopped_by":"timeout"'
cat >challenge.hellfire <<'GI'
fn normalize(x: Int) -> Int {
    if x == 7 { return 12 }
    return x
}
fn main(n: Int, active: Bool, label: Text) -> Int {
    if active { return normalize(n) + byte_count(label) }
    return 0
}
GI
printf '%s\n' '[[7,false,"a"],[7,true,"a,b"]]' >calls.json
trial 1 compare challenge.hellfire --without normalize --entry main --workloads calls.json --save-witnesses witnesses
has '"status":"DIFFERENT"'
has '"result":15'
has '"result":10'
for which in original candidate; do
    trial 0 replay "witnesses/$which.gtrace"
    has '"match":true'
done
trial 0 compare challenge.hellfire --without normalize --challenge --cases 3 --expect-difference
has '"status":"DIFFERENT"'
has '"forwarded_parameter":"x"'
trial 2 compare challenge.hellfire --without normalize --challenge --inputs 1,true,x
has '"code":"Arguments"'
cat >wide.hellfire <<'GI'
fn main(a: Int, b: Int, c: Int, d: Int, e: Int, f: Int, g: Int, h: Int, label: Text) -> Text {
    return label + text(a + b + c + d + e + f + g + h)
}
GI
trial 0 optimize wide.hellfire --inputs 1,2,3,4,5,6,7,8,values
has '"samples":1000'
has '"allocation_samples":1'
trial 0 optimize "$root/examples/guarded.hellfire" --with "$root/examples/experiments.hellfire" --plan storage --scenario declined_requests --inputs 71 --specialize --save-builds specialized
has '"paths_tested":49'
has '"backend":"specialized"'
has '"checked":49'
has '"samples":1000'
trial 0 build specialized/candidate-4.hellfire -o compiled
cmp compiled specialized/candidate-4
./compiled 71 | grep -Fq '"charge":60'
trial 2 optimize "$root/examples/guarded.hellfire" --with "$root/examples/experiments.hellfire" --plan storage --scenario declined_requests --inputs 71 --specialize --cases 48
has '"code":"FullDomainRequired"'
printf 'PASS  Offline native measurements, duplicate suppression, paired trials, witnesses and specialization\n'
