arithmetic="$sandbox/arithmetic"
mkdir -p "$arithmetic"
cat >"$arithmetic/loops.hellfire" <<'GI'
fn bounded(n: Int) -> Int {
    var x = 1
    var i = 0
    while i < n {
        set x = (x * 73 + 3) % 65521
        set i = i + 1
    }
    return x
}

fn reset(n: Int) -> Int {
    var x = 1
    var i = 0
    while i < 3 {
        set x = (x * 73 + i) % 65521
        if i == 0 { set x = n }
        set i = i + 1
    }
    return x
}

fn crossed(n: Int) -> Int {
    var x = 1
    var y = 2
    var i = 0
    while i < 6 {
        set x = (x * 17 + y) % 31
        set y = x
        if i == 4 { set y = n }
        set i = i + 1
    }
    return x
}

fn alias(n: Int, delta: Int) -> Int {
    var x = n
    first = (x + delta) / 100
    if delta > 0 { set x = x + 1 }
    return first + (x + delta) % 100
}

fn faults(n: Int, d: Int) -> Int {
    var x = n
    var i = 0
    while i < 1 {
        set x = (x + 1) / d + (x + 1) % d
        set i = i + 1
    }
    return x
}

fn main() -> Bool {
    return bounded(8192) == 55932 and reset(-1) == -5254 and alias(189, 10) == 1 and alias(200, -1) == 100
}
GI
./hellfire emit "$arithmetic/loops.hellfire" --library >"$arithmetic/loops.s"
sed -n '/^_g_bounded:/,/^ret$/p' "$arithmetic/loops.s" >"$arithmetic/fast.s"
grep -q '^umulh ' "$arithmetic/fast.s" || failed "Missing nonnegative reciprocal"
if grep -Eq '^(smulh|sdiv|b\.vs) ' "$arithmetic/fast.s"; then failed "Missed a proven loop bound"; fi
equal true ./hellfire run "$arithmetic/loops.hellfire"
reject Overflow ./hellfire call "$arithmetic/loops.hellfire" reset 9223372036854775807
equal -2 ./hellfire call "$arithmetic/loops.hellfire" crossed -1000
reject Overflow ./hellfire call "$arithmetic/loops.hellfire" crossed 9223372036854775807
reject Overflow ./hellfire call "$arithmetic/loops.hellfire" faults 9223372036854775807 0
reject DivideByZero ./hellfire call "$arithmetic/loops.hellfire" faults 0 0

cat >"$arithmetic/period.hellfire" <<'GI'
fn calendar(limit: Int, penalty: Int) -> Int {
    var day = -limit
    var total = 0
    while day < limit {
        if day % 8 == 0 { set total = total + penalty }
        else if day % 5 == 0 { set total = total + day }
        else { set total = total + 1 }
        set day = day + 1
    }
    return total
}
fn aligned(limit: Int) -> Int {
    var p = 0
    var cost = 0
    while p < limit {
        if p % 8 == 0 { set cost = cost + 1 }
        else { set cost = cost - 1 }
        set p = p + 8
    }
    return cost
}
fn residue(limit: Int) -> Int {
    var i = 0
    var total = 0
    while i < limit {
        cursor = i
        if cursor % 8 == 5 { set total = total + i }
        set i = i + 1
    }
    return total
}
fn captures(n: Int) -> Int {
    var i = n
    var count = 0
    while i < 10 {
        old = i % 8
        set i = i + 1
        if old == 0 { set count = count + i }
        else { set count = count + old }
    }
    return count
}
fn main() -> Bool {
    return calendar(8, 2) == 16 and calendar(0, 7) == 0 and aligned(19) == 3 and captures(-10) == 1 and residue(22) == 39
}
GI
./hellfire emit "$arithmetic/period.hellfire" --library --entry calendar >"$arithmetic/period.s"
grep -Eq '^and x[0-9]+, x[0-9]+, #7$' "$arithmetic/period.s" || failed 'Missing signed divisibility mask'
./hellfire emit "$arithmetic/period.hellfire" --library --entry aligned >"$arithmetic/aligned.s"
if grep -q 'rare:' "$arithmetic/aligned.s"; then failed 'An invariant remainder was treated as infrequent'; fi
./hellfire emit "$arithmetic/period.hellfire" --library --entry residue >"$arithmetic/residue.s"
grep -Eq '^and x[0-9]+, x[0-9]+, #7$' "$arithmetic/residue.s" || failed 'Missing nonnegative remainder mask'
equal true ./hellfire run "$arithmetic/period.hellfire"
reject Overflow ./hellfire call "$arithmetic/period.hellfire" calendar 8 9223372036854775807

for divisor in 3 8 1009 2147483647 4611686018427387905 9223372036854775807; do
    cat >"$arithmetic/limits.hellfire" <<GI
fn check_pair(n: Int, d: Int) -> Bool {
    var q = n
    var r = n
    var i = 0
    while i < 1 {
        set q = q / $divisor
        set r = r % $divisor
        set i = i + 1
    }
    return q == n / d and r == n % d
}

fn main() -> Bool {
    d = $divisor
    high = 9223372036854775807
    return check_pair(-high - 1, d) and check_pair(high, d) and check_pair(-d, d) and check_pair(-d + 1, d) and check_pair(d - 1, d) and check_pair(d, d)
}
GI
    equal true ./hellfire run "$arithmetic/limits.hellfire"
done

cat >"$arithmetic/count.hellfire" <<'GI'
fn periodic(n: Int) -> Int {
    var count = 0
    var i = 0
    while i < n {
        if i % 7 == 3 { set count = 1 + count }
        set i = i + 1
    }
    return count
}

fn inverted(n: Int) -> Int {
    var i = 0
    var count = 0
    while i < n {
        if 2 <= i % 11 { set count = count + 1 }
        set i = 1 + i
    }
    return count
}

fn remainder(n: Int) -> Int {
    var count = 0
    var i = 0
    while i < n {
        residue = i % 17
        if 5 >= residue { set count = 1 + count }
        set i = 1 + i
    }
    return count
}

fn predicate(n: Int) -> Int {
    var i = 0
    var count = 0
    while i < n {
        selected = i % 5 != 3
        if selected { set count = count + 1 }
        set i = i + 1
    }
    return count
}

fn matches(input: Text, key: Int) -> Int {
    var i = 0
    var count = 0
    while i < byte_count(input) {
        if key == byte_at(input, i) { set count = count + 1 }
        set i = i + 1
    }
    return count
}

fn threshold(items: List<Int>, n: Int) -> Int {
    var i = 0
    var count = 0
    while i < n {
        if 3 < items[i] { set count = count + 1 }
        set i = i + 1
    }
    return count * 100 + i
}

fn unsafe_seed(n: Int) -> Int {
    var i = 0
    var count = n
    while i < 1 {
        if i % 7 == 0 { set count = count + 1 }
        set i = i + 1
    }
    return count
}

fn invalid(n: Int, divisor: Int) -> Int {
    var i = 0
    var count = 0
    while i < n {
        if i % divisor == 0 { set count = count + 1 }
        set i = i + 1
    }
    return count
}

fn unused(n: Int) -> Int {
    var i = 0
    var count = 0
    while i < n {
        ignored = 1 / (2 - i)
        if i % 3 == 0 { set count = count + 1 }
        set i = i + 1
    }
    return count
}

fn overread(n: Int) -> Int { return threshold([1, 3, 5, 7], n) }

fn main() -> Bool {
    if remainder(20) != 9 or predicate(12) != 10 or unused(2) != 1 { return false }
    if periodic(23) != 3 or inverted(26) != 20 or inverted(-1) != 0 { return false }
    if matches("āaaÅ", 97) != 2 or matches("AB", 321) != 0 { return false }
    return overread(4) == 204 and invalid(0, 0) == 0
}
GI
./hellfire emit "$arithmetic/count.hellfire" --library >"$arithmetic/count.s"
sed -n '/^_g_periodic:/,/^_g_matches:/p' "$arithmetic/count.s" >"$arithmetic/formulas.s"
if grep -q '^Lir' "$arithmetic/formulas.s"; then failed "Periodic count unexpectedly emitted a loop"; fi
sed -n '/^_g_matches:/,/^_g_unsafe_seed:/p' "$arithmetic/count.s" >"$arithmetic/tallies.s"
equal 2 grep -c '^cinc ' "$arithmetic/tallies.s"
equal true ./hellfire run "$arithmetic/count.hellfire"
equal 1317624576693539401 ./hellfire call "$arithmetic/count.hellfire" periodic 9223372036854775807
equal 7546395302881180205 ./hellfire call "$arithmetic/count.hellfire" inverted 9223372036854775807
reject DivideByZero ./hellfire call "$arithmetic/count.hellfire" unused 3
reject Overflow ./hellfire call "$arithmetic/count.hellfire" unsafe_seed 9223372036854775807
reject DivideByZero ./hellfire call "$arithmetic/count.hellfire" invalid 1 0
reject Bounds ./hellfire call "$arithmetic/count.hellfire" overread 5
./hellfire emit "$arithmetic/count.hellfire" --target windows-x64 --library >"$arithmetic/count.c"
equal 4 grep -c '^ *GiWord matches = ' "$arithmetic/count.c"
printf '\nint main(void) { return !g_main() || g_periodic(INT64_MAX) != INT64_C(1317624576693539401) || g_inverted(INT64_MAX) != INT64_C(7546395302881180205); }\n' >>"$arithmetic/count.c"
xcrun clang -O2 -Wall -Wextra -Werror -pedantic -std=c11 "$arithmetic/count.c" -licucore -o "$arithmetic/count"
"$arithmetic/count" || failed "Portable periodic count differs"
passed

cat >"$arithmetic/checked.hellfire" <<'GI'
fn restore(x: Int) -> Int { return (x * 8) / 8 }
fn reverse(x: Int) -> Int { return x / -1 }
fn first(x: Int, d: Int) -> Int { return x % -1 + (x / d) * 0 }
fn last(x: Int, d: Int) -> Int { return (x / d) * 0 + x % -1 }
fn signed(x: Int) -> Int { return ((x % -5) + (-5)) % -5 }
fn saved(n: Int) -> Int {
    var x = n
    var total = 0
    var i = 0
    while i < 2 {
        before = x
        scaled = x * 8
        raised = before + 3
        inverted = -x
        set x = x + 1
        set total = total + scaled / 8 + (raised - 3) + (-inverted)
        set i = i + 1
    }
    return total
}
GI
./hellfire emit "$arithmetic/checked.hellfire" --library --entry restore >"$arithmetic/restore.s"
if grep -Eq '^(mul|smulh|sdiv) ' "$arithmetic/restore.s"; then failed 'Redundant arithmetic in checked round trip'; fi
equal -1152921504606846976 ./hellfire call "$arithmetic/checked.hellfire" restore -1152921504606846976
equal 7 ./hellfire call "$arithmetic/checked.hellfire" reverse -7
equal -4 ./hellfire call "$arithmetic/checked.hellfire" signed 6
equal 15 ./hellfire call "$arithmetic/checked.hellfire" saved 2
reject Overflow ./hellfire call "$arithmetic/checked.hellfire" restore 1152921504606846976
reject Overflow ./hellfire call "$arithmetic/checked.hellfire" restore -1152921504606846977
reject Overflow ./hellfire call "$arithmetic/checked.hellfire" reverse -9223372036854775808
reject Overflow ./hellfire call "$arithmetic/checked.hellfire" first -9223372036854775808 0
reject DivideByZero ./hellfire call "$arithmetic/checked.hellfire" last -9223372036854775808 0
reject DivideByZero ./hellfire call "$arithmetic/checked.hellfire" first 7 0

cat >"$arithmetic/halves.hellfire" <<'GI'
fn split(n: Int) -> Int { return n / 2 + n % 2 }
fn odd(n: Int) -> Bool { return n % 2 != 0 }
fn aligned(n: Int) -> Bool { return 0 == n % 16 }
fn saved(n: Int) -> Int {
    var x = n
    r = x % 8
    set x = 0
    if r == 0 { return x }
    return r
}
fn subtract(n: Int, d: Int) -> Int { return n + -7 + n / d }
fn add(n: Int) -> Int { return n - -4095 }
fn signed(n: Int) -> Int { return (n % 97) * -15 + (n % 73) * 17 }
fn product(n: Int) -> Int { return n * 65 }
GI
./hellfire emit "$arithmetic/halves.hellfire" --library --entry split >"$arithmetic/halves.s"
if grep -Eq '^(sdiv|msub) ' "$arithmetic/halves.s"; then failed "Expected signed half and remainder without division"; fi
equal -4611686018427387904 ./hellfire call "$arithmetic/halves.hellfire" split -9223372036854775808
equal -4 ./hellfire call "$arithmetic/halves.hellfire" split -7
equal 4611686018427387904 ./hellfire call "$arithmetic/halves.hellfire" split 9223372036854775807
equal true ./hellfire call "$arithmetic/halves.hellfire" odd -7
equal true ./hellfire call "$arithmetic/halves.hellfire" aligned -32
equal false ./hellfire call "$arithmetic/halves.hellfire" aligned -31
equal -7 ./hellfire call "$arithmetic/halves.hellfire" saved -7
equal -14 ./hellfire call "$arithmetic/halves.hellfire" signed -7
reject Overflow ./hellfire call "$arithmetic/halves.hellfire" subtract -9223372036854775808 0
reject DivideByZero ./hellfire call "$arithmetic/halves.hellfire" subtract 0 0
reject Overflow ./hellfire call "$arithmetic/halves.hellfire" add 9223372036854775807
reject Overflow ./hellfire call "$arithmetic/halves.hellfire" product 9223372036854775807
cat >"$arithmetic/immediate.hellfire" <<'GI'
fn below() -> Int { return -65537 }
fn high() -> Int { return 9223372036854775807 }
fn negative(n: Int) -> Int { return n + -281474976710656 }
fn mixed(n: Int) -> Int { return n + -9223372036854775807 }
fn minimum() -> Int { return -9223372036854775807 - 1 }
GI
./hellfire emit "$arithmetic/immediate.hellfire" --library >"$arithmetic/immediate.s"
grep -Eq '^movn x0, #1, lsl #16$' "$arithmetic/immediate.s" || failed 'Missing complemented negative literal'
grep -Eq '^movn x0, #32768, lsl #48$' "$arithmetic/immediate.s" || failed 'Missing complemented positive literal'
if grep -q '^negs ' "$arithmetic/immediate.s"; then failed 'Constant load changed condition flags'; fi
equal -65537 ./hellfire call "$arithmetic/immediate.hellfire" below
equal 9223372036854775807 ./hellfire call "$arithmetic/immediate.hellfire" high
equal -281474976710653 ./hellfire call "$arithmetic/immediate.hellfire" negative 3
equal -9223372036854775808 ./hellfire call "$arithmetic/immediate.hellfire" mixed -1
equal -9223372036854775808 ./hellfire call "$arithmetic/immediate.hellfire" minimum
reject Overflow ./hellfire call "$arithmetic/immediate.hellfire" mixed -2
