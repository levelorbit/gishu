storage="$sandbox/storage"
mkdir "$storage"

cat >"$storage/read.hellfire" <<'GI'
fn compiled_at(xs: List<Int>, pos: Int) -> Int { return xs[pos] }
fn changed_at(xs: List<Int>, previous: List<Int>, pos: Int) -> Int {
    if xs == previous { return 0 }
    return xs[pos]
}
fn compiled_total(xs: List<Int>) -> Int {
    var i = 0
    var acc = 0
    while i < len(xs) { set acc = acc + xs[i] set i = i + 1 }
    return acc
}
GI
./hellfire emit "$storage/read.hellfire" --library --entry changed_at >"$storage/framed.s"
grep -q '^bl _gi_tree_value$' "$storage/framed.s" || failed 'Missing framed tree read'
if grep -q '^mov x9, x30$' "$storage/framed.s"; then failed 'Saved the link register twice'; fi
passed
./hellfire build "$storage/read.hellfire" --library -o "$storage/read.o" >/dev/null
xcrun clang -O2 -Wall -Wextra -Werror -Wl,-dead_strip tests/tree.c "$storage/read.o" "$cached/values.o" "$cached/host.o" -o "$storage/tree"
equal '' "$storage/tree"
# The linker may move either reader and strip the unused meter stop routine.
printf '%s\n' _gi_tree_value _gi_drop _gi_tree_block >"$storage/order"
xcrun clang -O2 -Wl,-dead_strip,-order_file,"$storage/order" tests/tree.c "$storage/read.o" "$cached/values.o" "$cached/host.o" -o "$storage/reordered"
equal '' "$storage/reordered"
cat >"$storage/meter.c" <<'C'
extern void gi_count_start(void);
long g_os_meter_start(void) { return 0; }
int main(void) { gi_count_start(); return 2; }
C
xcrun clang -Os -Wl,-dead_strip "$storage/meter.c" "$cached/account.o" -o "$storage/meter"
status=0
"$storage/meter" || status=$?
[ "$status" -eq 1 ] || failed "Failed meter initialization exited with $status"
passed

xcrun clang -O2 -Wall -Wextra -Werror -pedantic -std=c11 -DNATIVE -Wl,-dead_strip tests/shared.c "$cached/values.o" "$cached/host.o" -o "$storage/shared"
equal '' "$storage/shared"
xcrun clang -O2 -Wall -Wextra -Werror -pedantic -std=c11 tests/shared.c -o "$storage/shared-portable"
equal '' "$storage/shared-portable"

# A foreign caller can supply a real, allocated empty tagged list. Converting
# the immortal empty sentinel must not discard a real owner's reference.
cat >"$storage/append.hellfire" <<'GI'
fn extend(xs: List<Int>, value: Int) -> List<Int> { return append(xs, value) }
fn grow(xs: List<Int>, n: Int) -> List<Int> { return reserve(xs, n) }
GI
./hellfire build "$storage/append.hellfire" --library -o "$storage/append.o" >/dev/null
cat >"$storage/append.c" <<'C'
#include <assert.h>
#include <stdint.h>

typedef int64_t *List;
extern List gi_empty(void), gi_tagged(int64_t), g_extend(List, int64_t), g_grow(List, int64_t);
extern List gi_append(List, int64_t, int64_t);
extern void gi_drop(List);

int main(void) {
    List empty = gi_tagged(4);
    List a = g_extend(empty, INT64_MIN);
    assert(empty[0] == 1 && empty[2] == 0 && a[2] == 1 && a[4] == INT64_MIN);
    List b = g_grow(empty, 8);
    assert(empty[0] == 1 && empty[2] == 0 && b[2] == 0 && b[3] >= 8);
    gi_drop(a);
    gi_drop(b);
    List tagged = gi_append(empty, INT64_MAX, 2);
    assert(tagged == empty && tagged[1] == 1 && tagged[4] == INT64_MAX && tagged[5] == 0);
    gi_drop(tagged);

    List packed = g_grow(gi_empty(), 4);
    assert(gi_append(packed, 17, 2) == packed);
    assert(gi_append(packed, -4, 2) == packed);
    List copy = g_extend(packed, 23);
    assert(packed[2] == 2 && packed[4] == 17 && packed[5] == -4);
    assert(copy != packed && copy[2] == 3 && copy[6] == 23);
    gi_drop(copy);
    gi_drop(packed);
}
C
xcrun clang -O2 -Wall -Wextra -Werror -Wl,-dead_strip "$storage/append.c" "$storage/append.o" "$cached/values.o" "$cached/host.o" -o "$storage/append"
equal '' "$storage/append"

cat >"$storage/export.hellfire" <<'GI'
record Pair { x: Int, y: Int }
fn exported(x: Int) -> Pair { return Pair(x, x + 1) }
fn local(x: Int) -> Int { return exported(x).x }
GI
expect_status 0 _gi_pack_fields ./hellfire explain "$storage/export.hellfire" --library --entry exported --why exported --json
json_value resources.direct_sites 1
expect_status 0 _gi_pack_record8 ./hellfire explain "$storage/export.hellfire" --library --entry local --why exported --json
expect_status 0 _gi_pack_fields ./hellfire explain "$storage/export.hellfire" --library --why exported --json
cat >"$storage/fields.c" <<'C'
#include <stdint.h>
#include <stdio.h>
#include <string.h>
extern uint64_t *g_fields(int64_t);
extern void gi_drop(void *);
int main(void) {
    for (int n = 1; n <= 2000; ++n) {
        uint64_t *p = g_fields(n);
        if (p[0] != 1 || p[1] != 1 || p[2] != WIDTH || p[3] != WIDTH) return 1;
        for (int i = 0; i < WIDTH; ++i) {
            uint64_t v = p[4 + i * 2];
            if (p[5 + i * 2] != (uint64_t)(i % 3 != 1)) return 2;
            if (i % 3 == 1) {
                if (v != (uint64_t)(n + i)) return 3;
            } else {
                const uint64_t *s = (const uint64_t *)(uintptr_t)v;
                char want[32];
                int size = snprintf(want, sizeof want, "%d", n + i);
                if (s[2] != (uint64_t)size || memcmp(s + 4, want, s[2])) return 4;
            }
        }
        gi_drop(p);
    }
    puts("match");
}
C
for width in 1 4 63 64; do
    awk -v n="$width" 'BEGIN {
        printf "record Fields { "
        for (i = 0; i < n; ++i) printf "%sx%d: %s", (i ? ", " : ""), i, (i%3==1 ? "Int" : "Text")
        printf " }\nfn fields(n: Int) -> Fields { return Fields("
        for (i = 0; i < n; ++i) printf "%s%s(n+%d)", (i ? ", " : ""), (i%3==1 ? "" : "text"), i
        print ") }"
    }' >"$storage/fields.hellfire"
    ./hellfire build "$storage/fields.hellfire" --library --entry fields -o "$storage/fields.o" >/dev/null
    xcrun clang -O2 -Wall -Wextra -Werror -DWIDTH="$width" -Wl,-dead_strip "$storage/fields.c" "$storage/fields.o" "$cached/host.o" "$cached/values.o" -o "$storage/fields"
    equal match "$storage/fields"
done

cat >"$storage/update.hellfire" <<'GI'
record Cursor { index: Int, label: Text }
record View { head: Text, cursor: Cursor, tail: List<Text> }
fn place(v: View, p: Cursor) -> View {
    return View(v.head, p, v.tail)
}
fn advance(v: View, n: Int) -> View {
    if n == 0 { return v }
    return place(v, Cursor(v.cursor.index + n, v.cursor.label + text(n)))
}
fn relay(v: View, amount: Int) -> View {
    return advance(v, amount)
}
fn main() -> Text {
    var v = View("H", Cursor(5, "a"), ["T"])
    snapshot = v
    set v = relay(v, 3)
    held = v.cursor
    set v = relay(v, 0)
    set v = relay(v, 1)
    set v = View(v.head + "!", Cursor(2, v.cursor.label), [v.tail[0] + "!"])
    return snapshot.cursor.label + ":" + text(held.index) + held.label + ":" + v.head + v.cursor.label + v.tail[0]
}
GI
equal 'a:8a3:H!a31T!' ./hellfire run "$storage/update.hellfire"
program 'a!a' 'record Item { label: Text, parents: List<Item> }
fn wrap(v: Item) -> Item { return Item(v.label + "!", [v]) }
fn main() -> Text {
    var x = Item("a", [])
    set x = wrap(x)
    return x.label + x.parents[0].label
}'
program 'old:41,new:42' 'record Cell { label: Text, num: Int }
fn copy(c: Cell, backup: Cell) -> Cell { return Cell("new", backup.num + 1) }
fn main() -> Text {
    var current = Cell("old", 41)
    saved = current
    set current = copy(current, current)
    return saved.label + ":" + text(saved.num) + "," + current.label + ":" + text(current.num)
}'
cat >"$storage/many.hellfire" <<'GI'
record Row { i: Int, title: Text, flags: List<Bool> }
fn rows(n: Int) -> List<Row> {
    var result: List<Row> = reserve([], n)
    var i = 0
    while i < n {
        set result = append(result, Row(i, text(i), [i % 2 == 0, true]))
        set i = i + 1
    }
    return result
}
fn escape(n: Int) -> Row {
    values = rows(n)
    return values[n - 1]
}
fn rename(r: Row, label: Text) -> Row {
    return Row(r.i, label, r.flags)
}
fn main(n: Int) -> Bool {
    var all = rows(n)
    before = all
    last = escape(n)
    var copy = all[n - 1]
    set copy = rename(copy, "alias")
    set all = put(all, n - 1, copy)
    set all = append(all, Row(n, "last", [false, true]))
    var other = escape(n)
    set other = Row(n, text(n), [false])
    return last == before[n - 1] and last == Row(n - 1, text(n - 1), [(n - 1) % 2 == 0, true]) and all[n - 1].title == "alias" and other.i == n and other.title == text(n) and all[n].flags[1] and len(before) == n
}
GI
./hellfire build "$storage/many.hellfire" -o "$storage/many"
for n in 1 4 5 8 9 32 65 127 129 512 513 16385; do
    equal true "$storage/many" "$n"
done

# Mixed lists can retain or transfer a row from a full group. Keep both
# builds within 80 bytes per row and preserve batching in a fresh run.
cat >"$storage/groups.hellfire" <<'GI'
record Pair { x: Int, y: Int }

fn main(n: Int, period: Int, move: Bool) -> Bool {
    var prior: List<Pair> = reserve([], n)
    var rows: List<Pair> = reserve([], n)
    var i = 0
    while i < n {
        set prior = append(prior, Pair(i, -i))
        set i = i + 1
    }
    empty = Pair(-1, 0)
    set i = 0
    while i < n {
        if period > 0 and i % period == 0 {
            set rows = append(rows, prior[i])
            if move { set prior = put(prior, i, empty) }
        } else {
            set rows = append(rows, Pair(i, i + 1))
        }
        set i = i + 1
    }
    set i = 0
    while i < n {
        kept = period > 0 and i % period == 0
        if rows[i].x != i or (rows[i].y == -i) != kept or (prior[i].x == -1) != (kept and move) {
            return false
        }
        set i = i + 1
    }
    return true
}
GI
for builder_inputs in 0,false 2,false 2,true 3,false 64,false; do
    equal true ./hellfire run "$storage/groups.hellfire" 1024 "${builder_inputs%,*}" "${builder_inputs#*,}"
    expect_status 0 MEASURED ./hellfire optimize "$storage/groups.hellfire" --inputs "1024,$builder_inputs" --json
    builder_bytes=$(/usr/bin/plutil -extract candidates.0.requested_bytes raw -o - "$sandbox/report.json")
    builder_calls=$(/usr/bin/plutil -extract candidates.0.allocations raw -o - "$sandbox/report.json")
    [ "$builder_bytes" -le 163840 ] || failed "Record lists requested $builder_bytes bytes for $builder_inputs"
    [ "$builder_calls" -le 64 ] || failed "Record lists took $builder_calls allocations for $builder_inputs"
    passed
done

cat >"$storage/edits.hellfire" <<'GI'
fn revised(xs: List<Int>, i: Int, x: Int) -> List<Int> { return put(xs, i, x) }
fn plain(n: Int) -> Int { return n }
fn main(n: Int) -> Bool {
    var xs: List<Int> = reserve([], n)
    var i = 0
    while i < n { set xs = append(xs, i) set i = i + 1 }
    snap = xs
    set xs = revised(xs, 113, 42)
    middle = xs
    set xs = revised(xs, n - 1, -9223372036854775807 - 1)
    set xs = reserve(xs, n + 5000)
    set xs = append(xs, 9223372036854775807)
    return snap[113] == 113 and xs[113] == 42 and middle[n - 1] == n - 1 and xs[n - 1] == -9223372036854775807 - 1 and xs[n] == 9223372036854775807
}
GI
equal true ./hellfire run "$storage/edits.hellfire" 2048
expect_status 0 '"regressions_observed":0' ./hellfire optimize "$storage/edits.hellfire" --arg n=2047..2049 --inputs 2048 --json
for width in chunks64 chunks512; do
    grep -Fq "\"backend\":\"$width\"" "$sandbox/report.json" || failed "Missing $width trial"
    ./hellfire build "$storage/edits.hellfire" --variant "$width" -o "$storage/$width" >/dev/null
    for n in 511 512 2049 16385 262145; do equal true "$storage/$width" "$n"; done
    reject Bounds "$storage/$width" 0
done
expect_status 0 MEASURED ./hellfire optimize "$storage/edits.hellfire" --entry plain --arg n=1 --json
if grep -q '"backend":"chunks' "$sandbox/report.json"; then failed "Unreachable put triggered layout trials"; fi
reject 'linked into an ARM64 executable' ./hellfire emit "$storage/edits.hellfire" --variant chunks64
reject 'linked into an ARM64 executable' ./hellfire build "$storage/edits.hellfire" --variant chunks512 --target windows-x64
cat >"$storage/local.hellfire" <<'GI'
record Note { items: List<Text> }
fn saved(s: Text) -> Note { return Note([s, "!"]) }
fn echo(s: Text) -> Text { return saved(slice(s, 0, byte_count(s))).items[0] }
fn length(s: Text) -> Int { return byte_count(s) }
fn label(s: Text) -> Text { return echo("[" + s + "]") }
fn total(s: Text) -> Int { return length(text(-9223372036854775807 - 1) + s + "🌟") }
fn nested(s: Text) -> Text {
    before = label(s)
    tmp = echo(echo("(" + s + ")") + ":" + s)
    return before + "/" + tmp + "/" + text(total(s))
}
fn main(s: Text, n: Int) -> Text {
    if n < 0 { return echo(slice(s, 0, 1) + s + text(1 / (n + 1))) }
    return nested(s)
}
GI
./hellfire emit "$storage/local.hellfire" main >"$storage/local.s"
for name in concat_local end_local_text end_local; do
    grep -q "^bl _gi_$name\$" "$storage/local.s" || failed "Local text lowering missed $name"
    passed
done
./hellfire build "$storage/local.hellfire" -o "$storage/local" >/dev/null
for n in 0 1 4 7 8 15 16 31 32 199 200 201 219 220 221 222 223 224 225 4096; do
    s=$(awk -v n="$n" 'BEGIN { for (i = 0; i < n; ++i) printf "%c", 97 + i % 26 }')
    equal "[$s]/($s):$s/$((n + 24))" "$storage/local" "$s" 0
done
equal '[ø🌙]/(ø🌙):ø🌙/30' "$storage/local" ø🌙 1
reject Utf8Boundary "$storage/local" 猫 -1
reject DivideByZero "$storage/local" x -1
cat >"$storage/retain.hellfire" <<'GI'
host fn hold(x: Text) -> Int
record Captured { name: Text }
fn escape_to_host(s: Text) -> Int { return hold(s) }
fn capture(s: Text) -> Captured { return Captured(s) }
fn indirect(s: Text) -> Int { return escape_to_host(s) }
fn external(s: Text) -> Captured {
    effect = indirect("*" + s + "*")
    return capture(s + text(effect) + s)
}
GI
./hellfire emit "$storage/retain.hellfire" --library --entry external >"$storage/retain.s"
if grep -q 'bl _gi_concat_local' "$storage/retain.s"; then failed 'Local text escaped through a host or aggregate'; fi
passed

cat >"$storage/fragments.hellfire" <<'GI'
fn main() -> Bool {
    var n = 0
    while n <= 130 {
        acc = text_repeat("x", n)
        decimal = text(n)
        joined = text(n) + acc + "-" + text(-n) + "🌕" + acc + "" + text(-9223372036854775807 - 1)
        if joined != text_join([decimal, acc, "-", text(-n), "🌕", acc, "", "-9223372036854775808"], "") { return false }
        set n = n + 1
    }
    return true
}
GI
./hellfire emit "$storage/fragments.hellfire" --entry main >"$storage/fragments.s"
grep -q 'bl _gi_concat' "$storage/fragments.s" || failed 'Mixed decimal concatenation was not fused'
equal true ./hellfire run "$storage/fragments.hellfire"

invalid TypeMismatch 'fn main() -> Int { return len(reserve(4, 2)) }'
invalid UnknownElementType 'fn main() -> Int { xs = reserve([], 2) return len(xs) }'
printf '%s\n' 'fn main() -> Int { xs: List<Text> = reserve([], -1) return len(xs) }' >"$storage/fault.hellfire"
reject Bounds ./hellfire run "$storage/fault.hellfire"

cat >"$storage/search.hellfire" <<'GI'
fn reference(s: Text, part: Text) -> Int {
    var pos = 0
    while pos + byte_count(part) <= byte_count(s) {
        var index = 0
        while index < byte_count(part) and byte_at(s, pos + index) == byte_at(part, index) {
            set index = index + 1
        }
        if index == byte_count(part) { return pos }
        set pos = pos + 1
    }
    return -1
}
fn main() -> Bool {
    var n = 0
    while n < 100 {
        value = text_repeat("a", n) + "b" + text_repeat("aa", n) + "🍎猫"
        var k = 0
        while k <= 41 {
            hit = text_repeat("a", k) + "b"
            miss = "ac" + text_repeat("a", k) + "a"
            if text_find(value, hit) != reference(value, hit) or text_find(value, miss) != reference(value, miss) { return false }
            set k = k + 1
        }
        if text_find(value, "🍎猫") != 3 * n + 1 or text_find_from(value, "", byte_count(value)) != byte_count(value) { return false }
        set n = n + 1
    }
    return text_matches_at("abc", "", 3) and not text_matches_at("abc", "", -1) and not text_matches_at("abc", "b", 3)
}
GI
equal true ./hellfire run "$storage/search.hellfire"
program 'i̇ος|STRASSE|✓' 'fn main() -> Text { return text_lower("İΟΣ") + "|" + text_upper("Straße") + "|" + text_trim("　 ✓ ") }'
program 'abcABCABCABCABCABCABCABCABCABCABCABCABCABCABCABCABC' 'fn main() -> Text { return text_lower("ABC") + text_upper(text_repeat("abc", 16)) }'
program true 'fn main() -> Bool {
    var a = "hello" + "!"
    snapshot = a
    set a = a + slice(a, 0, 5)
    set a = a + text(-9223372036854775807 - 1)
    return snapshot == "hello!" and a == "hello!hello-9223372036854775808" and len(text(1234)) == 4 and len("ab" + "cd" + "🍎") == 5
}'
program 'a-9223372036854775808b0c9223372036854775807d' 'fn main() -> Text {
    return "a" + text(-9223372036854775807 - 1) + "b" + text(0) + "c" + text(9223372036854775807) + "d"
}'
program 'one|two|three' 'fn main() -> Text { return text_join(["one", "two", "three"], "|") }'
program true 'fn main() -> Bool {
    return text_join([], "-") == "" and text_repeat("hello", 0) == "" and text_find("a", "") == 0 and text_trim(" 　") == ""
}'
printf '%s\n' 'fn main() -> Text { return replace_all("🍎aaa🍎", "aa", "梨") }' >"$storage/replace.hellfire"
equal '🍎梨a🍎' ./hellfire run --std "$storage/replace.hellfire"
printf '%s\n' 'fn main() -> Text { var a = "!" set a = a + slice("猫", 1, 3) return a }' >"$storage/fault.hellfire"
reject Utf8Boundary ./hellfire run "$storage/fault.hellfire"
printf '%s\n' 'fn main(offset: Int) -> Int { return text_find_from("猫", "x", offset) }' >"$storage/fault.hellfire"
reject Utf8Boundary ./hellfire run "$storage/fault.hellfire" 1
reject Bounds ./hellfire run "$storage/fault.hellfire" -1
reject Bounds ./hellfire run "$storage/fault.hellfire" 4
printf '%s\n' 'fn main(count: Int) -> Text { return text_repeat("hello", count) }' >"$storage/fault.hellfire"
reject Bounds ./hellfire run "$storage/fault.hellfire" -1
reject Overflow ./hellfire run "$storage/fault.hellfire" 9223372036854775807
printf '%s\n' 'fn main() -> Text { return "a" + text(1 / 0) + text(9223372036854775807 + 1) }' >"$storage/fault.hellfire"
reject DivideByZero ./hellfire run "$storage/fault.hellfire"

cat >"$storage/literals.hellfire" <<'GI'
fn unused() -> Text { return text_lower("UNUSED") }
fn seven() -> Int { return 7 }
fn same() -> Int { return 7 }
fn main() -> Text {
    return "echo" + text(seven()) + "echo" + text(same())
}
GI
equal 'echo7echo7' ./hellfire run "$storage/literals.hellfire"
./hellfire emit "$storage/literals.hellfire" main >"$storage/literals.s"
equal 1 grep -c '^literal_' "$storage/literals.s"
if grep -q '^_g_unused:' "$storage/literals.s"; then failed "Retained an unreachable helper"; fi
./hellfire emit "$storage/literals.hellfire" >"$storage/library.s"
grep -q '^_g_unused:' "$storage/library.s" || failed "Discarded a library export"
passed
./hellfire build "$storage/literals.hellfire" -o "$storage/literals"
if otool -L "$storage/literals" | grep -q 'icucore'; then failed "Retained an unreachable Unicode dependency"; fi
passed
printf '%s\n' 'fn unreachable() -> Bool { return 12 }' >>"$storage/literals.hellfire"
reject TypeMismatch ./hellfire build "$storage/literals.hellfire" -o "$storage/literals"
equal 'echo7echo7' "$storage/literals"
for name in first second; do
    case "$name" in first) step=1 ;; second) step=2 ;; esac
    cat >"$storage/$name.hellfire" <<GI
record Item { n: Int }
fn bump(item: Item) -> Item { return Item(item.n + $step) }
fn private(n: Int) -> Int { var x = Item(n) set x = bump(x) return x.n }
fn $name(n: Int) -> Int { return private(n) }
GI
    ./hellfire build "$storage/$name.hellfire" --library --entry "$name" -o "$storage/$name.o" >/dev/null
    equal "_g_$name" xcrun nm -gjU "$storage/$name.o"
done
cat >"$storage/export.c" <<'C'
#include <stdio.h>
extern long long g_first(long long), g_second(long long);
int main(void) {
    printf("%lld\n", g_first(19) + g_second(20));
    return 0;
}
C
xcrun clang -Wl,-dead_strip "$storage/export.c" "$storage/first.o" "$storage/second.o" "$cached/host.o" "$cached/values.o" -o "$storage/export"
equal 42 "$storage/export"

xcrun clang -O2 -Wall -Wextra -Werror -pedantic -std=c11 tests/byte_search.c -o "$storage/byte-search"
equal match "$storage/byte-search"
reject Bounds "$storage/byte-search" -1
reject Bounds "$storage/byte-search" 300

# Reuse preserves logical allocation accounting and cannot cross a host boundary.
cat >"$storage/reuse.hellfire" <<'GI'
record Label { id: Int, note: Text }
fn label(i: Int) -> Label {
    if i % 2 == 0 { return Label(i, "aa") }
    return Label(i + 11, "Å")
}
fn recursive(n: Int) -> Int {
    if n > 0 { return indirect(n - 1) }
    return main(n)
}
fn indirect(n: Int) -> Int { return recursive(n) }
fn main(n: Int) -> Int {
    var checksum = 0
    var i = 0
    while i < n {
        item = label(i)
        set checksum = checksum + byte_count(item.note) + item.id
        set i = i + 1
    }
    if n == 7 { fail("Stop after reuse") }
    return checksum
}
GI
reject 'Stop after reuse' ./hellfire run "$storage/reuse.hellfire" --variant reuse 7
reject NoTransformation ./hellfire emit "$storage/reuse.hellfire" --library --entry recursive --variant reuse
equal 240 ./hellfire run "$storage/reuse.hellfire" --variant reuse 16
./hellfire emit "$storage/reuse.hellfire" main --variant reuse >"$storage/reuse.s"
grep -q '^bl _gi_local_record$' "$storage/reuse.s" || failed "Missing scoped record allocation"
reject 'single --library --entry' ./hellfire emit "$storage/reuse.hellfire" --library --variant reuse
reject NoTransformation ./hellfire emit "$storage/export.hellfire" --entry local --variant reuse
reject 'native ARM64' ./hellfire build "$storage/reuse.hellfire" --variant reuse --target windows-x64
expect_status 0 '"variant":"reuse"' ./hellfire size "$storage/reuse.hellfire" --variant reuse --json
expect_status 0 '"backend":"reuse"' ./hellfire optimize "$storage/reuse.hellfire" --entry main --arg n=1024 --json
json_value candidates.1.backend reuse
json_value candidates.1.allocations 1024
json_value candidates.1.requested_bytes 49152
json_value candidates.1.heap_allocations 1
json_value candidates.1.heap_requested_bytes 48

cat >"$storage/nested.hellfire" <<'GI'
record Local { tag: Int, text_value: Text }
record Swapped { text_value: Text, tag: Int }
record Item { n: Int }
record Packet { items: List<Item> }
host fn nested(packet: Packet) -> Int
fn build(i: Int) -> Local { return Local(i, text(i)) }
fn swap(i: Int) -> Swapped { return Swapped(text(i), i) }
fn submit(n: Int) -> Packet {
    var saved: List<Local> = []
    var i = 0
    while i < 32 {
        a = build(i)
        b = swap(i)
        if a.text_value != b.text_value { fail("Different text") }
        if i % 3 == 0 { set saved = append(saved, a) }
        set i = i + 1
    }
    result = Packet([Item(n)])
    if n > 0 and nested(result) != n { fail("Incorrect host result") }
    if saved[10].tag != 30 or saved[10].text_value != "30" { fail("Alias lost") }
    return result
}
GI
cat >"$storage/nested.c" <<'C'
#include <assert.h>
#include <stdint.h>
typedef uintptr_t *Value;
extern Value g_submit(uintptr_t);
extern void gi_drop(Value);
static uintptr_t inspect(Value packet) {
    Value list = (Value)packet[4], item = (Value)list[4];
    assert(packet[1] == 1 && packet[5] == 1 && list[1] == 1 && list[5] == 1);
    assert(item[1] == 1 && item[5] == 0);
    return item[4];
}
uintptr_t g_nested(Value packet) {
    uintptr_t n = inspect(packet);
    Value inner = g_submit(n - 1);
    assert(inspect(inner) + 1 == n && inspect(packet) == n);
    gi_drop(inner);
    gi_drop(packet);
    return n;
}
int main(void) {
    Value a = g_submit(4), b = g_submit(3);
    assert(inspect(a) == 4 && inspect(b) == 3);
    gi_drop(a);
    gi_drop(b);
}
C
./hellfire build "$storage/nested.hellfire" --library --entry submit --variant reuse -o "$storage/nested.o" >/dev/null
xcrun clang -O2 -Wall -Wextra -Werror -Wl,-dead_strip "$storage/nested.c" "$storage/nested.o" "$cached/values.o" "$cached/host.o" -o "$storage/nested"
equal '' "$storage/nested"

printf 'PASS     Compact records, snapshots, Unicode, vector search, joined text and live code\n'
