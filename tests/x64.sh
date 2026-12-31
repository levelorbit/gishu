#!/bin/sh
# Cross-build both formats on any host. Execute only the native target.
set -eu
cli=${1:-./hellfire}
if [ -n "${LLVM_BIN:-}" ]; then PATH="$LLVM_BIN:$PATH"; fi
work=$(mktemp -d "${TMPDIR:-/tmp}/hellfire-x64.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
host=
case "$(uname -s)/$(uname -m)" in
    Linux/x86_64) host=linux-x64 ;;
    MSYS*/x86_64|MINGW*/x86_64|CYGWIN*/x86_64) host=windows-x64 ;;
esac

cat >"$work/case.hellfire" <<'GI'
fn mix(a: Int, b: Int) -> Int {
    return (a + b) * 17 - 7
}

fn fold8(a: Int, b: Int, c: Int, d: Int, e: Int, f: Int, g: Int, h: Int) -> Int {
    return a + b + c + d + e + f + g + h
}

fn wide(a: Int, b: Int, c: Int, d: Int, e: Int, f: Int, g: Int, h: Int) -> Int {
    return fold8(mix(h, a), mix(h, b), mix(h, c), mix(h, d),
                 mix(h, e), mix(h, f), mix(h, g),
                 fold8(mix(a, h), mix(b, h), mix(c, h), mix(d, h),
                       mix(e, h), mix(f, h), mix(g, h), mix(h, h))) + mix(h, h)
}

fn sparse(a: Int, b: Int, c: Int, d: Int, e: Int, f: Int, g: Int, h: Int) -> Int {
    return mix(h, a) + mix(h, e)
}

fn relay(a: Int, b: Int, c: Int, d: Int, e: Int, f: Int, g: Int, h: Int) -> Int {
    return sparse(a, b, c, d, e, f, g, h)
}

fn read_byte(s: Text, i: Int) -> Int {
    return byte_at(s, i)
}

fn read_word(xs: List<Int>, i: Int) -> Int {
    return xs[i]
}

fn badge() -> Text {
    return "雪"
}

fn snapshot() -> Text {
    var current = text_repeat("x", 2)
    kept = current
    set current = "wrong"
    return kept
}

fn report(a: Text, b: Int, c: Int, d: Text, e: Bool, f: Int, g: Int, h: Text, i: Text) -> Text {
    return text_join([a, text(b), text(c), d, text(e), text(f), text(g), h, i], "|")
}

fn live(initial: Int, divisor: Int, a: Int, b: Int, c: Int, d: Int, e: Int, f: Int, g: Int) -> Int {
    var value = initial
    var i = 0
    while i < 11 {
        old = value
        if i % 3 == 0 { set value = value + a }
        else if i % 4 == 0 { set value = b }
        else { set value = mix(value, c) % 1009 - d }
        set value = value + old % divisor + e * i - f + g
        set i = i + 1
    }
    return value
}

fn main(s: Text, n: Int, mode: Int) -> Text fails(Rejected) {
    if mode == 1 { return text(-n) }
    if mode == 2 { return text(n / (mode - 2)) }
    if mode == 3 { return text(mix(n, 1)) }
    if mode == 6 { return text(live(5, n, 7, 3, 11, 2, 4, 9, 13)) }
    if mode == 7 { return text(live(n, -1, 7, 3, 11, 2, 4, 9, 13)) }
    if mode == 8 { return text(relay(1, 2, 3, 4, 5, 6, 7, n)) }
    if mode == 9 { return text(wide(1, 2, 3, 4, 5, 6, 7, n)) }
    var items: List<Text> = []
    var i = 0
    while i < 3 {
        set items = append(items, s + text(i))
        set i = i + 1
    }
    frozen = items
    set items = put(items, 1, snapshot())
    if mode == 4 { return text(n + 1) }
    if mode == 5 { fail(Rejected, "value " + text(n)) }
    return report("ok", n / 31, n % 31, frozen[1], n == 0 or 100 / n == -1, n / 16, n % 16, items[1], s)
}
GI

# A flat expression must not consume one compiler stack frame per operator.
awk '
function chain(op, value, i) {
    printf "%s", value
    for (i = 1; i < 32000; i++) printf " %s %s", op, value
}
BEGIN {
    printf "fn main(x: Int, s: Text, flag: Bool) -> Int { if "
    chain("or", "flag")
    printf " { return byte_count("
    chain("+", "s")
    printf ") } return "
    chain("+", "x")
    print " }"
}
' >"$work/chains.hellfire"

expect() {
    want=$1
    shift
    got=$("$program" "$@")
    if [ "$(printf '%s' "$got" | tr -d '\r')" != "$want" ]; then
        printf 'Expected "%s", got "%s"\n' "$want" "$got" >&2
        exit 1
    fi
}
reject() {
    if "$program" x "$2" "$3" >"$work/out" 2>"$work/err"; then
        printf 'Expected %s\n' "$1" >&2
        exit 1
    fi
    test ! -s "$work/out"
    grep -q "$1" "$work/err"
}

for target in linux-x64 windows-x64; do
    stem="$work/$target"
    if [ "$target" = linux-x64 ]; then
        triple=x86_64-unknown-linux-gnu
        first=rdi second=rsi setup= restore= sections=".text .rodata"
        program="$stem"
        chains="$stem.chains"
        object="$stem.o"
    else
        triple=x86_64-pc-windows-msvc
        first=r10 second=rdx sections=".text .rdata .pdata"
        setup='subq $32, %rsp
    movq %rcx, %r10'
        restore='addq $32, %rsp'
        program="$stem.exe"
        chains="$stem.chains.exe"
        object="$stem.obj"
    fi
    "$cli" build "$work/case.hellfire" --target "$target" --entry main -o "$program"
    "$cli" build "$work/chains.hellfire" --target "$target" --entry main -o "$chains"
    "$cli" build "$work/case.hellfire" --target "$target" --library --entry mix -o "$object"
    "$cli" emit "$work/case.hellfire" --target "$target" --library --entry mix >"$stem.s"
    grep -q '^g_mix:' "$stem.s"
    "$cli" emit "$work/case.hellfire" --target "$target" --entry main >"$stem.main.s"
    grep -q '^main:' "$stem.main.s"
    grep -q '^\.str\.0:' "$stem.main.s"
    printf 'PASS  %s cross-build and standalone listings\n' "$target"
    if [ "$target" = "$host" ]; then
        expect 'ok|-3|-7|猫1|true|-6|-4|xx|猫' 猫 -100 0
        expect 'ok|0|0|a1|true|0|0|xx|a' a 0 0
        expect 'ok|-297528130221121800|-8|a1|false|-576460752303423488|0|xx|a' a -9223372036854775808 0
        expect 44 x 2 3
        reject Overflow -9223372036854775808 1
        reject DivideByZero 0 2
        reject Overflow 9223372036854775807 3
        reject Overflow 9223372036854775806 3
        reject Overflow 9223372036854775807 4
        reject 'Rejected  value 42' 42 5
        # Keep a snapshot and stack arguments live through joins, calls and signed division.
        expect 965 x 17 6
        expect 420 x -31 6
        expect 675 x -1 6
        reject DivideByZero 0 6
        reject Overflow -9223372036854775808 7
        reject Overflow 9223372036854775807 7
        # A stack argument stays live across both calls despite gaps in the parameter list.
        expect 360 x 8 8
        expect -966 x -31 8
        reject Overflow 9223372036854775807 8
        # Spills and outgoing stack arguments must not overlap incoming arguments.
        expect 3288 x 8 9
        expect -8646 x -31 9
        reject Overflow 9223372036854775807 9
        program="$chains"
        expect 64000 3 á true
        expect 96000 3 á false
        printf 'PASS  %s native arguments, snapshots, branches and checked arithmetic\n' "$target"
    fi
    if ! command -v llvm-mc >/dev/null || ! command -v llvm-objcopy >/dev/null; then
        printf 'SKIP  %s independent assembly requires llvm-mc and llvm-objcopy\n' "$target"
        continue
    fi
    # A separate, mnemonic implementation of mix, including the ABI frame and traps.
    cat >"$stem.expected.s" <<EOF
.text
.globl g_mix
g_mix:
    pushq %rbp
    $setup
    movq %$first, %rax
    addq %$second, %rax
    jno 1f
0:
    callq gi_overflow
1:
    imulq \$17, %rax, %rax
    jo 0b
    subq \$7, %rax
    jo 0b
    $restore
    popq %rbp
    retq
EOF
    llvm-objcopy --dump-section ".text=$stem.bytes" "$object"
    for source in "$stem.expected.s" "$stem.s" "$stem.main.s"; do
        llvm-mc -triple="$triple" -filetype=obj "$source" -o "$source.o"
        if [ "$source" != "$stem.main.s" ]; then
            llvm-objcopy --dump-section ".text=$source.bytes" "$source.o"
            cmp "$stem.bytes" "$source.bytes"
        fi
    done
    # One unsigned comparison rejects both negative and oversized indexes.
    for entry in read_byte read_word; do
        if [ "$entry" = read_byte ]; then
            load="movzbl 32(%$first,%$second), %eax"
        else
            # Public lists may use a 16-byte tagged field or an 8-byte packed word.
            load="movq %$second, %rcx
    cmpq \$1, 8(%$first)
    jne 2f
    addq %rcx, %rcx
2:
    movq 32(%$first,%rcx,8), %rax"
        fi
        cat >"$stem.$entry.s" <<EOF
.text
.globl g_$entry
g_$entry:
    pushq %rbp
    $setup
    cmpq 16(%$first), %$second
    jb 1f
    callq gi_bounds
1:
    $load
    $restore
    popq %rbp
    retq
EOF
        "$cli" build "$work/case.hellfire" --target "$target" --library --entry "$entry" -o "$stem.$entry.o"
        llvm-mc -triple="$triple" -filetype=obj "$stem.$entry.s" -o "$stem.$entry.ref"
        llvm-objcopy --dump-section ".text=$stem.bytes" "$stem.$entry.o"
        llvm-objcopy --dump-section ".text=$stem.expected" "$stem.$entry.ref"
        cmp "$stem.bytes" "$stem.expected"
    done
    # Also compare a literal's RIP-relative address and the Windows unwind records.
    "$cli" build "$work/case.hellfire" --target "$target" --library --entry badge -o "$stem.badge.o"
    "$cli" emit "$work/case.hellfire" --target "$target" --library --entry badge >"$stem.badge.s"
    llvm-mc -triple="$triple" -filetype=obj "$stem.badge.s" -o "$stem.badge.ref"
    for section in $sections; do
        llvm-objcopy --dump-section "$section=$stem$section" "$stem.badge.o"
        llvm-objcopy --dump-section "$section=$stem$section.ref" "$stem.badge.ref"
        cmp "$stem$section" "$stem$section.ref"
    done
    printf 'PASS  %s encoder and listing agree with LLVM\n' "$target"
done
if [ -z "$host" ]; then printf 'SKIP  Native execution needs Linux x64 or Windows x64\n'; fi
