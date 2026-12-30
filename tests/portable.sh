portable_dir="$sandbox/portable C"
mkdir -p "$portable_dir"
portable_source="$portable_dir/program.hellfire"
portable_c="$portable_dir/program.c"
portable_bin="$portable_dir/program"

portable_compile() {
    xcrun clang -O2 -std=c11 -Wall -Wextra -Werror -pedantic -I "$root/runtime" \
        "$portable_c" "$@" -licucore -o "$portable_bin"
    passed
}

portable_entry() {
    ./hellfire emit "$portable_source" --target windows-x64 --entry "$1" >"$portable_c"
    portable_compile
}

portable_contains() {
    grep -Fq "$1" "$portable_c" || failed "Missing portable lowering $1"
    passed
}

cat >"$portable_source" <<'GI'
fn arithmetic(op: Int, x: Int, y: Int) -> Int {
    if op == 0 { return x + y }
    if op == 1 { return x - y }
    if op == 2 { return x * y }
    if op == 3 { return x / y }
    if op == 4 { return x % y }
    if op == 5 { return -x }
    if op == 6 and (y == 0 or 10 / y == x) { return 7 }
    if op == 7 { return arithmetic(op, x, y) }
    fail("unknown operation " + text(op))
}
fn hidden() -> Int { return 99 }
GI
portable_entry arithmetic
if grep -Fq 'g_hidden(' "$portable_c"; then failed 'Exported an unreachable function'; fi
passed
equal 42 "$portable_bin" 0 19 23
equal -9223372036854775808 "$portable_bin" 1 -9223372036854775807 1
equal -14 "$portable_bin" 2 -7 2
equal -3 "$portable_bin" 3 -7 2
equal -1 "$portable_bin" 4 -7 2
equal 7 "$portable_bin" 6 123 0
reject Overflow "$portable_bin" 0 9223372036854775807 1
reject Overflow "$portable_bin" 1 -9223372036854775808 1
reject Overflow "$portable_bin" 2 9223372036854775807 -2
reject Overflow "$portable_bin" 3 -9223372036854775808 -1
reject Overflow "$portable_bin" 4 -9223372036854775808 -1
reject Overflow "$portable_bin" 5 -9223372036854775808 0
reject DivideByZero "$portable_bin" 3 0 0
reject DivideByZero "$portable_bin" 4 0 0
reject StackLimit "$portable_bin" 7 0 0
reject 'unknown operation 8' "$portable_bin" 8 0 0
reject 'Expected Int' "$portable_bin" 0 9223372036854775808 0
reject 'Expected Int' "$portable_bin" 0 -9223372036854775809 0
reject Arity "$portable_bin" 0 0
reject MissingEntry ./hellfire emit "$portable_source" --target windows-x64 --entry missing
reject UnsupportedTarget ./hellfire emit examples/battery.hellfire --target windows-x64
reject UnknownName ./hellfire emit - --target windows-x64 --entry main <<'GI'
fn main() -> Int { return 1 }
fn hidden() -> Int { return unknown }
GI

cat >"$portable_source" <<'GI'
fn shifted(x: Int, n: Int, other: Int) -> Int {
    if other != n { return ((x % n) + other) % n }
    return ((x % n) + n) % n
}
GI
portable_entry shifted
equal 1 grep -Fc ' = gi_mod_shift(' "$portable_c"
equal 4 "$portable_bin" -6 5 5
equal -4 "$portable_bin" 6 -5 -5
equal -1 "$portable_bin" -6 -5 -5
equal 2 "$portable_bin" 4 5 3
reject DivideByZero "$portable_bin" 2 0 0
reject Overflow "$portable_bin" -9223372036854775808 -1 -1
reject Overflow "$portable_bin" 1 9223372036854775807 9223372036854775807
reject Overflow "$portable_bin" -1 -9223372036854775808 -9223372036854775808

cat >"$portable_source" <<'GI'
record Choice { value: Int, add: Bool }
record Total { count: Int }
fn magnitude(c: Choice) -> Int { if c.add { return c.value } return -c.value }
fn adjust(old: Total, c: Choice) -> Total { return Total(old.count + c.value) }
fn again(old: Total) -> Total { return adjust(old, Choice(old.count, true)) }
fn pick(left: Int, c: Choice, right: Int) -> Int {
    if c.add { return left + c.value + right }
    return left - c.value - right
}
fn choose_row(n: Int, mode: Int) -> Int {
    if mode == 0 { return pick(3, Choice(magnitude(Choice(n, n >= 0)), true), 1) }
    if mode == 1 { return pick(1 / n, Choice(9223372036854775807 + (n + 1), true), 0) }
    if mode == 2 { return pick(3, Choice(9223372036854775807 + (n + 1), 1 / n == 0), 2 / n) }
    if mode == 4 {
        first = adjust(Total(2), Choice(n, true))
        return again(first).count + first.count
    }
    return pick(3, Choice(n, 1 / n == 0), 9223372036854775807 + (n + 1))
}
GI
portable_entry choose_row
equal 7 grep -Fc 'struct { GiHeader header; GiWord fields[2]; } row' "$portable_c"
portable_contains ' = gi_sequence(GI_INTS, 1);'
if grep -Fq ' = gi_sequence(GI_INTS, 2);' "$portable_c"; then failed 'Allocated a projection-only argument'; fi
passed
equal 11 "$portable_bin" -7 0
equal 5 "$portable_bin" 1 0
equal 42 "$portable_bin" 12 4
reject Overflow "$portable_bin" -9223372036854775808 0
reject DivideByZero "$portable_bin" 0 1
reject Overflow "$portable_bin" 0 2
reject DivideByZero "$portable_bin" 0 3

cat >"$portable_source" <<'GI'
record Counter { value: Int }
record Measure { value: Int }
record Box { item: Counter }
record Label { name: Text }
record Ticket { id: Int }
host fn hold(ticket: Ticket) -> Int
host fn stamp(n: Int) -> Int
fn wrap(c: Counter) -> Box { return Box(c) }
fn alias(c: Counter) -> Counter { return c }
fn inspect(c: Counter) -> Int { return c.value }
fn forward(c: Counter) -> Int { return inspect(c) }
fn width(label: Label) -> Int { return byte_count(label.name) }
fn sum(a: Int, count: Measure, b: Int) -> Int { return a + count.value + b }
fn deliver(n: Int) -> Box {
    total = sum(stamp(1), Measure(stamp(2)), stamp(3))
    saved = hold(Ticket(n))
    copied = alias(Counter(n))
    return wrap(Counter(total + copied.value + forward(Counter(saved)) + width(Label(text(n)))))
}
GI
./hellfire emit "$portable_source" --target windows-x64 --library --entry deliver >"$portable_c"
equal 1 grep -Fc 'struct { GiHeader header; GiWord fields[' "$portable_c"
portable_contains ' = (GiField){gi_retain('
cat >"$portable_dir/arguments.c" <<'C'
#include "portable.h"
extern GiWord g_deliver(GiWord n);
static GiWord order, held;
GiWord g_stamp(GiWord n) { order = order * 10 + n; return n; }
GiWord g_hold(GiWord ticket) { held = ticket; return gi_get(ticket, 0); }
int main(void) {
    GiWord box = g_deliver(17);
    int ok = order == 123 && gi_get(held, 0) == 17 && gi_get(gi_get(box, 0), 0) == 42;
    gi_drop(held);
    gi_drop(box);
    return !ok;
}
C
portable_compile "$portable_dir/arguments.c"
"$portable_bin" || failed 'Portable argument order, ownership or record lifetime changed'
passed

cat >"$portable_source" <<'GI'
record Frame { labels: List<Text> }
fn pack(s: Text) -> Frame { return Frame([s]) }
fn forward(s: Text) -> Text { return text_join(pack(s).labels, "") }
fn echo(s: Text) -> Text { return forward(slice(s, 0, byte_count(s))) }
fn size_of(s: Text) -> Int { return byte_count(s) }
fn borrow(s: Text, n: Int) -> Text {
    if n < 0 { return echo(slice(s, 0, 1) + s + text(1 / (n + 1))) }
    a = echo("(" + s + ")")
    b = echo("[" + echo("" + s + "") + "]")
    var out = a
    set out = out + slice(out, 0, 1) + out
    return out + "|" + b + "|" + text(size_of(":" + s + ":"))
}
GI
portable_entry borrow
portable_contains 'GiTemporary tmp'
for n in 0 1 2 3 4 7 8 9 15 16 17 31 32 33 126 127 128 129 512; do
    s=$(awk -v n="$n" 'BEGIN { for (i = 0; i < n; ++i) printf "%c", 97 + i % 26 }')
    equal "($s)(($s)|[$s]|$((n + 2))" "$portable_bin" "$s" "$n"
done
equal '(猫)((猫)|[猫]|5' "$portable_bin" 猫 0
reject Utf8Boundary "$portable_bin" 猫 -1
reject DivideByZero "$portable_bin" x -1

cat >"$portable_source" <<'GI'
record Stored { values: List<Text> }
host fn store(s: Text) -> Int
fn save(s: Text) -> Int { return store(s) }
fn forward(s: Text) -> Int { return save(s) }
fn capture(s: Text) -> Stored { return Stored([s]) }
fn collect(s: Text) -> List<Stored> { return [capture(s)] }
fn descend(s: Text) -> Text {
    if byte_count(s) > 10 { return s }
    return descend("[" + s + "]")
}
fn expose(s: Text) -> List<Stored> {
    if forward("(" + s + ")") != 0 { fail("store") }
    return append(collect("[" + s + "]"), capture("{" + s + "}"))
}
GI
./hellfire emit "$portable_source" --target windows-x64 --library >"$portable_c"
if grep -Fq 'GiTemporary tmp' "$portable_c"; then failed 'Temporary escaped through host or aggregate'; fi
passed
cat >"$portable_dir/escape.c" <<'C'
#include "portable.h"
#include <stdio.h>
#include <string.h>
extern GiWord g_expose(GiWord), g_descend(GiWord);
static GiWord saved;
GiWord g_store(GiWord value) { saved = value; return 0; }
static int matches(GiWord value, const char *want) {
    return gi_count(value) == 3 && !memcmp(gi_utf8(value), want, 3);
}
int main(void) {
    GiWord input = gi_string("x", 1), result = g_expose(input), nested = g_descend(input);
    gi_drop(input);
    GiWord a = gi_get(gi_get(gi_get(result, 0), 0), 0);
    GiWord b = gi_get(gi_get(gi_get(result, 1), 0), 0);
    if (!matches(saved, "(x)") || !matches(a, "[x]") || !matches(b, "{x}")) return 1;
    if (gi_count(nested) != 11 || memcmp(gi_utf8(nested), "[[[[[x]]]]]", 11)) return 2;
    gi_drop(nested);
    gi_drop(saved);
    gi_drop(result);
    puts("ok");
    return 0;
}
C
portable_compile "$portable_dir/escape.c"
equal ok "$portable_bin"

cat >"$portable_source" <<'GI'
fn main(x: Int) -> Int {
    var n = x
    set n = n
    if n < n { return 99 }
    if x == x { return n }
    return 17
}
GI
portable_entry main
equal -9223372036854775808 "$portable_bin" -9223372036854775808

cat >"$portable_source" <<'GI'
fn classify(s: Text) -> Int {
    if s == "" { return -32768 }
    if s == "é" { return 1 }
    if s == "ab" { return 2 }
    if s == "cd" { return 3 }
    if s == "ab" { return 4 }
    if s == "🌏" { return 5 }
    if s == "ghi" { return 6 }
    if s == "quote\"" { return 7 }
    if s == "jkl" { return 8 }
    if s == "mno" { return 9 }
    if s == "pqr" { return 10 }
    if s == "xyz" { return 32767 }
    return -1
}
GI
portable_entry classify
portable_contains 'return gi_dispatch(table,'
if grep -Eq '} s[0-9]+ GI_UNUSED' "$portable_c"; then failed 'Dispatch keys emitted twice'; fi
passed
equal -32768 "$portable_bin" ''
equal 1 "$portable_bin" é
equal 2 "$portable_bin" ab
equal 5 "$portable_bin" 🌏
equal 7 "$portable_bin" 'quote"'
equal 32767 "$portable_bin" xyz
equal -1 "$portable_bin" abc

cat >"$portable_source" <<'GI'
fn first(n: Int) -> Int { if n <= 0 { return 0 } return second(n - 1) + 1 }
fn second(n: Int) -> Int { if n <= 0 { return 0 } return third(n - 1) + 1 }
fn third(n: Int) -> Int { if n <= 0 { return 0 } return first(n - 1) + 1 }
GI
portable_entry first
equal 3 grep -Fc 'if (!gi_enter())' "$portable_c"
equal 32 "$portable_bin" 32
reject StackLimit "$portable_bin" 1000000

cat >"$portable_source" <<'GI'
fn main(value: Text, op: Int, n: Int) -> Text {
    if op == 0 { return value }
    if op == 1 {
        clean = text_trim(value)
        return text_join([text_upper(clean), text_lower(clean), text(len(clean)), text(byte_count(clean))], "|")
    }
    if op == 2 { return text(text_find_from(value, "x", n)) }
    if op == 3 { return text(text_matches_at(value, "x", n)) }
    if op == 4 { return text_repeat(value, n) }
    if op == 5 { return slice(value, n, byte_count(value)) + ":" + text(1 / n) }
    if op == 7 { return text(text_find(text_repeat(value, 350) + "xy", text_repeat(value, n) + "xy")) }
    if op == 8 { return text(text_find(text_repeat(value, 350), text_repeat(value, n) + "b" + value)) }
    if op == 9 { return text(value == slice(value, 0, n)) }
    if op == 10 { return text(slice(value, 0, n) != slice(value, n, byte_count(value))) }
    var built = value
    set built = built + slice(built, 0, n)
    old = built
    set built = built + text(n)
    set built = built + ":" + (slice(built, 0, n) + built)
    return old + "|" + built
}
GI
portable_entry main
portable_contains ' = gi_add_slice('
portable_contains ' = gi_add_int('
portable_contains ' = gi_build('
portable_contains ' = gi_text_equal('
portable_contains ' = !gi_text_equal('
equal true "$portable_bin" '' 9 0
equal false "$portable_bin" '猫猫' 9 3
equal false "$portable_bin" '猫猫' 10 3
printf 'a\000ba\000c' >"$portable_dir/embedded-nul"
equal true "$portable_bin" - 10 3 <"$portable_dir/embedded-nul"
reject Utf8Boundary "$portable_bin" '猫猫' 10 2
equal 'STRASSE|straße|6|7' "$portable_bin" '　 Straße  ' 1 0
equal 'É🐾|é🐾|2|6' "$portable_bin" ' é🐾 ' 1 0
equal 2 "$portable_bin" éx 2 2
equal -1 "$portable_bin" éx 2 3
reject Utf8Boundary "$portable_bin" éx 2 1
reject Bounds "$portable_bin" éx 2 -1
equal true "$portable_bin" éx 3 2
equal false "$portable_bin" éx 3 99
equal '猫猫猫' "$portable_bin" 猫 4 3
reject Bounds "$portable_bin" 猫 4 -1
reject Overflow "$portable_bin" 猫 4 9223372036854775807
reject DivideByZero "$portable_bin" abc 5 0
reject Utf8Boundary "$portable_bin" éx 5 1
equal 'abcab|abcab2:ababcab2' "$portable_bin" abc 6 2
equal '|0:0' "$portable_bin" '' 6 0
reject Utf8Boundary "$portable_bin" éx 6 1
equal 540 "$portable_bin" ab 7 80
equal 810 "$portable_bin" 猫 7 80
equal -1 "$portable_bin" a 8 200
equal -1 "$portable_bin" a 8 400
# Split a scalar at byte 4096 and end at exactly 8192, including a NUL.
{
    awk 'BEGIN { for (i = 0; i < 4095; i++) printf "a" }'
    printf '🌏\000'
    awk 'BEGIN { for (i = 0; i < 4092; i++) printf "b" }'
} >"$portable_dir/input"
{ cat "$portable_dir/input"; printf '\n'; } >"$portable_dir/want"
"$portable_bin" - 0 0 <"$portable_dir/input" >"$portable_dir/output"
cmp "$portable_dir/output" "$portable_dir/want" || failed 'Portable text lost a NUL or Unicode scalar'
passed
printf '\300\200' >>"$portable_dir/input"
reject InvalidUtf8 "$portable_bin" - 0 0 <"$portable_dir/input"

{
    printf 'fn chunk(start: Int, end: Int) -> Text { data = "'
    awk 'BEGIN { for (i = 0; i < 127; i++) printf "a" }'
    printf 'é'
    awk 'BEGIN { for (i = 0; i < 8192; i++) printf "b" }'
    printf '" return slice(data, start, end) }\n'
} >"$portable_source"
portable_entry chunk
portable_contains ' = gi_pair_slice('
equal 'aéb' "$portable_bin" 126 130
equal 'bb' "$portable_bin" 8319 8321
equal '' "$portable_bin" 8321 8321
reject Utf8Boundary "$portable_bin" 128 130
reject Utf8Boundary "$portable_bin" 126 128
reject Bounds "$portable_bin" 8321 8322

# 986 blocks of two-byte offsets plus 63047 dictionary codes fit in
# exactly 65535 bytes. One more input byte requires wide offsets.
for suffix in '' '!'; do
    awk -v suffix="$suffix" 'BEGIN {
        printf "fn chunk(start: Int, end: Int) -> Text { return slice(\""
        for (i = 0; i < 63047; i++) printf "%s", int(i / 64) % 2 ? "cd" : "ab"
        print suffix "\", start, end) }"
    }' >"$portable_source"
    portable_entry chunk
    portable_contains ' = gi_pair_slice('
    equal 'bc' "$portable_bin" 127 129
    equal 'cd' "$portable_bin" 126092 126094
    if [ -z "$suffix" ]; then
        portable_contains 'unsigned char data[65535]'
        reject Bounds "$portable_bin" 126094 126095
    else
        equal '!' "$portable_bin" 126094 126095
    fi
done

cat >"$portable_source" <<'GI'
record Pair { first: Text, second: Text }
record Node { value: Int, children: List<Node> }
fn insert(words: List<Text>, item: Text, enabled: Bool) -> List<Text> {
    if enabled { return append(words, item) }
    return words
}
fn swap(pair: Pair, label: Text) -> Pair { return Pair(pair.second, label) }
fn main(ok: Bool, limit: Int) -> Bool {
    var pair = Pair("a", "b")
    set pair = swap(pair, pair.first)
    old = pair
    set pair = Pair(pair.second, pair.first)
    var words = [pair.first]
    before = words
    set words = reserve(words, limit)
    set words = insert(words, words[0], ok)
    set words = put(words, 0, pair.second)
    numbers = append([], 5)
    flags: List<Bool> = append(reserve([], 8), true)
    var left = Node(1, [])
    var right = Node(1, [])
    var i = 0
    while i < limit {
        set left = Node(i, [left, left])
        set right = Node(i, [right, right])
        set i = i + 1
    }
    return ok and old == Pair("b", "a") and before == ["a"] and words == ["b", "a"] and left == right and numbers == [5] and flags[0]
}
GI
portable_entry main
portable_contains 'GiWord go_swap('
portable_contains ' = go_insert('
portable_contains '#define GI_PAIRS 1'
portable_contains ' = gi_equal('
if grep -Fq '#define GI_PATCHES' "$portable_c"; then failed 'Reference-list edits included scalar snapshot support'; fi
passed
if grep -Fq 'GiWord g_swap(' "$portable_c"; then failed 'Emitted an unreferenced borrowed entry'; fi
passed
equal true "$portable_bin" true 1000
equal false "$portable_bin" false 0
reject 'Expected Bool' "$portable_bin" 1 0
reject Bounds "$portable_bin" true -1

cat >"$portable_source" <<'GI'
record Page { lines: List<Int> }
fn numbers(n: Int) -> List<Int> {
    var lines: List<Int> = []
    var i = 0
    while i < n { set lines = append(lines, i) set i = i + 1 }
    return lines
}
fn edit(xs: List<Int>, pos: Int, value: Int) -> List<Int> { return put(xs, pos, value) }
fn grow(xs: List<Int>, n: Int) -> List<Int> { return reserve(xs, n) }
fn same(a: List<Int>, b: List<Int>) -> Bool { return [Page(a)] == [Page(b)] }
fn scatter(xs: List<Int>, count: Int) -> List<Int> {
    var lines = xs
    var i = 0
    while i < count {
        set lines = put(lines, (i * 71) % len(lines), -i - 1)
        set i = i + 1
    }
    return lines
}
fn flags(n: Int) -> List<Bool> {
    var bits: List<Bool> = []
    var i = 0
    while i < n { set bits = append(bits, false) set i = i + 1 }
    return bits
}
fn toggle(xs: List<Bool>, i: Int) -> List<Bool> { return put(xs, i, not xs[i]) }
record Event { title: Text, tick: Int, note: Text }
fn push(rows: List<Event>, row: Event) -> List<Event> { return append(rows, row) }
fn copy_first(rows: List<Event>) -> List<Event> { return put(rows, 1, rows[0]) }
fn events(n: Int) -> List<Event> {
    var rows: List<Event> = []
    var i = 0
    while i < n {
        set rows = push(rows, Event(text(i), i, text(i + 1)))
        set i = i + 1
    }
    return rows
}
fn bins(n: Int) -> Int {
    var values: List<Int> = []
    while len(values) < n { set values = append(values, 0) }
    set values = edit(values, n - 1, 42)
    return values[n - 1]
}
GI
portable_entry bins
portable_contains ' = gi_fill('
if grep -Fq '#define GI_PAIRS' "$portable_c"; then failed 'Scalar edits included reference-list pairs'; fi
equal 42 "$portable_bin" 71
reject Bounds "$portable_bin" 0
./hellfire emit "$portable_source" --target windows-x64 --library >"$portable_c"
portable_contains '#define GI_PATCHES 1'
portable_contains ', 3, GI_TAGGED(5))'
portable_contains ' = gi_put_scalar('
cat >"$portable_dir/snapshots.c" <<'C'
#include "portable.h"
#include <stdio.h>
#include <stdlib.h>
extern GiWord g_numbers(GiWord), g_edit(GiWord, GiWord, GiWord);
extern GiWord g_grow(GiWord, GiWord), g_same(GiWord, GiWord), g_scatter(GiWord, GiWord);
extern GiWord g_events(GiWord), g_flags(GiWord), g_toggle(GiWord, GiWord);

int main(int argc, char **argv) {
    if (argc != 3) return 2;
    GiWord n = atoll(argv[1]);
    GiWord base = g_numbers(n), saved = g_edit(base, 0, 0);
    GiWord first = g_edit(saved, n - 1, INT64_MIN);
    switch (atoi(argv[2])) {
        case 1: gi_get(first, -1); return 3;
        case 2: g_edit(first, n, 0); return 3;
        case 3: g_grow(first, -1); return 3;
        case 4: g_grow(first, INT64_MAX); return 3;
    }
    GiWord next = g_edit(first, 0, INT64_MAX), restored = g_edit(first, n - 1, n - 1);
    GiWord flat = g_grow(first, n + 4), longer = gi_append(gi_retain(first), 42, 0);
    if (!g_same(saved, base) || g_same(first, base) || g_same(first, next) || !g_same(base, restored) ||
        !g_same(flat, first) || g_same(longer, first)) return 4;
    if (gi_get(next, 0) != INT64_MAX || gi_get(next, n - 1) != INT64_MIN ||
        gi_get(longer, n) != 42 || gi_get(longer, n - 1) != INT64_MIN) return 5;
    gi_drop(base);
    gi_drop(saved);
    gi_drop(next);
    gi_drop(flat);
    gi_drop(longer);
    if (gi_get(first, 0) || gi_count(first) != n || gi_get(first, n - 1) != INT64_MIN) return 6;
    gi_drop(first);
    for (GiWord limit = 127; limit <= 129; ++limit) {
        GiWord edited = g_scatter(restored, limit);
        for (GiWord i = 0; i < limit; ++i)
            if (gi_get(edited, i * 71 % n) != -i - 1) return 7;
        gi_drop(edited);
    }
    for (GiWord i = 0; i < n; ++i) if (gi_get(restored, i) != i) return 8;
    gi_drop(restored);
    GiWord bits = g_flags(n), flipped = g_toggle(bits, n / 2);
    GiWord toggled = g_toggle(flipped, n / 2);
    if (gi_get(bits, n / 2) != 0 || gi_get(flipped, n / 2) != 1 || gi_get(toggled, n / 2) != 0) return 9;
    gi_drop(toggled);
    gi_drop(flipped);
    gi_drop(bits);
    /* The tagged bitmap can numerically equal GI_PATCH. */
    GiWord rows = g_events(37);
    if (gi_get(gi_get(rows, 31), 1) != 31) return 11;
    gi_drop(rows);
    GiWord host = gi_empty();
    for (GiWord i = 0; i < n; ++i) host = gi_append(host, i, 0);
    GiWord copy = g_edit(host, 0, 9);
    if (gi_get(host, 0) || gi_get(copy, 0) != 9) return 10;
    gi_drop(copy);
    gi_drop(host);
    puts("ok");
    return 0;
}
C
portable_compile "$portable_dir/snapshots.c"
for length in 4095 4096 4097 65537; do
    equal ok "$portable_bin" "$length" 0
done
reject Bounds "$portable_bin" 4096 1
reject Bounds "$portable_bin" 4096 2
reject Bounds "$portable_bin" 4096 3
reject Overflow "$portable_bin" 4096 4

# A separately compiled library can receive edits and grouped records even
# when none of its own functions constructs those layouts.
xcrun clang -O2 -std=c11 -Wall -Wextra -Werror -pedantic \
    -Dgi_string=p_string -Dgi_retain=p_retain -Dgi_drop=p_drop -Dgi_empty=p_empty \
    -Dgi_append=p_append -Dgi_count=p_count -Dgi_get=p_get -Dgi_utf8=p_utf8 \
    -c "$portable_c" -o "$portable_dir/producer.o"
cat >"$portable_source" <<'GI'
fn read(values: List<Int>, i: Int) -> Int { return values[i] }
fn larger(values: List<Int>) -> List<Int> { return append(values, 131) }
fn equal_lists(a: List<Int>, b: List<Int>) -> Bool { return a == b }
GI
./hellfire emit "$portable_source" --target windows-x64 --library >"$portable_c"
if grep -Fq '#define GI_WORD_AGGREGATES' "$portable_c"; then failed 'Library discarded host aggregate support'; fi
cat >"$portable_dir/consumer.c" <<'C'
#include "portable.h"
extern GiWord g_numbers(GiWord), g_edit(GiWord, GiWord, GiWord);
extern GiWord g_events(GiWord), g_copy_first(GiWord);
extern GiWord g_read(GiWord, GiWord), g_larger(GiWord), g_equal_lists(GiWord, GiWord);

int main(void) {
    GiWord a = g_numbers(4097), b = g_edit(a, 2, 2), c = g_edit(b, 42, -97);
    if (g_read(c, 42) != -97 || gi_get(c, 42) != -97 || g_read(a, 42) != 42) return 1;
    if (!g_equal_lists(a, b) || g_equal_lists(a, c)) return 2;
    GiWord d = g_larger(c);
    gi_drop(a);
    gi_drop(b);
    gi_drop(c);
    if (gi_count(d) != 4098 || gi_get(d, 42) != -97 ||
        gi_get(d, 4096) != 4096 || gi_get(d, 4097) != 131) return 3;
    gi_drop(d);
    GiWord rows = g_events(37), copy = g_copy_first(rows);
    GiWord row = gi_retain(gi_get(rows, 31));
    gi_drop(rows);
    if (gi_get(gi_get(copy, 1), 1) != 0) return 4;
    gi_drop(copy);
    if (gi_get(row, 1) != 31 || gi_count(gi_get(row, 0)) != 2) return 5;
    gi_drop(row);
    return 0;
}
C
portable_compile "$portable_dir/producer.o" "$portable_dir/consumer.c"
equal '' "$portable_bin"

cat >"$portable_source" <<'GI'
record Item { id: Int, name: Text, enabled: Bool, tags: List<Text> }
fn collect(count: Int) -> List<Item> {
    var items: List<Item> = []
    var i = 0
    while i < count {
        label = text(i)
        set items = append(items, Item(i, label, true, [label]))
        set i = i + 1
    }
    return items
}
fn disable(item: Item) -> Item { return Item(item.id, item.name, false, item.tags) }
fn replace_at(items: List<Item>, i: Int) -> List<Item> {
    return put(items, i, disable(items[i]))
}
fn equal_items(a: List<Item>, b: List<Item>) -> Bool { return a == b }
record Tree { children: List<Tree> }
fn tree(n: Int) -> List<Tree> {
    var nodes: List<Tree> = []
    var i = 0
    while i < n {
        set nodes = append(nodes, Tree(nodes))
        set i = i + 1
    }
    return nodes
}
GI
./hellfire emit "$portable_source" --target windows-x64 --library >"$portable_c"
portable_contains '#define GI_GROUPS 1'
portable_contains ', 4, GI_TAGGED(10))'
cat >"$portable_dir/records.c" <<'C'
#include "portable.h"
#include <stdio.h>
#include <string.h>
extern GiWord g_collect(GiWord), g_tree(GiWord);
extern GiWord g_replace_at(GiWord, GiWord), g_equal_items(GiWord, GiWord);
int main(void) {
    GiWord rows = g_collect(257), other = g_collect(257);
    if (!g_equal_items(rows, other)) return 1;
    GiWord snapshot = g_replace_at(rows, 64);
    if (g_equal_items(snapshot, rows) || gi_get(gi_get(snapshot, 64), 2)) return 2;
    GiWord item = gi_retain(gi_get(rows, 64)), neighbor = gi_retain(gi_get(rows, 65));
    gi_drop(rows);
    gi_drop(other);
    gi_drop(snapshot);
    if (gi_get(item, 0) != 64 || !gi_get(item, 2)) return 3;
    item = gi_append(item, 99, 0);
    if (gi_count(item) != 5 || gi_get(item, 4) != 99 || gi_get(neighbor, 0) != 65) return 4;
    gi_drop(neighbor);
    GiWord name = gi_get(item, 1);
    if (gi_count(name) != 2 || memcmp(gi_utf8(name), "64", 2) ||
        gi_get(gi_get(item, 3), 0) != name) return 5;
    gi_drop(item);
    GiWord tree = g_tree(160);
    GiWord parent = gi_retain(gi_get(tree, 127));
    gi_drop(tree);
    if (gi_count(gi_get(parent, 0)) != 127) return 6;
    gi_drop(parent);
    puts("ok");
    return 0;
}
C
portable_compile "$portable_dir/records.c"
equal ok "$portable_bin"

cat >"$portable_source" <<'GI'
record Label { first: Text, second: Text }
record Row { pair: Label, count: Int }
fn revise(row: Row, pair: Label) -> Row { return Row(pair, row.count) }
fn record_failure(n: Int) -> Text {
    row = Row(Label(text(1 / n), text(9223372036854775807 + (n + 1))), n)
    return row.pair.first
}
fn update(row: Row, borrowed: Text) -> Row {
    other = row.pair.second
    return revise(row, Label(other, borrowed))
}
fn main(value: Text) -> Text {
    var row = Row(Label(text_repeat(value, 2), text_repeat(value, 3)), 7)
    set row = revise(row, Label(row.pair.second, row.pair.first))
    snapshot = row
    set row = Row(Label(row.pair.second, text(row.count)), row.count)
    set row = update(row, row.pair.first)
    return text_join([snapshot.pair.first, snapshot.pair.second, row.pair.first, row.pair.second], "|")
}
GI
portable_entry main
portable_contains ' = gi_edit_member(&gi_words('
portable_contains ' = gi_sequence(GI_PACKED(3), 2);'
portable_contains 'gi_words(t'
equal 'xxx|xx|7|xx' "$portable_bin" x
equal '猫猫猫|猫猫|7|猫猫' "$portable_bin" 猫
portable_entry record_failure
reject DivideByZero "$portable_bin" 0
reject Overflow "$portable_bin" 1

cat >"$portable_source" <<'GI'
record Pair { first: Text, second: Text }
fn twins(x: Text) -> Pair {
    both = text_repeat(x, 2)
    return Pair(both, both)
}
fn swap(pair: Pair) -> Pair { return Pair(pair.second, pair.first) }
fn copies(pair: Pair) -> List<Text> {
    tag = pair.first + pair.second
    return [tag, tag]
}
fn main(x: Text) -> Text {
    var p = twins(x)
    set p = Pair(p.second, x + "!")
    old = p
    set p = swap(p)
    var rows: List<Pair> = []
    var i = 0
    while i < 80 {
        set rows = append(rows, Pair(p.first, old.first))
        set i = i + 1
    }
    set p = swap(p)
    if p != old or rows[42] != swap(old) { fail("lost snapshot") }
    tags = copies(rows[42])
    if tags[0] != tags[1] { fail("lost duplicate") }
    return tags[0]
}
GI
portable_entry main
portable_contains '#define GI_WORD_AGGREGATES 1'
portable_contains ' = gi_overwrite('
portable_contains ', 2, GI_PACKED(3))'
equal '猫!猫猫' "$portable_bin" 猫

# A wide record still uses tagged fields in a closed executable.
awk 'BEGIN {
    printf "record Wide {"
    for (i = 0; i < 63; i++) printf "f%d: Int, ", i
    print "label: Text }"
    printf "fn main(x: Text) -> Text { rows = [Wide("
    for (i = 0; i < 63; i++) printf "%d, ", i
    print "x)] return rows[0].label }"
}' >"$portable_source"
portable_entry main
portable_contains ' = gi_sequence(GI_RECORD, 64);'
if grep -Fq '#define GI_WORD_AGGREGATES' "$portable_c"; then failed 'Wide record discarded tagged fields'; fi
equal 'wide' "$portable_bin" wide

cat >"$portable_source" <<'GI'
record Page { label: Text, n: Int }
fn change(p: Page, label: Text) -> Page { return Page(label, p.n + 1) }
fn change_again(base: Page, next_label: Text) -> Page { return Page(next_label, base.n + 1) }
fn main(label: Text) -> Text {
    var page = Page(label, 0)
    set page = change(page, page.label)
    other = change_again(page, label + "!")
    return page.label + text(page.n) + other.label + text(other.n)
}
GI
portable_entry main
portable_contains '#define g_change_again g_change'
equal '猫1猫!2' "$portable_bin" 猫
./hellfire emit "$portable_source" --target windows-x64 --library >"$portable_c"
portable_contains 'GiWord g_change_again('
portable_contains 'GiWord g_change('
xcrun clang -std=c11 -Wall -Wextra -Werror -pedantic -fsyntax-only "$portable_c"
passed

cat >"$portable_source" <<'GI'
fn decode(data: Text, slot: Int) -> Int {
    i = slot * 4
    return (byte_at(data, i) - 48) * 1000 + (byte_at(data, i + 1) - 48) * 100 + (byte_at(data, i + 2) - 48) * 10 + byte_at(data, i + 3) - 48
}
fn count_to(data: Text, key: Int) -> Int {
    var lo = 0
    var hi = byte_count(data) / 4
    while lo < hi {
        mid = (lo + hi) / 2
        if decode(data, mid) <= key { set lo = mid + 1 } else { set hi = mid }
    }
    return lo
}
fn main(data: Text, index: Int, search: Bool) -> Int {
    if search { return count_to(data, index) }
    return decode(data, index)
}
GI
portable_entry main
portable_contains 'return gi_packed('
portable_contains 'return gi_upper_bound('
equal 42 "$portable_bin" 12340042 1 false
equal -1111 "$portable_bin" //// 0 false
reject Overflow "$portable_bin" 1234 9223372036854775807 false
reject Bounds "$portable_bin" 1234 -1 false
reject Bounds "$portable_bin" 123400 1 false
equal 3 "$portable_bin" 0001000200020008 2 true
equal 0 "$portable_bin" 0001000200020008 0 true
equal 4 "$portable_bin" 0001000200020008xx 9 true

# Three bytes per decoded value, checked index arithmetic, and a raw-use fallback.
cat >"$portable_source" <<'GI'
fn value(slot: Int, data: Text) -> Int {
    i = slot * 4
    return (byte_at(data, i) - 48) * 32768 + (byte_at(data, i + 1) - 48) * 1024 + (byte_at(data, i + 2) - 48) * 32 + byte_at(data, i + 3) - 48
}
fn main(n: Int) -> Int {
GI
awk 'BEGIN {
    printf "    data = \""
    for (i = 0; i <= 256; i++) {
        v = 65536 + (i*i*251) % 65536
        printf "%c%c%c%c", 48+int(v/32768), 48+int(v/1024)%32, 48+int(v/32)%32, 48+v%32
    }
    print "\""
}' >>"$portable_source"
cat >>"$portable_source" <<'GI'
    if n == -2 { return value(1 / (n + 2), data) }
    return value(n, data)
}
GI
portable_entry main
portable_contains ' = gi_compact_at('
portable_contains ', 24);'
equal 77835 "$portable_bin" 7
equal 65536 "$portable_bin" 256
reject Bounds "$portable_bin" -1
reject Bounds "$portable_bin" 257
reject DivideByZero "$portable_bin" -2
reject Overflow "$portable_bin" 9223372036854775807
reject Overflow "$portable_bin" -9223372036854775808
sed 's/if n == -2/if n == -1 { return byte_count(data) } if n == -2/' "$portable_source" >"$portable_dir/mixed.hellfire"
cp "$portable_dir/mixed.hellfire" "$portable_source"
portable_entry main
if grep -q ' = gi_compact_at(' "$portable_c"; then failed 'Duplicated a live literal'; fi
equal 1028 "$portable_bin" -1
equal 77835 "$portable_bin" 7

# Preserve host evaluation order through linear, constant and nested lookups.
cat >"$portable_source" <<'GI'
host fn tap(n: Int) -> Int
host fn mark(n: Int) -> Int
fn wide(s: Text, n: Int) -> Int {
    i = n * 4
    return (byte_at(s, i) - 48) * 16777216 + (byte_at(s, i + 1) - 48) * 65536 + (byte_at(s, i + 2) - 48) * 256 + byte_at(s, i + 3) - 48
}
fn narrow(s: Text, n: Int) -> Int {
    i = n * 2
    return (byte_at(s, i) - 191) * 32 + byte_at(s, i + 1) - 191
}
fn decimal(s: Text, n: Int) -> Int {
    i = n * 4
    return (byte_at(s, i) - 48) * 1000 + (byte_at(s, i + 1) - 48) * 100 + (byte_at(s, i + 2) - 48) * 10 + byte_at(s, i + 3) - 48
}
fn probe(which: Int, n: Int) -> Int {
GI
awk 'BEGIN {
    printf "    a = \""
    for (i=0;i<64;i++) printf "00¿01ÿ02Ŀ03ſ"
    print "\""
    printf "    b = \""
    for (i=0;i<64;i++) printf "¿ÿĿſ"
    print "\""
    printf "    c = \""
    for (i=0;i<256;i++) printf "0000"
    print "\""
    printf "    d = \""
    for (i=0;i<256;i++) printf "%04d", 255-i
    print "\""
}' >>"$portable_source"
cat >>"$portable_source" <<'GI'
    if which == 0 { return wide(a, mark(tap(n) + 0)) }
    if which == 1 { return wide(c, mark(tap(n) + 0)) }
    return decimal(d, narrow(b, mark(tap(n) + 0)))
}
GI
./hellfire emit "$portable_source" --target windows-x64 --library --entry probe >"$portable_c"
equal 2 grep -c ' = gi_compact_at(' "$portable_c"
equal 4 grep -c '(void)gi_mul(' "$portable_c"
cat >"$portable_dir/index.c" <<'C'
#include "portable.h"
extern GiWord g_probe(GiWord which, GiWord n);
static GiWord order;
GiWord g_tap(GiWord n) { order = order * 10 + 1; return n; }
GiWord g_mark(GiWord n) { order = order * 10 + 2; return n; }
int main(void) {
    if (g_probe(0, 3) != 234895 || order != 12) return 1;
    if (g_probe(1, 7) != 0 || order != 1212) return 2;
    if (g_probe(2, 0) != 159 || order != 121212) return 3;
    return 0;
}
C
portable_compile "$portable_dir/index.c"
"$portable_bin" || failed 'Index evaluation order or decoded values changed'
passed

cat >"$portable_source" <<'GI'
fn selected(keys: List<Text>, rows: List<Int>, query: Text) -> List<Int> {
    var hits: List<Int> = []
    var i = 0
    while i < len(rows) {
        row = rows[i]
        if text_find(keys[row], query) >= 0 { set hits = append(hits, row) }
        set i = i + 1
    }
    return hits
}
fn main(query: Text, row: Int) -> Int {
    var keys: List<Text> = []
    var i = 0
    while i < 300 {
        set keys = append(keys, "0123456789ab0123456789ab0123456789abc" + text(i))
        set i = i + 1
    }
    hits = text_filter(keys, query)
    sparse = selected(keys, [row, 2, row], query)
    if len(sparse) == 0 { return len(hits) }
    return len(hits) * 10000 + len(sparse) * 1000 + sparse[0]
}
GI
portable_entry main
portable_contains 'return gi_filter_rows('
equal 3003005 "$portable_bin" abc 5
equal 3003005 "$portable_bin" '' 5
equal 12299 "$portable_bin" abc299 299
equal 0 "$portable_bin" abc300 1
reject Bounds "$portable_bin" '' 300

cat >"$portable_source" <<'GI'
fn located(q: Text, docs: List<Text>) -> List<Int> { return text_filter(docs, q) }
fn frequency(q: Text, docs: List<Text>) -> Int { return len(text_filter(docs, q)) }
fn subset(rows: List<Int>, q: Text, docs: List<Text>) -> List<Int> {
    var matches: List<Int> = []
    var i = 0
    while i < len(rows) {
        row = rows[i]
        if text_find(docs[row], q) >= 0 { set matches = append(matches, row) }
        set i = i + 1
    }
    return matches
}
fn main(q: Text, index: Int, mode: Int) -> Int {
    docs = ["red", "green", "blue"]
    rows = [index, 0, index]
    if mode == 1 { return len(located(slice(q, 0, index), docs)) }
    if mode == 2 { return len(subset(rows, q, docs)) + 1 / (index - 3) }
    return len(text_filter(docs, q)) * 1000 + len(located(q, docs)) * 100 + len(subset(rows, q, docs)) * 10 + frequency(q, docs)
}
GI
portable_entry main
portable_contains 'return gi_filter_count('
equal 4 grep -Fc ' = gi_filter_count(' "$portable_c"
equal 3333 "$portable_bin" e 1 0
equal 1121 "$portable_bin" ee 1 0
equal 3333 "$portable_bin" '' 1 0
equal 3 "$portable_bin" ee 1 1
reject Utf8Boundary "$portable_bin" é 1 1
reject Bounds "$portable_bin" '' 3 2

cat >"$portable_source" <<'GI'
fn main(query: Text, trigger: Int, index: Int) -> Int {
    keys = ["a", "ab", "abc"]
    var hits: List<Int> = []
    var i = index
    var side = 0
    while i < len(keys) {
        if text_find(keys[i], query) >= 0 {
            if trigger > 0 and 1 / (i - 1) > 0 { set side = 1 }
            set hits = append(hits, i)
        }
        set i = i + 1
    }
    return 100 * len(hits) + 10 * side + i
}
GI
portable_entry main
portable_contains ' = gi_filter_rows('
portable_contains ' == 0 && gi_byte_count('
equal 303 "$portable_bin" a 0 0
equal 113 "$portable_bin" abc 1 0
equal 103 "$portable_bin" a 0 2
reject DivideByZero "$portable_bin" a 1 0
reject Bounds "$portable_bin" a 0 -1

cat >"$portable_source" <<'GI'
fn progression(limit: Int) -> List<Int> {
    var result: List<Int> = []
    var i = 0
    while i < limit {
        set result = append(result, i)
        set i = i + 1
    }
    return result
}
fn main(limit: Int, initial: Int, flag: Int) -> Int {
    values = progression(limit)
    var hits: List<Int> = []
    var i = initial
    var side = 0
    while i < len(values) {
        if flag > 0 and i == 2 { set side = 1 }
        set hits = append(hits, i)
        set i = i + 1
    }
    return len(hits) * 100 + i * 10 + side
}
GI
portable_entry main
portable_contains 'return gi_range('
portable_contains ' = gi_range('
portable_contains ' = gi_byte_count(range);'
equal 0 "$portable_bin" -40 0 0
equal 550 "$portable_bin" 5 0 0
equal 551 "$portable_bin" 5 0 1
equal 451 "$portable_bin" 5 1 1

cat >"$portable_source" <<'GI'
fn main(value: Text, pos: Int, limit: Int, pending: Int, keep: Bool) -> Text {
    var result = ""
    if keep { set result = value }
    var i = pos
    var start = pending
    while i < limit {
        b = byte_at(value, i)
        if b < 128 {
            if b >= 65 and b <= 67 {
                if start < i { set result = result + slice(value, start, i) }
                set result = result + slice("abc", b - 65, b - 64)
                set start = i + 1
            }
            set i = i + 1
        } else {
            set i = i + 1
        }
    }
    return result + "|" + text(i) + "|" + text(start)
}
GI
portable_entry main
portable_contains ' = gi_translate('
equal '123456789012345ab-c_éXba|25|25' "$portable_bin" '123456789012345AB-C_éXBA' 0 25 0 false
equal 'A😀ZBCa😀Zbc|8|8' "$portable_bin" 'A😀ZBC' 0 8 0 true
equal 'a|3|1' "$portable_bin" AxyzC 0 3 0 false
equal '|16|0' "$portable_bin" 0123456789abcdef 0 16 0 false
equal 'ab|2|2' "$portable_bin" AB 0 2 8 false
reject Utf8Boundary "$portable_bin" éA 0 3 1 false
reject Bounds "$portable_bin" ABC -1 3 0 false
reject Bounds "$portable_bin" ABC 0 4 0 false

cat >"$portable_source" <<'GI'
fn decorate(a: Text) -> Text { first = a + "~" return first + "~" }
fn relabel(b: Text) -> Text { head = b + "~" return head + "~" }
fn different(x: Text) -> Text { head = x + "~" return head + "!" }
fn main(s: Text) -> Text { return decorate(s) + relabel(s) + different(s) }
GI
portable_entry main
portable_contains '#define g_relabel g_decorate'
equal 'x~~x~~x~!' "$portable_bin" x
equal 2 grep -Fc 'GiHeader h; unsigned char data[1]; } s' "$portable_c"

cat >"$portable_source" <<'GI'
record Packet { data: Text, size: Int }
host fn packet(name: Text) -> Packet
host fn mark(value: Text, n: Int) -> Text
fn wrap(name: Text) -> Packet {
    item = packet(name)
    return Packet(mark(item.data, 1) + mark("", 2) + mark("!", 3), item.size + 1)
}
fn hidden() -> Int { return 50 }
GI
cat >"$portable_dir/host.c" <<'C'
#include "portable.h"
#include <string.h>
extern GiWord g_wrap(GiWord name);
static int order;
GiWord g_mark(GiWord value, GiWord n) {
    order = 10 * order + (int)n;
    return value;
}
GiWord g_packet(GiWord name) {
    GiWord n = gi_count(name);
    return gi_append(gi_append(gi_empty(), name, 1), n, 0);
}
int main(void) {
    GiWord name = gi_string("a\0b", 3);
    GiWord item = g_wrap(name);
    gi_drop(name);
    GiWord data = gi_get(item, 0);
    int ok = order == 123 && gi_get(item, 1) == 4 && gi_count(data) == 4 && !memcmp(gi_utf8(data), "a\0b!", 4);
    gi_drop(item);
    return !ok;
}
C
reject MissingEntry ./hellfire emit "$portable_source" --target windows-x64 --entry packet --library
./hellfire emit "$portable_source" --target=windows-x64 --entry wrap --library >"$portable_c"
if grep -Fq 'g_hidden(' "$portable_c"; then failed 'Library exported an unreachable function'; fi
portable_compile "$portable_dir/host.c"
"$portable_bin" || failed 'Portable host value ownership or layout changed'
passed
./hellfire emit "$portable_source" --target windows-x64 >"$portable_c"
portable_contains 'GiWord g_hidden('
portable_compile "$portable_dir/host.c"
"$portable_bin" || failed 'Portable unselected library failed'
passed
printf 'PASS     Windows x64 C output, checked arithmetic, Unicode, COW, packed tables, filters and host ABI\n'
