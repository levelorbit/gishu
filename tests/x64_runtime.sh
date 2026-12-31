#!/bin/sh
# Optional reference check. No compiler or sanitizer is needed by Hellfire.
set -eu
cd "$(dirname "$0")/.."
case "$(uname -s):$(uname -m)" in
    Darwin:*) set -- -arch x86_64 -licucore ;;
    Linux:x86_64) set -- -pthread -ldl ;;
    *) printf 'Use an x64 Linux host or macOS with x64 execution support.\n' >&2; exit 2 ;;
esac
work=$(mktemp -d "${TMPDIR:-/tmp}/hellfire-x64-runtime.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
program="$work/runtime"
"${CLANG:-clang}" -std=c17 -O1 -g -ffreestanding -Wall -Wextra -Werror \
    -fsanitize=address,undefined -fno-sanitize-recover=all -fno-omit-frame-pointer \
    runtime/x64.c runtime/xmeasure.c tests/x64_runtime.c "$@" -o "$program"
"$program"

reject() {
    expected=$1
    shift
    status=0
    # Fatal diagnostics terminate with live arguments. Check leaks on the
    # successful runs and retain address and UB checks on every error path.
    ASAN_OPTIONS="${ASAN_OPTIONS:+$ASAN_OPTIONS:}detect_leaks=0" \
        "$program" "$@" >"$work/out" 2>"$work/err" || status=$?
    if [ "$status" != 1 ] || [ -s "$work/out" ] || [ "$(cat "$work/err")" != "$expected" ]; then
        cat "$work/err" "$work/out" >&2
        printf 'Expected %s with exit 1, got exit %s.\n' "$expected" "$status" >&2
        exit 1
    fi
}

reject Overflow overflow
reject Overflow huge-record
for arg in "" t tru truex fals falsex True; do
    reject 'Expected Bool' bool "$arg"
done
reject DivideByZero divide
reject Overflow div-min
reject Overflow mod-min
reject Bounds put-low
reject Bounds put-high
reject StackLimit depth
reject Utf8Boundary boundary
reject Utf8Boundary slice-boundary
reject Bounds slice-order
reject UserFailure fail
reject Handled handled
reject 'Arity: wrong number of arguments' arity
reject 'Expected Int' ''
reject 'Expected Int' '+1'
reject 'Expected Int' '12a'
reject 'Expected Int' 9223372036854775808
reject 'Expected Int' -9223372036854775809
reject 'ClockError  Nonpositive sample duration' frozen
reject 'ClockError  Monotonic time went backwards' backwards
reject 'ClockMismatch  Result changed during measurement' unstable
"$program" coarse >"$work/times"
awk 'NR == 1 { width = $1; if (width < 2 || width > 4096) exit 1 }
     NR == 2 && $1 != 65536 { exit 1 }
     NR > 2 && ($1 <= 0 || $1 % 1000 || $1 < width*750-1000 || $1 > width*750+1000) { exit 1 }
     END { if (NR != 1002) exit 1 }' "$work/times"
for width in 0 16379 16380 16381 16382 16383 16384 32768; do
    # Split a four-byte scalar at each growth boundary and preserve NUL.
    awk -v n="$width" 'BEGIN { for (i = 0; i < n; ++i) printf "a" }' >"$work/in"
    printf '\360\237\214\217\000' >>"$work/in"
    { cat "$work/in"; printf '\n'; } >"$work/expected"
    "$program" - <"$work/in" >"$work/out"
    cmp "$work/expected" "$work/out"
done
printf '\355\240\200' >>"$work/in"
reject InvalidUtf8 - <"$work/in"
printf 'PASS  x64 value ABI, memory ownership, UTF-8 input and diagnostics under ASan and UBSan\n'
