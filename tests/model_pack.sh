#!/bin/sh
set -eu
root=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
cli=${1:-"$root/build/hellfire"}
work=$(mktemp -d "${TMPDIR:-/tmp}/hellfire-model.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
cp "$cli" "$work/hellfire.exe"
cd "$work"
mkdir empty

offline() {
    PATH="$work/empty" "$@"
}

expect_json() {
    expected=$1
    pattern=$2
    shift 2
    status=0
    offline "$@" --json >result 2>errors || status=$?
    if [ "$status" -ne "$expected" ] || [ -s errors ] || ! grep -Fq "$pattern" result; then
        cat errors result >&2
        printf 'Expected status %s and %s from %s\n' "$expected" "$pattern" "$*" >&2
        exit 1
    fi
}

# Include UTF-8 line separators which must survive embedding and trace hashing.
source='battery Δ.hellfire'
printf '\302\205\342\200\250\342\200\251' >"$source"
cat "$root/examples/battery.hellfire" >>"$source"
cp "$root/examples/routes.hellfire" routes.hellfire
offline ./hellfire.exe build "$source" --profile simulate -o battery.exe
offline ./hellfire.exe build "$source" --profile simulate -o second.exe
cmp battery.exe second.exe
expect_json 1 '"charge":9' ./hellfire.exe simulate "$source" --inputs 40,51 --save-trace failed.gtrace
offline ./hellfire.exe build routes.hellfire --plan dispatch --max-steps 2 --prove -o routes.exe
expect_json 2 'UnknownPlan' ./hellfire.exe build routes.hellfire --plan missing -o battery.exe
cmp battery.exe second.exe

for target in linux-x64 windows-x64 macos-arm64; do
    offline ./hellfire.exe build "$source" --profile simulate --target "$target" -o "$target.exe"
    offline ./hellfire.exe emit "$source" --profile simulate --target "$target" >"$target.s"
    if [ "$target" = windows-x64 ]; then
        grep -q 'g_os_run_capture' "$target.s" || { echo "Missing Windows measurement worker" >&2; exit 1; }
    elif grep -q 'g_os_run_capture' "$target.s"; then
        echo "Unexpected process launch in a $target model" >&2
        exit 1
    fi
    magic=$(od -An -tx1 -N4 "$target.exe" | tr -d ' \n')
    case "$target/$magic" in
        linux-x64/7f454c46|windows-x64/4d5a*|macos-arm64/cffaedfe) ;;
        *) echo "Unexpected header for $target ($magic)" >&2; exit 1 ;;
    esac
done

rm "$source" routes.hellfire hellfire.exe
expect_json 0 '"usable":0' ./battery.exe run --inputs 40,50
expect_json 1 '"charge":9' ./battery.exe simulate --inputs 40,51 --backend bytecode
expect_json 0 '"match":true' ./battery.exe replay failed.gtrace --backend bytecode
expect_json 0 '"phase":"rejected"' ./battery.exe trace failed.gtrace charge
expect_json 2 '"code":"ProgramMismatch"' ./routes.exe replay failed.gtrace
expect_json 3 '"proven":false' ./routes.exe
expect_json 0 '"frontier_size":3' ./routes.exe --max-steps=5
expect_json 0 '"plans":["dispatch"]' ./routes.exe check
printf 'PASS  Offline model packaging, cross-target headers, trace identity and plan defaults\n'
