members="$sandbox/member-transfer"
mkdir "$members"
cat >"$members/check.hellfire" <<'GI'
record Box { rows: List<Int>, tag: Int }
fn add(rows: List<Int>, item: Int) -> List<Int> { return append(rows, item) }
fn replace(box: Box, other: Box) -> Box {
    changed = add(box.rows, other.rows[0])
    return Box(changed, box.tag)
}
fn held(box: Box, other: Box) -> Box {
    saved = other
    changed = add(box.rows, box.tag)
    return Box(changed, saved.rows[0])
}
fn incoming(box: Box, other: Box) -> Box {
    saved = other
    changed = add(box.rows, saved.rows[0])
    return Box(changed, box.tag)
}
fn held_rows(box: Box, other: Box) -> Box {
    saved = other.rows
    changed = add(box.rows, box.tag)
    return Box(changed, len(saved))
}
fn from_owner(box: Box, other: Box) -> Box {
    saved = other
    changed = add(box.rows, 8)
    return Box(changed, len(saved.rows))
}
fn count(box: Box, other: Box) -> Box {
    changed = add(box.rows, len(other.rows))
    return Box(changed, box.tag)
}
fn repeat(n: Int, which: Int) -> Int {
    var box = Box([n], 0)
    if which == 0 { set box = replace(box, box) }
    if which == 1 { set box = held(box, box) }
    if which == 2 { set box = incoming(box, box) }
    if which == 3 { set box = held_rows(box, box) }
    if which == 4 { set box = from_owner(box, box) }
    if which == 5 { set box = count(box, box) }
    if which == 0 or which == 2 or which == 5 { return box.rows[0] + box.rows[1] }
    return box.tag + box.rows[0]
}

record Cell { data: Int, extra: Int }
record Pair { cell: Cell, count: Int }
fn change_cell(q: Cell, n: Int) -> Cell { return Cell(q.data + n, q.extra + 2) }
fn assign(b: Pair, fresh: Cell) -> Pair { return Pair(fresh, b.count) }
fn rebuild(b: Pair, fresh: Cell) -> Pair { return Pair(Cell(fresh.data + 1, fresh.extra), b.count) }
fn indirect(b: Pair, fresh: Cell) -> Pair { return assign(b, Cell(fresh.data + 1, fresh.extra)) }
fn automatic(b: Pair, n: Int) -> Pair {
    changed = change_cell(b.cell, n)
    return rebuild(b, changed)
}
fn forwarded(b: Pair, n: Int) -> Pair {
    changed = change_cell(b.cell, n)
    return indirect(b, changed)
}
fn direct(b: Pair, n: Int) -> Pair {
    changed = change_cell(b.cell, n)
    return assign(b, Cell(changed.data + 1, changed.extra))
}
fn nested(n: Int, which: Int) -> Int {
    var b = Pair(Cell(n, 1), 2)
    if which == 6 { set b = automatic(b, n) }
    if which == 7 { set b = forwarded(b, n) }
    if which == 8 { set b = direct(b, n) }
    return b.cell.data + b.cell.extra + b.count
}

record Ledger { book: Box, visits: Int }
fn push_row(xs: List<Int>, v: Int) -> List<Int> {
    pos = v % 3
    if pos == len(xs) { return append(xs, v) }
    return put(xs, pos, v)
}
fn enter(book: Box, v: Int) -> Box {
    fresh = push_row(book.rows, v)
    return Box(fresh, book.tag + 1)
}
fn visits(a: Ledger) -> Int { return a.visits }
fn finish(a: Ledger, updated: Box, delta: Int) -> Ledger {
    prior = visits(a)
    return Ledger(updated, prior + delta)
}
fn log_entry(a: Ledger, amount: Int) -> Ledger {
    updated = enter(a.book, amount)
    return finish(a, updated, updated.tag * 2 - 2 * a.book.tag)
}
fn run(n: Int) -> Int {
    var s = Ledger(Box([], 0), 0)
    var saved = s
    var i = 0
    while i < n {
        if i == 3 { set saved = s }
        set s = log_entry(s, i)
        set i = i + 1
    }
    return s.visits + s.book.tag + s.book.rows[(n-1)%3] + saved.book.rows[1]
}

record Memo { words: List<Text>, total: Int }
fn overwrite(xs: List<Text>, a: Text) -> List<Text> { return put(xs, 0, a) }
fn edit(m: Memo, old: Text, j: Int) -> Memo {
    first = old
    alias = first
    fresh = overwrite(m.words, text(j))
    return Memo(fresh, m.total + byte_count(alias))
}
fn spell(n: Int) -> Int {
    var m = Memo(["start"], 0)
    var i = 0
    while i < n {
        set m = edit(m, m.words[0], i)
        set i = i + 1
    }
    return m.total + byte_count(m.words[0])
}
fn main(n: Int, which: Int) -> Int {
    if which < 6 { return repeat(n, which) }
    if which < 9 { return nested(n, which) }
    if which == 9 { return run(n) }
    return spell(n)
}
GI
./hellfire build "$members/check.hellfire" -o "$members/arm"
./hellfire emit "$members/check.hellfire" --target windows-x64 --entry main >"$members/program.c"
xcrun clang -Os -std=c11 -Wall -Wextra -Werror -pedantic "$members/program.c" -licucore -o "$members/portable"
./hellfire emit "$members/check.hellfire" --library --entry run >"$members/moves.s"
./hellfire emit "$members/check.hellfire" --library --entry run --target windows-x64 >"$members/moves.c"
equal 2 grep -c '^bl _gi_take_member$' "$members/moves.s"
equal 2 grep -c 'gi_take_member(v' "$members/moves.c"
for binary in "$members/arm" "$members/portable"; do
    for which in 0 1 2; do equal 42 "$binary" 21 "$which"; done
    for which in 3 4 5; do equal 22 "$binary" 21 "$which"; done
    for which in 6 7 8; do equal 42 "$binary" 18 "$which"; done
    equal 16 "$binary" 4 9
    equal 2048 "$binary" 512 9
    reject Bounds "$binary" 2 9
    equal 5 "$binary" 0 10
    equal 195 "$binary" 100 10
done

cat >"$members/lengths.hellfire" <<'GI'
record Log { rows: List<Text>, total: Int }
fn add(xs: List<Text>, value: Text) -> List<Text> { return append(xs, value) }
fn replace(xs: List<Text>, value: Text) -> List<Text> { return put(xs, 0, value) }
fn record_size(s: Log, old: Text) -> Log {
    more = add(s.rows, "end")
    return Log(more, len(s.rows) * 100 + len(more) * 10 + byte_count(old))
}
fn rewrite(s: Log, old: Text) -> Log {
    alias = old
    word = replace(s.rows, "q")
    return Log(word, s.total + byte_count(alias) + byte_count(old))
}
fn main(n: Int) -> Int {
    var s = Log(["é" + text(n)], 0)
    set s = record_size(s, s.rows[0])
    set s = rewrite(s, s.rows[0])
    return s.total + byte_count(s.rows[0])
}
GI
./hellfire emit "$members/lengths.hellfire" --library --entry main >"$members/lengths.s"
equal 2 grep -c '^bl _gi_take_member$' "$members/lengths.s"

cat >"$members/destination.hellfire" <<'GI'
record Pair { total: Int, label: Text }
record Seed { number: Int }
fn initial(s: Seed) -> Pair { return Pair(s.number + 11, "ok") }
fn keep(p: Pair, n: Int) -> Pair {
    if false { return initial(Seed(n)) }
    return p
}
fn add(n: Int, p: Pair) -> Pair { return Pair(p.total + n, p.label) }
fn reset(p: Pair, n: Int) -> Pair { return Pair(n, text(n)) }
fn advance(p: Pair, n: Int) -> Pair {
    if n < 0 { return add(-n, p) }
    if n < 5 { return add(n * 2, p) }
    if n == 5 { return add(n - 4, p) }
    return add(n, p)
}
fn main(n: Int) -> Int {
    seed = Seed(n)
    var p = initial(seed)
    if p.total != n + 11 { fail("Unexpected initial value") }
    set p = keep(p, n)
    if n < 0 { set p = reset(p, n) }
    before = p
    set p = advance(p, n)
    if before.label != p.label { fail("Lost label") }
    return before.total * 100 + p.total
}
GI
./hellfire emit "$members/destination.hellfire" --entry main >"$members/destination.s"
grep -q '^b _go_add$' "$members/destination.s" || failed 'Missing branch from ordinary to reusable record constructor'
passed
for case_name in lengths destination; do
    ./hellfire build "$members/$case_name.hellfire" -o "$members/$case_name.arm"
    ./hellfire emit "$members/$case_name.hellfire" --target windows-x64 --entry main >"$members/$case_name.c"
    xcrun clang -Os -std=c11 -Wall -Wextra -Werror -pedantic "$members/$case_name.c" -licucore -o "$members/$case_name.cbin"
done
for target in arm cbin; do
    equal 130 "$members/lengths.$target" 1
    equal 142 "$members/lengths.$target" 12345
    equal 1111 "$members/destination.$target" 0
    equal 1523 "$members/destination.$target" 4
    equal 1617 "$members/destination.$target" 5
    equal 2233 "$members/destination.$target" 11
    equal -700 "$members/destination.$target" -7
    reject Overflow "$members/destination.$target" 9223372036854775807
done
echo 'PASS     Last-use field updates, snapshots, prior projections and record destinations'
