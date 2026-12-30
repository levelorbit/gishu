reduction="$sandbox/reduction"
mkdir -p "$reduction"
sed '/^optimize /,$d' examples/handshakes.hellfire >"$reduction/sums.hellfire"
sed '/^optimize /,$d' examples/totals.hellfire >>"$reduction/sums.hellfire"
sed '/^optimize /,$d; s/fn total(/fn direct(/; s/item % 100/item/' examples/totals.hellfire >>"$reduction/sums.hellfire"
sed '/^optimize /,$d; s/fn total(/fn reversed(/; s/result + amounts\[index\]/amounts[index] + result/' examples/totals.hellfire >>"$reduction/sums.hellfire"
for period in 1 3 4294967296 4294967297; do
    sed "/^optimize /,\$d; s/fn total(/fn cycle$period(/; s/% 100/% $period/" examples/totals.hellfire >>"$reduction/sums.hellfire"
done
cat >>"$reduction/sums.hellfire" <<'GI'
fn shifted(a: Int, b: Int, c: Int, d: Int, e: Int, f: Int, g: Int, h: Int, limit: Int) -> Int {
    var cursor = 9223372036854775806
    var total_cost = 0
    while cursor < limit {
        cost = cursor
        set total_cost = total_cost + cost
        set cursor = cursor + 1
    }
    return total_cost
}
fn offset(n: Int) -> Int {
    var position = 1
    var sum = 0
    while position < n {
        residue = position % 7
        set sum = residue + sum
        set position = 1 + position
    }
    return sum
}
fn ordered(values: List<Int>, n: Int) -> Int {
    var collected: List<Int> = []
    var i = 0
    while i < n {
        set collected = append(collected, values[i])
        set i = i + 1
    }
    var j = 0
    var amount = 9223372036854775807
    while j < len(collected) {
        set amount = amount + collected[j]
        set j = j + 1
    }
    return amount
}
fn checked(n: Int) -> Int {
    var i = 0
    var result = 0
    while i < n {
        unused = 1 / (1 - i)
        set result = result + i
        set i = i + 1
    }
    return result
}
fn stride(n: Int) -> Int {
    var i = 0
    var result = 0
    while i < n {
        set result = result + i
        set i = i + 2
    }
    return result
}
record Reading { level: Int, valid: Bool }
fn filtered(n: Int) -> Int {
    var sample = 0
    var buffer: List<Reading> = []
    while sample < n {
        scaled = sample % 127
        if scaled != 0 { set buffer = append(buffer, Reading(scaled, scaled % 5 == 1)) }
        set sample = sample + 1
    }
    var cursor = 0
    var balance = 11
    while cursor < len(buffer) {
        reading = buffer[cursor]
        if reading.valid and reading.level % 9 != 0 { set balance = balance - reading.level }
        set cursor = cursor + 1
    }
    return balance
}
fn counted(values: List<Int>) -> Int {
    var kept: List<Int> = []
    var i = 0
    while i < len(values) {
        if values[i] >= 3 { set kept = append(kept, i) }
        set i = 1 + i
    }
    return len(kept)
}
fn mirrored(n: Int) -> Int {
    var sum = 0
    var i: Int = 0
    while n > i {
        set sum = i + sum
        set i = 1 + i
    }
    return sum
}
fn hits(n: Int) -> Int {
    var count = 0
    var i = 0
    while n > i {
        r: Int = i % 11
        if 3 == r { set count = 1 + count }
        set i = 1 + i
    }
    return count
}
fn width(n: Int) -> Int {
    var count = 0
    var i = 0
    while i < n {
        if i % 8 <= 2 { set count = count + 1 }
        set i = i + 1
    }
    return count
}
fn run_sum(which: Int, n: Int) -> Int {
    if which == 0 { return handshakes(n) }
    if which == 1 { return total(n) }
    if which == 2 { return cycle1(n) }
    if which == 3 { return cycle3(n) }
    if which == 4 { return cycle4294967296(n) }
    if which == 5 { return cycle4294967297(n) }
    if which == 6 { return shifted(0, 0, 0, 0, 0, 0, 0, 0, n) }
    if which == 7 { return ordered([1], n) }
    if which == 8 { return checked(n) }
    if which == 10 { return direct(n) }
    if which == 11 { return filtered(n) }
    if which == 12 { return rolling(n) }
    if which == 13 { return skipped(n) }
    if which == 14 { return producer(n) }
    if which == 15 { return consumer(n) }
    if which == 16 { return alias(n) }
    if which == 17 { return neighbour(n) }
    if which == 18 { return altered(n) }
    if which == 19 { return counted([3, 0, 9, 10]) }
    if which == 20 { return offset(n) }
    if which == 21 { return reversed(n) }
    if which == 22 { return mirrored(n) }
    if which == 23 { return hits(n) }
    if which == 24 { return width(n) }
    return stride(n)
}
GI
reduction_case() {
    cat <<GI
fn $1(n: Int) -> Int {
    var rows: List<Reading> = []
    var i = 0
    while i < n {
        set rows = append(rows, Reading($2))
        set i = i + 1
    }
    var score = $3
    set i = 0
    while i < len(rows) {
        $4
        set i = i + 1
    }
    return score
}
GI
}

# Producer expressions are strict even when their fields are unused.
# A distinct failure in a later row must still precede any consumer failure.
{
    reduction_case rolling '(i * 11 + 4) % 127, i % 3 != 0' 1 'if rows[i].valid { set score = (score * 3 + rows[i].level) % 1009 }'
    reduction_case skipped '9223372036854775807 + i, false' 1 'if rows[i].valid { set score = score + 1 }'
    reduction_case producer '1 / (1 - i), true' 9223372036854775807 'row = rows[i] set score = score + row.level'
    reduction_case consumer 'i, 9223372036854775807 + i > 0' 1 'set score = score / rows[i].level'
    reduction_case alias 'i, true' 0 'row = rows[i] set score = score + row.level + len(rows)'
    reduction_case neighbour 'i, true' 0 'set score = score + rows[i + 1].level'
    reduction_case altered 'i, true' 0 'if rows[i].valid { set i = i + 1 set score = score + 1 }'
} >>"$reduction/sums.hellfire"
./hellfire check "$reduction/sums.hellfire" --entry run_sum --no-alloc filtered --no-alloc rolling --no-alloc skipped --json >"$reduction/folds.json"
{
    printf '%s\n' 'record Reading { level: Int, valid: Bool }' 'host fn trace(i: Int) -> Int'
    reduction_case observed 'trace(i), true' 0 'set score = score + trace(rows[i].level)'
} | build/hellfirec - @ >"$reduction/observed.s"
grep -q '^bl _gi_append' "$reduction/observed.s" || failed 'Host calls in different phases must remain ordered'
passed
./hellfire emit "$reduction/sums.hellfire" >"$reduction/sums.s"
sed -n '/^_g_handshakes:/,/^_g_ordered:/p' "$reduction/sums.s" >"$reduction/direct.s"
if grep -Eq '^b Lir.*at|^bl ' "$reduction/direct.s"; then failed 'Expected direct arithmetic for checked sums'; fi
./hellfire build "$reduction/sums.hellfire" --entry run_sum -o "$reduction/native"
./hellfire emit "$reduction/sums.hellfire" --target windows-x64 --entry run_sum >"$reduction/sums.c"
awk '/^GI_LOCAL GiWord g_(handshakes|total|direct|cycle[0-9]+|shifted|offset|reversed|mirrored|hits|width)\(.*\) \{/ { direct=1 } /^}/ { direct=0 } direct && /for \(;;\)/ { exit 1 }' "$reduction/sums.c" || failed 'Expected portable arithmetic for checked sums'
xcrun clang -O2 -Wall -Wextra -Werror -pedantic -std=c11 "$reduction/sums.c" -o "$reduction/portable"
for sums_bin in "$reduction/native" "$reduction/portable"; do
    equal 0 "$sums_bin" 0 -9223372036854775808
    equal 9223372034707292160 "$sums_bin" 0 4294967296
    reject Overflow "$sums_bin" 0 4294967297
    equal 0 "$sums_bin" 1 -1
    equal 4953 "$sums_bin" 1 103
    equal 9223372036854775806 "$sums_bin" 1 186330748219288404
    reject Overflow "$sums_bin" 1 186330748219288405
    reject Overflow "$sums_bin" 1 9223372036854775807
    equal 0 "$sums_bin" 2 9223372036854775807
    equal 9223372036854775806 "$sums_bin" 3 9223372036854775807
    equal 9223372036854743040 "$sums_bin" 4 4295032832
    reject Overflow "$sums_bin" 4 4295032833
    equal 9223372034707292160 "$sums_bin" 5 4294967296
    reject Overflow "$sums_bin" 5 4294967297
    equal 9223372036854775806 "$sums_bin" 6 9223372036854775807
    equal 0 "$sums_bin" 6 -1
    equal 9223372036854775807 "$sums_bin" 7 0
    reject Overflow "$sums_bin" 7 1
    reject Bounds "$sums_bin" 7 2
    reject DivideByZero "$sums_bin" 8 2
    equal 12 "$sums_bin" 9 7
    equal 9223372034707292160 "$sums_bin" 10 4294967296
    equal 11 "$sums_bin" 11 -1
    equal -11260 "$sums_bin" 11 1024
    equal 545 "$sums_bin" 12 25
    equal 1 "$sums_bin" 13 1
    reject Overflow "$sums_bin" 13 2
    reject Overflow "$sums_bin" 14 1
    reject DivideByZero "$sums_bin" 14 2
    reject DivideByZero "$sums_bin" 15 1
    reject Overflow "$sums_bin" 15 2
    equal 35 "$sums_bin" 16 5
    reject Bounds "$sums_bin" 17 2
    equal 3 "$sums_bin" 18 5
    equal 3 "$sums_bin" 19 4
    equal 0 "$sums_bin" 20 1
    equal 423 "$sums_bin" 20 143
    equal 9223372036854775806 "$sums_bin" 20 3074457345618258604
    reject Overflow "$sums_bin" 20 3074457345618258605
    equal 4953 "$sums_bin" 21 103
    equal 0 "$sums_bin" 22 -9223372036854775808
    equal 9223372034707292160 "$sums_bin" 22 4294967296
    reject Overflow "$sums_bin" 22 4294967297
    equal 0 "$sums_bin" 23 -9223372036854775808
    equal 9 "$sums_bin" 23 102
    equal 39 "$sums_bin" 24 103
    equal 3458764513820540928 "$sums_bin" 24 9223372036854775807
done
printf 'PASS     Checked sums, record folds and producer failure order\n'
