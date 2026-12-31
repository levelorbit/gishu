#!/bin/sh
set -eu

root=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
cli=${1:-"$root/build/hellfire"}
box=$(mktemp -d "${TMPDIR:-/tmp}/hellfire-size.XXXXXXXX")
trap 'rm -rf "$box"' EXIT
cp "$cli" "$box/hellfire.exe"
cp "$root/examples/battery.hellfire" "$box"
cd "$box"
mkdir empty
printf '%s\n' 'fn main(n: Int) -> Int { return n + 1 }' >small.hellfire
printf '%s\n' 'host fn os_now() -> Int' 'fn main() -> Int { return os_now() }' >clock.hellfire
printf '%s\n' 'fn main(n: Int) -> Int { return parse_int(label(n)) }' >shared.hellfire
printf '%s\n' 'fn label(n: Int) -> Text { if n == 0 { return "123" } return text(n) }' >label.hellfire
printf '%s\n' 'fn adjust(n: Int, k: Int) -> Int { if k == 1 { return n + 1 } return n * 2 }' \
    'fn main(n: Int) -> Int { return adjust(n, 1) }' >variant.hellfire
printf 'fn main(n: Int) -> Text { return "%40000s" + text(n) }\n' x >large.hellfire
printf '%s\n' 'fn make(n: Int) -> Int { return len([n, n + 1]) }' \
    'fn main(n: Int) -> Int { return make(n) }' >once.hellfire
printf '%s\n' 'fn make(n: Int) -> Int { return len([n, n + 1]) }' \
    'fn main(n: Int) -> Int { var i = 0 while i < n { set i = i + make(i) } return i }' >loop.hellfire

failed() {
    cat out err >&2
    printf 'FAIL  %s\n' "$*" >&2
    exit 1
}

check_size() {
    expected=$1
    shift
    status=0
    PATH="$box/empty" ./hellfire.exe "$@" >out 2>err || status=$?
    [ "$status" = "$expected" ] || failed "Expected status $expected for $*, got $status"
    case " $* " in
        *' --json '*) [ ! -s err ] || failed "Unexpected standard error for $*" ;;
    esac
}

has() {
    grep -Fq -- "$1" out err || failed "Missing $1"
}

number() {
    n=$(sed -n 's/^.*"'"$1"'":\([-0-9][0-9]*\).*$/\1/p' out)
    [ -n "$n" ] || failed "Missing numeric field $1"
    printf '%s\n' "$n"
}

for target in macos-arm64 linux-x64 windows-x64; do
    check_size 0 check small.hellfire --target "$target" --no-alloc main --json
    has "\"allocation_target\":\"$target\""
    has '"allocation_free":true'
    if [ "$target" = macos-arm64 ]; then
        check_size 0 check once.hellfire --target "$target" --no-alloc main --json
        has '"allocation_free":true'
        check_size 0 check loop.hellfire --target "$target" --against once.hellfire --json
    else
        check_size 1 check once.hellfire --target "$target" --no-alloc main --json
        has '"path":["main","make","gi_sequence"]'
        check_size 1 build once.hellfire --target "$target" --no-alloc main --json -o rejected
        has 'AllocationPossible'
        test ! -f rejected
        check_size 1 check loop.hellfire --target "$target" --against once.hellfire --json
        has 'AllocationRegression'
        has 'repeating paths'
    fi
    check_size 0 build small.hellfire --target "$target" --library --against small.hellfire --no-new-hosts -o checked
    check_size 2 build small.hellfire --target "$target" --library --no-new-hosts -o checked
    has 'requires --against'
    check_size 2 build variant.hellfire --target "$target" --no-alloc main --variant specialize -o rejected
    has 'ordinary builds'
    case "$target" in
        macos-arm64) prefix=_ text=__text constants=__const ;;
        linux-x64) prefix= text=.text constants=.rodata ;;
        windows-x64) prefix= text=.text constants=.rdata ;;
    esac
    check_size 0 build small.hellfire --target "$target" --report-size -o program
    has 'Largest linked symbols'
    cp program prior
    check_size 0 size small.hellfire --target "$target" --json
    has '"status":"PASS"'
    has "\"target\":\"$target\""
    has "\"name\":\"${prefix}g_main\",\"category\":\"function\",\"origin\":\"application\""
    has "\"name\":\"${prefix}main\",\"category\":\"function\",\"origin\":\"generated\""
    bytes=$(number file_bytes)
    code=$(number code_bytes)
    data=$(number constant_bytes)
    other=$(number other_bytes)
    [ "$bytes" -eq "$(wc -c <program)" ] || failed 'File size differs from build'
    [ "$bytes" -eq "$((code + data + other))" ] || failed 'Section totals differ from file size'
    [ "$(number literal_bytes)" -eq 0 ] || failed 'Unwind data was counted as a literal'
    total=0
    for group in application standard_library shared generated simulation runtime platform unattributed; do
        n=$(number "$group")
        total=$((total + n))
    done
    [ "$total" -eq "$code" ] || failed 'Origins differ from code size'
    [ "$(number function_code_bytes)" -gt 0 ] && [ "$(number runtime_code_bytes)" -gt 0 ] || failed 'Missing linked code'
    if command -v llvm-size >/dev/null 2>&1; then
        llvm-size -A program >sections
        [ "$code" = "$(awk -v key="$text" '$1 == key { print $2 }' sections)" ] || failed 'Code differs from llvm-size'
        [ "$data" = "$(awk -v key="$constants" '$1 == key { print $2 }' sections)" ] || failed 'Constants differ from llvm-size'
    fi
    check_size 0 build small.hellfire --target "$target" --report-size --json -o program
    [ "$(number file_bytes)" -eq "$bytes" ] && [ "$(number code_bytes)" -eq "$code" ] || failed 'Build and size reports disagree'
    check_size 0 size small.hellfire --target "$target" --max-bytes "$bytes" --max-code-bytes "$code" --against small.hellfire --max-growth 0 --json
    has '"violations":[]'
    has '"delta_code_breakdown":{"application":0'
    [ "$(number delta_bytes)" -eq 0 ] && [ "$(number delta_code_bytes)" -eq 0 ] || failed 'Identical builds have a delta'
    check_size 1 size small.hellfire --target "$target" --max-bytes "$((bytes - 1))" --max-code-bytes "$((code - 1))" --json
    has '"status":"FAIL"'
    has "Executable exceeds $((bytes - 1)) bytes by 1"
    has "Machine code exceeds $((code - 1)) bytes by 1"
    check_size 1 build small.hellfire --target "$target" --max-code-bytes 0 -o program
    has SizeLimit
    cmp program prior || failed 'Code limit replaced an existing build'
    check_size 1 size large.hellfire --target "$target" --against small.hellfire --max-growth 0 --json
    growth=$(number delta_bytes)
    [ "$growth" -eq "$(($(number file_bytes) - bytes))" ] || failed 'Growth differs from file delta'
    has "Executable growth exceeds 0 bytes by $growth"
    check_size 0 size large.hellfire --target "$target" --against small.hellfire --max-growth "$growth"
    check_size 0 size small.hellfire --target "$target" --against large.hellfire --max-growth 0 --json
    [ "$(number delta_bytes)" -eq "$((-growth))" ] || failed 'Negative file delta was lost'
    check_size 1 build large.hellfire --target "$target" --against small.hellfire --max-growth "$((growth - 1))" -o program
    cmp program prior || failed 'Growth limit replaced an existing build'
    check_size 1 build small.hellfire --target "$target" --max-bytes 1 -o oversize
    [ ! -e oversize ] || failed 'Failed build published an executable'
    check_size 0 build small.hellfire --target "$target" --library --entry main -o object
    object_bytes=$(wc -c <object | tr -d ' ')
    check_size 0 build small.hellfire --target "$target" --library --entry main --max-bytes "$object_bytes" -o checked
    cmp object checked || failed 'Object at its size ceiling changed'
    check_size 1 build small.hellfire --target "$target" --library --entry main --max-bytes "$((object_bytes - 1))" -o program
    cmp program prior || failed 'Object limit replaced an existing build'
    check_size 0 size shared.hellfire --target "$target" --with label.hellfire --std --json
    [ "$(number shared)" -gt 0 ] && [ "$(number standard_library)" -gt 0 ] || failed 'Missing shared or standard code'
    [ "$(number literal_bytes)" -gt 0 ] && [ "$(number literal_bytes)" -le "$(number constant_bytes)" ] || failed 'Literal data outside constants'
    check_size 0 size variant.hellfire --target "$target" --std --variant specialize --json
    has '"variant":"specialize"'
    [ "$(number standard_library)" -eq 0 ] || failed 'A generated helper was counted as library code'
    check_size 0 size clock.hellfire --target "$target" --json
    has "\"name\":\"${prefix}g_os_now\",\"category\":\"runtime\",\"origin\":\"platform\""
    check_size 0 size battery.hellfire --profile simulate --target "$target" --json
    [ "$(number simulation)" -gt 0 ] && [ "$(number application)" -eq 0 ] || failed 'Missing simulation code'
    rm program object checked
done

check_size 0 size small.hellfire --max-bytes 9223372036854775807
check_size 2 size small.hellfire --max-bytes 9223372036854775808
has InvalidLimit
check_size 2 size small.hellfire --max-code-bytes 2K
has InvalidLimit
check_size 2 size small.hellfire --max-growth -1
has InvalidLimit
check_size 2 size small.hellfire --max-growth 0
has 'with --against'
check_size 2 size small.hellfire --library
printf 'PASS     Standalone size, source attribution and atomic size limits on all targets\n'
