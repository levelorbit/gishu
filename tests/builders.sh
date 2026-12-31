builders="$sandbox/builders"
mkdir "$builders"
cat >"$builders/edits.hellfire" <<'GI'
fn room(rows: List<Int>, n: Int) -> List<Int> { return reserve(rows, n) }

fn store(rows: List<Int>, pos: Int, val: Int) -> List<Int> {
    if pos < 0 { return rows }
    if pos < len(rows) { return put(rows, pos, val) }
    return append(rows, val)
}

fn accumulate(n: Int) -> Int {
    var rows: List<Int> = []
    set rows = room(rows, n)
    var i = 0
    while i < n {
        set rows = store(rows, i, 2 * i + 1)
        set i = i + 1
    }
    return len(rows) + rows[0] + rows[n - 1]
}

fn first(rows: List<Text>, item: Text) -> List<Text> { return put(rows, 0, item) }
fn alternate(rows: List<Text>, other: List<Text>, flag: Bool) -> List<Text> {
    if flag { return append(rows, other[0]) }
    return other
}

fn alias(n: Int) -> Bool {
    var rows = [text(n), text(n + 1)]
    old = rows
    set rows = first(rows, rows[1])
    if old[0] != text(n) or rows[0] != old[1] { return false }
    set rows = alternate(rows, old, false)
    return rows == old
}

fn numbered(n: Int) -> List<Int> {
    var rows: List<Int> = reserve([], n)
    var i = 0
    while i < n {
        set rows = append(rows, i)
        set i = i + 1
    }
    return rows
}

fn prior(n: Int, skip: Bool) -> Int {
    var rows: List<Int> = []
    var i = 0
    if skip { set i = 1 } else { set rows = append(rows, 19) }
    set rows = reserve(rows, n)
    while i < n {
        set rows = append(rows, i)
        set i = i + 1
    }
    return len(rows) * 10 + rows[0]
}

fn ordered(n: Int, d: Int) -> Int {
    return len(numbered(n)) + 1 / d
}

fn faults(n: Int, d: Int) -> Int {
    var rows = [8]
    set rows = store(rows, n + 1, 1 / d)
    return rows[0]
}

fn fragments(n: Int, part: Text) -> Int {
    var out = ""
    var i = 0
    while i < n {
        set out = out + ":" + part + text(i)
        set i = i + 1
    }
    return byte_count(out)
}
fn relay_fragment(value: Text, n: Int) -> Text {
    if n < 0 { return "" }
    return value
}
fn sampled_fragments(n: Int) -> Int {
    var out = "log"
    set out = out + ":" + text(n)
    var total = 0
    var i = 0
    while i < n {
        saved_prefix = out
        set out = out + " " + text(i)
        set total = total + byte_count(saved_prefix)
        relayed = relay_fragment(out, i)
        set out = out + ":" + text(i)
        set total = total + byte_count(relayed)
        set out = "log"
        set out = out + "," + text(i)
        set i = i + 1
    }
    return total + byte_count(out)
}
fn borrowed_fragment(parts: List<Text>, n: Int) -> Text {
    if n > 0 { return parts[0] }
    return parts[1]
}
fn grouped_fragments(n: Int) -> Text {
    var out = text(n)
    parts = [out, "猫"]
    while byte_count(out) == 1 {
        set out = out + (":" + borrowed_fragment(parts, n) + text(byte_count(out))) + out
    }
    return parts[0] + "/" + out
}
fn fragment_faults(n: Int) -> Text {
    var out = "log"
    while byte_count(out) == 3 {
        set out = out + text(1 / n) + text(9223372036854775807 + (n + 1))
    }
    return out
}

GI
# Exercise the last decimal mask bit and the fallback for even longer suffixes.
for width in 8 63 64; do
    awk -v width="$width" 'BEGIN {
        printf "fn chain_%d(n: Int) -> Text { var out = text(n) while byte_count(out) == 1 { set out = out + out", width
        for (i = 1; i < width; ++i) printf " + text(n + %d)", i
        print " } return out }"
    }' >>"$builders/edits.hellfire"
done
./hellfire emit "$builders/edits.hellfire" --library --entry accumulate >"$builders/loop.s"
for op in append put reserve; do
    grep -q "^bl _gi_$op$" "$builders/loop.s" || failed "Missing direct list $op"
done
if grep -Eq '(_g_|_go_)(room|store)|_gi_retain' "$builders/loop.s"; then failed "Cloning a list across its own edit"; fi
equal 771 ./hellfire call "$builders/edits.hellfire" accumulate 257
equal true ./hellfire call "$builders/edits.hellfire" alias 53
equal 31 ./hellfire call "$builders/edits.hellfire" prior 4 true
equal 69 ./hellfire call "$builders/edits.hellfire" prior 4 false
reject Bounds ./hellfire call "$builders/edits.hellfire" ordered -1 0
reject Overflow ./hellfire call "$builders/edits.hellfire" ordered 9223372036854775807 0
reject DivideByZero ./hellfire call "$builders/edits.hellfire" ordered 0 0
equal 8 ./hellfire call "$builders/edits.hellfire" faults -2 1
reject DivideByZero ./hellfire call "$builders/edits.hellfire" faults -2 0
reject Overflow ./hellfire call "$builders/edits.hellfire" faults 9223372036854775807 0
./hellfire emit "$builders/edits.hellfire" --library --entry fragments >"$builders/fragments.s"
grep -q '^bl _gi_add_text$' "$builders/fragments.s" || failed "Lost the owned text builder in a chain"
if grep -q '^bl _gi_concat$' "$builders/fragments.s"; then failed "Rebuilt the full prefix during append"; fi
grep -q '^bl _gi_add_int$' "$builders/fragments.s" || failed "Allocated a decimal suffix"
./hellfire emit "$builders/edits.hellfire" --library --entry sampled_fragments >"$builders/sampled.s"
if grep -q '^bl _gi_add_text$' "$builders/sampled.s"; then failed "Grew a fresh or snapshotted prefix"; fi
equal 29 ./hellfire call "$builders/edits.hellfire" sampled_fragments 2
equal 31658 ./hellfire call "$builders/edits.hellfire" fragments 4096 猫
equal '7/7:717' ./hellfire call "$builders/edits.hellfire" grouped_fragments 7
equal '0/0:猫10' ./hellfire call "$builders/edits.hellfire" grouped_fragments 0
for width in 8 63 64; do
    expected=$(awk -v width="$width" 'BEGIN { printf "00"; for (i = 1; i < width; ++i) printf "%d", i }')
    equal "$expected" ./hellfire call "$builders/edits.hellfire" "chain_$width" 0
done
reject DivideByZero ./hellfire call "$builders/edits.hellfire" fragment_faults 0
reject Overflow ./hellfire call "$builders/edits.hellfire" fragment_faults 1
cat >>"$builders/edits.hellfire" <<'GI'
host fn mint(n: Int) -> Text
fn optional(rows: List<Text>, item: Text, enabled: Bool) -> List<Text> {
    if enabled { return append(rows, item) }
    return rows
}
fn temporary(enabled: Bool) -> Int {
    var rows: List<Text> = []
    set rows = optional(rows, mint(123), enabled)
    return len(rows)
}
host fn keep(rows: List<Int>) -> Int
fn snapshot(n: Int) -> Int {
    var rows = [n]
    set rows = store(rows, -1, keep(rows))
    set rows = store(rows, 0, keep(rows))
    return rows[0]
}
fn text_snapshot(n: Int) -> Bool {
    var out = text(n)
    old = out
    while byte_count(out) == 1 {
        set out = out + text(keep([byte_count(out)])) + text(keep([byte_count(out) + 1])) + out
    }
    return old == "7" and out == "741427"
}
GI
./hellfire build "$builders/edits.hellfire" --library -o "$builders/edits.o" >/dev/null
cat >"$builders/keep.c" <<'C'
#include <assert.h>
#include <stdint.h>
typedef int64_t *List;
extern int64_t g_snapshot(int64_t);
extern int64_t g_text_snapshot(int64_t);
extern List g_numbered(int64_t);
extern List g_store(List, int64_t, int64_t);
extern void gi_drop(List);
extern List gi_text_int(int64_t), gi_retain(List);
extern int64_t g_temporary(int64_t);
static List keep_text;
List g_mint(int64_t n) {
    keep_text = gi_text_int(n);
    return gi_retain(keep_text);
}
static List saved[2];
static int calls;
int64_t g_keep(List rows) {
    assert(calls < 2);
    saved[calls++] = rows;
    return 40 + calls;
}
int main(void) {
    for (int n = 0; n <= 9; ++n) {
        List rows = g_numbered(n);
        assert(rows[2] == n && rows[3] == (n && n < 4 ? 4 : n));
        for (int j = 0; j < n; ++j) assert(rows[4 + j] == j);
        gi_drop(rows);
    }
    for (int enabled = 0; enabled < 2; ++enabled) {
        keep_text = 0;
        assert(g_temporary(enabled) == enabled);
        assert(keep_text && keep_text[0] == 1);
        gi_drop(keep_text);
    }
    assert(g_snapshot(7) == 42 && calls == 2);
    assert(saved[0] == saved[1] && saved[0][0] == 2 && saved[0][4] == 7);
    gi_drop(saved[0]);
    List updated = g_store(saved[1], 0, 99);
    assert(updated[4] == 99 && saved[1][0] == 1 && saved[1][4] == 7);
    gi_drop(updated);
    gi_drop(saved[1]);
    calls = 0;
    assert(g_text_snapshot(7) && calls == 2);
    assert(saved[0][4] == 1 && saved[1][4] == 2);
    gi_drop(saved[0]);
    gi_drop(saved[1]);
}
C
printf '%s\n' _gi_reserved_range _gi_drop _gi_range >"$builders/order"
xcrun clang -Os -Wl,-dead_strip,-order_file,"$builders/order" "$builders/keep.c" "$builders/edits.o" "$cached/host.o" "$cached/values.o" -o "$builders/keep"
equal '' "$builders/keep"

cat >"$builders/forward.hellfire" <<'GI'
fn push(rows: List<Int>, value: Int) -> List<Int> { return append(rows, value) }
fn shift(rows: List<Int>, value: Int) -> List<Int> { return append(rows, value + 1) }

fn natural(n: Int) -> List<Int> {
    var rows: List<Int> = []
    var i = 0
    while i < n {
        set rows = push(rows, i)
        set i = i + 1
    }
    return rows
}

fn observed(n: Int) -> Bool {
    var rows: List<Int> = []
    set rows = reserve(rows, n)
    old = rows
    var i = 0
    while i < n {
        set rows = push(rows, i)
        set i = i + 1
    }
    return len(old) == 0 and len(rows) == i
}

fn verify(n: Int) -> Bool {
    var same: List<Int> = []
    while len(same) < n { set same = push(same, 5) }
    var shifted: List<Int> = []
    var i = 0
    while i < n {
        set shifted = shift(shifted, i)
        set i = i + 1
    }
    var reserved: List<Int> = []
    set reserved = reserve(reserved, n)
    var j = 0
    while j < n {
        set reserved = push(reserved, j)
        set j = j + 1
    }
    if len(shifted) != n or len(same) != n or reserved != natural(n) { return false }
    if not observed(n) { return false }
    if n == 0 { return true }
    return shifted[0] == 1 and shifted[n - 1] == n and same[n - 1] == 5 and reserved[n - 1] == n - 1
}
GI
./hellfire emit "$builders/forward.hellfire" --library >"$builders/forward.s"
for op in range fill reserve reserved_range; do
    grep -Eq "^(b|bl) _gi_$op$" "$builders/forward.s" || failed "Missing $op for forwarding helper"
done
if [ "$(grep -Ec '^(b|bl) _gi_range$' "$builders/forward.s")" != 1 ]; then failed 'Discarded or duplicated reserved storage'; fi
xcrun clang -c "$builders/forward.s" -o "$builders/forward.o"
xcrun nm -gU "$builders/forward.o" >"$builders/exports"
for name in push shift; do
    grep -Eq " T _g_${name}$" "$builders/exports" || failed "Missing public $name helper"
done
if grep -Eq ' _g[bo]_(push|shift)$' "$builders/exports"; then failed 'Exported a private list helper'; fi
equal true ./hellfire call "$builders/forward.hellfire" verify 17
reject Bounds ./hellfire call "$builders/forward.hellfire" verify -1
./hellfire emit "$builders/forward.hellfire" --target windows-x64 --entry verify >"$builders/forward.c"
xcrun clang -Os -std=c11 -Wall -Wextra -Werror -pedantic -I "$root/runtime" "$builders/forward.c" -licucore -o "$builders/forward"
equal true "$builders/forward" 0
equal true "$builders/forward" 17
reject Bounds "$builders/forward" -1

cat >"$builders/nested.hellfire" <<'GI'
fn push(rows: List<Int>, value: Int) -> List<Int> { return append(rows, value) }

fn nested(n: Int) -> Int {
    var rows: List<Int> = []
    var i = 0
    while i < n {
        set rows = push(append(rows, i), len(rows))
        set i = i + 1
    }
    set rows = put(put(rows, 0, 9), 1, rows[0])
    return rows[0] + rows[1] + rows[len(rows) - 1]
}

fn main(n: Int) -> Bool {
    var words = [text(n)]
    saved = words
    set words = append(append(words, "next"), words[0])
    set words = append(put(words, 0, "new"), words[0])
    if words != ["new", "next", text(n), text(n)] or saved != [text(n)] { return false }
    var empty: List<Int> = []
    if n == 0 { set empty = append(append(empty, 1), empty[0]) }
    if n == 1 { set empty = append(put(empty, 0, 8 / len(empty)), empty[0]) }
    if n == 2 { set empty = push(push(append(empty, 1), 9223372036854775807 + n), empty[0]) }
    if n == 3 { set empty = append(put(empty, 0, 2), 8 / len(empty)) }
    if n == 4 { set empty = append(append(empty, 1), empty[9223372036854775807]) }
    return nested(n) == n * 2 + 7
}
GI
./hellfire emit "$builders/nested.hellfire" --entry nested >"$builders/nested.s"
if grep -q '^bl _gi_retain$' "$builders/nested.s"; then failed 'Copied a chain of independent edits'; fi
./hellfire build "$builders/nested.hellfire" -o "$builders/chain"
./hellfire emit "$builders/nested.hellfire" --target windows-x64 --entry main >"$builders/nested.c"
xcrun clang -Os -std=c11 -Wall -Wextra -Werror -pedantic "$builders/nested.c" -licucore -o "$builders/portable-chain"
for binary in "$builders/chain" "$builders/portable-chain"; do
    equal true "$binary" 5
    equal true "$binary" 2049
    reject Bounds "$binary" 0
    reject DivideByZero "$binary" 1
    reject Overflow "$binary" 2
    reject Bounds "$binary" 3
    reject Bounds "$binary" 4
done

# The empty list passed to count must stay empty when the next initializer
# and loop become a range. A nonpositive bound leaves the counter at zero.
cat >"$builders/independent-range.hellfire" <<'GI'
fn count(xs: List<Int>) -> Int { return len(xs) }
fn main(n: Int) -> Int {
    previous: List<Int> = []
    var rows: List<Int> = []
    var i = 0
    while i < n {
        set rows = append(rows, i)
        set i = 1 + i
    }
    return count(previous) * 100 + len(rows) + i
}
GI
./hellfire build "$builders/independent-range.hellfire" -o "$builders/independent-range"
./hellfire emit "$builders/independent-range.hellfire" --target windows-x64 --entry main >"$builders/independent-range.c"
xcrun clang -Os -std=c11 -Wall -Wextra -Werror -pedantic "$builders/independent-range.c" -licucore -o "$builders/portable-range"
for binary in "$builders/independent-range" "$builders/portable-range"; do
    equal 0 "$binary" -9223372036854775808
    equal 0 "$binary" 0
    equal 14 "$binary" 7
    equal 258 "$binary" 129
done

owned="$sandbox/owned"
mkdir "$owned"
cat >"$owned/nested.hellfire" <<'GI'
record Reading { value: Int, title: Text }
record Sample { previous: Reading, current: Reading }

fn shift(r: Reading, delta: Int) -> Reading {
    if delta == 0 { return r }
    return Reading(r.value + delta, r.title)
}
fn update(s: Sample, delta: Int) -> Sample {
    return Sample(s.previous, shift(s.current, delta))
}
fn twice(r: Reading, delta: Int) -> Reading {
    return shift(shift(r, delta), 1)
}
fn after(r: Reading) -> Reading {
    return shift(shift(r, 2), r.value)
}
fn title(r: Reading, text_value: Text) -> Reading {
    return Reading(r.value, text_value)
}
fn late(r: Reading) -> Reading {
    saved = r.title
    return title(title(r, "changed"), saved)
}
fn verify(n: Int) -> Bool {
    initial = Reading(n, "σ" + text(n))
    var s = Sample(initial, initial)
    set s = update(s, 1)
    old = s
    set s = update(s, 2)
    set s = update(s, 0)
    value = twice(s.current, n)
    if old.current.value != n + 1 or old.previous != initial { return false }
    if s.current.value != n + 3 or s.previous != initial { return false }
    if late(value).title != initial.title { return false }
    return after(value).value == 4 * n + 10
}
fn checked(r: Reading, delta: Int) -> Reading {
    return Reading(1 / delta, r.title)
}
fn faults(n: Int) -> Int {
    r = Reading(n,"a")
    return checked(shift(r, 1), 0).value
}
GI
./hellfire emit "$owned/nested.hellfire" --library --entry verify >"$owned/all.s"
sed -n '/^_go_update:/,/^ret$/p' "$owned/all.s" >"$owned/update.s"
sed -n '/^_go_twice:/,/^ret$/p' "$owned/all.s" >"$owned/chain.s"
grep -q '^bl _go_shift$' "$owned/update.s" || failed "Nested field was copied into its own update"
grep -q '^bl _go_shift$' "$owned/chain.s" || failed "Missing consuming helper in chained update"
if grep -q '^bl _g_shift$' "$owned/chain.s"; then failed "Chained update retained its input"; fi
equal true ./hellfire call "$owned/nested.hellfire" verify 17
reject Overflow ./hellfire call "$owned/nested.hellfire" faults 9223372036854775807
reject DivideByZero ./hellfire call "$owned/nested.hellfire" faults 0
