#!/bin/sh
set -eu
export LC_ALL=C
root=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
cli=${1:-"$root/build/hellfire"}
case "$cli" in /*) ;; *) cli="$PWD/$cli" ;; esac
cd "$root"
[ -x "$cli" ] || { echo 'Install or bootstrap build/hellfire before testing.' >&2; exit 2; }
printf '%s\n' compiler/*.hellfire engine/*.hellfire | cmp tools/compiler.sources -
scratch=$(mktemp -d "${TMPDIR:-/tmp}/hellfire-check.XXXXXXXX")
trap 'rm -rf "$scratch"' EXIT
cat compiler/*.hellfire engine/*.hellfire >"$scratch/compiler.hellfire"
"$cli" check "$scratch/compiler.hellfire" --library --strict --json >"$scratch/audit.json" || {
    cat "$scratch/audit.json" >&2
    exit 1
}
for file in compiler/*.hellfire engine/*.hellfire examples/*.hellfire std/*.hellfire tests/*.hellfire tests/simulation/*.hellfire tests/simulation/*/*.hellfire tools/*.hellfire; do
    "$cli" fmt --check "$file" >/dev/null || { echo "Format $file" >&2; exit 1; }
done
for suite in offline effects providers standalone_run standalone_trials standalone_size model_pack x64 x64_loops x64_text; do
    /bin/sh "tests/$suite.sh" "$cli"
done
reference_test() {
    code=0
    /bin/sh "$@" || code=$?
    if [ "$code" = 77 ]; then
        echo "SKIP  Optional reference tools unavailable for $1"
    elif [ "$code" != 0 ]; then
        exit "$code"
    fi
}
if command -v python3 >/dev/null; then
    python3 -B tests/release_docs.py "$cli"
    python3 tests/x64_assembly.py "$cli"
    python3 -B tests/benchmark_gate.py
fi
reference_test tests/elf.sh "$cli"
reference_test tests/pe_reference.sh "$cli"
if [ "$(uname -s)/$(uname -m)" = Darwin/arm64 ] && command -v xcrun >/dev/null && xcrun --find as >/dev/null 2>&1; then
    reference_test tests/macho.sh "$cli"
    reference_test tests/xhost.sh "$cli"
    if /usr/bin/arch -x86_64 /usr/bin/true 2>/dev/null; then
        reference_test tests/x64_runtime.sh
    fi
    if [ -n "${HELLFIRE_SEED:-}" ] || [ -f dist/hellfire-0.6.0-unstable-macos-arm64.zip ] || [ -f build/hellfirec ]; then
        . ./tools/verified-seed.sh
        verified_seed "$scratch/seed" "${HELLFIRE_SEED:-}"
        reference_test tests/darwin.sh "$scratch/seed"
        if command -v python3 >/dev/null; then python3 tests/arm_runtime.py "$scratch/seed"; fi
        HELLFIRE_SEED="$scratch/seed" /bin/sh tests/native.sh
    else
        echo 'SKIP  Seed comparisons require the verified 0.6.0 macOS compiler'
    fi
else
    echo 'SKIP  Apple SDK reference suite requires a macOS ARM64 development machine'
fi
