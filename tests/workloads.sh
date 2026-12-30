kernels="$sandbox/workloads"
./hellfire build --std tools/workloads.hellfire -o "$kernels" --strict >/dev/null
./hellfire emit --std tools/workloads.hellfire --entry main --target windows-x64 >"$kernels.c"
xcrun clang -O2 -Wall -Wextra -Werror -pedantic -std=c11 "$kernels.c" -licucore -o "$kernels-portable"
for kernel in "$kernels" "$kernels-portable"; do
    equal 32 "$kernel" 0
    equal 821698 "$kernel" 1
    equal 1396017357 "$kernel" 7
    equal 147221429 "$kernel" 63
    equal 1618698605 "$kernel" 128
    equal 1331935630 "$kernel" 512
    equal 1649185590 "$kernel" 1024
    equal 1296784397 "$kernel" 2048
done
./hellfire build examples/search.hellfire --strict -o "$kernels-search" >/dev/null
equal 769552802 "$kernels-search" 32 no false
equal 148456696 "$kernels-search" 256 not false
equal 219033562 "$kernels-search" 256 東京 true
equal 592448208 "$kernels-search" 1024 café true
for implementation in adaptive indexed postings fused; do
    ./hellfire emit examples/search.hellfire --variant "$implementation" --show-source >"$kernels-$implementation.hellfire"
    if grep -q 'hellfire_cache_all:' "$kernels-$implementation.hellfire"; then failed "Unused $implementation range cache"; fi
    ./hellfire emit examples/search.hellfire --variant "$implementation" --entry main >"$kernels-selected.s"
    ./hellfire emit "$kernels-$implementation.hellfire" --entry main >"$kernels-recompiled.s"
    cmp "$kernels-selected.s" "$kernels-recompiled.s" || failed "Generated $implementation source did not reproduce its assembly"
    passed
    expect_status 0 MATCH ./hellfire compare examples/search.hellfire "$kernels-$implementation.hellfire" --workloads examples/search.json --arg count=0..8 --json
    json_value checked 13
    json_value original_failures 0
done
reject NoTransformation ./hellfire emit examples/add.hellfire add --variant indexed
reject NoTransformation ./hellfire build examples/add.hellfire --entry add --variant postings -o "$kernels-search"
equal 769552802 "$kernels-search" 32 no false

cat >"$kernels-reuse.hellfire" <<'GI'
fn citations(term: Text, papers: List<Text>) -> List<Int> {
    return text_filter(papers, term)
}

fn bibliography(papers: List<Text>, terms: List<Text>) -> Int {
    var count = 0
    var i = 0
    while i < len(terms) {
        set count = count + len(citations(terms[i], papers))
        set i = i + 1
    }
    return count
}

fn alerts(lines: List<Text>, terms: List<Text>) -> Int {
    var count = 0
    var i = 0
    while i < len(terms) {
        if len((text_filter(lines, terms[i]))) > 0 { set count = count + 1 }
        set i = i + 1
    }
    return count
}

fn query(terms: List<Text>, i: Int, mode: Int) -> Text {
    if i == 3 and mode == 5 { fail("RejectedQuery") }
    return terms[i]
}

fn main(term: Text, mode: Int) -> Int {
    var lines = ["open", "read", "redo", "read", "京都"]
    var terms = ["", "r", "re", "re", "red", "ed", "京", "京都", term, term]
    if mode == 4 { set terms = [] }
    var prior: List<Int> = []
    var i = 0
    var digest = 0
    while i < len(terms) {
        if i == 3 and mode == 1 { set lines = put(lines, 0, "redraw") }
        if i == 4 and mode == 2 { set lines = put(lines, 0, "redraw") }
        if i == 3 and mode == 3 { set lines = [] }
        hits = text_filter((lines), query(terms, i, mode))
        set digest = (digest * 31 + len(prior)) % 1000003
        var j = 0
        while j < len(hits) {
            set digest = (digest * 31 + hits[j]) % 1000003
            set j = j + 1
        }
        set prior = hits
        set i = i + 1
    }
    return digest + alerts(lines, terms) + bibliography(["reading", "redshift", "京都大学"], terms)
}
GI
printf '%s\n' '[["京都",0],["re",1],["read",2],["",3]]' >"$kernels-reuse.json"
for implementation in memo adaptive; do
    generated="$kernels-reuse-$implementation.hellfire"
    ./hellfire emit "$kernels-reuse.hellfire" --variant "$implementation" --show-source >"$generated"
    if [ "$implementation" = memo ]; then
        equal 2 grep -c 'var hellfire_cache_value: Int' "$generated"
        equal 1 grep -c 'var hellfire_cache_value: List<Int>' "$generated"
    else
        equal 3 grep -c 'var hellfire_cache_position:' "$generated"
    fi
    expect_status 0 MATCH ./hellfire compare "$kernels-reuse.hellfire" "$generated" --workloads "$kernels-reuse.json" --arg mode=0..5 --json
    json_value checked 10
    json_value original_failures 1
    ./hellfire emit "$generated" --target windows-x64 --entry main >"$kernels-reuse.c"
    xcrun clang -O2 -Wall -Wextra -Werror -pedantic -std=c11 "$kernels-reuse.c" -licucore -o "$kernels-reuse"
    equal "$(./hellfire run "$kernels-reuse.hellfire" 京都 2)" "$kernels-reuse" 京都 2
done

cat >"$kernels-adjust.hellfire" <<'GI'
fn tagged(keys: List<Text>, term: Text) -> List<Int> { return text_filter(keys, term + "!") }
fn main(term: Text) -> Int {
    keys = ["open!", "closed!"]
    terms = [term, "closed"]
    var i = 0
    var count = 0
    while i < len(terms) {
        if i > 0 and len(text_filter(keys, terms[i - 1])) > 0 { set count = count + 1 }
        set count = count + len(tagged(keys, terms[i]))
        set i = i + 1
    }
    return count
}
GI
reject NoTransformation ./hellfire emit "$kernels-adjust.hellfire" --variant adaptive --show-source
sed 's/term + "!"/observe(term)/' "$kernels-adjust.hellfire" >"$kernels-observe.hellfire"
printf '\nhost fn observe(value: Text) -> Text\n' >>"$kernels-observe.hellfire"
for implementation in memo adaptive; do
    reject NoTransformation ./hellfire emit "$kernels-observe.hellfire" --library --entry main --variant "$implementation" --show-source
done

cat >"$kernels-concordance.hellfire" <<'GI'
record Concordance { words: List<Text>, rows: List<Int> }
fn entries(q: Text, words: List<Text>) -> List<Int> { return text_filter(words, q) }
fn refresh(source: List<Text>, term: Text, prior: List<Int>, mode: Int) -> Concordance {
    var words = source
    if mode == 3 { set words = put(words, 0, "杏") }
    var rows = prior
    if mode == 0 {
        set rows = [3, 3]
    } else if mode != 1 {
        q = term
        set rows = (entries(q, words))
    }
    return Concordance(words, rows)
}
fn main(q: Text) -> Int {
    first = refresh(["mint", "mineral", "lime", "杏"], "m", [99], 2)
    bypass = refresh(first.words, "mi", first.rows, 0)
    held = refresh(bypass.words, "mi", bypass.rows, 1)
    again = refresh(held.words, "mi", held.rows, 2)
    changed = refresh(again.words, "mi", again.rows, 3)
    last = refresh(changed.words, q, changed.rows, 2)
    return len(first.rows) * 100000 + bypass.rows[0] * 10000 + held.rows[1] * 1000 + len(again.rows) * 100 + changed.rows[0] * 10 + len(last.rows)
}
GI
for implementation in adaptive indexed postings fused; do
    ./hellfire emit "$kernels-concordance.hellfire" --variant "$implementation" --show-source >"$kernels-direct.hellfire"
    if grep -q 'hellfire_cache_all:' "$kernels-direct.hellfire"; then failed "Unused $implementation range cache on a direct call"; fi
    ./hellfire build "$kernels-concordance.hellfire" --variant "$implementation" -o "$kernels-concordance" >/dev/null
    equal 333212 "$kernels-concordance" 杏
    equal 333211 "$kernels-concordance" mi
    equal 333214 "$kernels-concordance" ""
done
sed 's/return text_filter(words, q)/seen = observe(q) return text_filter(words, q)/' "$kernels-concordance.hellfire" >"$kernels-callback.hellfire"
printf '\nhost fn observe(value: Text) -> Int\n' >>"$kernels-callback.hellfire"
reject NoTransformation ./hellfire emit "$kernels-callback.hellfire" --library --entry main --variant postings --show-source
reject NoTransformation ./hellfire emit "$kernels-concordance.hellfire" --library --entry refresh --variant indexed --show-source

printf 'PASS     Numeric, Unicode, parsing, collection, snapshot and order workloads on both backends\n'
