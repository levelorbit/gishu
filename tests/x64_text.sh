#!/bin/sh
# Exercise x64 lowering on both targets and compare results on the current host.
set -eu
cli=${1:-./hellfire}
box=$(mktemp -d "${TMPDIR:-/tmp}/hellfire-x64-text.XXXXXXXX")
trap 'rm -rf "$box"' EXIT
src="$box/text.hellfire"
cat >"$src" <<'GI'
fn count(items: List<Text>, part: Text) -> Int {
    return len(text_filter(items, part))
}
fn selected(rows: List<Int>, part: Text, items: List<Text>) -> List<Int> {
    var hits: List<Int> = []
    var i = 0
    while i < len(rows) {
        row = rows[i]
        if text_find(items[row], part) >= 0 { set hits = append(hits, row) }
        set i = i + 1
    }
    return hits
}
fn sparse(rows: List<Int>, items: List<Text>, part: Text) -> Int {
    return len(selected(rows, part, items))
}
fn dense(items: List<Text>, part: Text) -> Int {
    var hits: List<Int> = []
    var i = 0
    while i < len(items) {
        if text_find(items[i], part) >= 0 { set hits = append(hits, i) }
        set i = i + 1
    }
    return i + len(hits)
}
fn checked(items: List<Text>, part: Text) -> List<Int> {
    if len(items) == 0 { fail(Empty, "no items") }
    return text_filter(items, part)
}
fn changed(items: List<Text>, part: Text) -> Int {
    var events = 0
    var hits: List<Int> = []
    var i = 0
    while i < len(items) {
        if text_find(items[i], part) >= 0 {
            set events = events + 1
            set hits = append(hits, i)
        }
        set i = i + 1
    }
    return events + len(hits)
}
fn bad_rows() -> List<Int> { fail(BadRows, "rows first") }
fn bad_query() -> Text { fail(BadQuery, "query first") }
fn caption(prefix: Text, n: Int, suffix: Text) -> Text {
    return prefix + text(n) + suffix
}
fn chain(n: Int) -> Text { return "p" + text(n) + "." + text(n) + "!" }
fn more(n: Int) -> Text {
    var s = ""
    var i = 0
    while i < n {
        set s = s + text(i) + ":"
        set i = i + 1
    }
    return s
}
GI
cat "$(dirname "$0")/simulation/compiler/pieces.hellfire" >>"$src"
cat >>"$src" <<'GI'
fn digits(s: Text) -> Int {
    var i = 0
    var result = 0
    while i < byte_count(s) {
        digit = byte_at(s, i) - 48
        if digit >= 0 and digit <= 9 { set result = result + digit }
        set i = i + 1
    }
    return result
}
fn sum(xs: List<Int>) -> Int {
    var i = 0
    var result = 0
    while i < len(xs) {
        set result = result + xs[i]
        set i = i + 1
    }
    return result
}
fn negative(xs: List<Int>, n: Int) -> Int {
    var i = 0
    if n < 0 { set i = n }
    var result = 0
    while i < len(xs) {
        set result = result + xs[i]
        set i = i + 1
    }
    return result
}
fn resize(n: Int) -> Int {
    var xs = [1, 2]
    var i = 0
    var result = 0
    while i < len(xs) {
        if i == n { set xs = [] }
        set result = result + xs[i]
        set i = i + 1
    }
    return result
}
fn grow(n: Int) -> Int {
    var xs = [1]
    var i = 0
    var total = 0
    while i < len(xs) {
        set total = total + xs[i]
        if i == 0 { set xs = append(xs, 2) }
        if n > 0 { set i = n }
        set i = i + 1
    }
    return total
}
fn jump(xs: List<Int>, n: Int) -> Int {
    var i = 0
    var result = 0
    while i < len(xs) {
        if i == 1 { set i = n }
        set result = result + xs[i]
        set i = i + 1
    }
    return result
}
fn main(mode: Int, n: Int) -> Text {
    items = ["café", "cafe", "é"]
    if mode == 0 { return text(count(items, "é")) }
    if mode == 1 { return text(sparse([2, 1, 2, n], items, "")) }
    if mode == 2 { return text(dense(items, "é")) }
    if mode == 3 { return text(len(selected(bad_rows(), bad_query(), items))) }
    if mode == 4 { return text(len(checked([], ""))) }
    if mode == 5 { return caption("λ:", n, "🦊") }
    if mode == 6 { return more(n) }
    if mode == 7 { return pieces(n) }
    if mode == 8 { return text(digits("A91é")) }
    if mode == 9 { return text(sum([n, 2])) }
    if mode == 10 { return text(negative([1], n)) }
    if mode == 11 { return text(resize(n)) }
    if mode == 12 { return text(jump([1, 2], n)) }
    if mode == 13 { return text(changed(items, "é")) }
    if mode == 14 { return chain(n) }
    if mode == 16 { return text(grow(n)) }
    return text(n < 48 or n > 57)
}
GI

for target in linux-x64 windows-x64; do
    for entry in count sparse; do
        "$cli" check "$src" --library --entry "$entry" --target "$target" --no-alloc "$entry" >/dev/null
    done
    for entry in count sparse dense caption more chain pieces digits sum negative resize jump; do
        "$cli" emit "$src" --library --entry "$entry" --target "$target" >"$box/$entry"
    done
    grep -q gi_filter_count "$box/count"
    grep -q gi_filter_count "$box/sparse"
    grep -q gi_text_filter "$box/dense"
    grep -q gi_concat_int "$box/caption"
    grep -q gi_append_slice "$box/pieces"
    for entry in negative resize jump; do grep -q gi_bounds "$box/$entry"; done
    if grep -q gi_concat_int "$box/more" "$box/chain" || grep -q gi_bounds "$box/digits" "$box/sum"; then
        echo "Unexpected copy or duplicate bounds check on $target" >&2
        exit 1
    fi
done

program="$box/program"
case "$(uname -s)" in MSYS*|MINGW*|CYGWIN*) program="$program.exe" ;; esac
"$cli" build "$src" -o "$program" >/dev/null
expect() {
    actual=$("$program" "$2" "$3")
    test "$(printf '%s' "$actual" | tr -d '\r')" = "$1"
}
reject() {
    if "$program" "$2" "$3" >"$box/out" 2>"$box/err"; then
        echo "Expected $1 for mode $2, n=$3" >&2
        exit 1
    fi
    test ! -s "$box/out"
    grep -q "$1" "$box/err"
}
expect 2 0 0
expect 4 1 0
reject Bounds 1 3
expect 5 2 0
reject BadRows 3 0
reject Empty 4 0
expect 'λ:-9223372036854775808🦊' 5 -9223372036854775808
expect '0:1:2:' 6 3
expect 'éé:二|é|' 7 2
expect 'éé:二|éé|' 7 4
reject Utf8Boundary 7 1
reject Bounds 7 5
expect 10 8 0
expect 5 9 3
reject Overflow 9 9223372036854775807
reject Bounds 10 -1
reject Bounds 11 1
reject Bounds 12 2
expect 4 13 0
expect 'p12.12!' 14 12
expect true 15 -9223372036854775808
expect false 15 48
expect false 15 57
expect true 15 9223372036854775807
expect 3 16 0
reject Overflow 16 9223372036854775807
printf 'PASS     x64 filter and slice lowering, bounds, aliasing and fault order, execution on %s\n' "$("$cli" --version | awk '{print $NF}')"
