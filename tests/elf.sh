#!/bin/sh
# Optional LLVM/binutils checks. On Linux x64, exercise both directions of the C ABI.
set -eu
export LC_ALL=C
root=$(cd "$(dirname "$0")/.." && pwd)
compiler=${1:-"$root/build/hellfire"}
if [ -n "${LLVM_BIN:-}" ]; then PATH="$LLVM_BIN:$PATH"; fi
reader=${READELF:-$(command -v llvm-readelf || command -v readelf || true)}
linker=${LD_LINUX:-$(command -v ld.lld || true)}
host=$(uname -s)/$(uname -m)
if [ "$host" = Linux/x86_64 ]; then
    linker=${linker:-ld}
    cc=${CC:-cc}
else
    cc=${CLANG:-clang}
fi
if [ -z "$reader" ] || [ -z "$linker" ] || ! command -v "$cc" >/dev/null; then
    echo 'ELF reference checks need readelf, a Linux x64 linker and a C compiler.' >&2
    exit 77
fi

work=$(mktemp -d "${TMPDIR:-/tmp}/hellfire-elf.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
cp "$compiler" "$work/hellfire"
cd "$work"
mkdir empty
build() {
    env -i HOME="$work" PATH="$work/empty" TMPDIR="$work" ./hellfire build "$@" --target linux-x64
}

cat > abi.hellfire <<'GI'
host fn anchor(a: Int, b: Int, c: Int, d: Int, e: Int, f: Int, g: Int, h: Int, i: Int, j: Int) -> Int
fn relay(a: Int, b: Int, c: Int, d: Int, e: Int, f: Int, g: Int, h: Int, i: Int, j: Int) -> Int {
    return anchor(j, i, h, g, f, e, d, c, b, a)
}
GI
build abi.hellfire --library --entry relay -o abi.o
build abi.hellfire --library --entry relay -o 'second object.o'
cmp abi.o 'second object.o'
"$reader" -Whsr abi.o > object
grep -Eq 'Type: +REL' object
grep -Eq 'GLOBAL +DEFAULT +[0-9]+ +g_relay$' object
grep -Eq 'R_X86_64_PLT32 .*g_anchor - 4' object

cat > caller.c <<'C'
extern long g_relay(long,long,long,long,long,long,long,long,long,long);
long g_anchor(long a, long b, long c, long d, long e, long f, long g, long h, long i, long j) {
    return a == 10 && b == 9 && c == 8 && d == 7 && e == 6 &&
           f == 5 && g == 4 && h == 3 && i == -2 && j == -1 ? 42 : -1;
}
int main(void) {
    return g_relay(-1,-2,3,4,5,6,7,8,9,10) != 42;
}
C
if [ "$host" = Linux/x86_64 ]; then
    "$cc" -std=c17 -O2 -Wall -Wextra -Werror -fPIE -c caller.c -o caller.o
else
    "$cc" --target=x86_64-linux-gnu -std=c17 -O2 -Wall -Wextra -Werror -fPIE -ffreestanding -c caller.c -o caller.o
fi
"$linker" -r abi.o caller.o -o combined.o
"$reader" -Ws combined.o > linked
grep -Eq 'GLOBAL +DEFAULT +[0-9]+ +g_anchor$' linked
/bin/sh "$root/tests/xlink.sh" "$work/hellfire" "$work"
PATH="$work/empty" ./link.exe linux-x64 caller.o native abi.o
"$reader" -Wh native | grep -Eq 'Type: +DYN'

cat > program.hellfire <<'GI'
fn total(a: Int, b: Int, c: Int, d: Int, e: Int, f: Int, g: Int, h: Int) -> Text {
    return "sum=" + text(a + b - c + d * e - f + g * h)
}
GI
build program.hellfire --entry total -o sum
build program.hellfire --entry total -o 'second output'
cmp sum 'second output'
"$reader" -Whldr sum > image
grep -Eq 'Type: +DYN' image
grep -Fq '/lib64/ld-linux-x86-64.so.2' image
grep -Eq 'NEEDED.*libc\.so\.6' image
grep -Eq 'R_X86_64_GLOB_DAT .*__libc_start_main' image
grep -Eq 'FLAGS_1.*NOW.*PIE' image
grep -q 'GNU_RELRO' image
grep -Eq 'GNU_STACK .* RW ' image
if grep -Eq 'LOAD .* RWE |TEXTREL' image; then
    echo 'Unexpected writable code or text relocation.' >&2
    exit 1
fi

if [ "$host" != Linux/x86_64 ]; then
    echo 'PASS  ELF64 cross-build, relocations and reference link. Linux execution untested.'
    exit 0
fi
"$cc" -pie caller.o abi.o -o caller
./caller
./native
test "$(./sum 1 2 3 4 5 6 7 8)" = 'sum=70'
if ./sum 9223372036854775807 1 0 0 0 0 0 0 >log 2>&1; then
    echo 'Expected checked addition to fail.' >&2
    exit 1
fi
grep -q Overflow log
"$cc" -std=gnu11 -O2 -Wall -Wextra -Werror -pedantic "$root/tests/byte_search.c" -o byte-search
test "$(./byte-search)" = match
echo 'PASS  ELF64 reference link, System V ABI, executable startup and results.'
