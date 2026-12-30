snapdir="$sandbox/snapshots"
mkdir "$snapdir"
cat >"$snapdir/stocks.hellfire" <<'GI'
record Lot { to: Int, counts: List<Int>, from: Int }
fn main(n: Int) -> Int {
    var counts = [2, 3, 7]
    saved = counts
    var log: List<Lot> = []
    var i = 0
    while i < n {
        a = (i + 1) % 3
        b = i % 3
        if i % 3 != 1 {
            set log = append(log, Lot(a, counts, b))
        }
        set counts = put(counts, a, counts[a] + 1)
        set counts = put(counts, b, counts[b] + i)
        set i = i + 1
    }
    var score = saved[0]
    var cursor = len(log) - 1
    while cursor >= 0 {
        lot = log[cursor]
        set score = score + counts[lot.to] - lot.counts[lot.to] + counts[lot.from] * 2 - lot.counts[lot.from]
        set counts = lot.counts
        set cursor = cursor - 1
    }
    return score
}
GI
./hellfire emit "$snapdir/stocks.hellfire" --variant snapshots --show-source >"$snapdir/projected.hellfire"
expect_status 0 PASS ./hellfire check "$snapdir/projected.hellfire" --entry main --strict --json
expect_status 0 MATCH ./hellfire compare "$snapdir/stocks.hellfire" "$snapdir/projected.hellfire" --arg n=-1..31 --json
expect_status 0 '"name":"snapshots"' ./hellfire optimize "$snapdir/stocks.hellfire" --arg n=0..4 --inputs 4 --json
sed 's/log\[cursor\]/log[0]/' "$snapdir/stocks.hellfire" >"$snapdir/order.hellfire"
sed 's/return score/return score + counts[1]/' "$snapdir/stocks.hellfire" >"$snapdir/escape.hellfire"
for negative in order escape; do
    reject NoTransformation ./hellfire emit "$snapdir/$negative.hellfire" --variant snapshots --show-source
done
sed '
    s/var cursor = len(log) - 1/var cursor = len(log)/
    s/while cursor >= 0 {/while cursor > 0 { set cursor = cursor - 1/
    /^        set cursor = cursor - 1$/d
    s/set i = i + 1/set counts = append(counts, i) set i = i + 1/
    s/return score/return score + len(counts)/
' "$snapdir/stocks.hellfire" >"$snapdir/reverse.hellfire"
./hellfire emit "$snapdir/reverse.hellfire" --variant snapshots --show-source >"$snapdir/previous.hellfire"
expect_status 0 MATCH ./hellfire compare "$snapdir/reverse.hellfire" "$snapdir/previous.hellfire" --arg n=-1..31 --json

printf '%s\n' 'fn exported(item: Lot) -> Int { return item.counts[item.to] }' >>"$snapdir/stocks.hellfire"
./hellfire emit "$snapdir/stocks.hellfire" --library --variant snapshots --show-source >"$snapdir/lib.hellfire"
equal 1 grep -c '^record Lot {' "$snapdir/lib.hellfire"

cat >"$snapdir/deferred.hellfire" <<'GI'
record Entry { cells: List<Int>, key: Int, score: Int }
fn main(n: Int) -> Int {
    var xs = [3, 8]
    var entries: List<Entry> = []
    set entries = append(entries, Entry(xs, n, 1 / (n + 5)))
    set xs = put(xs, 0, 9)
    item: Entry = entries[0]
    if n == 7 { return len(item.cells) }
    if n == -1 { return 9223372036854775807 - n + item.cells[item.key] }
    if n == 3 { fail("prior") }
    return item.cells[item.key] + item.score
}
GI
./hellfire build "$snapdir/deferred.hellfire" --variant snapshots -o "$snapdir/arm" >/dev/null
./hellfire emit "$snapdir/deferred.hellfire" --entry main --variant snapshots --target windows-x64 >"$snapdir/portable.c"
xcrun clang -Os -std=c11 -I "$root/runtime" "$snapdir/portable.c" -licucore -o "$snapdir/portable"
for snapshot_program in "$snapdir/arm" "$snapdir/portable"; do
    equal 3 "$snapshot_program" 0
    equal 8 "$snapshot_program" 1
    equal 2 "$snapshot_program" 7
    reject DivideByZero "$snapshot_program" -5
    reject Overflow "$snapshot_program" -1
    reject Bounds "$snapshot_program" 2
    reject prior "$snapshot_program" 3
done

# An update in the other branch cannot prove a captured index valid.
cat >"$snapdir/mixed.hellfire" <<'GI'
record Flag { bits: List<Bool>, at: Int }
record Count { values: List<Int>, at: Int }
fn changed(n: Int) -> Int {
    var bits = [false, true]
    var log: List<Flag> = []
    if n < 0 { set bits = put(bits, n, true) }
    else { set log = append(log, Flag(bits, n)) }
    set bits = put(bits, 0, true)
    k = 1
    set log = append(log, Flag(bits, k))
    set bits = put(bits, k, false)
    var total = 0
    var i = len(log)
    while i != 0 {
        set i = i - 1
        row = log[i]
        if n != 8 and bits[row.at] != row.bits[row.at] { set total = total + 1 }
        set bits = row.bits
    }
    return total
}
fn main(n: Int) -> Int {
    var xs = [40]
    var log: List<Count> = []
    k = 0
    set log = append(log, Count(xs, k))
    set xs = put(xs, k, n)
    row = log[0]
    return changed(n) + row.values[row.at] + xs[0]
}
GI
./hellfire emit "$snapdir/mixed.hellfire" --variant snapshots --show-source >"$snapdir/mixed-result.hellfire"
if grep -Eq '^record (Flag|Count) ' "$snapdir/mixed-result.hellfire"; then failed "Missed a scalar history"; fi
expect_status 0 MATCH ./hellfire compare "$snapdir/mixed.hellfire" "$snapdir/mixed-result.hellfire" --arg n=-1..8 --json
equal 48 ./hellfire run "$snapdir/mixed.hellfire" --variant snapshots 8
reject Bounds ./hellfire run "$snapdir/mixed.hellfire" --variant snapshots 2

cp "$snapdir/mixed.hellfire" "$snapdir/names.hellfire"
for snapshot_suffix in '' xx x xxxx xxx; do
    printf 'fn hellfire_cache_%sBool_probe() -> Bool { return false }\n' "$snapshot_suffix" >>"$snapdir/names.hellfire"
done
equal 48 ./hellfire run "$snapdir/names.hellfire" --variant snapshots 8
snapshot_suffix=$(printf '%04096d' 0 | tr 0 x)
printf 'fn hellfire_cache_%s() -> Bool { return false }\n' "$snapshot_suffix" >>"$snapdir/names.hellfire"
equal 48 ./hellfire run "$snapdir/names.hellfire" 8
reject NoTransformation ./hellfire emit "$snapdir/names.hellfire" --variant snapshots --show-source

# A mutable record initialized from history owns its fields. Updating either
# field must leave subsequent reads of the snapshot and current row unchanged.
cat >"$snapdir/independent.hellfire" <<'GI'
record Entry { cells: List<Int>, key: Int }
record Pair { old: Int, current: Int }
fn main(n: Int, key: Int) -> Int {
    var cells = [10, 20]
    var history: List<Entry> = []
    var i = 0
    while i < n {
        set history = append(history, Entry(cells, key))
        set cells = put(cells, key, 100 / (key + 1) + i)
        set i = i + 1
    }
    var score = 0
    set i = len(history)
    while i > 0 {
        set i = i - 1
        row = history[i]
        var pair = Pair(row.cells[row.key], cells[row.key])
        set pair = Pair(pair.old + 1, pair.current + 2)
        set score = score + pair.old * 1000 + row.cells[row.key] * 100 + pair.current * 10 + cells[row.key]
        set cells = row.cells
    }
    return score
}
GI
./hellfire emit "$snapdir/independent.hellfire" main >"$snapdir/independent.s"
grep -q '^bl _gi_probe$' "$snapdir/independent.s" || failed "Missed a verified history"
./hellfire build "$snapdir/independent.hellfire" -o "$snapdir/independent" >/dev/null
./hellfire emit "$snapdir/independent.hellfire" --target windows-x64 --entry main >"$snapdir/independent.c"
xcrun clang -Os -std=c11 -I "$root/runtime" "$snapdir/independent.c" -licucore -o "$snapdir/independent-portable"
for snapshot_program in "$snapdir/independent" "$snapdir/independent-portable"; do
    equal 0 "$snapshot_program" 0 -1
    equal 23570 "$snapshot_program" 1 1
    equal 80151 "$snapshot_program" 2 1
    reject DivideByZero "$snapshot_program" 1 -1
    reject Bounds "$snapshot_program" 1 2
done

# Two direct captures use the same original key and a changing selected key.
# The first row has no predecessor. Both keys must retain their captured values.
cat >"$snapdir/direct.hellfire" <<'GI'
record Snap { cells: List<Int>, selected: Int, original: Int }
fn main(key: Int) -> Int {
    var cells = [2, 3]
    var history: List<Snap> = []
    var selected = key
    set history = append(history, Snap(cells, selected, key))
    set cells = put(cells, key, 12 / (key + 1))
    set selected = 1
    set history = append(history, Snap(cells, selected, key))
    set cells = put(cells, selected, 20)
    var total = 0
    var i = len(history) - 1
    while i >= 0 {
        row = history[i]
        set total = total * 1000 + cells[row.selected] * 10 + cells[row.original]
        set cells = row.cells
        set i = i - 1
    }
    return total
}
GI
./hellfire emit "$snapdir/direct.hellfire" --variant snapshots --show-source >"$snapdir/direct-result.hellfire"
expect_status 0 PASS ./hellfire check "$snapdir/direct-result.hellfire" --entry main --strict --json
expect_status 0 MATCH ./hellfire compare "$snapdir/direct.hellfire" "$snapdir/direct-result.hellfire" --arg key=-2..3 --json
sed 's/^    set history = append.*/    if selected != 1 { & }/' "$snapdir/direct.hellfire" >"$snapdir/optional.hellfire"
./hellfire emit "$snapdir/optional.hellfire" --variant snapshots --show-source >"$snapdir/optional-result.hellfire"
expect_status 0 MATCH ./hellfire compare "$snapdir/optional.hellfire" "$snapdir/optional-result.hellfire" --arg key=-2..3 --json
