explore="$sandbox/native exploration"
mkdir "$explore"
cat >"$explore/kernel.hellfire" <<'GI'
fn reference(keys: List<Text>, query: Text) -> List<Int> {
    var hits: List<Int> = []
    var i = 0
    while i < len(keys) {
        key = keys[i]
        if text_find(key, query) >= 0 { set hits = append(hits, i) }
        set i = i + 1
    }
    return hits
}

fn recognized(query: Text, keys: List<Text>) -> List<Int> {
    var i = 0
    var hits: List<Int> = []
    while i < len(keys) {
        if text_find(keys[i], query) >= 0 { set hits = append(hits, i) }
        set i = i + 1
    }
    return hits
}

fn verify_scan(keys: List<Text>, q: Text) -> Int {
    expected = reference(keys, q)
    actual = text_filter(keys, q)
    automatic = recognized(q, keys)
    if actual != expected or actual != automatic { fail("Unexpected filter result on " + q + " size " + text(len(keys))) }
    if append(actual, -1) != append(expected, -1) { fail("Append failed") }
    if len(actual) > 0 and put(actual, 0, -2) != put(expected, 0, -2) { fail("Put failed") }
    return len(actual)
}

fn main(size: Int) -> Int {
    var keys: List<Text> = []
    var i = 0
    while i < size {
        bases = ["🌲", "0123456789ABCDEF", "abcdefgabcdefghijk123456789", ""]
        set keys = append(keys, text_repeat("a", i % 53) + bases[i % len(bases)] + "z")
        set i = i + 1
    }
    queries = ["", "z", "a", "🌲", "0", "EFz", "Z", "b", "✨", "123", "aa", "aaz", "aazzz", "12345", "123456", "1234567", "12345678", "aaaaaaz", "azaa", "a0za", "1a34", "9BBDEFG8", text_repeat("a", 39), text_repeat("a", 71)]
    var k = 0
    while k < len(queries) {
        baseline = verify_scan(keys, queries[k])
        if size > 1 {
            changed = put(keys, 1, "z🌲")
            again = verify_scan(changed, queries[k])
        }
        set k = k + 1
    }
    return size
}
GI
./hellfire emit "$explore/kernel.hellfire" main >"$explore/kernel.s"
grep -A4 '^_g_recognized:' "$explore/kernel.s" | grep -q '^b _gi_borrow_filter$' || failed 'Ordinary full-filter lowering missing'
passed
./hellfire build "$explore/kernel.hellfire" -o "$explore/kernel" >/dev/null
for width in 0 1 7 15 16 17 127 128 129 255 256 257 511 512 513 16400; do
    equal "$width" "$explore/kernel" "$width"
done

cat >"$explore/subset.hellfire" <<'GI'
fn selected(rows: List<Int>, query: Text, keys: List<Text>) -> List<Int> {
    var hits: List<Int> = []
    var i = 0
    while i < len(rows) {
        key = rows[i]
        if text_find(keys[key], query) >= 0 { set hits = append(hits, key) }
        set i = i + 1
    }
    return hits
}

fn reference(rows: List<Int>, query: Text, keys: List<Text>) -> List<Int> {
    var hits: List<Int> = []
    var i = 0
    while i < len(rows) {
        key = rows[i]
        match = text_find(keys[key], query)
        if match >= 0 { set hits = append(hits, key) }
        set i = i + 1
    }
    return hits
}

fn guarded(rows: List<Int>, query: Text, keys: List<Text>, start: Int, watch: Int) -> Int {
    var hits: List<Int> = []
    var cursor = 0
    var i = start
    if watch < 0 { set hits = append(hits, 77) }
    while i < len(rows) {
        row = rows[i]
        if text_find(keys[row], query) >= 0 {
            if watch > 0 and row == watch { set cursor = len(hits) }
            set hits = append(hits, row)
        }
        set i = i + 1
    }
    return i * 100 + len(hits) * 10 + cursor
}

fn main(n: Int, query: Text, first: Int) -> Int {
    var rows = [first, 0, 0]
    var keys = ["abc", "🌲"]
    probe = [1, 0, 1, 0, 1]
    if guarded(probe, "🌲", keys, 0, 0) != 530 or guarded(probe, "", keys, 0, 1) != 554 { fail("Guarded sparse filter") }
    if guarded(probe, "🌲", keys, 1, 0) != 520 or guarded(probe, "🌲", keys, 0, -1) != 540 { fail("Sparse scalar fallback") }
    if n < 0 { return guarded(rows, query, keys, n + 1, 0) }
    var i = 0
    while i < n {
        set keys = append(keys, text(i) + "ab")
        set rows = append(rows, n - i)
        set i = i + 1
    }
    a = put(rows, 1, 1)
    b = put(keys, 1, "ab🌲")
    if selected(a, query, b) != reference(a, query, b) { fail("Unexpected sparse result") }
    result = selected(rows, query, keys)
    if result != reference(rows, query, keys) { fail("Unexpected flat result") }
    return len(result)
}
GI
./hellfire emit "$explore/subset.hellfire" main >"$explore/subset.s"
grep -q '^b _gi_borrow_filter_rows' "$explore/subset.s" || failed 'Subset filtering missed the ordinary build'
grep -q '^bl _gi_borrow_filter_rows' "$explore/subset.s" || failed 'Guarded subset filtering lost its fast path'
grep -q '^Lir.*scalar:' "$explore/subset.s" || failed 'Guarded subset filtering bypassed register allocation'
passed
./hellfire build "$explore/subset.hellfire" -o "$explore/subset" >/dev/null
equal 16403 "$explore/subset" 16400 "" 0
equal 16402 "$explore/subset" 16400 ab 0
equal 1 "$explore/subset" 16400 🌲 0
equal 0 "$explore/subset" 16400 absent 0
reject Bounds "$explore/subset" 4 "" 8
reject Bounds "$explore/subset" 5 a -1
reject Bounds "$explore/subset" -1 "" 2
reject Bounds "$explore/subset" -2 "" 0

cat >"$explore/history.hellfire" <<'GI'
record View {
    keys: List<Text>,
    visible: List<Int>,
    cursor: Int
}

fn has(haystack: Text, needle: Text) -> Bool {
    return text_find(haystack, needle) >= 0
}

fn select(keys: List<Text>, query: Text, target: Int, bound: List<Int>) -> View {
    var hits: List<Int> = []
    var i = 0
    var pos = 0
    if query == "" {
        while i < len(bound) {
            if target != 0 and bound[i] == target { set pos = i }
            set hits = append(hits, i)
            set i = i + 1
        }
    } else {
        while i < len(bound) {
            if has(keys[i], query) {
                if target != 0 and bound[i] == target { set pos = len(hits) }
                set hits = append(hits, i)
            }
            set i = i + 1
        }
    }
    return View(keys, hits, pos + i)
}

fn main(q: Text, mode: Int) -> Int {
    var view = View(["abcdef", "a", "🌲", "acd", "z"], [], 0)
    var ids = [1, 2, 3, 4, 5]
    queries = ["", "a", "ab", "a", "a", "ac", q, "🌲", "🌲a", "🌲", "", "a", "z"]
    var total = 0
    var i = 0
    while i < len(queries) {
        if i == 2 and mode == 1 { set view = View(put(view.keys, 2, "ab"), view.visible, 0) }
        if i == 2 and mode == 2 { set view = View(view.keys, [99], 0) }
        if i == 3 and mode == 3 { set view = View(view.keys, view.visible, 0) }
        if i == 2 and mode == 4 { set ids = [1, 2, 3] }
        if i == 2 and mode == 5 { set ids = append(ids, 6) }
        set view = select(view.keys, queries[i], mode % 6, ids)
        set total = (total * 13 + view.cursor) % 700001
        var k = 0
        while k < len(view.visible) {
            set total = (total * 31 + view.visible[k]) % 700001
            set k = k + 1
        }
        set i = i + 1
    }
    return total
}
GI
./hellfire emit "$explore/history.hellfire" main >"$explore/history.s"
grep -q 'bl _gi_borrow_filter' "$explore/history.s" || failed 'Embedded filter missed the ordinary build'
equal 2 grep -c '^Lir.*scalar:' "$explore/history.s"
passed
./hellfire emit "$explore/history.hellfire" --variant adaptive --show-source >"$explore/cached.hellfire"
grep -q 'text_filter(' "$explore/cached.hellfire" || failed 'Full scans should use the native kernel'
passed
printf '%s\n' '[["a",0],["ab",1],["🙂,z",2],["",3],["x",4],["a",5]]' >"$explore/queries.json"
expect_status 0 '"status":"MATCH"' ./hellfire compare "$explore/history.hellfire" "$explore/cached.hellfire" --workloads "$explore/queries.json" --arg mode=0..8 --json
json_value checked 15
json_value original_failures 2
json_value proven false
sed 's/while i < len(bound)/while (len(bound)) > i/; s/target != 0/0 != target/g; s/i + 1/1 + i/; s/if has(keys\[i\], query)/key: Text = (keys[i]) if has(key, query)/' "$explore/history.hellfire" >"$explore/reversed.hellfire"
./hellfire emit "$explore/reversed.hellfire" --entry main --variant stream >"$explore/reversed.s"
grep -q '^bl _gi_range' "$explore/reversed.s" || failed 'Reversed range missed its kernel'
grep -q '^bl _gi_borrow_filter' "$explore/reversed.s" || failed 'Named row missed its filter'
passed
for variant in stream stream+adaptive stream+indexed stream+postings; do
    ./hellfire emit "$explore/reversed.hellfire" --variant "$variant" --show-source >"$explore/ordered.hellfire"
    expect_status 0 MATCH ./hellfire compare "$explore/reversed.hellfire" "$explore/ordered.hellfire" --workloads "$explore/queries.json" --arg mode=0..8 --json
    json_value checked 15
    json_value original_failures 2
done

expect_status 1 '"name":"stream+postings"' ./hellfire optimize "$explore/reversed.hellfire" --inputs a,5 --json
json_value status FAIL
json_value candidates.0.samples 0
grep -Fq '"selected":null' "$sandbox/report.json" || failed 'Selected a candidate after a workload failure'
passed

cat >"$explore/positions.hellfire" <<'GI'
fn stride() -> Int { return 1 }
fn main(data: Text, bias: Int) -> Int {
    var offsets: List<Int> = []
    var i = 0
    while i < byte_count(data) {
        if byte_at(data, i) == 44 { set offsets = append(offsets, i) }
        set i = i + 1
    }
    var j = 0
    var hash = 0
    while j < len(offsets) {
        set hash = (hash * 31 + offsets[j]) % 1000003
        set j = j + stride()
    }
    return hash + j + bias
}
GI
sed 's/stride() -> Int { return 1/marker() -> Int { return 44/; s/== 44/== marker()/; s/j + stride()/j + 1/' "$explore/positions.hellfire" >"$explore/delimiters.hellfire"
printf '%s\n' '[["a,b,c,,d",0]]' >"$explore/positions.json"
for source in positions delimiters; do
    expect_status 0 '"name":"specialize+stream"' ./hellfire optimize "$explore/$source.hellfire" --workloads "$explore/positions.json" --arg bias=4..7 --json
    json_value paths_tested 5
    json_value regressions_observed 0
done
json_value workloads.0.candidates.1.duplicate_of 0
json_value workloads.0.candidates.1.samples 0
./hellfire emit "$explore/positions.hellfire" --variant specialize+stream --show-source >"$explore/flattened.hellfire"
sed 's/return hash + j + bias/if bias == 7 { return -1 } return hash + j + bias/' "$explore/positions.hellfire" >"$explore/changed-bias.hellfire"
expect_status 0 MEASURED ./hellfire optimize "$explore/positions.hellfire" --candidate "$explore/flattened.hellfire" --candidate "$explore/positions.hellfire" --candidate "$explore/changed-bias.hellfire" --workloads "$explore/positions.json" --arg bias=4..7 --json
json_value regressions_observed 1
json_value workloads.0.candidates.1.allocations 0
json_value workloads.0.candidates.2.duplicate_of 0
json_value workloads.0.candidates.3.counterexample.inputs.1 7
json_value workloads.0.candidates.3.samples 0
if grep -Fq '"name":"specialize+stream"' "$sandbox/report.json"; then failed 'Rebuilt an explicit candidate'; fi
passed

cat >"$explore/typed.hellfire" <<'GI'
fn contains(needle: Text, key: Text) -> Bool { return -1 < text_find_from(key, needle, 0) }
fn add(rows: List<Int>, row: Int) -> List<Int> { return append(rows, row) }
fn select(rows: List<Int>, keys: List<Text>, query: Text) -> List<Int> {
    var i = 0
    var hits: List<Int> = []
    while len(rows) > i {
        index: Int = rows[i]
        key: Text = keys[index]
        if contains(query, key) { set hits = add(hits, index) }
        set i = 1 + i
    }
    return hits
}
fn main(q: Text, row: Int) -> Int {
    hits = select([2, 0, row, 2, 1, 1], ["abc", "x", "🌲q"], q)
    if len(hits) == 0 { return 0 }
    return 10 * len(hits) + hits[len(hits) - 1]
}
GI
./hellfire emit "$explore/typed.hellfire" --entry main --variant stream >"$explore/typed.s"
grep -q '^b _gi_borrow_filter_rows' "$explore/typed.s" || failed 'Typed rows missed sparse filtering'
passed
./hellfire emit "$explore/typed.hellfire" --variant stream --show-source >"$explore/direct.hellfire"
printf '%s\n' '[["a",0],["🌲",1],["x",2],["",1],["",3],["",0],["a",-1]]' >"$explore/typed.json"
expect_status 0 MATCH ./hellfire compare "$explore/typed.hellfire" "$explore/direct.hellfire" --workloads "$explore/typed.json" --json
json_value original_failures 2
sed 's/set hits = add/if 0 < index and key == "" { fail("empty") } set hits = add/' "$explore/typed.hellfire" >"$explore/retained-key.hellfire"
reject NoTransformation ./hellfire emit "$explore/retained-key.hellfire" --variant stream --show-source
sed 's/keys: List<Text>/input: List<Text>/; /var hits/i\
    var keys = input
s/set hits = add/if 0 < index { set keys = [] } set hits = add/' "$explore/typed.hellfire" >"$explore/changed-keys.hellfire"
reject NoTransformation ./hellfire emit "$explore/changed-keys.hellfire" --variant stream --show-source
for expression in 'return append' 'return -1'; do
    sed "s/$expression/observed = observe(4) $expression/" "$explore/typed.hellfire" >"$explore/callback.hellfire"
    printf '\nhost fn observe(n: Int) -> Int\n' >>"$explore/callback.hellfire"
    reject NoTransformation ./hellfire emit "$explore/callback.hellfire" --library --entry main --variant stream --show-source
done

cat >"$explore/count-only.hellfire" <<'GI'
fn keep(a: List<Int>, value: Int) -> List<Int> { return append(a, value) }
fn main(size: Int, divisor: Int) -> Int {
    var values: List<Int> = []
    var i = 0
    while size > i {
        if i % divisor == 0 { set values = keep(values, i) }
        if i % 3 == 2 { set values = append(values, 0) }
        set i = 1 + i
    }
    return (len(values))
}
GI
./hellfire emit "$explore/count-only.hellfire" --variant series --show-source >"$explore/count.hellfire"
grep -q 'var values = 0' "$explore/count.hellfire" || failed 'Missing scalar count'
expect_status 0 MATCH ./hellfire compare "$explore/count-only.hellfire" "$explore/count.hellfire" --arg size=-1..12 --arg divisor=-2..3 --json
json_value checked 84
json_value original_failures 12
sed 's/keep(values, i)/keep(values, i \/ (size - 3))/' "$explore/count-only.hellfire" >"$explore/checked-value.hellfire"
reject NoTransformation ./hellfire emit "$explore/checked-value.hellfire" --variant series --show-source
reject DivideByZero ./hellfire run "$explore/checked-value.hellfire" 3 1
sed 's/keep(values, i)/keep(values, observe(i))/' "$explore/count-only.hellfire" >"$explore/observed-value.hellfire"
printf '\nhost fn observe(n: Int) -> Int\n' >>"$explore/observed-value.hellfire"
reject NoTransformation ./hellfire emit "$explore/observed-value.hellfire" --library --entry main --variant series --show-source
sed 's/if i % 3/if len(values) % 3/' "$explore/count-only.hellfire" >"$explore/observed-list.hellfire"
reject NoTransformation ./hellfire emit "$explore/observed-list.hellfire" --variant series --show-source

cat >"$explore/counts.hellfire" <<'GI'
fn quantity(rows: List<Int>) -> Int { return len(rows) }
fn main(n: Int, divisor: Int) -> Int {
    var evens: List<Int> = []
    var rest: List<Int> = []
    var i = 0
    while n > i {
        if i % divisor == 0 { set evens = append(evens, i) }
        if i % 3 != 1 { set rest = append(rest, i) }
        set i = 1 + i
    }
    return ((quantity((evens))) * 97 + len(rest)) / (divisor - 2) + len(evens)
}
GI
./hellfire emit "$explore/counts.hellfire" --variant series --show-source >"$explore/scalars.hellfire"
if grep -q 'append(' "$explore/scalars.hellfire"; then failed 'Missed independent counts'; fi
passed
expect_status 0 MATCH ./hellfire compare "$explore/counts.hellfire" "$explore/scalars.hellfire" --arg n=-1..12 --arg divisor=-2..3 --json
json_value checked 84
json_value original_failures 26
sed 's/+ len(evens)/+ evens[0]/' "$explore/counts.hellfire" >"$explore/count-partial.hellfire"
./hellfire emit "$explore/count-partial.hellfire" --variant series --show-source >"$explore/count-retained.hellfire"
grep -q 'append(evens,' "$explore/count-retained.hellfire" || failed 'Removed a list with indexed reads'
grep -q 'var rest = 0' "$explore/count-retained.hellfire" || failed 'Missed the independent count'
passed
expect_status 0 MATCH ./hellfire compare "$explore/count-partial.hellfire" "$explore/count-retained.hellfire" --arg n=-1..12 --arg divisor=-2..3 --json
json_value checked 84
json_value original_failures 36

./hellfire emit "$explore/history.hellfire" --variant indexed --show-source >"$explore/indexed.hellfire"
grep -q 'archive: List<' "$explore/indexed.hellfire" || failed 'Missing bounded short-query cache'
passed
expect_status 0 '"status":"MATCH"' ./hellfire compare "$explore/history.hellfire" "$explore/indexed.hellfire" --workloads "$explore/queries.json" --arg mode=0..8 --json
json_value checked 15
json_value original_failures 2
sed 's/fn select(keys: List<Text>/fn select(input: List<Text>/; /fn select(input:/a\
    var keys = input\
    if query == "" { set keys = put(keys, 2, "ab") }\
    if query == "ab" { set keys = put(keys, 0, "x") }
' "$explore/history.hellfire" >"$explore/mutable.hellfire"
for implementation in indexed postings; do
    ./hellfire emit "$explore/mutable.hellfire" --variant "$implementation" --show-source >"$explore/invalidated.hellfire"
    expect_status 0 '"status":"MATCH"' ./hellfire compare "$explore/mutable.hellfire" "$explore/invalidated.hellfire" --workloads "$explore/queries.json" --arg mode=0..8 --json
done
grep -q 'archive: List<List<Int>>' "$explore/invalidated.hellfire" || failed 'Missing character posting lists'
grep -q 'letters = ""' "$explore/invalidated.hellfire" || failed 'Missing index invalidation'
passed
cp "$explore/history.hellfire" "$explore/hosted.hellfire"
printf '\nhost fn log_once(value: Int) -> Int\nfn execute(q: Text, mode: Int) -> Int { return log_once(main(q, mode)) }\n' >>"$explore/hosted.hellfire"
./hellfire emit "$explore/hosted.hellfire" --library --entry execute --variant indexed --show-source >"$explore/hosted-index.hellfire"
grep -q '^host fn log_once' "$explore/hosted-index.hellfire" || failed 'Lost host import during rewrite'
grep -q 'archive: List<' "$explore/hosted-index.hellfire" || failed 'Missed private history with a host wrapper'
./hellfire build "$explore/hosted.hellfire" --library --entry execute --variant indexed -o "$explore/hosted.o"
xcrun nm -gU "$explore/hosted.o" >"$explore/exports"
equal _g_execute awk '$NF ~ /^_go?_/ { print $NF }' "$explore/exports"
./hellfire emit "$explore/hosted.hellfire" --library --entry execute --target windows-x64 --variant indexed >"$explore/hosted.c"
grep -q '^extern GiWord g_log_once' "$explore/hosted.c" || failed 'Lost external call in Windows version'
passed
reject NoTransformation ./hellfire emit "$explore/hosted.hellfire" --library --entry select --variant indexed --show-source
reject NoTransformation ./hellfire emit "$explore/hosted.hellfire" --library --variant indexed --show-source
cp "$explore/hosted.hellfire" "$explore/nested.hellfire"
printf 'record Folder { views: List<List<View>> }\nhost fn load() -> List<Folder>\n' >>"$explore/nested.hellfire"
reject NoTransformation ./hellfire emit "$explore/nested.hellfire" --library --entry execute --variant indexed --show-source
reject NoTransformation ./hellfire emit "$explore/nested.hellfire" --library --entry execute --variant postings --show-source
printf 'host fn inspect(view: View) -> Int\n' >>"$explore/hosted.hellfire"
reject NoTransformation ./hellfire emit "$explore/hosted.hellfire" --library --entry main --variant indexed --show-source
./hellfire emit "$explore/history.hellfire" --target windows-x64 --entry main --variant indexed >"$explore/standalone.c"
xcrun clang -O2 -Wall -Wextra -Werror -pedantic -std=c11 "$explore/standalone.c" -licucore -o "$explore/standalone"
equal "$(./hellfire run "$explore/history.hellfire" abc 0)" "$explore/standalone" abc 0
reject 'standalone ARM64' ./hellfire emit "$explore/history.hellfire" --target windows-x64 --variant register

cp "$explore/history.hellfire" "$explore/observable.hellfire"
printf '\n%s\n' 'record Item { views: List<View> } fn same(x: Item, y: Item) -> Bool { return x == y }' >>"$explore/observable.hellfire"
reject NoTransformation ./hellfire emit "$explore/observable.hellfire" --variant adaptive --show-source
reject NoTransformation ./hellfire emit "$explore/observable.hellfire" --variant indexed --show-source
reject NoTransformation ./hellfire emit "$explore/observable.hellfire" --variant postings --show-source
sed 's/return text_find(haystack, needle) >= 0/return byte_count(haystack) == byte_count(needle)/' "$explore/history.hellfire" >"$explore/opaque.hellfire"
reject NoTransformation ./hellfire emit "$explore/opaque.hellfire" --variant adaptive --show-source

cat >"$explore/session.hellfire" <<'GI'
record Marker { cursor: Int, keep: Bool }
record Session { keys: List<Text>, rows: List<Int>, marker: Marker }
fn search(keys: List<Text>, query: Text, marker: Marker, target: Int) -> Session {
    var rows: List<Int> = []
    var i = 0
    var cursor = marker.cursor
    if query == "" {
        while i < len(keys) {
            if target != 0 and i == target { set cursor = i }
            set rows = append(rows, i)
            set i = i + 1
        }
    } else {
        while i < len(keys) {
            if text_find(keys[i], query) >= 0 {
                if target != 0 and i == target { set cursor = len(rows) }
                set rows = append(rows, i)
            }
            set i = i + 1
        }
    }
    return Session(keys, rows, Marker(cursor, marker.keep))
}
fn main(count: Int, seed: Int) -> Int {
    samples = ["a", "🌲b", "abc", "x", "aba", "y", "ab🌲", "z", "", "q"]
    var keys: List<Text> = []
    var i = 0
    while i < count {
        set keys = append(keys, text(i) + samples[(i + seed) % len(samples)])
        set i = i + 1
    }
    var view = search(keys, "", Marker(0, true), 1)
    queries = ["a", "", "b", "ba", "b", "", "x", "", "b", "b", "ab", "abc", "ab", "🌲", "", "q", "r", "s", "t", "u", "v", "w", "🌲"]
    var result = 0
    set i = 0
    while i < 80 {
        if count > 0 and (seed + i) % 29 == 0 {
            changed = put(view.keys, i % count, samples[i % len(samples)])
            set view = Session(changed, view.rows, view.marker)
        }
        var target = 0
        if i % 11 == seed % 11 { set target = seed + 1 }
        set view = search(view.keys, queries[(i + seed) % len(queries)], Marker(view.marker.cursor, true), target)
        var j = 0
        while j < len(view.rows) {
            set result = (result * 11 + view.rows[j]) % 810119
            set j = j + 1
        }
        set result = (result * 19 + view.marker.cursor) % 810119
        set i = i + 1
    }
    return result
}
GI
printf '%s\n' '[[0,0],[1,1],[32,17],[128,3],[129,11],[514,8]]' >"$explore/session.json"
for implementation in indexed postings fused; do
    ./hellfire emit "$explore/session.hellfire" --variant "$implementation" --show-source >"$explore/$implementation-session.hellfire"
    expect_status 0 MATCH ./hellfire compare "$explore/session.hellfire" "$explore/$implementation-session.hellfire" --workloads "$explore/session.json" --arg seed=0..8 --arg count=96 --json
    json_value checked 15
    json_value original_failures 0
done
sed 's/^    queries = .*/    queries = ["🌲", "z", "a", "🌲", "abc", "ç", "界", "é", "x", "🌲b", "q", "aa", "a", "xx", "u", "b", "o", "k", "l", "s", "t", "w", "d", "g", "f", "v", "j", "👩", "y", "ab", "🌲", "é", "abc", "a", "z"]/' "$explore/session.hellfire" >"$explore/cap.hellfire"
./hellfire emit "$explore/cap.hellfire" --variant postings --show-source >"$explore/cap-postings.hellfire"
expect_status 0 MATCH ./hellfire compare "$explore/cap.hellfire" "$explore/cap-postings.hellfire" --workloads "$explore/session.json" --json
./hellfire emit "$explore/cap.hellfire" --target windows-x64 --entry main --variant postings >"$explore/postings.c"
xcrun clang -O2 -Wall -Wextra -Werror -pedantic -std=c11 "$explore/postings.c" -licucore -o "$explore/postings"
equal "$(./hellfire run "$explore/cap.hellfire" 514 8)" "$explore/postings" 514 8

cat >"$explore/sorted.hellfire" <<'GI'
fn table() -> Text { return "abbdxy" }
fn unpack(data: Text, i: Int) -> Int { return byte_at(data, i) }
fn rank(data: Text, code: Int) -> Int {
    var lo = 0
    var hi = byte_count(data) / 1
    while lo < hi {
        mid = (lo + hi) / 2
        if unpack(data, mid) <= code { set lo = mid + 1 } else { set hi = mid }
    }
    return lo
}
fn exact(key: Int) -> Int {
    pos = rank(table(), key) - 1
    if pos >= 0 and unpack(table(), pos) == key { return pos + 1 }
    return 0
}
fn shifted(key: Int) -> Int {
    pos = rank(table(), key) - 1 - 1
    if pos >= 0 and unpack(table(), pos) == key { return pos + 1 }
    return 0
}
fn main(key: Int) -> Int {
    return rank(table(), key) * 100 + exact(key) * 10 + shifted(key)
}
GI
./hellfire emit "$explore/sorted.hellfire" --variant lookup --show-source >"$explore/table.hellfire"
grep -q '_data = "' "$explore/table.hellfire" || failed 'Missing sparse exact lookup'
grep -q 'if pos >= 0 and unpack' "$explore/table.hellfire" || failed 'Removed a required key comparison'
passed
printf '%s\n' '[[-9223372036854775807],[-1],[0],[9223372036854775807]]' >"$explore/limits.json"
expect_status 0 '"status":"MATCH"' ./hellfire compare "$explore/sorted.hellfire" "$explore/table.hellfire" --workloads "$explore/limits.json" --arg key=94..126 --json
json_value checked 37
sed 's/abbdxy/zyxdba/' "$explore/sorted.hellfire" >"$explore/unsorted.hellfire"
reject NoTransformation ./hellfire emit "$explore/unsorted.hellfire" --variant lookup --show-source
sed 's/byte_at(data, i)/byte_at(data, i + 1)/' "$explore/sorted.hellfire" >"$explore/outside.hellfire"
reject NoTransformation ./hellfire emit "$explore/outside.hellfire" --variant lookup --show-source
sed 's/^fn unpack.*/host fn unpack(data: Text, i: Int) -> Int/' "$explore/sorted.hellfire" >"$explore/decoder.hellfire"
reject NoTransformation ./hellfire emit "$explore/decoder.hellfire" --library --entry main --variant lookup --show-source

cat >"$explore/parts.hellfire" <<'GI'
record Pair { first: Int, second: Int }
record Box { id: Int, pair: Pair, active: Bool }
fn score(bias: Int, p: Pair, enabled: Bool) -> Int {
    if enabled { return bias + p.first }
    return bias + p.second
}
fn duplicate(box: Box) -> Box { return Box(box.id, box.pair, box.active) }
fn select(box: Box) -> Pair { return box.pair }
fn main(x: Int) -> Int {
    box = Box(1, Pair(x, x + 1), true)
    if duplicate(box) != box or select(box) != Pair(x, x + 1) { fail("Round trip") }
    local = Pair(x, 100 / x)
    a = score(1, (Pair(local.first, 50 / (x + 1))), true)
    b = score(2, box.pair, false)
    return a + b + box.pair.second
}
GI
./hellfire emit "$explore/parts.hellfire" --variant unpack --show-source >"$explore/parts-split.hellfire"
grep -q '^fn score(' "$explore/parts-split.hellfire" || failed 'Missing source compatibility wrapper'
grep -q 'part_field_second: Int' "$explore/parts-split.hellfire" || failed 'Missed nested record specialization'
grep -q 'local_field_second = 100 / x' "$explore/parts-split.hellfire" || failed 'Lost unused argument evaluation'
./hellfire emit "$explore/parts-split.hellfire" main >"$explore/parts.s"
if grep -q '^_g_score:' "$explore/parts.s"; then failed 'The closed build kept a dead wrapper'; fi
grep -q '^_g_.*part_call:' "$explore/parts.s" || failed 'The closed build lost the specialized helper'
passed
expect_status 0 MATCH ./hellfire compare "$explore/parts.hellfire" "$explore/parts-split.hellfire" --arg x=-5..5 --json
json_value original_failures 2
sed 's/p\.first/((p)).first/; s/p\.second/(p).second/
s/box\.pair, box\.active/(((box).pair)), box.active/; s/return box\.pair/return ((box)).pair/
s/local = Pair/local: Pair = Pair/; s/local\.first/((local)).first/; s/box\.pair\.second/((box).pair).second/' "$explore/parts.hellfire" >"$explore/grouped.hellfire"
./hellfire emit "$explore/grouped.hellfire" --variant unpack --show-source >"$explore/grouped-split.hellfire"
grep -q '^    .*part_field_second: Int,' "$explore/grouped-split.hellfire" || failed 'Missed grouped record projection'
grep -q 'local_field_second = 100 / x' "$explore/grouped-split.hellfire" || failed 'Lost grouped argument evaluation'
grep -q '^fn .*part_call(' "$explore/grouped-split.hellfire" || failed 'Missed grouped parameter projection'
expect_status 0 MATCH ./hellfire compare "$explore/grouped.hellfire" "$explore/grouped-split.hellfire" --arg x=-5..5 --json
json_value original_failures 2
cat >"$explore/opaque-pair.hellfire" <<'GI'
record Pair { x: Int, y: Int }
fn keep(p: Pair) -> Pair { return p }
fn main(x: Int) -> Int { return keep(Pair(x, x)).x }
GI
reject NoTransformation ./hellfire emit "$explore/opaque-pair.hellfire" --variant unpack --show-source

cat >"$explore/powers.hellfire" <<'GI'
fn squares(n: Int) -> Int {
    var i = 0
    var acc = 0
    while i < n {
        set acc = acc + i * i
        set i = i + 1
    }
    return acc
}
fn cubes(n: Int) -> Int {
    var acc = 0
    var i = n
    while i > 0 {
        term = i * i * i
        set acc = acc - term
        set i = i - 1
    }
    return acc
}
fn weighted(n: Int, w: Int) -> Int {
    var i = 1
    var acc = 0
    while i <= n {
        set acc = acc + (w * i)
        set i = i + 1
    }
    return acc
}
fn divided(n: Int) -> Int {
    var i = 0
    var acc = 0
    while i < n {
        set acc = acc - i / 7
        set i = i + 1
    }
    return acc
}
fn selected(n: Int) -> Int {
    var i = 0
    var acc = 0
    while i < n {
        if i % 5 == 3 { set acc = acc + i }
        set i = i + 1
    }
    return acc
}
fn counted(n: Int, w: Int) -> Int {
    var i = 0
    var acc = 0
    while i < n {
        if i % 3 == 1 { set acc = acc - w }
        set i = i + 1
    }
    return acc
}
fn main(n: Int, w: Int) -> Text {
    return text(squares(n)) + "/" + text(cubes(n)) + "/" + text(weighted(n, w)) + "/" + text(divided(n)) + "/" + text(selected(n)) + "/" + text(counted(n, w))
}
GI
./hellfire emit "$explore/powers.hellfire" --variant series --show-source >"$explore/formulas.hellfire"
if grep -q 'while ' "$explore/formulas.hellfire"; then failed 'Missed a supported series'; fi
passed
expect_status 0 MATCH ./hellfire compare "$explore/powers.hellfire" "$explore/formulas.hellfire" --arg n=-3..20 --arg w=-1..1 --json
json_value checked 72
printf '%s\n' '[[3024616],[3024617],[3024618],[3024619],[-9223372036854775807]]' >"$explore/squares.json"
printf '%s\n' '[[77934],[77935],[77936],[77937],[-9223372036854775807]]' >"$explore/cubes.json"
for power in squares cubes; do
    expect_status 0 MATCH ./hellfire compare "$explore/powers.hellfire" "$explore/formulas.hellfire" --entry "$power" --workloads "$explore/$power.json" --json
    json_value original_failures 2
done
printf '%s\n' '[[2,0],[1,-9223372036854775808],[2,-9223372036854775808],[1,9223372036854775807],[2,9223372036854775807],[3,1537228672809129302],[3,1537228672809129301]]' >"$explore/weighted.json"
expect_status 0 MATCH ./hellfire compare "$explore/powers.hellfire" "$explore/formulas.hellfire" --entry weighted --workloads "$explore/weighted.json" --json
json_value original_failures 3
equal 0 ./hellfire call "$explore/formulas.hellfire" weighted 9223372036854775806 0
reject Overflow ./hellfire call "$explore/formulas.hellfire" weighted 9223372036854775807 0
equal -9223372036854775806 ./hellfire call "$explore/formulas.hellfire" counted 9223372036854775807 3
reject Overflow ./hellfire call "$explore/formulas.hellfire" counted 9223372036854775807 4
sed 's/i % 3 == 1/i % 3 == 2/' "$explore/powers.hellfire" >"$explore/last-in-period.hellfire"
./hellfire emit "$explore/last-in-period.hellfire" --variant series --show-source >"$explore/periods.hellfire"
expect_status 0 MATCH ./hellfire compare "$explore/last-in-period.hellfire" "$explore/periods.hellfire" --entry counted --arg n=-3..20 --arg w=-1..1 --json
json_value checked 72
equal -9223372035439966425 ./hellfire call "$explore/formulas.hellfire" divided 11363415357
reject Overflow ./hellfire call "$explore/formulas.hellfire" divided 11363415358
equal 9223372028221960773 ./hellfire call "$explore/formulas.hellfire" selected 9603838833
reject Overflow ./hellfire call "$explore/formulas.hellfire" selected 9603838834
sed 's/while i < n/while n > (i)/; s/while i > 0/while 0 < (i)/; s/while i <= n/while n >= i/; s/i + 1/(1 + i)/; s/term = i \* i \* i/term: Int = i * (i * i)/; s/i % 5 == 3/3 == (i % 5)/; s/acc + i }/i + acc }/' "$explore/powers.hellfire" >"$explore/mirrored.hellfire"
./hellfire emit "$explore/mirrored.hellfire" --variant series --show-source >"$explore/mirrored-series.hellfire"
if grep -q 'while ' "$explore/mirrored-series.hellfire"; then failed 'Missed a mirrored series'; fi
passed
expect_status 0 MATCH ./hellfire compare "$explore/mirrored.hellfire" "$explore/mirrored-series.hellfire" --arg n=-3..20 --arg w=-1..1 --json
json_value checked 72
expect_status 0 MATCH ./hellfire compare "$explore/mirrored.hellfire" "$explore/mirrored-series.hellfire" --entry weighted --workloads "$explore/weighted.json" --json
json_value original_failures 3

cat >"$explore/pipeline.hellfire" <<'GI'
fn selected(n: Int) -> Int {
    var rows: List<Int> = []
    var i = 0
    while i < n {
        if i % 5 == 3 { set rows = append(rows, i) }
        set i = i + 1
    }
    var j = 0
    var acc = 0
    while j < len(rows) {
        set acc = acc + rows[j]
        set j = j + 1
    }
    return acc
}

fn chosen(keys: List<Text>, query: Text) -> Int {
    var i = 0
    var matches: List<Text> = []
    while i < len(keys) {
        if text_find(keys[i], query) >= 0 { set matches = append(((matches)), (keys[i])) }
        set i = i + 1
    }
    var score = 0
    var j = 0
    while j < len(matches) {
        if len(matches[j]) > 1 { set score = score + j + byte_count(matches[j]) }
        set j = j + 1
    }
    return score + j
}

fn main(n: Int, query: Text) -> Int {
    return selected(n) + chosen(["abc", "", "🍎", "🍎🍎", "abc", "A", "Ö", "🍎-"], query)
}
GI
printf '%s\n' '[[12,"🍎"],[0,"a"],[-1,""],[1,"Ö"],[1024,"absent"]]' >"$explore/pipeline.json"
for implementation in stream fused; do
    ./hellfire emit "$explore/pipeline.hellfire" --variant "$implementation" --show-source >"$explore/$implementation-pipeline.hellfire"
    if grep -q 'append(' "$explore/$implementation-pipeline.hellfire"; then failed "Intermediate list survived $implementation"; fi
    passed
    expect_status 0 MATCH ./hellfire compare "$explore/pipeline.hellfire" "$explore/$implementation-pipeline.hellfire" --workloads "$explore/pipeline.json" --arg n=-4..27 --json
    json_value checked 37
done
grep -q 'stride_count' "$explore/fused-pipeline.hellfire" || failed 'Filtered stream did not compose with the reduction'
passed
sed '/^fn chosen/,$d' "$explore/pipeline.hellfire" >"$explore/producer.hellfire"
sed 's/i % 5/i % (n - 1)/' "$explore/producer.hellfire" >"$explore/denominator.hellfire"
reject NoTransformation ./hellfire emit "$explore/denominator.hellfire" --variant stream --show-source
sed 's/return acc/return acc + len(rows)/' "$explore/producer.hellfire" >"$explore/retained.hellfire"
reject NoTransformation ./hellfire emit "$explore/retained.hellfire" --variant stream --show-source
sed 's/set acc = acc + rows\[j\]/set j = j + 1 set acc = acc + rows[j]/' "$explore/producer.hellfire" >"$explore/changed.hellfire"
reject NoTransformation ./hellfire emit "$explore/changed.hellfire" --variant stream --show-source
sed 's/while i < n/while n > i/; s/while j < len(rows)/while len(rows) > (j)/; s/i + 1/1 + i/; s/j + 1/1 + j/; s/append(rows, i)/save(rows, i)/' "$explore/producer.hellfire" >"$explore/reversed-stream.hellfire"
printf '\nfn save(xs: List<Int>, x: Int) -> List<Int> { return append(xs, x) }\n' >>"$explore/reversed-stream.hellfire"
./hellfire emit "$explore/reversed-stream.hellfire" --variant series --show-source >"$explore/summed.hellfire"
if grep -q 'while ' "$explore/summed.hellfire"; then failed 'Fusion missed a mirrored reduction'; fi
passed
expect_status 0 MATCH ./hellfire compare "$explore/reversed-stream.hellfire" "$explore/summed.hellfire" --entry selected --arg n=-4..27 --json
json_value checked 32
sed 's/return append/check = 1 \/ (x - 3) return append/' "$explore/reversed-stream.hellfire" >"$explore/checked-wrapper.hellfire"
reject NoTransformation ./hellfire emit "$explore/checked-wrapper.hellfire" --variant stream --show-source
reject DivideByZero ./hellfire call "$explore/checked-wrapper.hellfire" selected 4
sed 's/set j = 1 + j/set j = 1 - j/' "$explore/reversed-stream.hellfire" >"$explore/wrong-stride.hellfire"
reject NoTransformation ./hellfire emit "$explore/wrong-stride.hellfire" --variant stream --show-source

cat >"$explore/memo.hellfire" <<'GI'
fn heavy(n: Int) -> Int {
    var i = 0
    var total = 0
    while i < n {
        set total = total + i % 27
        set i = i + 1
    }
    return total
}

fn main(n: Int, times: Int) -> Int {
    var i = 0
    var sum = 0
    while i < times {
        set sum = sum + heavy(n + i / 10)
        set i = i + 1
    }
    return sum
}
GI
sed 's/return total/return indirect(total)/' "$explore/memo.hellfire" >"$explore/impure.hellfire"
printf '\nfn indirect(x: Int) -> Int { return observe(x) }\nhost fn observe(x: Int) -> Int\n' >>"$explore/impure.hellfire"
reject NoTransformation ./hellfire emit "$explore/impure.hellfire" --library --entry main --variant memo --show-source

for implementation in memo fused; do
    ./hellfire emit "$explore/memo.hellfire" --variant "$implementation" --show-source >"$explore/$implementation-result.hellfire"
    expect_status 0 MATCH ./hellfire compare "$explore/memo.hellfire" "$explore/$implementation-result.hellfire" --arg n=11 --arg times=0..21 --json
done
sed 's/return total/return total + 1 \/ n/' "$explore/memo.hellfire" >"$explore/lazy.hellfire"
./hellfire emit "$explore/lazy.hellfire" --variant memo --show-source >"$explore/lazy-memo.hellfire"
expect_status 0 MATCH ./hellfire compare "$explore/lazy.hellfire" "$explore/lazy-memo.hellfire" --arg n=0 --arg times=0..2 --json
json_value original_failures 2
printf '%s\n' '[[12,10],[25,32]]' >"$explore/timed.json"
sed 's/return sum/if n == 7 { return sum + 1 } return sum/' "$explore/memo.hellfire" >"$explore/edited.hellfire"
expect_status 0 '"status":"MEASURED"' ./hellfire optimize "$explore/memo.hellfire" --candidate "$explore/edited.hellfire" --workloads "$explore/timed.json" --arg n=0..8 --save-builds "$explore/builds" --json
json_value paths_tested 11
json_value regressions_observed 1
json_value workloads.0.candidates.0.samples 1000
json_value workloads.1.inputs.1 32
json_value workloads.0.requested_rounds 1
json_value workloads.0.round_order.0.0 0
json_value workloads.1.round_order.0.0 "$(/usr/bin/plutil -extract workloads.0.round_order.0.1 raw -o - "$sandbox/report.json")"
json_value holdouts.parameters.0.high 8
json_value candidates.0.vs_native.executable_bytes_delta 0
json_value candidates.0.vs_native.max_requested_bytes_delta 0
json_value candidates.0.vs_native.slower_workloads 0
json_value complete true
json_value proven false
grep -Fq '"counterexample":{"inputs":[7,10]' "$sandbox/report.json" || failed 'Holdout change went undetected'
cmp "$sandbox/report.json" "$explore/builds/report.json" || failed 'Saved workload report changed'
passed
expect_status 3 '"selected":null' ./hellfire optimize "$explore/memo.hellfire" --workloads "$explore/timed.json" --arg n=1..20 --cases 3 --save-builds "$explore/incomplete" --json
json_value complete false
json_value stopped_by 'case limit'
json_value workloads.0.candidates.0.samples 1000
json_value workloads.0.candidates.0.eligible false
[ ! -e "$explore/incomplete/candidate-0" ] || failed "Exported a build from sampled holdouts"
passed

cat >"$explore/challenge.hellfire" <<'GI'
fn normalize(x: Int) -> Int {
    if x == 7 { return 12 }
    return x
}

fn main(n: Int, active: Bool, label: Text) -> Int {
    if active { return normalize(n) + byte_count(label) }
    return 0
}
GI
printf '%s\n' '[[7,false,"a"],[7,true,"a,b"]]' >"$explore/calls.json"
expect_status 1 DIFFERENT ./hellfire compare "$explore/challenge.hellfire" --without normalize --entry main --workloads "$explore/calls.json" --save-witnesses "$explore/witnesses" --json
json_value counterexample.inputs.2 'a,b'
json_value counterexample.expected.result 15
json_value counterexample.actual.result 10
expect_status 0 '"match":true' ./hellfire replay "$explore/witnesses/original.gtrace" --json
expect_status 0 '"match":true' ./hellfire replay "$explore/witnesses/candidate.gtrace" --json
expect_status 1 DIFFERENT ./hellfire compare "$explore/challenge.hellfire" --without normalize --challenge --cases 3 --json
json_value counterexample.inputs.0 7
json_value forwarded_parameter x
json_value sampling challenge
json_value complete false
json_value proven false
sed 's/if x == 7/if x == 7919/' "$explore/challenge.hellfire" >"$explore/rare.hellfire"
sed 's/if x == 7/if false/' "$explore/challenge.hellfire" >"$explore/flat.hellfire"
expect_status 1 DIFFERENT ./hellfire compare "$explore/flat.hellfire" "$explore/rare.hellfire" --challenge --json
json_value counterexample.inputs.0 7919
expect_status 0 DIFFERENT ./hellfire compare "$explore/flat.hellfire" "$explore/rare.hellfire" --challenge --expect-difference --json
json_value counterexample.inputs.0 7919
json_value expectation_met true
expect_status 0 DIFFERENT ./hellfire compare "$explore/challenge.hellfire" --without normalize --expect-difference --workloads "$explore/calls.json" --json
expect_status 1 MATCH ./hellfire compare "$explore/flat.hellfire" "$explore/rare.hellfire" --expect-difference --inputs 1,true,a --json
json_value expectation_met false
expect_status 3 INCOMPLETE ./hellfire compare "$explore/flat.hellfire" --without normalize --expect-difference --challenge --cases 3 --json
expect_status 2 IncompatibleCandidate ./hellfire compare "$explore/challenge.hellfire" "$explore/memo.hellfire" --expect-difference --challenge --json
expect_status 3 INCOMPLETE ./hellfire compare "$explore/flat.hellfire" --without normalize --challenge --cases 4 --json
json_value checked 4
json_value complete false
cat >"$explore/finite.hellfire" <<'GI'
fn forward(x: Bool) -> Bool { return x }
fn pair(x: Bool, y: Bool) -> Bool { return forward(x) != y }
fn main() -> Bool { return pair(true, false) }
GI
expect_status 0 MATCH ./hellfire compare "$explore/finite.hellfire" --without forward --challenge --json
json_value total 1
json_value checked 1
json_value complete true
json_value proven false
expect_status 1 MATCH ./hellfire compare "$explore/finite.hellfire" --entry pair --without forward --challenge --expect-difference --json
json_value total 4
json_value checked 4
json_value complete true
json_value expectation_met false
expect_status 3 INCOMPLETE ./hellfire compare "$explore/finite.hellfire" --entry pair --without forward --challenge --cases 3 --json
json_value total 4
json_value checked 3
json_value complete false
json_value stopped_by 'case limit'
expect_status 2 Arguments ./hellfire compare "$explore/challenge.hellfire" --without normalize --challenge --inputs 1,true,a --json
expect_status 0 MATCH ./hellfire compare "$explore/challenge.hellfire" --without normalize --arg n=0..6 --arg active=true --arg label=x --json
json_value allocation_sample.inputs.0 0
expect_status 3 INCOMPLETE ./hellfire compare "$explore/challenge.hellfire" --without normalize --arg n=0..100 --arg active=true --arg label=x --cases 2 --json
expect_status 3 INCOMPLETE ./hellfire compare "$explore/challenge.hellfire" --without normalize --workloads "$explore/calls.json" --timeout 0ms --json
expect_status 2 UnsupportedBypass ./hellfire compare "$explore/challenge.hellfire" --without main --workloads "$explore/calls.json" --json
cat >"$explore/forward.hellfire" <<'GI'
fn decorate(enabled: Bool, value: Text, width: Int) -> Text {
    if enabled and byte_count(value) > 2 and byte_at(value, 2) == 90 { return value + text(width) }
    return value
}
fn main(label: Text, divisor: Int) -> Text {
    return decorate(true, label, 1 / divisor)
}
GI
expect_status 0 MATCH ./hellfire compare "$explore/forward.hellfire" --without decorate --arg label=abc --arg divisor=0..2 --json
json_value forwarded_parameter value
json_value original_failures 1
expect_status 1 DIFFERENT ./hellfire compare "$explore/forward.hellfire" --without decorate --challenge --json
json_value counterexample.inputs.0 xxZ
sed 's/byte_at(value, 2) == 90/byte_at(value, 2) == 240/' "$explore/forward.hellfire" >"$explore/multibyte.hellfire"
expect_status 1 DIFFERENT ./hellfire compare "$explore/multibyte.hellfire" --without decorate --challenge --json
sed 's/byte_at(value, 2) == 90/text_find(value, "rare") == 11/' "$explore/forward.hellfire" >"$explore/offset.hellfire"
expect_status 1 DIFFERENT ./hellfire compare "$explore/offset.hellfire" --without decorate --challenge --json
json_value counterexample.inputs.0 xxxxxxxxxxxrare
printf '%s\n' 'fn combine(a: Int, b: Int) -> Int { return a + b } fn main(x: Int) -> Int { return combine(x, 0) }' >"$explore/ambiguous.hellfire"
expect_status 2 UnsupportedBypass ./hellfire compare "$explore/ambiguous.hellfire" --without combine --challenge --json
printf '%s\n' '[[1,true,2]]' >"$explore/invalid.json"
expect_status 2 InvalidWorkload ./hellfire compare "$explore/challenge.hellfire" --without normalize --workloads "$explore/invalid.json" --json
expect_status 2 Arguments ./hellfire optimize "$explore/memo.hellfire" --inputs 1,2 --workloads "$explore/timed.json" --json

printf '%s\n' 'fn main(n: Int) -> Int { return n }' >"$explore/fast.hellfire"
cat >"$explore/slow.hellfire" <<'GI'
fn main(n: Int) -> Int {
    var i = 0
    var total = 0
    while i < n {
        set total = total + i % 23
        set i = i + 1
    }
    if total < 0 { return total }
    return n
}
GI
printf '%s\n' '[[4000],[6000]]' >"$explore/pairs.json"
expect_status 1 REGRESSION ./hellfire compare "$explore/fast.hellfire" "$explore/slow.hellfire" --workloads "$explore/pairs.json" --max-slowdown-percent 100 --json
json_value timing.violations 2
json_value timing.workloads.0.exceeds_limit true
json_value timing.workloads.0.pairs.0.first original
json_value timing.workloads.0.pairs.1.first candidate
json_value timing.workloads.1.pairs.2.first candidate
json_value timing.samples_per_block 1000
expect_status 0 MATCH ./hellfire compare "$explore/fast.hellfire" --against "$explore/slow.hellfire" --inputs 4000 --arg n=3999..4001 --max-slowdown-percent 0 --json
json_value checked 3
json_value timing.measured 1
json_value timing.workloads.0.inputs.0 4000
expect_status 2 'Use --arg n=1..3' ./hellfire compare "$explore/fast.hellfire" "$explore/fast.hellfire" --inputs 1..3 --max-slowdown-percent 10 --json
expect_status 2 InvalidArgument ./hellfire optimize "$explore/fast.hellfire" --inputs 1..3 --json
printf '%s\n' 'fn main(value: Text) -> Text { return value }' >"$explore/dots.hellfire"
expect_status 0 MATCH ./hellfire compare "$explore/dots.hellfire" "$explore/dots.hellfire" --inputs 1..3 --json
json_value checked 1
expect_status 0 MATCH ./hellfire compare "$explore/fast.hellfire" "$explore/fast.hellfire" --arg n=1..2 --max-slowdown-percent 0 --json
json_value timing.measured 2
json_value timing.shared_executable true
json_value timing.violations 0
expect_status 1 DIFFERENT ./hellfire compare "$explore/memo.hellfire" "$explore/edited.hellfire" --workloads "$explore/timed.json" --arg n=1..8 --max-slowdown-percent 5 --json
json_value timing.measured 0
json_value timing.complete false
json_value counterexample.inputs.0 7
expect_status 3 INCOMPLETE ./hellfire compare "$explore/forward.hellfire" "$explore/forward.hellfire" --inputs abc,0 --max-slowdown-percent 10 --json
json_value timing.complete false
expect_status 3 INCOMPLETE ./hellfire compare "$explore/fast.hellfire" "$explore/slow.hellfire" --arg n=0..5 --cases 1 --max-slowdown-percent 10 --json
json_value timing.measured 0
expect_status 3 INCOMPLETE ./hellfire compare "$explore/fast.hellfire" "$explore/slow.hellfire" --inputs 4000 --max-slowdown-percent 10 --timeout 0ms --json
expect_status 2 Arguments ./hellfire compare "$explore/fast.hellfire" "$explore/slow.hellfire" --inputs 1 --max-slowdown-percent -1 --json
expect_status 2 Arguments ./hellfire compare "$explore/fast.hellfire" "$explore/slow.hellfire" --challenge --max-slowdown-percent 10 --json
expect_status 2 Arguments ./hellfire compare "$explore/fast.hellfire" "$explore/slow.hellfire" --expect-difference --max-slowdown-percent 10 --json
expect_status 2 Arguments ./hellfire compare examples/battery.hellfire --without reserve --expect-difference --json
printf 'PASS     Native filter kernels, adaptive queries, workload selection and replayable differences\n'
