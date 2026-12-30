tables="$sandbox/table proofs"
mkdir -p "$tables"
table_source="$tables/program.hellfire"

table_build() {
    ./hellfire emit "$table_source" --entry main >"$tables/macos.s"
    ./hellfire build "$table_source" -o "$tables/macos"
    ./hellfire emit "$table_source" --target windows-x64 --entry main >"$tables/windows.c"
    xcrun clang -O2 -std=c11 -Wall -Wextra -Werror -pedantic "$tables/windows.c" -licucore -o "$tables/portable"
    passed
}

cat >"$table_source" <<'GI'
fn main(key: Text) -> Int {
    if key == "a" { return -32768 }
    if key == "A" { return 32767 }
    if key == "a" { return 72 }
    if key == "🤍" { return 0 }
    if key == "" { return -5 }
    if key == "x\ny" { return 2 }
    if key == "\\" { return 3 }
    if key == "α" { return 4 }
    if key == "β" { return 5 }
    if key == "γ" { return 6 }
    if key == "δ" { return 7 }
    if key == "\"" { return 8 }
    return -1
}
GI
table_build
equal 1 grep -c '^b _gi_dispatch$' "$tables/macos.s"
equal 1 grep -c 'return gi_dispatch(table,' "$tables/windows.c"
for app in "$tables/macos" "$tables/portable"; do
    equal -32768 "$app" a
    equal 32767 "$app" A
    equal -5 "$app" ''
    equal 0 "$app" 🤍
    equal 2 "$app" "$(printf 'x\ny')"
    equal 3 "$app" '\'
    equal 6 "$app" γ
    equal 8 "$app" '"'
    equal -1 "$app" '!'
    equal -1 "$app" 'a much longer key'
done
sed 's/return 32767/return 32768/' "$table_source" >"$tables/wide.hellfire"
equal 32768 ./hellfire run "$tables/wide.hellfire" A
sed 's/return -5/return 9 \/ len(key)/' "$table_source" >"$tables/checked.hellfire"
reject DivideByZero ./hellfire run "$tables/checked.hellfire" ''

cat >"$table_source" <<'GI'
fn active(key: Int) -> Bool {
    if key == 0 { return false }
    if key == 1 { return true }
    if key == 2 { return false }
    if key == 3 { return false }
    if key == 62 { return false }
    if key == 63 { return true }
    return true
}
fn number(key: Int) -> Int {
    if key == 0 { return -42 }
    if key == 4 { return 77 }
    if key == 9 { return -41 - 1 }
    if key == 10 { return 88 }
    return -42
}
fn main(key: Int) -> Int {
    if active(key) { return number(key) }
    return 17
}
GI
expect_status 1 RedundantCase ./hellfire check "$table_source" --strict --json
json_value analysis.proven 4
expect_status 1 'key == 9' ./hellfire check "$table_source" --strict
sed '/if key == 1 {/d; /if key == 9 {/d' "$table_source" >"$tables/fewer.hellfire"
expect_status 0 '"introduced":0' ./hellfire check "$tables/fewer.hellfire" --against "$table_source" --strict --json
expect_status 1 '"introduced":2' ./hellfire check "$table_source" --against "$tables/fewer.hellfire" --strict --json
cat >"$tables/reference.hellfire" <<'GI'
fn main(key: Int) -> Int {
    if key == 0 or key == 2 or key == 3 or key == 62 { return 17 }
    if key == 4 { return 77 }
    if key == 10 { return 88 }
    return -42
}
GI
expect_status 0 MATCH ./hellfire compare "$table_source" "$tables/reference.hellfire" --arg key=-2..70 --json
table_build
grep -q 'lsr x8, x8, x0' "$tables/macos.s" || failed 'Missing compact membership test'
grep -q 'UINT64_C(4611686018427387917)' "$tables/windows.c" || failed 'Missing portable membership test'
for app in "$tables/macos" "$tables/portable"; do
    for hit in 0 2 3 62; do equal 17 "$app" "$hit"; done
    for miss in -9223372036854775808 -1 1 9 63 64 66 9223372036854775807; do equal -42 "$app" "$miss"; done
    equal 77 "$app" 4
    equal 88 "$app" 10
done

cat >"$table_source" <<'GI'
fn near_limit(i: Int) -> Int {
    if i == 9223372036854775802 { return 1 }
    if i == 9223372036854775803 { return 2 }
    if i == 9223372036854775805 { return 3 }
    if i == 9223372036854775806 { return 2 }
    if i == 9223372036854775807 { return 1 }
    return 0
}
fn narrow(i: Int) -> Int {
    if i == 16 { return -128 }
    if i == 17 { return 3 }
    if i == 18 { return 4 }
    if i == 19 { return 5 }
    if i == 21 { return 6 }
    if i == 22 { return 7 }
    if i == 23 { return 8 }
    if i == 24 { return 9 }
    if i == 25 { return 10 }
    if i == 26 { return 127 }
    return -1
}
fn local(i: Int) -> Int {
    if i == 0 { return -128 }
    if i == 1 { return 19 }
    if i == 2 { return 3 }
    if i == 3 { return 111 }
    if i == 4 { return 127 }
    return -70000
}
fn shifted(i: Int) -> Int {
    if i == 9223372036854775803 { return -128 }
    if i == 9223372036854775804 { return 19 }
    if i == 9223372036854775805 { return 3 }
    if i == 9223372036854775806 { return 111 }
    if i == 9223372036854775807 { return 127 }
    return 17
}
fn member(c: Int) -> Bool {
    return c == 95 or c >= 65 and c <= 90 or c >= 97 and c <= 122 or c == 127
}
fn main(i: Int, mode: Int) -> Int {
    if mode == 0 { return near_limit(i) }
    if mode == 1 { return narrow(i) }
    if mode == 6 { return local(i) }
    if mode == 7 { return shifted(i) }
    if mode == 2 {
        if member(i) { return 1 }
        return 0
    }
    if i == 11 or i == 13 or i == 14 or i == 15 or mode == 5 or 42 / i == 1 { return 11 }
    return 12
}
GI
table_build
grep -q 'lsr x9, x9, x8' "$tables/macos.s" || failed 'Missing packed return values'
grep -q 'ldrsb x0, \[x0, x8\]' "$tables/macos.s" || failed 'Missing signed byte dispatch'
grep -q '^csel x8, x8, xzr, lo$' "$tables/macos.s" || failed 'Missing bounded dispatch index'
equal 1 grep -c '^\.byte 128,19,3,111,127$' "$tables/macos.s"
grep -q 'lsr x9, x9, x17' "$tables/macos.s" || failed 'Missing local range mask'
grep -q 'index << 1' "$tables/windows.c" || failed 'Missing portable packed return values'
grep -q 'return gi_compact_at(compact' "$tables/windows.c" || failed 'Missing portable compact dispatch'
./hellfire emit "$table_source" --entry narrow --profile bare >"$tables/bare.s"
if grep -Eq '^\.section|\[sp' "$tables/bare.s"; then failed 'Bare dispatch lost scalar register lowering'; fi
for app in "$tables/macos" "$tables/portable"; do
    equal 0 "$app" -9223372036854775808 0
    equal 0 "$app" 9223372036854775804 0
    equal 3 "$app" 9223372036854775805 0
    equal 1 "$app" 9223372036854775807 0
    equal -128 "$app" 0 6
    equal 127 "$app" 4 6
    equal -70000 "$app" 5 6
    equal -70000 "$app" -1 6
    equal -128 "$app" 9223372036854775803 7
    equal 127 "$app" 9223372036854775807 7
    equal 17 "$app" 9223372036854775802 7
    equal 17 "$app" -9223372036854775808 7
    equal -128 "$app" 16 1
    equal 127 "$app" 26 1
    for miss in -9223372036854775808 15 20 27 9223372036854775807; do equal -1 "$app" "$miss" 1; done
    for hit in 65 90 95 97 122 127; do equal 1 "$app" "$hit" 2; done
    for miss in -1 1 64 91 96 123 128 129 9223372036854775807; do equal 0 "$app" "$miss" 2; done
    equal 11 "$app" 0 5
    equal 12 "$app" 5 3
    reject DivideByZero "$app" 0 3
done

cat >"$table_source" <<'GI'
fn repeat_key(i: Int) -> Int {
    if i == 0 { return 9 }
    if i == 1 { return 8 }
    if i == 2 { return 0 }
    if i == 2 { return 7 }
    if i == 3 { return 6 }
    if i == 4 { return 5 }
    return 0
}
fn checked(i: Int) -> Int {
    if i == 1 { return 0 }
    if i == 2 { return 1 / 0 }
    if i == 3 { return 9223372036854775807 + 1 }
    if i == 4 { return 1 }
    if i == 5 { return 2 }
    if i == 6 { return 3 }
    return 0
}
fn main(i: Int) -> Int {
    if i == 0 { return repeat_key(2) }
    return checked(i)
}
GI
./hellfire check "$table_source" --json >"$tables/cases.json"
if grep -q 'RedundantCase' "$tables/cases.json"; then failed 'Pruned overlapping or checked return arms'; fi
table_build
for app in "$tables/macos" "$tables/portable"; do
    equal 0 "$app" 0
    equal 0 "$app" 1
    reject DivideByZero "$app" 2
    reject Overflow "$app" 3
done

cat >"$table_source" <<'GI'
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
GI
awk 'BEGIN { printf "fn table() -> Text { return \""; for (i=0;i<512;i++) printf "%04d",int(i/2)*3; print "\" }" }' >>"$table_source"
cat >>"$table_source" <<'GI'
fn rank_for(x: Int) -> Int { return count_to(table(), x) }
fn main() -> Bool {
    var i = 0
    while i <= 800 {
        var count = (i / 3 + 1) * 2
        if count > 512 { set count = 512 }
        if rank_for(i) != count { return false }
        set i = i + 1
    }
    return rank_for(-9223372036854775807 - 1) == 0 and rank_for(9223372036854775807) == 512
}
GI
table_build
if grep -Eq '(_gi_rank_|_gi_digit_|,2048,2048)' "$tables/macos.s"; then failed 'Regular groups retained a table'; fi
grep -q ' = gi_rank_series(' "$tables/windows.c" || failed 'Missing portable regular upper bound'
passed
equal true "$tables/macos"
equal true "$tables/portable"
sed 's/00000000/99990000/' "$table_source" >"$tables/unsorted.hellfire"
./hellfire emit "$tables/unsorted.hellfire" --entry main >"$tables/fallback.s"
if grep -q '_gi_rank_pages' "$tables/fallback.s"; then failed 'Indexed an unsorted literal'; fi
passed

cp "$table_source" "$tables/repeated.hellfire"

# Unsorted rows may advance the lower bound past an earlier exact hit.
# Keep the last comparison that moved it and ignore incomplete rows.
sed '/^fn table()/,$d' "$tables/repeated.hellfire" >"$table_source"
cat >>"$table_source" <<'GI'
fn main(data: Text, key: Int) -> Int {
    slot = count_to(data, key) - 1
    if slot >= 0 and key == decode(data, slot) { return slot }
    return -1
}
GI
table_build
grep -q 'bl _gi_digit_exact4' "$tables/macos.s" || failed 'Failed to reuse the search comparison'
if grep -Eq '(_gi_digit_bound4|_gi_digits4)' "$tables/macos.s"; then failed 'Retained separate upper bound and decode'; fi
grep -q ' = gi_bound_range(' "$tables/windows.c" || failed 'Portable search repeated the last comparison'
for app in "$tables/macos" "$tables/portable"; do
    equal -1 "$app" '' 0
    equal -1 "$app" 000 0
    equal 2 "$app" 00010004000400058 4
    equal -1 "$app" 000100040002 4
    equal 1 "$app" 000100040008 4
    equal 0 "$app" 000100040008 1
    equal -1 "$app" 000100040008 9223372036854775807
    equal -1 "$app" 000100040008 -9223372036854775808
    equal 0 "$app" '////0000' -1111
done

# A distinct text argument must still be checked by the original decoder.
sed -e 's/main(data: Text, key/main(data: Text, other: Text, key/' -e 's/decode(data, slot)/decode(other, slot)/' "$table_source" >"$tables/different.hellfire"
cp "$tables/different.hellfire" "$table_source"
table_build
for app in "$tables/macos" "$tables/portable"; do
    equal 1 "$app" 000100020005 12340004 4
    reject Bounds "$app" 000100020005 1234 4
done

# A read of the original digits and a guaranteed search can share one
# representation. Both reads still enforce the source's exact byte bounds.
sed '/^fn table()/,$d' "$tables/repeated.hellfire" >"$tables/records.hellfire"
awk 'BEGIN { printf "fn table() -> Text { return \""; for (i=0;i<511;i++) printf "%04d",i*3+int(i/5); print "\" }" }' >>"$tables/records.hellfire"
cat >>"$tables/records.hellfire" <<'GI'
fn search(key: Int) -> Int { return count_to(table(), key) }
GI
cp "$tables/records.hellfire" "$table_source"
cat >>"$table_source" <<'GI'
fn main(key: Int, at: Int) -> Int { return search(key) * 1000 + byte_at(table(), at) }
GI
table_build
grep -q '_gi_rank_byte' "$tables/macos.s" || failed 'Missing reversible key storage'
grep -q ' = gi_rank_byte(' "$tables/windows.c" || failed 'Missing reversible portable storage'
if grep -q ',2044,2044' "$tables/macos.s"; then failed 'Reversible index duplicated the raw literal'; fi
equal 1 sh -c 'grep -c "^static const unsigned char table[0-9]" "$1"' sh "$tables/windows.c"
for app in "$tables/macos" "$tables/portable"; do
    equal 1048 "$app" 0 0
    equal 2051 "$app" 3 7
    equal 6054 "$app" 16 23
    equal 511050 "$app" 1632 2043
    reject Bounds "$app" 16 -1
    reject Bounds "$app" 0 2044
    reject Bounds "$app" 0 -9223372036854775808
done
build/hellfirec - '@!main,table' <"$table_source" >"$tables/public.s"
if grep -q '_gi_rank_' "$tables/public.s"; then failed 'A public provider still requires the raw bytes'; fi
passed

# Immutable aliases share one lookup across equivalent parameter orders.
cp "$tables/records.hellfire" "$table_source"
cat >>"$table_source" <<'GI'
fn reordered(key: Int, bytes: Text) -> Int {
    var lo = 0
    var hi = byte_count(bytes) / 4
    while lo < hi {
        mid = lo + (hi - lo) / 2
        if key < decode(bytes, mid) { set hi = mid } else { set lo = mid + 1 }
    }
    return lo
}
fn main(key: Int, at: Int) -> Int {
    rows: Text = (table())
    alias = rows
    rank = count_to(rows, key)
    pos = reordered(key, alias) - 1
    digit = byte_at(alias, 14 / at)
    if pos >= 0 and decode(rows, pos) == key { return rank * 1000 + digit }
    return digit
}
GI
table_build
if grep -q ',2044,2044' "$tables/macos.s"; then failed 'Immutable aliases retained their raw table'; fi
equal 1 sh -c 'grep -c "^static const unsigned char table[0-9]" "$1"' sh "$tables/windows.c"
for app in "$tables/macos" "$tables/portable"; do
    equal 2051 "$app" 3 2
    equal 51 "$app" 4 2
    reject DivideByZero "$app" 3 0
done
sed 's/alias = rows/var alias = rows if key == 3 { set alias = "00010005" }/' "$table_source" >"$tables/changed.hellfire"
cp "$tables/changed.hellfire" "$table_source"
table_build
if grep -q '_gi_rank_' "$tables/macos.s" || grep -q ' = gi_rank_' "$tables/windows.c"; then failed 'A mutable alias escaped the table proof'; fi
equal 53 "$tables/macos" 3 2
equal 53 "$tables/portable" 3 2

# A second reader may fall back to ordinary calls when building a large list.
cp "$tables/records.hellfire" "$table_source"
cat >>"$table_source" <<'GI'
fn collect(key: Int, at: Int) -> List<Int> {
    rows = table()
    return [byte_at(rows, at), count_to(rows, key),
        0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30]
}
fn main(key: Int, at: Int) -> Int {
    values = collect(key, at)
    return values[0] + values[1] + search(key)
}
GI
table_build
if grep -q ',2044,2044' "$tables/macos.s" && grep -q '_gi_rank_' "$tables/macos.s"; then failed 'Fallback kept both the table and index'; fi
equal 55 "$tables/macos" 3 7
equal 55 "$tables/portable" 3 7

# A helper can be called more frequently than the lookup. A conditional
# search may not run at all.
for form in loop conditional; do
    cp "$tables/records.hellfire" "$table_source"
    if [ "$form" = loop ]; then
        cat >>"$table_source" <<'GI'
fn read(i: Int) -> Int { return byte_at(table(), i) }
fn main(x: Int) -> Int {
    var i = 0
    var total = 0
    while i < 4 {
        set total = total + read(i)
        set i = i + 1
    }
    return total + search(x)
}
GI
        want=194
    else
        cat >>"$table_source" <<'GI'
fn main(x: Int) -> Int {
    b = byte_at(table(), x)
    if x < 5 { return b }
    return b + search(x)
}
GI
        want=48
    fi
    table_build
    if grep -q '_gi_rank_' "$tables/macos.s" || grep -q ' = gi_rank_' "$tables/windows.c"; then failed "Reconstructed a separately used byte in $form"; fi
    equal "$want" "$tables/macos" 3
    equal "$want" "$tables/portable" 3
done

cat >"$table_source" <<'GI'
fn token() -> Text { return "é\nα\\\"" }
fn main(n: Int) -> Int {
    if n == 0 { return byte_count(token()) * 10000 + byte_at(token(), 1) * 10 + byte_at(token(), 2) }
    if n == 1 { return byte_at(token(), 5) * 100 + byte_at(token(), 6) }
    if n == 2 { return byte_at(token(), -1) }
    if n == 3 { return byte_at(token(), -9223372036854775807 - 1) }
    return byte_at(token(), 7)
}
GI
table_build
for app in "$tables/macos" "$tables/portable"; do
    equal 71700 "$app" 0
    equal 9234 "$app" 1
    reject Bounds "$app" 2
    reject Bounds "$app" 3
    reject Bounds "$app" 4
done

cat >"$tables/fold.hellfire" <<'GI'
fn decode(data: Text, slot: Int) -> Int {
    base: Int = 4 * slot
    a = byte_at(data, base) - 48
    b = byte_at(data, base + 1) - 48
    c = byte_at(data, 2 + base) - 48
    d = byte_at(data, 3 + base) - 48
    return d + 10 * (c + 10 * (b + 10 * a))
}
fn main(data: Text, index: Int, search: Bool) -> Int {
    if search { return count_to(data, index) }
    return decode(data, index)
}
GI
sed -n '/^fn count_to(/,/^}/p' "$tables/repeated.hellfire" >>"$tables/fold.hellfire"
cp "$tables/fold.hellfire" "$table_source"
table_build
grep -q '^b _gi_digits4' "$tables/macos.s" || failed 'Horner decoder was missed'
grep -q '^b _gi_digit_bound4' "$tables/macos.s" || failed 'Dynamic packed search was missed'
grep -q 'return gi_packed(' "$tables/windows.c" || failed 'Portable Horner decoder was missed'
grep -q 'return gi_upper_bound(' "$tables/windows.c" || failed 'Portable packed search was missed'
for app in "$tables/macos" "$tables/portable"; do
    equal 42 "$app" 12340042 1 false
    equal -1111 "$app" //// 0 false
    equal 160801 "$app" éΩ 0 false
    equal 3 "$app" 0001000200020008xx 2 true
    equal 0 "$app" 123 0 true
    reject Bounds "$app" 123400 1 false
    reject Bounds "$app" 1234 2305843009213693951 false
    reject Bounds "$app" 1234 -2305843009213693952 false
    reject Overflow "$app" 1234 2305843009213693952 false
    reject Overflow "$app" 1234 -2305843009213693953 false
done
sed 's/10 \*/16 */g; s/ - 48//g' "$tables/fold.hellfire" >"$table_source"
table_build
if grep -q '^b _gi_digits4' "$tables/macos.s"; then failed 'Replaced direct shifted adds by general multiplication'; fi
grep -q '^b _gi_digit_bound4' "$tables/macos.s" || failed 'Power-of-two search lost its fast path'
for app in "$tables/macos" "$tables/portable"; do
    equal 214372 "$app" 1234 0 false
    equal 2 "$app" 1111123422223333 214372 true
done
for change in 's/3 + base/2 + base/' 's/d + 10/d + 11/' 's/return d +/return a * b - a * b + d +/' 's/return d +/return d + 1 +/'; do
    sed "$change" "$tables/fold.hellfire" >"$table_source"
    ./hellfire emit "$table_source" --entry main >"$tables/not-packed.s"
    if grep -Eq '^b _gi_(digits4|digit_bound4)' "$tables/not-packed.s"; then failed "Unsafe four-byte decoder for $change"; fi
    passed
done
for fault in Overflow Bounds; do
    case "$fault" in
        Overflow) bad='byte_at(data, base) * 1000000000 * 1000000000' ;;
        Bounds) bad='byte_at(data, base + 4)' ;;
    esac
    sed "s|return d +|extra = $bad return (extra - extra) + d +|" "$tables/fold.hellfire" >"$table_source"
    table_build
    reject "$fault" "$tables/macos" 1234 0 false
    reject "$fault" "$tables/portable" 1234 0 false
done
# First byte accessed determines Bounds versus Overflow near the signed limit.
cat >"$table_source" <<'GI'
fn digits(row: Int, bytes: Text) -> Int {
    base = row * 3
    return (byte_at(bytes, base) - 48) * 100 + (byte_at(bytes, base + 1) - 48) * 10 + byte_at(bytes, base + 2) - 48
}
fn count_to(key: Int, bytes: Text) -> Int {
    var lo = 0
    var hi = byte_count(bytes) / 3
    while lo < hi {
        mid = lo + (hi - lo) / 2
        if key < digits(mid, bytes) { set hi = mid } else { set lo = mid + 1 }
    }
    return lo
}
fn main(s: Text, k: Int, search: Bool) -> Int {
    if search { return count_to(k, s) }
    return digits(k, s)
}
GI
cp "$table_source" "$tables/three.hellfire"
table_build
grep -q '^b _gi_digits3' "$tables/macos.s" || failed 'Three-byte decoder was missed'
grep -q '^b _gi_digit_bound3' "$tables/macos.s" || failed 'Reversed search was missed'
grep -q 'return gi_upper_bound(' "$tables/windows.c" || failed 'Portable reversed search was missed'
for app in "$tables/macos" "$tables/portable"; do
    equal 42 "$app" 123042 1 false
    equal 2 "$app" 0030030070 3 true
    equal 0 "$app" 0030030070 -9223372036854775808 true
    equal 3 "$app" 0030030070 9223372036854775807 true
    equal 0 "$app" 00 8 true
    reject Bounds "$app" 123 3074457345618258602 false
done
sed 's/return (byte_at/last = byte_at(bytes, base + 2) return (byte_at/;s/+ byte_at(bytes, base + 2) - 48/+ last - 48/;s/bytes) \/ 3/bytes) \/ 2/' "$tables/three.hellfire" >"$table_source"
table_build
for app in "$tables/macos" "$tables/portable"; do
    reject Overflow "$app" 123 3074457345618258602 false
    reject Bounds "$app" 1234 5 true
done

cat >"$table_source" <<'GI'
fn mask() -> List<Bool> { return [false, true, true, false, false, true, true, true, false, true] }
fn narrow(i: Int) -> Int {
    flags = mask()
    a = [0, 1, 0, 1, 1]
    b = [-128, 127, 0, 64, -1]
    c = [255, 0, 1, 4, 88]
    d = [-32768, 32767, 0, 300, -51]
    e = [65535, 101, 2, 128, 33]
    f = [-2147483648, 2147483647, 0, 701, -3]
    g = [4294967295, 1, 2, 3, 5]
    h = [-9223372036854775807 - 1, 9223372036854775807, 0, 10000000000, -2]
    if i == 0 { return h[0] }
    if i == 1 { return h[1] }
    j = i - 2
    var extra = 0
    if flags[j * 2 + 1] { set extra = len(flags) }
    return a[j] + b[j] + c[j] + d[j] + e[j] + f[j] + g[j] + [10, 20, 30, 40, 50][j] + extra
}
fn shifted(n: Int) -> Int {
    values = [10,20,30,40,50,60]
    var ids: List<Int> = []
    var i = 0
    while i < len(values) { set ids = append(ids, i) set i = i + 1 }
    return ids[n] + values[n]
}
fn main(n: Int) -> Int {
    if n == 7 { return shifted(5) }
    if n == 8 { return [7, 1 / 0][2] }
    if n == 9 { return [7, 9223372036854775807 + 1][0] }
    return narrow(n)
}
GI
table_build
grep -q ' = gi_compact_at(' "$tables/windows.c" || failed 'Missing compact portable lookup'
for app in "$tables/macos" "$tables/portable"; do
    equal -9223372036854775808 "$app" 0
    equal 9223372036854775807 "$app" 1
    equal 2147516561 "$app" 2
    equal 2147516664 "$app" 3
    equal 45 "$app" 4
    equal 1251 "$app" 5
    equal 132 "$app" 6
    equal 65 "$app" 7
    reject DivideByZero "$app" 8
    reject Overflow "$app" 9
    reject Bounds "$app" 10
    reject Bounds "$app" -1
done

awk 'BEGIN {
    print "fn main(i: Int) -> Int {"
    printf "    values = ["
    for (j = 0; j < 80; j++) printf "(-9223372036854775807 - 1), ((5 - 2) * 7), "
    print "(-14 / 3), 55 % 7]"
    print "    return values[i]\n}"
}' >"$table_source"
table_build
./hellfire check "$table_source" --entry main --strict --no-alloc main >/dev/null
passed
for app in "$tables/macos" "$tables/portable"; do
    equal -9223372036854775808 "$app" 0
    equal 21 "$app" 159
    equal -4 "$app" 160
    equal 6 "$app" 161
    reject Bounds "$app" -1
    reject Bounds "$app" 162
done
cp "$table_source" "$tables/expressions.hellfire"
for fault in Overflow DivideByZero; do
    case "$fault" in
        Overflow) bad='9223372036854775807 + 1' ;;
        DivideByZero) bad='1 / 0' ;;
    esac
    sed "s|55 % 7|$bad|" "$tables/expressions.hellfire" >"$table_source"
    table_build
    reject "$fault" "$tables/macos" 0
    reject "$fault" "$tables/portable" 0
done

cat >"$table_source" <<'GI'
fn main(x: Int, mode: Int) -> Int {
    if mode == 0 { return [1000,1001,1002,1003,1004,1005,1006,1007][x] }
    if mode == 1 { return [-10,-11,-12,-13,-14,-15,-16,-17][x] }
    if mode == 2 { return [7,7,7,7,7,7,7,7][42 / x] }
    if mode == 4 { return [-32,-24,-16,-8,0,8,16,24][x] }
    if mode == 5 { return [80,64,48,32,16,0,-16,-32][x] }
    a = [9223372036854775807,9223372036854775806,9223372036854775805,9223372036854775804,
         9223372036854775803,9223372036854775802,9223372036854775801,9223372036854775800]
    return a[x] - (8 - len(a))
}
GI
table_build
if grep -q '^\.byte' "$tables/macos.s" || grep -q 'gi_compact_at(compact' "$tables/windows.c"; then
    failed 'Regular progressions retained data lookups'
fi
for app in "$tables/macos" "$tables/portable"; do
    equal 1004 "$app" 4 0
    equal -17 "$app" 7 1
    equal 7 "$app" 6 2
    equal 9223372036854775800 "$app" 7 3
    equal 16 "$app" 6 4
    equal -32 "$app" 7 5
    reject Bounds "$app" -9223372036854775808 0
    reject Bounds "$app" 9223372036854775807 1
    reject DivideByZero "$app" 0 2
    reject Bounds "$app" 1 2
    reject Bounds "$app" 8 3
done
cp "$tables/repeated.hellfire" "$table_source"

sed '/^fn table()/,$d' "$table_source" >"$tables/ordered.hellfire"
awk 'BEGIN { printf "fn table() -> Text { return \""; for (i=0;i<777;i++) printf "%04d",(i<256 ? i*2+1 : i*3+513); print "\" }" }' >>"$tables/ordered.hellfire"
cat >>"$tables/ordered.hellfire" <<'GI'
fn member(x: Int) -> Int {
    pos = count_to(table(), x) - 1
    marker = x / 2
    if pos >= 0 and decode(table(), pos) == x { return pos + marker - marker }
    return -1
}
fn prior(x: Int) -> Int {
    pos = count_to(table(), x) - 1
    if pos >= 0 and decode(table(), pos) == x { return pos }
    return pos + 3000
}
fn on_miss(x: Int) -> Int {
    pos = count_to(table(), x) - 1
    if pos >= 0 and decode(table(), pos) == x { return 0 } else { return pos }
}
fn changed(x: Int) -> Bool {
    var key = x
    pos = count_to(table(), key) - 1
    set key = 3
    if pos >= 0 and decode(table(), pos) == key { return true }
    return false
}
fn main() -> Bool {
    var count = 0
    var i = -10
    while i <= 3500 {
        var hit = -1
        if i >= 1 and i < 512 and i % 2 == 1 or i >= 1281 and i <= 2841 and i % 3 == 0 {
            set hit = count
            set count = count + 1
        }
        if count_to(table(), i) != count or member(i) != hit { return false }
        if hit < 0 {
            if prior(i) != count + 2999 or on_miss(i) != count - 1 { return false }
        } else {
            if prior(i) != hit or on_miss(i) != 0 { return false }
        }
        if changed(i) != (count == 2) { return false }
        set i = i + 1
    }
    return member(-9223372036854775807 - 1) == -1 and member(9223372036854775807) == -1 and count_to(table(), 9223372036854775807) == 777
}
GI
cp "$tables/ordered.hellfire" "$table_source"
table_build
# Other reachable calls still need the original bytes. Do not retain both
# a decoded index and the original table in the same executable.
if grep -Eq '^bl? _gi_rank_' "$tables/macos.s" || grep -q ' = gi_rank_' "$tables/windows.c"; then failed 'Duplicated a live table'; fi
passed
equal true "$tables/macos"
equal true "$tables/portable"
./hellfire emit "$table_source" --entry member >"$tables/member.s"
if grep -Eq '(_gi_digits4|_gi_rank_pages|,3108,3108)' "$tables/member.s"; then failed 'Ordinal lookup retained its original table'; fi
grep -q 'bl _gi_rank_bits' "$tables/member.s" || failed 'Missing exact ordinal lookup'
./hellfire emit "$table_source" --target windows-x64 --entry member >"$tables/member.c"
grep -q ' = gi_rank_bits(' "$tables/member.c" || failed 'Missing portable exact ordinal lookup'
./hellfire emit "$table_source" --library >"$tables/public.s"
if grep -Eq '^bl? _gi_rank_' "$tables/public.s"; then failed 'Duplicated an exported table'; fi
equal 256 ./hellfire call "$table_source" member 1281
equal -1 ./hellfire call "$table_source" member 1282
expect_status 0 '"allocation_free":true' ./hellfire check "$table_source" --no-alloc member --json

cat >"$tables/upper.hellfire" <<'GI'
fn upper(data: Text, key: Int) -> Int {
    var low: Int = 0
    var high: Int = byte_count(data) / WIDTH
    while low < high {
        mid = low + (high - low) / 2
        if code(data, mid) <= key { set low = mid + 1 } else { set high = mid }
    }
    return low
}
fn member(key: Int) -> Int {
    slot = upper(catalog(), key) - 1
    if slot >= 0 and code(catalog(), slot) == key { return slot }
    return -1
}
fn main() -> Bool {
    var i = 0
    while i <= 960 {
        if upper(catalog(), i) != (i + 1) / 2 { return false }
        if i % 2 == 0 and member(i) != -1 { return false }
        if i % 2 == 1 and member(i) != i / 2 { return false }
        set i = i + 1
    }
    return upper(catalog(), -9223372036854775807 - 1) == 0 and member(9223372036854775807) == -1
}
GI
for width in 2 3; do
    awk -v width="$width" 'BEGIN {
        printf "fn catalog() -> Text { return \""
        for (i=0;i<480;i++) {
            if (width==2) printf "%c%c",48+int(i/16),49+i%16*2
            else printf "%03d",i*2+1
        }
        print "\" }"
    }' >"$table_source"
    if [ "$width" = 2 ]; then
        cat >>"$table_source" <<'GI'
fn code(data: Text, slot: Int) -> Int {
    pos = slot * 2
    return (byte_at(data, pos) - 48) * 32 + byte_at(data, pos + 1) - 48
}
GI
    else
        cat >>"$table_source" <<'GI'
fn code(data: Text, slot: Int) -> Int {
    pos = slot * 3
    bias = 48 - byte_at(data, pos)
    value = (-bias * 10 + byte_at(data, pos + 1) - 48) * 10 + byte_at(data, pos + 2) - 48
    return value
}
GI
    fi
    sed "s/WIDTH/$width/" "$tables/upper.hellfire" >>"$table_source"
    table_build
    if grep -Eq '(_gi_rank_|_gi_digit|,960,960|,1440,1440)' "$tables/macos.s"; then failed "Regular $width-byte keys retained a table"; fi
    grep -q ' = gi_rank_series(' "$tables/windows.c" || failed "Missing portable regular $width-byte keys"
    equal true "$tables/macos"
    equal true "$tables/portable"
    ./hellfire emit "$table_source" --variant lookup --show-source >"$tables/lookup.hellfire"
    equal true ./hellfire run "$tables/lookup.hellfire"
done
cp "$table_source" "$tables/catalog.hellfire"
for fault in Overflow DivideByZero Bounds; do
    case "$fault" in
        Overflow) bad='9223372036854775807 + slot' ;;
        DivideByZero) bad='1 / (slot - 240)' ;;
        Bounds) bad='byte_at(data, slot - 241)' ;;
    esac
    sed "s|return value$|probe = $bad return value + (probe - probe)|" "$tables/catalog.hellfire" >"$table_source"
    table_build
    reject "$fault" "$tables/macos"
    reject "$fault" "$tables/portable"
    reject NoTransformation ./hellfire emit "$table_source" --variant lookup --show-source
done
for change in 'value - 2' 'value % 3'; do
    sed "s|return value$|return $change|" "$tables/catalog.hellfire" >"$table_source"
    ./hellfire emit "$table_source" --entry member >"$tables/fallback.s"
    if ! grep -q '^_g_upper:' "$tables/fallback.s"; then failed "Unsafe rank for $change"; fi
    passed
done

# Equal keys retain separate ordinals, including when both calls and
# their comparisons have the opposite argument order.
sed -e '/^fn main(/,$d' -e 's/return value$/return value \/ 4/' \
    -e 's/code(data: Text, slot: Int)/code(slot: Int, data: Text)/' \
    -e 's/upper(data: Text, key: Int)/upper(key: Int, data: Text)/' \
    -e 's/code(data, mid) <= key/key >= code(mid, data)/' \
    -e 's/upper(catalog(), key)/upper(key, catalog())/' \
    -e 's/slot >= 0 and code(catalog(), slot) == key/0 <= slot and key == code(slot, catalog())/' \
    "$tables/catalog.hellfire" >"$table_source"
cat >>"$table_source" <<'GI'
fn main() -> Bool {
    var i = 0
    while i < 240 {
        if member(i) != 2 * i + 1 or upper(i, catalog()) != 2 * i + 2 { return false }
        set i = i + 1
    }
    return member(-1) == -1 and member(240) == -1 and member(9223372036854775807) == -1
}
GI
table_build
grep -q ' = gi_rank_series(' "$tables/windows.c" || failed 'Duplicate runs lost their regular layout'
if grep -Eq '(_gi_rank_|_gi_digit|,1440,1440)' "$tables/macos.s"; then failed 'Duplicate groups retained a table'; fi
equal true "$tables/macos"
equal true "$tables/portable"

# Source variants use the same ordinal proof for reversed arguments,
# grouping, literal providers and nested search keys.
./hellfire emit "$table_source" --variant lookup --show-source >"$tables/lookup.hellfire"
grep -q '_data = "' "$tables/lookup.hellfire" || failed 'Reversed ordinal kept its decoder'
equal true ./hellfire run "$tables/lookup.hellfire"
cat >"$table_source" <<'GI'
record Note { rank: Int }
fn unpack(pos: Int, data: Text) -> Int { return byte_at(data, pos) }
fn rank(key: Int, data: Text) -> Int {
    var lo = 0
    var hi = byte_count(data) / 1
    while lo < hi {
        mid = (lo + hi) / 2
        if key < unpack(mid, data) { set hi = mid } else { set lo = mid + 1 }
    }
    return lo
}
fn exact(key: Int) -> Int {
    pos: Int = (rank((key), ("abbdxy")) - 1)
    if (0 <= pos) and key == unpack(pos, ("abbdxy")) { return pos }
    return -1
}
fn insertion(key: Int) -> Int {
    pos = rank(key, "abbdxy") - 1
    if 0 <= pos and key == unpack(pos, "abbdxy") { return pos }
    return pos + 1
}
fn changed(key: Int) -> Int {
    var query = key
    pos = rank(query, "abbdxy") - 1
    set query = 98
    if 0 <= pos and query == unpack(pos, "abbdxy") { return pos }
    return -1
}
fn main(key: Int) -> Int {
    inside = (rank((rank(key, "abbdxy") + 96), "abbdxy"))
    return inside * 1000 + exact(key) * 100 + insertion(key) * 10 + changed(key)
}
GI
./hellfire emit "$table_source" --variant lookup --show-source >"$tables/lookup.hellfire"
equal 1 grep -c '_data = "' "$tables/lookup.hellfire"
equal 2 grep -c '== unpack(' "$tables/lookup.hellfire"
equal 1 grep -c 'fn hellfire_cache_lookup_' "$tables/lookup.hellfire"
equal 1 grep -c ' rank(' "$tables/lookup.hellfire"
expect_status 0 '"status":"MATCH"' ./hellfire compare "$table_source" "$tables/lookup.hellfire" --arg key=88..128 --json
sed 's/rank(key, "abbdxy") + 96/rank(key \/ (key - 98), "abbdxy") + 96/' "$table_source" >"$tables/key-fault.hellfire"
./hellfire emit "$tables/key-fault.hellfire" --variant lookup --show-source >"$tables/lookup.hellfire"
reject DivideByZero ./hellfire run "$tables/lookup.hellfire" 98

# The final group can be partial. A single irregular run needs a directory.
for change in 'value / 14' 'value / 4 + value / 9' 'value * 30000' 'value - value'; do
    sed -e '/^fn main(/,$d' -e "s|return value$|return $change|" "$tables/catalog.hellfire" >"$table_source"
    cat >>"$table_source" <<'GI'
fn main() -> Bool {
    var i = 0
    while i < 480 {
        key = code(catalog(), i)
        var last = i
        while last + 1 < 480 and code(catalog(), last + 1) == key { set last = last + 1 }
        if member(key) != last or upper(catalog(), key) != last + 1 { return false }
        set i = last + 1
    }
    return member(-1) == -1 and upper(catalog(), 9223372036854775807) == 480
}
GI
    table_build
    equal true "$tables/macos"
    equal true "$tables/portable"
    if [ "$change" = 'value / 4 + value / 9' ]; then
        ./hellfire emit "$table_source" --entry member >"$tables/member.s"
        ./hellfire emit "$table_source" --target windows-x64 --entry member >"$tables/member.c"
        grep -q '_gi_rank_pages' "$tables/member.s" || failed 'Missing directory for unequal runs'
        grep -q ' = gi_rank_pages(' "$tables/member.c" || failed 'Missing portable directory for unequal runs'
    fi
done

sed -e '/^fn main(/,$d' -e 's/return value$/return value * 10000/' "$tables/catalog.hellfire" >"$table_source"
cat >>"$table_source" <<'GI'
fn main() -> Bool {
    var i = 0
    while i < 480 {
        key = (i * 2 + 1) * 10000
        if member(key) != i or member(key + 1) != -1 { return false }
        if upper(catalog(), key - 1) != i or upper(catalog(), key) != i + 1 { return false }
        set i = i + 1
    }
    return member(-9223372036854775807 - 1) == -1 and upper(catalog(), 9223372036854775807) == 480
}
GI
table_build
equal true "$tables/macos"
equal true "$tables/portable"
sed 's/) <= key/) < key/' "$tables/catalog.hellfire" >"$table_source"
equal -1 ./hellfire call "$table_source" member 1
reject NoTransformation ./hellfire emit "$table_source" --variant lookup --show-source

cat >"$table_source" <<'GI'
record Entry { name: Text, id: Int }
fn collect(data: List<Entry>, key: Int, start: Int) -> Int {
    var found = 88
    var indices: List<Int> = []
    var i = start
    while i < len(data) {
        if key != 0 and data[i].id == key { set found = i }
        set indices = append(indices, i)
        set i = i + 1
    }
    return found * 100 + len(indices) * 10 + i
}
fn main(key: Int, start: Int) -> Int {
    return collect([Entry("a", 3), Entry("b", 0), Entry("c", 3)], key, start)
}
GI
table_build
sed -n '/^Lmatch[0-9][0-9]*:$/,/^Lmatch[0-9][0-9]*end:$/p' "$tables/macos.s" >"$tables/reverse.s"
grep -Eq '^b\.ne Lmatch[0-9]+$' "$tables/reverse.s" || failed 'Missing guarded reverse scan'
if grep -q '^b\.hs .*_bounds$' "$tables/reverse.s"; then failed 'Repeated reverse scan bounds check'; fi
grep -q 'at; --at' "$tables/windows.c" || failed 'Missing portable reverse scan'
passed
for app in "$tables/macos" "$tables/portable"; do
    equal 233 "$app" 3 0
    equal 8833 "$app" 0 0
    equal 8833 "$app" -5 0
    equal 213 "$app" 3 2
    equal 8805 "$app" 3 5
    reject Bounds "$app" 3 -1
done

sample=$(awk 'BEGIN { for (i=0;i<1000;i++) printf "aé🤍yz\\t\\n" }')
cat >"$table_source" <<GI
fn direct(lo: Int, hi: Int) -> Text { return slice("$sample", lo, hi) }
fn local_cut(lo: Int, hi: Int) -> Text {
    payload = "$sample"
    return slice(payload, lo, hi)
}
fn retained(lo: Int) -> Text {
    both = "$sample"
    return slice(both, lo, byte_count(both))
}
fn prefix() -> Text { return slice("$sample", 0, 3) + "OK" }
fn main(lo: Int, hi: Int) -> Bool {
    raw = retained(0)
    if prefix() != "aéOK" { return false }
    if lo != -2 { return local_cut(lo, hi) == direct(lo, hi) and local_cut(lo, hi) == slice(raw, lo, hi) }
    if byte_count(raw) != 11000 or raw != text_repeat("aé🤍yz\t\n", 1000) { return false }
    var i = 0
    while i < byte_count(raw) {
        if byte_at(raw, i) / 64 != 2 {
            var j = i
            while j <= i + 12 and j <= byte_count(raw) {
                if j == byte_count(raw) or byte_at(raw, j) / 64 != 2 {
                    want = slice(raw, i, j)
                    if local_cut(i, j) != want or direct(i, j) != want { return false }
                }
                set j = j + 1
            }
        }
        set i = i + 1
    }
    return raw == direct(0, byte_count(raw))
}
GI
table_build
equal 1 grep -c '^.quad -1,0,11000,11000$' "$tables/macos.s"
if grep -Eq '^bl? _gi_pair_slice$' "$tables/macos.s" || grep -q ' = gi_pair_slice(' "$tables/windows.c"; then
    failed 'A second encoded copy was kept alongside the shared text'
fi
for app in "$tables/macos" "$tables/portable"; do
    equal true "$app" -2 0
    reject Utf8Boundary "$app" 4 7
done

# These exports can share their literal but must keep both entry points.
build/hellfirec - '@!direct,local_cut' <"$table_source" >"$tables/only-slices.s"
equal 1 grep -c '^.globl _g_direct$' "$tables/only-slices.s"
equal 1 grep -c '^.globl _g_local_cut$' "$tables/only-slices.s"
equal 1 grep -Ec '^b _g_(direct|local_cut)$' "$tables/only-slices.s"
equal 1 grep -c '^b _gi_pair_slice$' "$tables/only-slices.s"
equal 1 grep -c '^.quad -1,0,' "$tables/only-slices.s"

# An unreachable raw use must not disable encoding in the closed program.
sed -e 's/raw = retained(0)/raw = text_repeat("aé🤍yz\\t\\n", 1000)/' \
    -e '/if prefix() !=/d' "$table_source" >"$tables/packed.hellfire"
mv "$tables/packed.hellfire" "$table_source"
table_build
equal 1 grep -c '^b _gi_pair_slice$' "$tables/macos.s"
equal 2 grep -c ' = gi_pair_slice(' "$tables/windows.c"
for app in "$tables/macos" "$tables/portable"; do
    equal true "$app" -2 0
    equal true "$app" 11000 11000
    equal true "$app" 3 10999
    reject Bounds "$app" -1 0
    reject Bounds "$app" 7 3
    reject Bounds "$app" 2 11001
    reject Utf8Boundary "$app" 0 2
    reject Utf8Boundary "$app" 2 2
    reject Utf8Boundary "$app" 4 7
done

cat >"$tables/library.hellfire" <<'GI'
host fn host_add(x: Int, y: Int) -> Int
fn answer(n: Int) -> Int { return host_add(n, 5) }
fn private(n: Int) -> Int { return n * 2 }
GI
cat >"$tables/driver.c" <<'C'
#include <stdint.h>
extern int64_t g_answer(int64_t);
int64_t g_host_add(int64_t x, int64_t y) { return x + y; }
int main(void) { return g_answer(37) != 42; }
C
./hellfire build "$tables/library.hellfire" --library --entry answer -o "$tables/library.o"
xcrun nm -g "$tables/library.o" >"$tables/symbols"
grep -q ' T _g_answer$' "$tables/symbols" || failed 'Missing library entry'
if grep -E ' (_g_private|_main)$' "$tables/symbols"; then failed 'Library exported unreachable symbols or a main driver'; fi
xcrun clang -Wl,-dead_strip "$tables/driver.c" "$tables/library.o" build/runtime-arm64-macos14/host.o build/runtime-arm64-macos14/values.o -o "$tables/client"
"$tables/client" || failed 'Native host call returned an incorrect result'
passed
reject MissingEntry ./hellfire emit "$tables/library.hellfire" --library --entry host_add
cat examples/totals.hellfire >>"$tables/library.hellfire"
./hellfire build "$tables/library.hellfire" --library --entry answer -o "$tables/library.o"
xcrun clang -Wl,-dead_strip "$tables/driver.c" "$tables/library.o" build/runtime-arm64-macos14/host.o build/runtime-arm64-macos14/values.o -o "$tables/client"
"$tables/client" || failed 'An optimization declaration changed the native host ABI'
passed
cat >"$tables/total.c" <<'C'
extern long g_total(long);
int main(void) {
    long sum = 0;
    for (long n = -1; n <= 103; ++n) {
        if (g_total(n) != sum) return 1;
        if (n > 0) sum += n % 100;
    }
    return 0;
}
C
for plan in native stream series; do
    if [ "$plan" = native ]; then
        ./hellfire build examples/totals.hellfire --library --entry total -o "$tables/total.o"
    else
        ./hellfire build examples/totals.hellfire --library --entry total --variant "$plan" -o "$tables/total.o"
    fi
    xcrun clang -Wl,-dead_strip "$tables/total.c" "$tables/total.o" build/runtime-arm64-macos14/host.o build/runtime-arm64-macos14/values.o -o "$tables/client"
    "$tables/client" || failed "Unexpected $plan result from a native library"
    passed
done
printf 'PASS     Exact UTF-8 dispatch, sorted tables, guarded row selection and native host exports\n'
