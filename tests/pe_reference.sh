#!/bin/sh
# Optional reference tools for development. The cross-build uses only Hellfire.
set -eu
export LC_ALL=C
root=$(cd "$(dirname "$0")/.." && pwd)
cli=${1:-"$root/build/hellfire"}
destination=${2:-}
if [ -n "${LLVM_BIN:-}" ]; then PATH="$LLVM_BIN:$PATH"; fi
for tool in clang llvm-readobj llvm-objdump lld-link; do
    command -v "$tool" >/dev/null || {
        printf 'Missing %s. Put LLVM and LLD on PATH or set LLVM_BIN.\n' "$tool" >&2
        exit 77
    }
done
work=$(mktemp -d "${TMPDIR:-/tmp}/hellfire-pe-reference.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
mkdir "$work/empty"
build() {
    source_file=$1
    shift
    PATH="$work/empty" "$cli" build "$source_file" --target windows-x64 "$@"
}

cat >"$work/weighted.hellfire" <<'GI'
fn weighted_sum(a: Int, b: Int, c: Int, d: Int, e: Int, f: Int, g: Int, h: Int) -> Int {
    return a + b * 2 + c * 3 + d * 4 + e * 5 + f * 6 + g * 7 + h * 8
}

fn main() -> Int {
    return weighted_sum(1, 2, 3, 4, 5, 6, 7, 8)
}
GI
for pass in first second; do
    build "$work/weighted.hellfire" -o "$work/$pass.exe"
    build "$work/weighted.hellfire" --library --entry weighted_sum -o "$work/$pass.obj"
done
cmp "$work/first.exe" "$work/second.exe"
cmp "$work/first.obj" "$work/second.obj"

llvm-readobj --file-headers --unwind --coff-imports "$work/first.exe" >"$work/image"
grep -q 'IMAGE_FILE_MACHINE_AMD64' "$work/image"
grep -q 'Magic: 0x20B' "$work/image"
grep -q 'IMAGE_DLL_CHARACTERISTICS_DYNAMIC_BASE' "$work/image"
grep -q 'IMAGE_DLL_CHARACTERISTICS_HIGH_ENTROPY_VA' "$work/image"
grep -q 'IMAGE_DLL_CHARACTERISTICS_NX_COMPAT' "$work/image"
grep -q 'Name: KERNEL32.dll' "$work/image"
grep -q 'Symbol: WriteFile ' "$work/image"
grep -q 'RuntimeFunction {' "$work/image"

llvm-readobj --relocations --unwind "$work/first.obj" >"$work/object"
grep -q 'IMAGE_REL_AMD64_ADDR32NB' "$work/object"
grep -q 'IMAGE_REL_AMD64_REL32 gi_overflow' "$work/object"
llvm-objdump -d "$work/first.obj" >"$work/code"
grep -q '<g_weighted_sum>:' "$work/code"

cat >"$work/relay.hellfire" <<'GI'
host fn anchor(a: Int, b: Int, c: Int, d: Int, e: Int, f: Int, g: Int, h: Int) -> Int
fn relay(a: Int, b: Int, c: Int, d: Int, e: Int, f: Int, g: Int, h: Int) -> Int {
    return anchor(h, g, f, e, d, c, b, a)
}
GI
build "$work/relay.hellfire" --library --entry relay -o "$work/relay.obj"
llvm-readobj --relocations "$work/relay.obj" >"$work/relay"
grep -q 'IMAGE_REL_AMD64_REL32 g_anchor' "$work/relay"

cat >"$work/caller.c" <<'C'
typedef long long Word;
extern Word g_weighted_sum(Word, Word, Word, Word, Word, Word, Word, Word);
extern Word g_relay(Word, Word, Word, Word, Word, Word, Word, Word);
_Noreturn void gi_overflow(void) { __builtin_trap(); }
Word g_anchor(Word a, Word b, Word c, Word d, Word e, Word f, Word g, Word h) {
    return a == 8 && b == 7 && c == 6 && d == 5 && e == 4 && f == 3 && g == -2 && h == -1;
}
int gi_start(void) {
    if (g_weighted_sum(1, 2, 3, 4, 5, 6, 7, 8) != 204) return 1;
    return g_relay(-1, -2, 3, 4, 5, 6, 7, 8) != 1;
}
C
clang --target=x86_64-pc-windows-msvc -ffreestanding -fno-stack-protector -funwind-tables -O2 -c "$work/caller.c" -o "$work/caller.obj"
# The reference image should also compare byte-for-byte across runs.
lld-link -timestamp:0 -entry:gi_start -subsystem:console -nodefaultlib "$work/caller.obj" "$work/first.obj" "$work/relay.obj" "-out:$work/linked.exe"
llvm-readobj --unwind "$work/linked.exe" >"$work/linked"
grep -q 'RuntimeFunction {' "$work/linked"
/bin/sh "$root/tests/xlink.sh" "$cli" "$work"
PATH="$work/empty" "$work/link.exe" windows-x64 "$work/caller.obj" "$work/native.exe" "$work/first.obj" "$work/relay.obj"
if command -v python3 >/dev/null; then
    python3 "$root/tests/pe_unwind.py" "$work/first.exe" "$work/linked.exe" "$work/native.exe"
fi
printf 'PASS  Reproducible PE32+ and AMD64 COFF, LLVM inspection and Clang caller linked by LLD and Hellfire\n'
if [ "${OS:-}" = Windows_NT ]; then
    "$work/linked.exe"
    "$work/native.exe"
    "$work/first.exe" >"$work/result"
    result=$(tr -d '\r' <"$work/result")
    [ "$result" = 204 ]
    printf 'PASS  Windows x64 native execution and eight-argument calls in both directions\n'
fi
if [ -n "$destination" ]; then
    mkdir "$destination"
    cp "$work/linked.exe" "$work/native.exe" "$destination/"
fi
