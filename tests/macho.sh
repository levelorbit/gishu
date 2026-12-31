#!/bin/sh
# Optional development checks against Apple's assembler, linker and loader.
set -eu
export LC_ALL=C
export MACOSX_DEPLOYMENT_TARGET=14.0
[ "$(uname -s)/$(uname -m)" = Darwin/arm64 ] || {
    echo 'These reference checks require an Apple Silicon Mac.' >&2
    exit 77
}
if ! xcode-select -p >/dev/null 2>&1 || ! xcrun --find dyld_info >/dev/null 2>&1; then
    echo "These reference checks require Apple's command line tools." >&2
    exit 77
fi
root=$(cd "$(dirname "$0")/.." && pwd)
compiler=${1:-"$root/build/hellfire"}
work=$(mktemp -d "${TMPDIR:-/tmp}/hellfire-macho.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
mkdir "$work/empty"
cp "$compiler" "$work/hellfire"
cd "$work"

native() {
    env -i HOME="$work" PATH="$work/empty" TMPDIR="$work" ./hellfire "$@"
}

verify_image() {
    codesign --verify --strict "$1"
    xcrun dyld_info -validate_only "$1"
    otool -hv "$1" | grep -q ' PIE'
    otool -lv "$1" > commands
    grep -q 'cmd LC_DYLD_CHAINED_FIXUPS' commands
    grep -q 'cmd LC_CODE_SIGNATURE' commands
    grep -q 'cmd LC_MAIN' commands
    grep -q 'flags SG_READ_ONLY' commands
    grep -q 'initprot r-x' commands
    if grep -Eq '(maxprot|initprot) .wx' commands; then
        echo 'A segment allows writes and execution.' >&2
        exit 1
    fi
}

check_object() {
    native emit "$1.hellfire" --library --entry "$2" --target macos-arm64 > "$1.s"
    native build "$1.hellfire" --library --entry "$2" --target macos-arm64 -o "$1.o"
    native build "$1.hellfire" --library --entry "$2" --target macos-arm64 -o 'second object.o'
    cmp "$1.o" 'second object.o'
    xcrun as -arch arm64 "$1.s" -o apple.o
    for object in "$1.o" apple.o; do
        otool -s __TEXT __text "$object" | tail -n +2 > "$object.text"
        otool -rv "$object" | tail -n +2 > "$object.reloc"
    done
    test -s apple.o.text
    grep -q "$3" apple.o.reloc
    cmp "$1.o.text" apple.o.text
    cmp "$1.o.reloc" apple.o.reloc
}

# Check register and stack arguments at a real C boundary. Compare the raw
# instructions and relocations separately from the Mach-O container.
cat > abi.hellfire <<'GI'
fn accumulate(a: Int, b: Int, c: Int, d: Int, e: Int, f: Int, g: Int, h: Int, i: Int, j: Int) -> Int {
    return a + b - c + d * e - f + g * h + 2 * i - 3 * j
}
GI
cat > relay.hellfire <<'GI'
host fn anchor(a: Int, b: Int, c: Int, d: Int, e: Int, f: Int, g: Int, h: Int, i: Int, j: Int) -> Int
fn relay(a: Int, b: Int, c: Int, d: Int, e: Int, f: Int, g: Int, h: Int, i: Int, j: Int) -> Int {
    return anchor(j, i, h, g, f, e, d, c, b, a)
}
GI
check_object abi accumulate _gi_overflow
check_object relay relay _g_anchor
cat > caller.c <<'C'
#include <stdlib.h>
extern long g_accumulate(long, long, long, long, long, long, long, long, long, long);
extern long g_relay(long, long, long, long, long, long, long, long, long, long);
long g_anchor(long a, long b, long c, long d, long e, long f, long g, long h, long i, long j) {
    return a == 10 && b == 9 && c == 8 && d == 7 && e == 6 &&
           f == 5 && g == 4 && h == 3 && i == -2 && j == -1;
}
void gi_overflow(void) { abort(); }
int main(void) {
    return g_accumulate(1,2,3,4,5,6,7,8,9,10) != 58 ||
           g_accumulate(1,2,3,4,5,6,7,8,-9,-10) != 82 ||
           g_relay(-1,-2,3,4,5,6,7,8,9,10) != 1;
}
C
xcrun clang -arch arm64 -std=c17 -Wall -Wextra -Werror caller.c abi.o relay.o -o caller
./caller
native build abi.hellfire --entry accumulate -o sum
verify_image sum
otool -L sum > libraries
if grep -q 'libicucore' libraries; then
    echo 'Scalar execution unexpectedly links the Unicode runtime.' >&2
    exit 1
fi
test "$(./sum 1 2 3 4 5 6 7 8 9 10)" = 58
if ./sum 9223372036854775807 1 3 4 5 6 7 8 9 10 >log 2>&1; then
    echo 'Expected checked overflow.' >&2
    exit 1
fi
grep -q 'Overflow' log

# Retained list operations contain local branches across early returns
# and shared fall-through paths. Exercise both flat and chunked copies.
cat > shared.hellfire <<'GI'
fn shared(n: Int) -> Int {
    var values: List<Int> = []
    var i = 0
    while i < n {
        set values = append(values, i * 2)
        set i = i + 1
    }
    original = values
    set values = put(values, n / 2, -3)
    set values = put(values, n - 1, 7)
    return original[n / 2] + values[n / 2] + original[n - 1] + values[n - 1]
}
GI
native build shared.hellfire --entry shared -o shared
verify_image shared
for n in 511 512 513 16385; do
    test "$(./shared "$n")" = "$((n / 2 * 2 + n * 2 + 2))"
done

# Exercise relocated constants and both system libraries. A different path
# must not change the image UUID or its embedded signature.
cat > unicode.hellfire <<'GI'
fn decorate(value: Text) -> Text {
    return "«" + text_nfc(text_upper(value)) + "»"
}
GI
native build unicode.hellfire --target macos-arm64 --entry decorate -o unicode
native build unicode.hellfire --target macos-arm64 --entry decorate -o 'another name'
cmp unicode 'another name'
verify_image unicode
otool -L unicode > libraries
grep -Fq '/usr/lib/libSystem.B.dylib' libraries
grep -Fq '/usr/lib/libicucore.A.dylib' libraries
native emit unicode.hellfire --target macos-arm64 --entry decorate > unicode.s
xcrun as -arch arm64 unicode.s -o unicode.o
xcrun as -arch arm64 "$root/runtime/host.s" -o host.o
cat "$root/runtime/values.s" "$root/runtime/filter.s" > values.s
xcrun as -arch arm64 values.s -o values.o
xcrun ld -arch arm64 -syslibroot "$(xcrun --show-sdk-path)" -platform_version macos 14.0 14.0 \
    -dead_strip -lSystem -licucore unicode.o host.o values.o -o reference
sample=$(printf 'Straße e\314\201')
./reference "$sample" > expected
./unicode "$sample" > actual
cmp expected actual
test "$(cat actual)" = '«STRASSE É»'
echo 'PASS  ARM64 encoding, relocations, C ABI, Mach-O linking, signing and execution.'
