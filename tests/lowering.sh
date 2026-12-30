kernel="$sandbox/kernels"
mkdir -p "$kernel"

cat >"$kernel/ascii.hellfire" <<'GI'
fn translate(value: Text, initial: Int, limit: Int, head: Int) -> Text {
    var pending = head
    var index = initial
    var output = ""
    while index < limit {
        c = byte_at(value, index)
        if c < 128 {
            if c >= 97 and c <= 100 {
                if pending < index { set output = output + slice(value, pending, index) }
                set output = output + slice("0123", c - 97, c - 96)
                set pending = index + 1
            }
            set index = index + 1
        } else {
            set index = index + 1
        }
    }
    return output + ":" + text(pending) + ":" + text(index)
}
GI
sed 's/fn translate(/fn reference(/;s/c >= 97/96 < c/' "$kernel/ascii.hellfire" >"$kernel/scalar.hellfire"
cat "$kernel/scalar.hellfire" >>"$kernel/ascii.hellfire"
cat >>"$kernel/ascii.hellfire" <<'GI'
fn main() -> Bool {
    var n = 0
    while n < 87 {
        prefix = text_repeat("x", n)
        words = prefix + "da🤍abca漢字dèad00ab" + text_repeat("qaaacbxy", n)
        var m = n
        while m <= n + 38 and m <= byte_count(words) {
            if translate(words, 0, m, 0) != reference(words, 0, m, 0) { return false }
            if translate(words, n, m, n + 5) != reference(words, n, m, n + 5) { return false }
            set m = m + 1
        }
        if translate(words, 0, byte_count(words), 0) != reference(words, 0, byte_count(words), 0) { return false }
        set n = n + 1
    }
    return true
}
GI
./hellfire emit "$kernel/ascii.hellfire" >"$kernel/ascii.s"
equal 1 grep -c '^bl _gi_translate$' "$kernel/ascii.s"
equal true ./hellfire run "$kernel/ascii.hellfire"
./hellfire build "$kernel/ascii.hellfire" --entry translate -o "$kernel/translate"
equal 'x01:3:4' "$kernel/translate" xabz 0 4 0
equal ':0:0' "$kernel/translate" abc 0 -1 0
equal ':-1:2' "$kernel/translate" xx 0 2 -1
reject Bounds "$kernel/translate" b 0 1 -1
reject Bounds "$kernel/translate" a 0 2 0
reject Bounds "$kernel/translate" a -1 1 0
reject Utf8Boundary "$kernel/translate" 猫b 3 4 1
sed 's/"0123"/"0124"/' "$kernel/ascii.hellfire" >"$kernel/different.hellfire"
equal '4:1:1' ./hellfire call "$kernel/different.hellfire" translate d 0 1 0

sed 's/slice("0123", c - 97, c - 96)/mapped(c)/g' "$kernel/ascii.hellfire" >"$kernel/forward.hellfire"
cat >>"$kernel/forward.hellfire" <<'GI'
fn mapped(code: Int) -> Text {
    if code < 99 {
        if code < 98 { return "0" }
        return "1"
    }
    if code < 100 { return "2" }
    return "3"
}
GI
./hellfire emit "$kernel/forward.hellfire" main >"$kernel/forward.s"
equal 1 grep -c '^bl _gi_translate$' "$kernel/forward.s"
equal true ./hellfire run "$kernel/forward.hellfire"
./hellfire emit "$kernel/forward.hellfire" --target windows-x64 --entry main >"$kernel/forward.c"
xcrun clang -O2 -Wall -Wextra -Werror -pedantic -std=c11 "$kernel/forward.c" -licucore -o "$kernel/portable"
equal true "$kernel/portable"

cat >"$kernel/later.hellfire" <<'GI'
fn read(i: Int) -> Int { return add_one(numbers()[i]) }
fn double(i: Int) -> Int { return read(i) * 2 }
fn hidden(n: Int) -> Int { return n / 0 }
fn numbers() -> List<Int> { return [56, 20, 32, 255] }
fn add_one(n: Int) -> Int { return n + 1 }
GI
equal 42 ./hellfire call "$kernel/later.hellfire" double 1
reject Bounds ./hellfire call "$kernel/later.hellfire" read 4
build/hellfirec - '@!read,double,read' <"$kernel/later.hellfire" >"$kernel/exports.s"
equal 2 grep -c '^.globl _g_' "$kernel/exports.s"
grep -q '^.byte 56,20,32,255$' "$kernel/exports.s" || failed 'Forward array getter was left unpacked'
if grep -Eq '^_g_(hidden|numbers|add_one):' "$kernel/exports.s"; then failed 'Emitted redundant bodies for multiple exports'; fi
passed
sed 's/return n \/ 0/return false/;s/return \[56, 20, 32, 255\]/return bad()/' "$kernel/later.hellfire" >"$kernel/invalid.hellfire"
reject TypeMismatch build/hellfirec - '@!read,double' <"$kernel/invalid.hellfire"
reject TypeMismatch ./hellfire emit "$kernel/invalid.hellfire" read
reject TypeMismatch ./hellfire check "$kernel/invalid.hellfire" --entry read --no-alloc read
reject TypeMismatch ./hellfire emit "$kernel/invalid.hellfire" --target windows-x64 --entry read

cat >"$kernel/order.hellfire" <<'GI'
fn order(limit: Int) -> List<Int> {
    var acc: List<Int> = []
    var i = 0
    while i < limit {
        set acc = append(acc, i)
        set i = i + 1
    }
    return acc
}
fn sum(limit: Int, start: Int, observe: Int) -> Int {
    var output: List<Int> = []
    var i = start
    var seen = 0
    if start > 0 { set output = append(output, 99) }
    while i < limit {
        if observe != 0 and i == observe { set seen = i }
        set output = append(output, i)
        set i = i + 1
    }
    if len(output) == 0 { return i }
    return seen + i + output[0] + output[len(output) - 1]
}
fn main() -> Bool {
    empty: List<Int> = []
    return order(-5) == empty and order(0) == empty and order(1) == [0] and order(5) == [0,1,2,3,4] and order(512)[511] == 511 and order(65539)[65538] == 65538 and sum(20,0,0) == 39 and sum(20,0,11) == 50 and sum(20,3,0) == 138 and sum(5,-3,0) == 6 and sum(-4,0,0) == 0
}
GI
equal true ./hellfire run "$kernel/order.hellfire"
./hellfire emit "$kernel/order.hellfire" main >"$kernel/order.s"
grep -q '^b _gi_range$' "$kernel/order.s" || failed 'Consecutive whole-function list lost its single allocation'
grep -q '^bl _gi_range$' "$kernel/order.s" || failed 'Guarded consecutive list was not lowered'
passed

cat >"$kernel/fresh.hellfire" <<'GI'
fn fresh(n: Int) -> Int {
    var xs: List<Int> = []
    var i = 0
    while i < n { set xs = append(xs, i) set i = i + 1 }
    return len(xs) * 10 + i
}
fn alternate(n: Int, skip: Bool) -> Int {
    var xs: List<Int> = []
    var i = 0
    if skip { set xs = append(xs, 7) set i = 2 } else {
        while i < n { set xs = append(xs, i) set i = i + 1 }
    }
    return len(xs) * 10 + i
}
fn repeat_choice(n: Int) -> Int {
    var xs: List<Int> = []
    var round = 0
    while round < 4 {
        var i = 0
        if round % 2 == 0 { set xs = append(xs, 3) } else {
            while i < n { set xs = append(xs, i) set i = i + 1 }
        }
        set round = round + 1
    }
    return len(xs) * 10 + xs[0]
}
fn count(n: Int) -> Int {
    var values: List<Int> = []
    var i = 0
    var acc = 0
    if n > 0 { set values = append(values, 99) } else { set acc = 1 }
    while i < n {
        set values = append(values, i)
        set i = i + 1
    }
    return len(values) + acc
}
fn skips(n: Int) -> Int {
    var values: List<Int> = []
    var i = 0
    var acc = 0
    if n > 0 { set i = 1 } else { set acc = 1 }
    while i < n {
        set values = append(values, i)
        set i = i + 1
    }
    return len(values) + acc
}
fn changed(n: Int, reset: Bool) -> Int {
    var i = 0
    var xs: List<Int> = []
    if reset { set i = 1 } else { set xs = append(xs, 7) }
    while i < n { set xs = append(xs, i) set i = i + 1 }
    return len(xs) * 10 + xs[0]
}
fn nested(n: Int) -> Int {
    var xs: List<Int> = []
    var round = 0
    while round < n {
        var i = 0
        while i < round { set xs = append(xs, i) set i = i + 1 }
        set round = round + 1
    }
    return len(xs)
}
GI
./hellfire emit "$kernel/fresh.hellfire" --library --entry fresh >"$kernel/fresh.s"
equal 1 grep -c '^bl _gi_range$' "$kernel/fresh.s"
if grep -q '^bl _gi_append$' "$kernel/fresh.s"; then failed 'Kept a scalar fallback for a fresh consecutive range'; fi
equal 0 ./hellfire call "$kernel/fresh.hellfire" fresh -5
equal 77 ./hellfire call "$kernel/fresh.hellfire" fresh 7
./hellfire emit "$kernel/fresh.hellfire" --library --entry alternate >"$kernel/alternate.s"
equal 1 grep -c '^bl _gi_range$' "$kernel/alternate.s"
equal 1 grep -c '^bl _gi_append$' "$kernel/alternate.s"
equal 12 ./hellfire call "$kernel/fresh.hellfire" alternate 7 true
equal 77 ./hellfire call "$kernel/fresh.hellfire" alternate 7 false
equal 0 ./hellfire call "$kernel/fresh.hellfire" alternate -1 false
equal 163 ./hellfire call "$kernel/fresh.hellfire" repeat_choice 7
equal 6 ./hellfire call "$kernel/fresh.hellfire" count 5
equal 4 ./hellfire call "$kernel/fresh.hellfire" skips 5
equal 1 ./hellfire call "$kernel/fresh.hellfire" count 0
equal 1 ./hellfire call "$kernel/fresh.hellfire" skips -1
equal 31 ./hellfire call "$kernel/fresh.hellfire" changed 4 true
equal 57 ./hellfire call "$kernel/fresh.hellfire" changed 4 false
equal 10 ./hellfire call "$kernel/fresh.hellfire" nested 5

cat >"$kernel/indices.hellfire" <<'GI'
fn indices(input: List<Int>) -> List<Int> {
    var rows: List<Int> = []
    var i = 0
    while i < len(input) { set rows = append(rows, i) set i = i + 1 }
    return rows
}
fn count(input: List<Int>) -> Int {
    var i = 0
    var rows: List<Int> = []
    while i < len(input) { set rows = append(rows, i) set i = 1 + i }
    return len(rows) + i
}
fn changed(input: List<Int>) -> Int {
    var data = input
    old = len(data)
    set data = append(data, 7)
    var rows: List<Int> = []
    before = rows
    var i = 0
    while i < len(data) { set rows = append(rows, i) set i = i + 1 }
    return old * 100 + len(before) * 10 + i + len(rows)
}
fn main() -> Bool {
    empty: List<Int> = []
    return indices([6,7,8]) == [0,1,2] and indices(empty) == empty and count(empty) == 0 and count([7,8]) == 4 and changed([1,2]) == 206
}
GI
equal true ./hellfire run "$kernel/indices.hellfire"
for item in indices count; do
    ./hellfire emit "$kernel/indices.hellfire" --library --entry "$item" >"$kernel/$item.s"
    if grep -Eq '^bl _gi_(empty|append)$' "$kernel/$item.s"; then failed "Kept an empty list for the completed $item range"; fi
    equal 1 grep -Ec '^bl _gi_(reserved_)?range$' "$kernel/$item.s"
done

cat >"$kernel/fill.hellfire" <<'GI'
fn repeated(n: Int, x: Int) -> List<Int> {
    var xs: List<Int> = []
    while len(xs) < n { set xs = append(xs, x) }
    return xs
}
fn flags(s: Text) -> List<Bool> {
    var xs: List<Bool> = []
    while byte_count(s) > len(xs) { set xs = append(xs, true) }
    if len(xs) > 0 { set xs = put(xs, 0, false) }
    return xs
}
fn later(n: Int, extra: Bool) -> List<Int> {
    var xs: List<Int> = []
    while len(xs) < n { set xs = append(xs, -7) }
    if extra { set xs = append(xs, 13) }
    return xs
}
fn guarded(n: Int) -> List<Int> {
    var xs: List<Int> = []
    while len(xs) < n { set xs = append(xs, 7 / len(xs)) }
    return xs
}
fn fail_when_called(n: Int) -> Int { return len(guarded(n)) }
fn main() -> Bool {
    frozen = repeated(513, -9223372036854775807 - 1)
    updated = put(frozen, 2, 8)
    empty: List<Int> = []
    return repeated(-2, 5) == empty and repeated(3, -9) == [-9, -9, -9] and updated[2] == 8 and frozen[2] < -1 and flags("🙂a") == [false, true, true, true, true] and later(2, true) == [-7, -7, 13] and guarded(0) == empty
}
GI
./hellfire emit "$kernel/fill.hellfire" --library >"$kernel/fill.s"
equal 2 grep -c '^bl _gi_fill$' "$kernel/fill.s"
./hellfire emit "$kernel/fill.hellfire" --target windows-x64 --entry main >"$kernel/fill.c"
equal 2 grep -c ' = gi_fill(' "$kernel/fill.c"
xcrun clang -O2 -Wall -Wextra -Werror -pedantic -std=c11 -fsanitize=address,undefined "$kernel/fill.c" -licucore -o "$kernel/portable"
equal true "$kernel/portable"
equal true ./hellfire run "$kernel/fill.hellfire"
reject DivideByZero ./hellfire call "$kernel/fill.hellfire" fail_when_called 1

cat >"$kernel/reduce.hellfire" <<'GI'
record Price { active: Bool, amount: Int }
fn bill(rows: List<Price>, initial: Int) -> Int {
    var values: List<Int> = []
    var i = 0
    while i < len(rows) {
        row = rows[i]
        if row.active { set values = append(values, row.amount) }
        set i = i + 1
    }
    var j = 0
    var total = initial
    while j < len(values) {
        set total = total + values[j]
        set j = j + 1
    }
    return total
}
fn selected(data: Text, target: Int) -> Int {
    var k = 0
    var marks: List<Int> = []
    while k < byte_count(data) {
        if byte_at(data,k) != target { set marks = append(marks,k) }
        set k = k + 1
    }
    return len(marks)
}
fn divide(data: Text) -> Int {
    var marks: List<Int> = []
    var k = 0
    while k < byte_count(data) {
        set marks = append(marks, byte_at(data,k) % 97)
        set k = k + 1
    }
    var subtotal = 100
    var at = 0
    while at < len(marks) {
        set subtotal = subtotal / marks[at]
        set at = at + 1
    }
    return subtotal
}
fn main(seed: Int) -> Bool {
    return bill([Price(true,1),Price(false,10),Price(true,-1)],seed) == seed and bill([],seed) == seed and selected("a🙂bc",97) == 6 and selected("",1) == 0 and divide("cd") == 16 and divide("") == 100
}
GI
equal true ./hellfire run "$kernel/reduce.hellfire" 12
expect_status 0 '"allocation_free":true' ./hellfire check "$kernel/reduce.hellfire" --entry main --no-alloc bill --no-alloc selected --no-alloc divide --json
reject Overflow ./hellfire run "$kernel/reduce.hellfire" 9223372036854775807
reject DivideByZero ./hellfire call "$kernel/reduce.hellfire" divide aa
# A late producer fault must precede the earlier element's division by zero.
sed 's/byte_at(data,k) %/byte_at(data,k+1) %/' "$kernel/reduce.hellfire" >"$kernel/unsafe.hellfire"
reject Bounds ./hellfire call "$kernel/unsafe.hellfire" divide aa
sed 's/byte_at(data,k) != target/len(marks) == 0/' "$kernel/reduce.hellfire" >"$kernel/depends.hellfire"
equal 1 ./hellfire call "$kernel/depends.hellfire" selected abc 0
sed 's/if byte_at(data,k) != target { set marks = append(marks,k) }/set marks = append(marks,byte_at(data,k))/' "$kernel/reduce.hellfire" >"$kernel/count.hellfire"
equal 7 ./hellfire call "$kernel/count.hellfire" selected 'a🙂bc' 0
./hellfire emit "$kernel/count.hellfire" selected >"$kernel/count.s"
if grep -Eq '^bl _gi_(append|reserve|byte_at)' "$kernel/count.s"; then failed 'Total map followed by count still builds a list'; fi
passed

cat >"$kernel/project.hellfire" <<'GI'
record Item { label: Text, priority: Int }
fn names(rows: List<Item>) -> List<Text> {
    var labels: List<Text> = []
    var i = 0
    while i < len(rows) {
        row = rows[i]
        set labels = append(labels,row.label)
        set i = i + 1
    }
    return labels
}
fn priorities(rows: List<Item>) -> List<Int> {
    var values: List<Int> = []
    var i = 0
    while i < len(rows) {
        set values = append(values,rows[i].priority % 7)
        set i = i + 1
    }
    return values
}
fn main() -> Bool {
    rows = [Item("a",8), Item("🙂",1), Item("猫",33), Item("b",63), Item("",2)]
    return names(rows) == ["a","🙂","猫","b",""] and priorities(rows) == [1,1,5,0,2] and len(names([])) == 0 and len(priorities([])) == 0
}
GI
equal true ./hellfire run "$kernel/project.hellfire"
./hellfire emit "$kernel/project.hellfire" main >"$kernel/project.s"
equal 2 grep -c '^bl _gi_reserve$' "$kernel/project.s"
sed 's/rows\[i\].priority % 7/rows[i].priority \/ 0/' "$kernel/project.hellfire" >"$kernel/fallible.hellfire"
./hellfire emit "$kernel/fallible.hellfire" main >"$kernel/fallible.s"
equal 1 grep -c '^bl _gi_reserve$' "$kernel/fallible.s"
reject DivideByZero ./hellfire run "$kernel/fallible.hellfire"

cat >"$kernel/hits.hellfire" <<'GI'
fn count(query: Text, keys: List<Text>) -> Int {
    var hits: List<Int> = []
    var i = 0
    while i < len(keys) {
        if text_find(keys[i], query) >= 0 { set hits = append(hits,i) }
        set i = i + 1
    }
    return len(hits)
}
fn subset(rows: List<Int>, keys: List<Text>, query: Text) -> Int {
    var hits: List<Int> = []
    var i = 0
    while i < len(rows) {
        row = rows[i]
        if text_find(keys[row], query) >= 0 { set hits = append(hits,row) }
        set i = i + 1
    }
    return len(hits)
}
fn main(last: Int) -> Bool {
    keys = ["a","b🙂","ab",""]
    var many: List<Text> = []
    var i = 0
    while i < 513 {
        set many = append(many,"a")
        set i = i + 1
    }
    return count("",[]) == 0 and count("",keys) == 4 and count("a",many) == 513 and count("🙂",keys) == 1 and subset([1,0,1],keys,"b") == 2 and subset([1,last],keys,"") == 2
}
GI
equal true ./hellfire run "$kernel/hits.hellfire" 3
reject Bounds ./hellfire run "$kernel/hits.hellfire" 4
reject Bounds ./hellfire run "$kernel/hits.hellfire" -1
expect_status 0 '"allocation_free":true' ./hellfire check "$kernel/hits.hellfire" --strict --no-alloc count --no-alloc subset --json
./hellfire emit "$kernel/hits.hellfire" main >"$kernel/hits.s"
equal 2 grep -c '^b _gi_borrow_filter_count$' "$kernel/hits.s"
./hellfire emit "$kernel/hits.hellfire" --target windows-x64 --entry main >"$kernel/hits.c"
equal 2 grep -c 'return gi_filter_count(' "$kernel/hits.c"
xcrun clang -O2 -Wall -Wextra -Werror -std=c11 "$kernel/hits.c" -o "$kernel/portable-hits"
equal true "$kernel/portable-hits" 3
reject Bounds "$kernel/portable-hits" -1
reject Bounds "$kernel/portable-hits" 4
sed 's/append(hits,i)/append(hits,i \/ 0)/' "$kernel/hits.hellfire" >"$kernel/failing-hit.hellfire"
reject DivideByZero ./hellfire run "$kernel/failing-hit.hellfire" 3
expect_status 1 AllocationPossible ./hellfire check "$kernel/failing-hit.hellfire" --no-alloc count --json

cat >"$kernel/filter-values.hellfire" <<'GI'
fn pick(needle: Text, items: List<Text>) -> List<Int> {
    return text_filter(items, needle)
}
fn full(items: List<Text>, needle: Text) -> Int {
    return len(text_filter(items, needle))
}
fn tally(needle: Text, items: List<Text>) -> Int {
    return len(pick(needle, items)) + len(text_filter(items, "a"))
}
fn select(keys: List<Text>, picks: List<Int>, q: Text) -> List<Int> {
    var matches: List<Int> = []
    var i = 0
    while i < len(picks) {
        row = picks[i]
        if text_find(keys[row], q) >= 0 { set matches = append(matches, row) }
        set i = i + 1
    }
    return matches
}
fn count_rows(items: List<Text>, rows: List<Int>, query: Text) -> Int {
    return 3 * len(select(items, rows, query))
}
fn main(last: Int) -> Bool {
    keys = ["b", "ab", "猫", "a猫"]
    return full(keys, "") == 4 and tally("猫", keys) == 4 and count_rows(keys, [1, 1, 2, last], "a") == 9 and pick("a", keys) == [1, 3]
}
GI
expect_status 0 '"allocation_free":true' ./hellfire check "$kernel/filter-values.hellfire" --no-alloc full --no-alloc tally --no-alloc count_rows --json
equal true ./hellfire run "$kernel/filter-values.hellfire" 3
reject Bounds ./hellfire run "$kernel/filter-values.hellfire" -1
reject Bounds ./hellfire run "$kernel/filter-values.hellfire" 4
cat >"$kernel/filter-order.hellfire" <<'GI'
fn query(n: Int) -> Text { return text(3 / n) }
fn rows(i: Int) -> List<Text> { return [text([0, 1][i])] }
fn lookup(q: Text, lines: List<Text>) -> List<Int> { return text_filter(lines, q) }
fn main(n: Int) -> Int { return len(lookup(query(n), rows(n - 1))) }
GI
equal 0 ./hellfire run "$kernel/filter-order.hellfire" 1
reject DivideByZero ./hellfire run "$kernel/filter-order.hellfire" 0
reject Bounds ./hellfire run "$kernel/filter-order.hellfire" 3

cat >"$kernel/cells.hellfire" <<'GI'
record Pair { x: Int, y: Int }
record Rotor { x: Int, y: Int, up: Bool }
fn rotate(count: Int, r: Rotor, offset: Int) -> Rotor {
    if count < 0 { return r }
    if r.up { return Rotor(r.y, r.x + offset, false) }
    if count == 0 { return Rotor(1, r.y, true) } else { return Rotor(r.y - offset, r.x, true) }
}
fn cycle(n: Int) -> Int {
    var r = Rotor(5, 6, true)
    var i = 0
    while i < n {
        set r = rotate(i, r, i + 1)
        set i = i + 1
    }
    return r.x * 100 + r.y
}
fn two(a: Int, b: Int) -> Int {
    var p = Pair(a, b)
    var q = Pair(p.y, p.x)
    set q = Pair(q.y, q.x)
    return q.x * 100 + q.y
}
fn nested(a: Int, b: Int) -> Int {
    var i = 0
    var acc = 0
    while i < a {
        var p = Pair(i, b)
        before = p.x
        set p = Pair(p.y + 0, p.x + 0)
        set acc = acc + p.x + p.y + before
        set i = i + 1
    }
    return acc
}
fn saved(a: Int, b: Int) -> Int {
    var p = Pair(a, b)
    old = p
    set p = Pair(p.y, p.x)
    return old.x * 100 + p.x
}
fn identity(p: Pair) -> Pair { return p }
fn escape(a: Int, b: Int) -> Pair {
    var p = Pair(a, b)
    set p = Pair(b, a)
    return identity(p)
}
fn strict(flag: Int, value: Int) -> Int {
    var r = Rotor(0, 0, false)
    set r = rotate(flag, r, 1 / value)
    return r.y
}
fn trapped(n: Int, zero: Int) -> Int {
    var p = Pair(4, 6)
    set p = Pair(p.y + n, p.x / zero)
    return p.y
}
fn snapshot(n: Int) -> Int {
    var k = n
    first = k
    var j = 0
    while j < 5 {
        second = k
        if j == 2 { set k = k + 1 }
        set k = k + second
        set j = j + 1
    }
    return first * 1000 + k
}
fn main(a: Int, b: Int) -> Int {
    result = escape(a, b)
    return cycle(a) + two(a, b) + nested(a, b) + saved(a, b) + result.x + result.y + snapshot(b)
}
GI
./hellfire check "$kernel/cells.hellfire" --library --no-alloc cycle --no-alloc two --no-alloc nested --no-alloc trapped --json >"$kernel/cells.json"
passed
expect_status 1 AllocationPossible ./hellfire check "$kernel/cells.hellfire" --library --no-alloc escape --json
./hellfire build "$kernel/cells.hellfire" -o "$kernel/native-cells"
./hellfire emit "$kernel/cells.hellfire" --target windows-x64 --entry main >"$kernel/cells.c"
xcrun clang -O2 -Wall -Wextra -Werror -pedantic -std=c11 "$kernel/cells.c" -licucore -o "$kernel/portable-cells"
for cells in "$kernel/native-cells" "$kernel/portable-cells"; do
    equal 510 "$cells" 0 0
    equal 4757 "$cells" 5 3
    equal -687 "$cells" 12 -3
done
equal 704 ./hellfire call "$kernel/cells.hellfire" two 7 4
equal 60 ./hellfire call "$kernel/cells.hellfire" nested 5 8
equal 704 ./hellfire call "$kernel/cells.hellfire" saved 7 4
equal 4132 ./hellfire call "$kernel/cells.hellfire" snapshot 4
reject DivideByZero ./hellfire call "$kernel/cells.hellfire" strict -1 0
reject Overflow ./hellfire call "$kernel/cells.hellfire" trapped 9223372036854775807 0
reject DivideByZero ./hellfire call "$kernel/cells.hellfire" trapped 1 0

cat >"$kernel/forward-cells.hellfire" <<'GI'
record State { first: Int, second: Int }
fn combine(x: Int, y: Int, unused: Int, positive: Bool) -> State {
    if positive { return State(y, x + y) }
    return State(x - y, y)
}
fn update(s: State, divisor: Int) -> State {
    return combine(s.first, s.second + 1, 8 / divisor, s.first >= 0)
}
fn main(a: Int, b: Int, divisor: Int) -> Int {
    var s = State(a, b)
    set s = update(s, divisor)
    return 100 * s.first + s.second
}
GI
./hellfire check "$kernel/forward-cells.hellfire" --library --no-alloc main --json >"$kernel/forward-cells.json"
passed
./hellfire build "$kernel/forward-cells.hellfire" -o "$kernel/forward-native"
./hellfire emit "$kernel/forward-cells.hellfire" --target windows-x64 --entry main >"$kernel/forward-cells.c"
if grep -Eq ' = go?_update[(]' "$kernel/forward-cells.c"; then failed 'Kept a scalar record update through a constructor'; fi
passed
xcrun clang -O2 -Wall -Wextra -Werror -pedantic -std=c11 "$kernel/forward-cells.c" -licucore -o "$kernel/forward-portable"
for cells in "$kernel/forward-native" "$kernel/forward-portable"; do
    equal 609 "$cells" 3 5 1
    equal -894 "$cells" -3 5 1
    reject DivideByZero "$cells" 3 5 0
    reject Overflow "$cells" 3 9223372036854775807 0
done

cat >"$kernel/aliases.hellfire" <<'GI'
fn left(a: Int, b: Int) -> Int {
    if a < b { return a * 3 / b }
    return b * 3 / a
}
fn right(x: Int, y: Int) -> Int {
    if x < y { return x * 3 / y }
    return y * 3 / x
}
fn different(x: Int, y: Int) -> Int {
    if x < y { return x * 3 / y }
    return x * 3 / y
}
fn main(n: Int, k: Int) -> Int {
    return left(n,k) + right(n,k) + different(n,k)
}
GI
./hellfire emit "$kernel/aliases.hellfire" main >"$kernel/aliases.s"
if grep -q '^_g_right:' "$kernel/aliases.s"; then failed 'Retained a duplicate body with local labels'; fi
passed
equal 8 ./hellfire run "$kernel/aliases.hellfire" 4 2
reject DivideByZero ./hellfire run "$kernel/aliases.hellfire" 4 0
reject Overflow ./hellfire run "$kernel/aliases.hellfire" 9223372036854775807 9223372036854775807

cat >"$kernel/returns.hellfire" <<'GI'
fn forward(a: Int, b: Int) -> Int { return a * 5 + b }
fn copy(x: Int, y: Int) -> Int { return x * 5 + y }
fn reverse(x: Int, y: Int) -> Int { return y * 5 + x }
fn merged(n: Int, k: Int) -> Int {
    if n < k { return forward(n, k) }
    if n % 7 == 2 { return copy(n, k) } else { return forward(n, k) }
}
fn swapped(n: Int, k: Int) -> Int {
    if n < k { return forward(n, k) }
    return reverse(n, k)
}
fn argument(n: Int, k: Int) -> Int {
    if n < k { return forward(n, k) }
    return copy(k, n)
}
fn fault(n: Int) -> Int {
    if 1 / n > 0 { return 7 }
    return 7
}
fn edge(n: Int) -> Int {
    if n + 1 < 0 { return 7 }
    return 7
}
fn different(n: Int) -> Text {
    if n < 0 { return "left" }
    return "right"
}
fn units(t: Text, flag: Bool) -> Int {
    if flag { return len(t) }
    return byte_count(t)
}
fn main(n: Int, k: Int) -> Text {
    return text(merged(n, k)) + ":" + text(swapped(n, k)) + ":" + text(argument(n, k)) + ":" + different(n) + ":" + text(units("猫", n < 0))
}
GI
./hellfire emit "$kernel/returns.hellfire" --library --entry merged >"$kernel/merged.s"
if grep -Eq '^(sdiv|b\.(lt|gt|le|ge|eq)) ' "$kernel/merged.s"; then failed 'Redundant return tests survived inlining'; fi
./hellfire emit "$kernel/returns.hellfire" --target windows-x64 --entry main >"$kernel/returns.c"
xcrun clang -O2 -Wall -Wextra -Werror -std=c11 "$kernel/returns.c" -licucore -o "$kernel/portable-returns"
./hellfire build "$kernel/returns.hellfire" -o "$kernel/native-returns"
for returns in "$kernel/native-returns" "$kernel/portable-returns"; do
    equal '22:14:14:right:3' "$returns" 4 2
    equal '-3:-3:-3:left:1' "$returns" -1 2
    reject Overflow "$returns" 9223372036854775807 1
done
reject DivideByZero ./hellfire call "$kernel/returns.hellfire" fault 0
reject Overflow ./hellfire call "$kernel/returns.hellfire" edge 9223372036854775807

cat >"$kernel/choices.hellfire" <<'GI'
fn early(a: Int, b: Int) -> Int { if a < b { return a } return b }
fn switched(x: Int, y: Int) -> Int { if y > x { return x } else { return y } }
fn inverted(x: Int, y: Int) -> Int { if x >= y { return y } return x }
fn earlier(a: Int, b: Int) -> Bool { if a >= b { return false } else { return true } }
fn mark(flag: Bool) -> Int { if flag { return 1 } else { return 0 } }
fn main(x: Int, y: Int) -> Int {
    return early(x,y) + switched(x,y) + inverted(x,y) + mark(earlier(x,y))
}
GI
./hellfire emit "$kernel/choices.hellfire" main >"$kernel/choices.s"
if grep -Eq '^_g_(early|switched|inverted|earlier|mark):' "$kernel/choices.s"; then failed 'Simple conditional returns were left out of line'; fi
passed
./hellfire build "$kernel/choices.hellfire" -o "$kernel/choices" >/dev/null
equal -8 "$kernel/choices" -3 4
equal -9 "$kernel/choices" 4 -3
equal 6 "$kernel/choices" 2 2
reject Overflow "$kernel/choices" 9223372036854775807 9223372036854775807
./hellfire build "$kernel/choices.hellfire" --library --entry mark -o "$kernel/mark.o" >/dev/null
cat >"$kernel/mark.c" <<'C'
#include <stdint.h>
extern int64_t g_mark(int64_t);
int main(void) { return g_mark(0) != 0 || g_mark(1) != 1 || g_mark(-1) != 1; }
C
xcrun clang -O2 "$kernel/mark.c" "$kernel/mark.o" -o "$kernel/mark"
"$kernel/mark" || failed 'A host condition converted to Int must return zero or one'
passed

cat >"$kernel/chain.hellfire" <<'GI'
record Pair { total: Int, title: Text }
fn outer_l(n: Int, k: Int) -> Int { return inner_l(n, k) + k }
fn outer_r(n: Int, k: Int) -> Int { return inner_r(n, k) + k }
fn inner_l(n: Int, k: Int) -> Int { return leaf_l(n, k) * 2 }
fn inner_r(n: Int, k: Int) -> Int { return leaf_r(n, k) * 2 }
fn leaf_l(x: Int, y: Int) -> Int { if x < y { return x * 3 / y } return y * 3 / x }
fn leaf_r(a: Int, b: Int) -> Int { if a < b { return a * 3 / b } return b * 3 / a }
fn plus_l(p: Pair, n: Int) -> Pair { return Pair(p.total + n, p.title) }
fn plus_r(v: Pair, k: Int) -> Pair { return Pair(v.total + k, v.title) }
fn tag_l(n: Int) -> Text { if n < 0 { fail("negative left") } return "L" }
fn tag_r(n: Int) -> Text { if n < 0 { fail("negative right") } return "R" }
fn main(n: Int, k: Int) -> Text {
    original = Pair(3, tag_l(n) + tag_r(k) + text(n))
    var current = plus_l(original, outer_l(n, k))
    set current = plus_r(current, outer_r(n, k))
    return current.title + ":" + text(current.total) + ":" + text(original.total)
}
GI
./hellfire emit "$kernel/chain.hellfire" main >"$kernel/chain.s"
if grep -Eq '_go?_(outer|inner|leaf|plus)_r(:|$)' "$kernel/chain.s"; then failed 'Retained a transitive or owned duplicate'; fi
equal 1 grep -c '^bl _go_plus_l$' "$kernel/chain.s"
equal 1 grep -c '^bl _g_plus_l$' "$kernel/chain.s"
./hellfire emit "$kernel/chain.hellfire" --target windows-x64 --entry main >"$kernel/chain.c"
equal 4 grep -Ec '^#define g_(outer|inner|leaf|plus)_r ' "$kernel/chain.c"
xcrun clang -O2 -Wall -Wextra -Werror -std=c11 "$kernel/chain.c" -o "$kernel/portable-chain"
./hellfire build "$kernel/chain.hellfire" -o "$kernel/native-chain" >/dev/null
for chain_binary in "$kernel/native-chain" "$kernel/portable-chain"; do
    equal 'LR4:11:3' "$chain_binary" 4 2
    reject 'negative left' "$chain_binary" -1 -1
    reject 'negative right' "$chain_binary" 1 -1
    reject DivideByZero "$chain_binary" 0 0
    reject Overflow "$chain_binary" 9223372036854775807 9223372036854775807
done

cat >"$kernel/targets.hellfire" <<'GI'
host fn north(n: Int) -> Int
host fn south(n: Int) -> Int
fn select_a(a: Text, b: Text, first: Bool) -> Text { if first { return a } return b }
fn select_b(x: Text, y: Text, flag: Bool) -> Text { if flag { return x } return y }
fn nested(flag: Bool) -> Int {
    return byte_count(select_a("a", "bc", flag)) * 10 + byte_count(select_b("xyz", "abcd", flag))
}
fn route(n: Int) -> Int { return (mirror(n) + left(n)) * 100 + right(n) }
fn left(n: Int) -> Int { return up(n) + 1 }
fn right(n: Int) -> Int { return down(n) + 1 }
fn mirror(n: Int) -> Int { return repeat_up(n) + 1 }
fn up(n: Int) -> Int { if n < 0 { fail("negative") } return north(n) }
fn down(n: Int) -> Int { if n < 0 { fail("negative") } return south(n) }
fn repeat_up(n: Int) -> Int { if n < 0 { fail("negative") } return north(n) }
fn even(n: Int) -> Int { if n == 0 { return 1 } return odd(n - 1) }
fn odd(n: Int) -> Int { if n == 0 { return 0 } return even(n - 1) }
fn zero(n: Int) -> Int { if n == 0 { return 0 } return zero(n - 1) }
fn observe(n: Int) -> Int { if north(n) > 0 { return 0 } return 0 }
fn entry(n: Int) -> Int { return route(n) + even(n) * 10 + odd(n) + zero(n) + observe(n) }
GI
cat >"$kernel/calls.c" <<'C'
#include <stdint.h>
static int calls;
int64_t g_north(int64_t n) { calls = calls * 10 + 1; return n + 10; }
int64_t g_south(int64_t n) { calls = calls * 10 + 2; return n + 20; }
extern int64_t g_entry(int64_t), g_left(int64_t), g_mirror(int64_t), g_right(int64_t);
int main(void) {
    if (g_entry(4) != 3035 || g_entry(5) != 3227 || calls != 11211121) return 1;
#ifdef EXPORTS
    extern int64_t g_nested(int64_t);
    if (g_nested(0) != 24 || g_nested(1) != 13) return 3;
    calls = 0;
    if (g_left(4) != 15 || g_mirror(4) != 15 || g_right(4) != 25 || calls != 112) return 2;
#endif
    return 0;
}
C
./hellfire build "$kernel/targets.hellfire" --library --entry entry -o "$kernel/targets.o" >/dev/null
equal "_g_entry" xcrun nm -gjU "$kernel/targets.o"
xcrun clang -Wl,-dead_strip "$kernel/calls.c" "$kernel/targets.o" "$cached/host.o" "$cached/values.o" -o "$kernel/targets"
"$kernel/targets" || failed 'Native aliases changed recursion or host effects'
passed
./hellfire emit "$kernel/targets.hellfire" --library >"$kernel/exports.s"
equal 1 grep -Ec '^b _g_(left|mirror)$' "$kernel/exports.s"
equal 1 grep -Ec '^b _g_(select_a|select_b)$' "$kernel/exports.s"
./hellfire build "$kernel/targets.hellfire" --library -o "$kernel/exports.o" >/dev/null
xcrun clang -Wl,-dead_strip -DEXPORTS "$kernel/calls.c" "$kernel/exports.o" "$cached/host.o" "$cached/values.o" -o "$kernel/exports"
"$kernel/exports" || failed 'Shared native bodies changed exports, borrowed text or host calls'
passed
./hellfire emit "$kernel/targets.hellfire" --library --target windows-x64 >"$kernel/targets.c"
xcrun clang -O2 -Wall -Wextra -Werror -std=c11 -DEXPORTS "$kernel/calls.c" "$kernel/targets.c" -o "$kernel/portable-targets"
"$kernel/portable-targets" || failed 'Portable aliases changed exports, recursion or host effects'
passed

cat >"$kernel/fields.hellfire" <<'GI'
fn field(needle: Text, data: Text) -> Int {
    available: Int = byte_count(data)
    width: Int = byte_count(needle)
    var pos: Int = 0
    while available - width >= pos {
        var j: Int = 0
        while width > j and byte_at(needle, j) == byte_at(data, j + pos) { set j = 1 + j }
        if width == j { return pos }
        set pos = 1 + pos
    }
    return -1
}

fn has_label(needle: Text, data: Text) -> Bool {
    return 0 <= text_find_from(data, needle, 0)
}

fn starts_at_any(data: Text, needle: Text) -> Bool {
    width = byte_count(needle)
    var pos: Int = 0
    if 0 == width { return true }
    while pos <= byte_count(data) - width {
        if byte_at(needle,0) == byte_at(data,pos) {
            var j: Int = 1
            while j < width and byte_at(needle,j) == byte_at(data, j+pos) { set j = j+1 }
            if width == j { return true }
        }
        set pos = pos + 1
    }
    return false
}

fn delim(value: Int, data: Text, from: Int) -> Int {
    size: Int = byte_count(data)
    var pos: Int = from
    while size > pos {
        if value == byte_at(data, pos) { return pos }
        set pos = 1 + pos
    }
    return pos
}

fn uses_second(data: Text, query: Text) -> Bool { return text_find_from(data, query, 1) >= 0 }

fn wrong_edge(data: Text, needle: Text) -> Bool {
    n = byte_count(needle)
    head = byte_at(needle,0)
    if n == 0 { return true }
    var i = 0
    while i <= byte_count(data) - n {
        if byte_at(data,i) == head {
            var j = 1
            while j < n and byte_at(data,i+j) == byte_at(needle,j) { set j = j + 1 }
            if j == n { return true }
        }
        set i = i + 1
    }
    return false
}

fn paired(data: Text, needle: Text) -> Bool {
    n = byte_count(needle)
    if n == 0 { return true }
    first = byte_at(needle,0)
    stop = byte_count(data) - n
    var i = 0
    if n == 1 {
        while i <= stop {
            if byte_at(data,i) == first { return true }
            set i = i+1
        }
        return false
    }
    last = byte_at(needle,n-1)
    while i <= stop {
        if byte_at(data,i) == first and byte_at(data,i+(n-1)) == last {
            var j = 1
            while j < n-1 and byte_at(data,i+j) == byte_at(needle,j) { set j = j+1 }
            if n-1 == j { return true }
        }
        set i = i+1
    }
    return false
}

fn main() -> Bool {
    labels = ["", "a", "ab", "b", "abb", "baaab", "a🙂Ω", "abc", "木", "木🌳", "🌳", "åß", "ß", "é"]
    var i = 0
    while i < len(labels) {
        data = labels[i] + labels[(i * 3) % len(labels)]
        var j = 0
        while j < len(labels) {
            q = labels[j]
            pos = text_find(data, q)
            if field(q, data) != pos or has_label(q, data) != (pos >= 0) { return false }
            if starts_at_any(data, q) != (pos >= 0) or paired(data, q) != (pos >= 0) { return false }
            set j = j + 1
        }
        set i = i + 1
    }
    return delim(44, "red,blue", 0) == 3 and delim(0, "x", 8) == 8 and delim(289, "xxx", 1) == 3 and not uses_second("xy", "x")
}
GI
./hellfire emit "$kernel/fields.hellfire" --library >"$kernel/fields.s"
./hellfire emit "$kernel/fields.hellfire" --target windows-x64 --library >"$kernel/fields.c"
equal 3 grep -c '^b _gi_borrow_contains$' "$kernel/fields.s"
equal 1 grep -c '^b _gi_borrow_find$' "$kernel/fields.s"
equal 1 grep -c '^b _gi_borrow_scan$' "$kernel/fields.s"
equal 3 grep -c 'return gi_contains(' "$kernel/fields.c"
equal 1 grep -c 'return gi_scan(' "$kernel/fields.c"
equal true ./hellfire run "$kernel/fields.hellfire"
reject Bounds ./hellfire call "$kernel/fields.hellfire" wrong_edge abc ""
reject Bounds ./hellfire call "$kernel/fields.hellfire" delim 65 abc -1
reject Utf8Boundary ./hellfire call "$kernel/fields.hellfire" uses_second 猫 abc
./hellfire emit "$kernel/fields.hellfire" --target windows-x64 --entry main >"$kernel/fields_main.c"
xcrun clang -O2 -Wall -Wextra -Werror -pedantic -std=c11 "$kernel/fields_main.c" -licucore -o "$kernel/fields"
equal true "$kernel/fields"
sed 's/if width == j { return pos }/if width == j { return 0 }/' "$kernel/fields.hellfire" >"$kernel/not-first.hellfire"
equal 0 ./hellfire call "$kernel/not-first.hellfire" field a bba
sed 's/if n == 1 {/if n == 3 {/' "$kernel/fields.hellfire" >"$kernel/not-single.hellfire"
equal false ./hellfire call "$kernel/not-single.hellfire" paired a a

cat >"$kernel/accessor.hellfire" <<'GI'
record Cell { tag: Text, priority: Int }
record Index { rows: List<Cell>, names: List<Text> }

fn lookup(rows: List<Cell>, i: Int) -> Text {
    if i >= len(rows) { return "---" }
    return rows[i].tag
}

fn read_cell(cell: Cell) -> Text { return cell.tag }

fn list_names(index: Index) -> List<Text> { return index.names }

fn either(x: Text, y: Text, a: Bool) -> Text {
    if a { return x }
    return y
}

fn make_or_pass(x: Text, y: Text, a: Bool) -> Text {
    if a { return x }
    return x + y
}

fn select_words(index: Index, i: Int) -> Int {
    value = lookup(index.rows, i)
    fallback = either(list_names(index)[0], index.names[1], i == 2)
    return byte_count(value) + byte_count(fallback) + byte_count(read_cell(index.rows[0]))
}

fn mutable_name(s: Text, i: Int) -> Text {
    var rows = [Cell(s + "-a", i), Cell(s + "-b", 7)]
    old = lookup(rows, i)
    set rows = put(rows, 0, Cell(s + "-c", 1))
    return old + rows[0].tag
}

fn mutable_nested(s: Text, n: Int) -> Text {
    var index = Index([Cell(s + "!", 1)], [s + "?", "beta"])
    saved = list_names(index)
    prior = lookup(index.rows, 0)
    set index = Index([], ["-", "+"])
    return prior + saved[0] + list_names(index)[n]
}

fn fresh_arg(s: Text) -> Int {
    row = either(s + "z", s, true)
    return byte_count(row) + byte_count(lookup([Cell(s + s, 9)], 0))
}

fn dirty(s: Text) -> Int {
    return byte_count(make_or_pass(s, "!", false))
}

fn main() -> Bool {
    index = Index([Cell("x", 1), Cell("yy", 2)], ["ABCD", "f"])
    if select_words(index, 0) != 3 or select_words(index, 2) != 8 { return false }
    if mutable_name("go", 0) != "go-ago-c" or mutable_name("go", 1) != "go-bgo-c" { return false }
    return mutable_nested("λ", 1) == "λ!λ?+" and fresh_arg("hi") == 7 and dirty("no") == 3
}
GI
./hellfire emit "$kernel/accessor.hellfire" --library >"$kernel/accessor.s"
sed -n '/^_g_select_words:/,/^_g_mutable_name:/p' "$kernel/accessor.s" >"$kernel/borrow.s"
equal 1 grep -c '^bl _gb_lookup$' "$kernel/borrow.s"
equal 1 grep -c '^bl _gb_either$' "$kernel/borrow.s"
if grep -Eq '^bl (_g_read_cell|_g_list_names|_gi_retain|_gi_drop)$' "$kernel/borrow.s"; then failed 'Stable projections retained owned temporaries'; fi
if grep -q '^_gb_make_or_pass:' "$kernel/accessor.s"; then failed 'A fresh allocation escaped as a borrowed result'; fi
./hellfire check "$kernel/accessor.hellfire" --library --no-alloc select_words
equal true ./hellfire run "$kernel/accessor.hellfire"
reject Bounds ./hellfire call "$kernel/accessor.hellfire" mutable_name first -1
reject Bounds ./hellfire call "$kernel/accessor.hellfire" mutable_nested first 2
equal "---go-c" ./hellfire call "$kernel/accessor.hellfire" mutable_name go 5
equal λ-β ./hellfire call "$kernel/accessor.hellfire" either λ-β z true

cat >"$kernel/reread.hellfire" <<'GI'
record District { residents: Int, acres: Int }
fn area(rows: List<District>, key: Int) -> Int {
    return rows[key].residents + rows[key].acres
}
fn bucket(xs: List<Int>, i: Int) -> Int {
    if xs[i] > 4 and xs[i] < 80 { return xs[i] + xs[i] }
    return 0
}
fn moved(xs: List<Int>, n: Int) -> Int {
    var i = 0
    before = xs[i]
    set i = n
    return xs[i] - before
}
fn nested(n: Int, save: Bool) -> Int {
    var items = [[8], [3]]
    var total = 0
    if save { set total = items[n][0] }
    set items = put(items, 0, [20])
    return items[n][0] - total
}
fn changed(n: Int) -> Int { return moved([5, 6], n) }
fn main() -> Bool {
    if area([District(7, 11)], 0) != 18 or bucket([8], 0) != 16 { return false }
    return changed(1) == 1 and nested(0, true) == 12 and nested(0, false) == 20
}
GI
./hellfire emit "$kernel/reread.hellfire" --library >"$kernel/reread.s"
sed -n '/^_g_area:/,/^_g_bucket:/p' "$kernel/reread.s" >"$kernel/area.s"
equal 1 grep -Ec '^bl _gi_(borrow_at|tree_value)$' "$kernel/area.s"
equal true ./hellfire run "$kernel/reread.hellfire"
reject Bounds ./hellfire call "$kernel/reread.hellfire" changed 2
reject Bounds ./hellfire call "$kernel/reread.hellfire" nested -1 false

cat >"$kernel/owner.hellfire" <<'GI'
fn select_name(value: Text, take: Bool) -> Text {
    if take { return value }
    return "none"
}
fn copy_text(n: Int, take: Bool) -> Int {
    value = text(n)
    borrowed = select_name(value, take)
    var copy = value
    set copy = copy + "abc"
    return byte_count(borrowed) * 100 + byte_count(copy)
}
fn choose_list(other: List<Int>, xs: List<Int>, take: Bool) -> List<Int> {
    if take { return xs }
    return other
}
fn copy_list(n: Int, take: Bool) -> Int {
    other = [n + 10]
    xs = [n, n + 1]
    prior = choose_list(other, xs, take)
    var edited = xs
    set edited = put(edited, 0, n + 2)
    return prior[0] * 100 + edited[0]
}
fn main() -> Bool {
    return copy_text(1, true) == 104 and copy_text(108789145, true) == 912 and copy_text(1, false) == 404 and copy_list(1, true) == 103 and copy_list(1, false) == 1103
}
GI
./hellfire emit "$kernel/owner.hellfire" --library >"$kernel/owner.s"
equal 2 grep -c '^bl _gb_select_name$' "$kernel/owner.s"
equal 2 grep -c '^bl _gb_choose_list$' "$kernel/owner.s"
equal 104 ./hellfire call "$kernel/owner.hellfire" copy_text 1 true
equal 912 ./hellfire call "$kernel/owner.hellfire" copy_text 108789145 true
equal 103 ./hellfire call "$kernel/owner.hellfire" copy_list 1 true
equal true ./hellfire run "$kernel/owner.hellfire"

cat >"$kernel/returned.hellfire" <<'GI'
record Bundle { before: List<Int>, after: List<Int>, snapshot: List<Int>, label: Text }
fn collect(n: Int) -> Bundle {
    var xs = [n]
    old = xs
    var i = 0
    while i < n {
        set xs = append(xs, n + i)
        set i = i + 1
    }
    set xs = put(xs, 0, n + 4)
    return Bundle(old, xs, xs, text(xs[0]))
}
fn strings(value: Text, n: Int) -> List<Text> {
    var s = value
    var i = 0
    while i < n {
        set s = s + "w"
        if i >= 3 { return [s, s] }
        set i = i + 1
    }
    return [s, value]
}
fn main() -> Bool {
    b = collect(3)
    var edited = b.after
    set edited = put(edited, 0, -7)
    if b.before[0] != 3 or len(b.before) != 1 or len(b.after) != 4 or edited[0] != -7 { return false }
    if b.snapshot[0] != 7 or b.after[0] != 7 or b.label != "7" { return false }
    short = strings("a", 1)
    long = strings("b", 6)
    return short[0] == "aw" and short[1] == "a" and long[0] == "bwwww" and long[1] == "bwwww"
}
GI
./hellfire emit "$kernel/returned.hellfire" >"$kernel/returned.s"
sed -n '/^_g_collect:/,/^_g_strings:/p' "$kernel/returned.s" >"$kernel/bundle.s"
equal 2 grep -c '^bl _gi_retain$' "$kernel/bundle.s"
if grep -q '^bl _gi_drop$' "$kernel/bundle.s"; then failed 'Dropped owners just moved into a result'; fi
equal true ./hellfire run "$kernel/returned.hellfire"

cat >"$kernel/prior.hellfire" <<'GI'
record Note { title: Text, split: Int }
fn extend(n: Int, extra: Text, end: Int) -> Note {
    start = text(n) + " ("
    title = start + slice(extra, 0, end)
    return Note(title, byte_count(start))
}
fn changed(n: Int) -> Int {
    xs = [n, n + 4]
    ys = put(xs, 0, n + 1)
    return len(xs) * 100 + ys[0]
}
fn result(n: Int, extra: Text, end: Int) -> Int {
    entry = extend(n, extra, end)
    return entry.split * 100 + byte_count(entry.title)
}
fn preserved(n: Int) -> Int {
    token = text(n)
    longer = token + "row"
    return byte_count(token) * 100 + byte_at(token, 0) + byte_count(longer)
}
fn main() -> Bool {
    return result(2, "λ)", 3) == 306 and changed(7) == 208 and preserved(2) == 154
}
GI
./hellfire emit "$kernel/prior.hellfire" >"$kernel/prior.s"
sed -n '/^_g_extend:/,/^\.globl /p' "$kernel/prior.s" >"$kernel/start.s"
equal 1 grep -c '^bl _gi_add_borrowed_slice$' "$kernel/start.s"
if grep -q '^bl _gi_retain$' "$kernel/start.s"; then failed 'Copied a value just to save its length'; fi
equal true ./hellfire run "$kernel/prior.hellfire"
equal 505 ./hellfire call "$kernel/prior.hellfire" result 100 abc 0
equal 323 ./hellfire call "$kernel/prior.hellfire" result 7 abcdefghijklmnopqrst 20
reject Bounds ./hellfire call "$kernel/prior.hellfire" result 2 a -1
reject Utf8Boundary ./hellfire call "$kernel/prior.hellfire" result 2 λ 1

cat >"$kernel/equality.hellfire" <<'GI'
fn exact(a: Text, b: Text) -> Bool { return a == b }
fn blank(a: Text) -> Bool { return a == "" }
fn fixed(a: Text) -> Bool { return "hybrid" == a }
fn classify(a: Text) -> Bool {
    return a == "x" or "aj" == a or a == "XYZ" or a == "ping" or a == "Øabc" or "hybrid" == a or a == "a🙂Ω"
}
fn different(a: Text) -> Bool {
    return a != "x" and a != "aj" and a != "XYZ" and "ping" != a and a != "Øabc" and "hybrid" != a and a != "a🙂Ω"
}
fn changed(a: Text, b: Text) -> Bool {
    var value = a
    if value == "aj" { set value = b }
    return value == "XYZ"
}
fn digit(a: Text) -> Int {
    if a == "x" { return 1 }
    if a == "aj" { return 2 }
    if a == "XYZ" { return 3 }
    if a == "ping" { return 4 }
    if a == "Øabc" { return 5 }
    if a == "hybrid" { return 6 }
    if a == "a🙂Ω" { return 7 }
    return 0
}
fn skipped(a: Text, b: Text) -> Int {
    if a == "x" or b == "y" {
        if b == "z" { return 1 }
    }
    if b == "y" { return 2 }
    return 3
}
fn affix(a: Text) -> Bool { return a == "a\tb" or a == "a\\b" or a != "abcdefgh" }
GI
./hellfire emit "$kernel/equality.hellfire" --library >"$kernel/equality.s"
sed -n '/^_g_digit:/,/^_g_skipped:/p' "$kernel/equality.s" >"$kernel/digit.s"
equal 1 grep -c '^bl _gi_text_key$' "$kernel/digit.s"
equal 1 ./hellfire call "$kernel/equality.hellfire" skipped x z
equal 2 ./hellfire call "$kernel/equality.hellfire" skipped x y
equal 3 ./hellfire call "$kernel/equality.hellfire" skipped z z
./hellfire check "$kernel/equality.hellfire" --library --no-alloc classify
./hellfire build "$kernel/equality.hellfire" --library -o "$kernel/equality.o"
xcrun clang -O2 -Wall -Wextra -Werror -pedantic -std=c11 -Wl,-dead_strip tests/short_text.c "$kernel/equality.o" "$cached/host.o" "$cached/values.o" -o "$kernel/equality"
"$kernel/equality" || failed 'Packed text comparison read past the data or included spare capacity'
passed

printf 'PASS     Guarded loops, byte searches, short text, vector substitutions, checked arithmetic and equivalent function bodies\n'
