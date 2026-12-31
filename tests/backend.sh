backend_source="$sandbox/backend.hellfire"
backend_asm="$sandbox/backend.s"
cat >"$backend_source" <<'GI'
fn decode(s: Text, pos: Int) -> Int {
    return byte_at(s, pos) % 64 * 4 + byte_at(s, pos) / 64
}
fn tally(s: Text, rounds: Int) -> Int {
    var total = 0
    var round = 0
    while round < rounds {
        var pos = 0
        while pos < byte_count(s) {
            old = pos
            set pos = pos + 1
            if old % 2 == 0 or pos == 2 {
                set total = total + decode(s, old)
            }
        }
        set round = round + 1
    }
    return total
}
fn least(a: Int, b: Int) -> Int {
    if a < b { return a }
    return b
}
fn minimum(a: Int, b: Int, c: Int) -> Int {
    return least(a, least(b, c))
}
GI
equal 1290 ./hellfire call "$backend_source" tally Az0 3
equal 0 ./hellfire call "$backend_source" tally '' 100
equal -9 ./hellfire call "$backend_source" minimum 5 -9 2
reject Bounds ./hellfire call "$backend_source" decode abc -1
reject Bounds ./hellfire call "$backend_source" decode abc 3
./hellfire emit "$backend_source" >"$backend_asm"
if grep -Eq '\[sp|\[x29|^bl |x18([^0-9]|$)' "$backend_asm"; then
    failed 'Register-resident loops or small helpers spilled or called out'
fi
for operation in 'ldrb w' 'lsr x' 'lsl #2' 'and x' 'csel x'; do
    grep -Fq "$operation" "$backend_asm" || failed "Missing ARM64 lowering for $operation"
done
passed

cat >"$backend_source" <<'GI'
fn window(s: Text, i: Int) -> Int {
    a = byte_at(s, i)
    b = byte_at(s, i + 1)
    c = byte_at(s, i + 2)
    d = byte_at(s, i + 3)
    return a * 16777216 + b * 65536 + c * 256 + d
}
fn retreat(s: Text, pos: Int) -> Int {
    var i = pos
    while i > 0 and i < byte_count(s) and byte_at(s, i) == 97 {
        set i = i - 1
    }
    return i
}
fn reassigned(s: Text, pos: Int, replacement: Int) -> Int {
    var i = pos
    if i > 0 and i < byte_count(s) {
        set i = replacement
        return byte_at(s, i - 1)
    }
    return i
}
fn optional(s: Text, i: Int, read: Bool) -> Int {
    if read { checked = byte_at(s, i + 1) }
    return i + 2
}
fn changed(s: Text, replacement: Int) -> Int {
    var i = 0
    checked = byte_at(s, i + 1)
    set i = replacement
    return i + 2
}
GI
equal 1094861636 ./hellfire call "$backend_source" window xABCD 1
equal 1 ./hellfire call "$backend_source" retreat xyaa 3
equal -1 ./hellfire call "$backend_source" retreat xyaa -1
reject Bounds ./hellfire call "$backend_source" reassigned abc 2 0
reject Overflow ./hellfire call "$backend_source" reassigned abc 2 -9223372036854775808
reject Bounds ./hellfire call "$backend_source" window xABC 1
reject Bounds ./hellfire call "$backend_source" window xABCD -1
reject Bounds ./hellfire call "$backend_source" optional x 9223372036854775806 true
reject Overflow ./hellfire call "$backend_source" optional x 9223372036854775806 false
reject Overflow ./hellfire call "$backend_source" changed xx 9223372036854775806
./hellfire emit "$backend_source" >"$backend_asm"
sed -n '/^_g_retreat:/,/^_g_reassigned:/p' "$backend_asm" >"$sandbox/retreat.s"
grep -q '^ldrb ' "$sandbox/retreat.s" || failed 'Missing guarded byte read'
if grep -Eq '_gi_(bounds|overflow)' "$sandbox/retreat.s"; then failed 'Redundant checks after positive index guard'; fi
sed -n '/^_g_window:/,/^_g_retreat:/p' "$backend_asm" >"$sandbox/window.s"
grep -Eq '^add x[0-9]+, x[0-9]+, x[0-9]+, lsl #' "$sandbox/window.s" || failed 'Missing shifted addition'
if grep -Fq '_gi_overflow' "$sandbox/window.s"; then
    failed 'A preceding bounds check proves the next byte offset fits'
fi
passed

cat >"$backend_source" <<'GI'
fn bounded(s: Text, i: Int) -> Int {
    a = byte_at(s, i)
    if a < 32 { return 1 }
    b = byte_at(s, i + 1)
    if a > 64 { return a * 256 + b }
    return a + b
}
fn sometimes_negative(s: Text) -> Int {
    a = byte_at(s, 0)
    if a < 100 { return -3 }
    return a
}
fn quotient(s: Text) -> Int { return bounded(s, 0) / 64 + bounded(s, 1) % 64 }
fn signed(s: Text) -> Int { return sometimes_negative(s) % 64 }
fn recurse(s: Text, k: Int) -> Int {
    if k <= 0 { return -3 }
    if k == 1 { return byte_at(s, 0) }
    return recurse(s, k - 2)
}
fn recursive_mod(s: Text, k: Int) -> Int { return recurse(s, k) % 64 }
fn partial(s: Text, stop: Bool) -> Int {
    if stop { fail("StopAtCall") }
    return byte_at(s, 0)
}
fn strict_mod(s: Text, stop: Bool) -> Int { return partial(s, stop) % 1 }
GI
equal 264 ./hellfire call "$backend_source" quotient ABC
reject Bounds ./hellfire call "$backend_source" quotient A
equal -3 ./hellfire call "$backend_source" signed A
equal 58 ./hellfire call "$backend_source" signed z
equal -3 ./hellfire call "$backend_source" recursive_mod z 4
equal 58 ./hellfire call "$backend_source" recursive_mod z 3
reject Bounds ./hellfire call "$backend_source" recursive_mod '' 3
equal 0 ./hellfire call "$backend_source" strict_mod x false
reject StopAtCall ./hellfire call "$backend_source" strict_mod '' true
reject Bounds ./hellfire call "$backend_source" strict_mod '' false
invalid UnknownName 'fn main() -> Int { return later() % 64 }
fn later() -> Int { return missing % 8 }'
./hellfire emit "$backend_source" >"$backend_asm"
sed -n '/^_g_quotient:/,/^_g_signed:/p' "$backend_asm" >"$sandbox/range.s"
grep -Fq 'bl _g_bounded' "$sandbox/range.s" || failed 'Missing call to the bounded helper'
if grep -Eq '^sdiv |b _gi_overflow' "$sandbox/range.s"; then
    failed 'Known helper return range should remove signed division and redundant overflow checks'
fi
passed

cat >"$backend_source" <<'GI'
fn first(a: Int, b: Int) -> Int { return a }
fn strict(n: Int) -> Int { return first(1 / n, 9223372036854775807 + n) }
fn zero(n: Int) -> Int { return (9223372036854775807 + n) * 0 }
fn divisor(n: Int, d: Int) -> Bool { return d == 0 or n / d > 0 }
fn safe(a: Int, b: Int, c: Int) -> Bool {
    return divisor(a, b) and (divisor(a, c) or divisor(c, b))
}
fn remainder(n: Int) -> Int { return n % 64 }
fn quotient(n: Int) -> Int { return n / 64 }
GI
reject DivideByZero ./hellfire call "$backend_source" strict 0
reject Overflow ./hellfire call "$backend_source" strict 1
reject Overflow ./hellfire call "$backend_source" zero 1
equal -1 ./hellfire call "$backend_source" strict -1
equal true ./hellfire call "$backend_source" safe 8 0 0
equal false ./hellfire call "$backend_source" safe -9223372036854775808 1 -1
reject Overflow ./hellfire call "$backend_source" safe -9223372036854775808 0 -1
equal -3 ./hellfire call "$backend_source" remainder -67
equal -1 ./hellfire call "$backend_source" quotient -67

cat >"$backend_source" <<'GI'
fn linear(seed: Int, x: Int, y: Int, z: Int) -> Int {
    return seed + x * 3 + y * 5 + z * 7
}
fn reused(x: Int) -> Int {
    first = x * 3
    return first + first + x * 5 + x * 7
}
fn wrap(x: Int, n: Int) -> Int {
    if n > 0 { return (x % n + n) % n }
    return -1
}
fn divrem(x: Int, n: Int) -> Int { return x / n + x % n }
fn changed(x: Int, y: Int) -> Int {
    var t = x
    q = t / 7
    if y != 0 { set t = y }
    return q + t % 7
}
GI
equal 50 ./hellfire call "$backend_source" linear 1 2 3 4
equal 37 ./hellfire call "$backend_source" linear -1 -2 6 2
equal 9223372036854775807 ./hellfire call "$backend_source" linear 1 3074457345618258602 0 0
equal -9223372036854775808 ./hellfire call "$backend_source" linear -2 -3074457345618258602 0 0
reject Overflow ./hellfire call "$backend_source" linear -1 3074457345618258603 0 0
reject Overflow ./hellfire call "$backend_source" linear 9223372036854775807 1 -1 0
equal 72 ./hellfire call "$backend_source" reused 4
equal 5 ./hellfire call "$backend_source" wrap -9 7
equal 2 ./hellfire call "$backend_source" wrap 9 7
reject Overflow ./hellfire call "$backend_source" wrap 1 9223372036854775807
equal -8 ./hellfire call "$backend_source" divrem -23 6
reject DivideByZero ./hellfire call "$backend_source" divrem 3 0
equal 5 ./hellfire call "$backend_source" changed 15 3
./hellfire emit "$backend_source" >"$backend_asm"
grep -q '^madd ' "$backend_asm" || failed 'Missing guarded multiply-add chain'
sed -n '/^_g_wrap:/,/^_g_changed:/p' "$backend_asm" >"$sandbox/divrem.s"
equal 2 grep -c '^sdiv ' "$sandbox/divrem.s"

cat >"$backend_source" <<'GI'
fn adjust(row: Int, delta: Int, n: Int, looped: Bool) -> Int {
    var pos = 0
    if n > 0 {
        if looped {
            set pos = ((row + delta) % n + n) % n
        } else {
            set pos = row + delta
        }
    }
    return pos
}
fn bounded(value: Text) -> Int {
    item = byte_at(value, 0)
    return (item - 77) / 256 + (item - 77) % 256
}
fn failure(value: Text) -> Int {
    return byte_at(value, 1) / 777
}
fn negative(x: Int, n: Int) -> Int { return ((x % n) + n) % n }
GI
equal 0 ./hellfire call "$backend_source" adjust 8 -1 7 true
equal 5 ./hellfire call "$backend_source" adjust 1 -3 7 true
equal 5 ./hellfire call "$backend_source" adjust 2 3 7 true
equal 6 ./hellfire call "$backend_source" adjust -9223372036854775808 0 7 true
equal -4 ./hellfire call "$backend_source" negative 6 -5
reject Overflow ./hellfire call "$backend_source" adjust 1 0 9223372036854775807 true
reject Overflow ./hellfire call "$backend_source" adjust 9223372036854775807 1 7 true
reject DivideByZero ./hellfire call "$backend_source" negative 1 0
reject Overflow ./hellfire call "$backend_source" negative -9223372036854775808 -1
equal -12 ./hellfire call "$backend_source" bounded A
equal 45 ./hellfire call "$backend_source" bounded z
reject Bounds ./hellfire call "$backend_source" failure x
./hellfire emit "$backend_source" >"$backend_asm"
sed -n '/^_g_adjust:/,/^_g_bounded:/p' "$backend_asm" >"$sandbox/cyclic.s"
grep -q '^b.lo 1f' "$sandbox/cyclic.s" || failed 'Normalized remainder lost the in-range path'
if sed -n '/^_g_bounded:/,/^_g_negative:/p' "$backend_asm" | grep -q '^sdiv '; then failed 'Redundant bounded division'; fi
passed

cat >"$backend_source" <<'GI'
record Pair { x: Int, y: Int }
record Row { point: Pair, label: Text }
fn pair(x: Int) -> Pair { return Pair(x, x + 1) }
fn row(s: Text, x: Int) -> Row {
    p = pair(x)
    return Row(p, s)
}
fn total(p: Pair) -> Int { return p.x + p.y }
fn projected(s: Text, x: Int) -> Int {
    var i = x
    before = Row(Pair(i, i + 1), s)
    set i = i + 2
    after = row(s, i)
    return before.point.x + after.point.y + byte_count(after.label) + total(pair(i))
}
fn strict(s: Text, x: Int) -> Int { return Pair(byte_at(s, x), 5 / x).x }
fn snapshot(s: Text) -> Text {
    var label = s
    saved = row(label, 1)
    set label = label + "!"
    return saved.label + label
}
GI
equal 23 ./hellfire call "$backend_source" projected 猫 3
reject Overflow ./hellfire call "$backend_source" projected a 9223372036854775805
equal 98 ./hellfire call "$backend_source" strict ab 1
reject Bounds ./hellfire call "$backend_source" strict '' 0
reject DivideByZero ./hellfire call "$backend_source" strict a 0
equal 'oldold!' ./hellfire call "$backend_source" snapshot old
./hellfire emit "$backend_source" >"$backend_asm"
sed -n '/^_g_projected:/,/^_g_snapshot:/p' "$backend_asm" >"$sandbox/projection.s"
if grep -Eq '^bl |\[sp|\[x29' "$sandbox/projection.s"; then
    failed 'Projected records should stay in registers'
fi
passed

cat >"$backend_source" <<'GI'
fn bits(i: Int) -> Bool { return [true,false,false,true,true,false,false,true,false,true][i] }
fn u8(i: Int) -> Int { return [0,3,255][i] }
fn s8(i: Int) -> Int { return [-128,0,127][i] }
fn u16(i: Int) -> Int { return [256,511,65535][i] }
fn s16(i: Int) -> Int { return [-32768,0,32767][i] }
fn u32(i: Int) -> Int { return [65536,65537,4294967295][i] }
fn s32(i: Int) -> Int { return [-2147483648,0,2147483647][i] }
fn wide(i: Int) -> Int { return [-9223372036854775807 - 1,0,9223372036854775807][i] }
fn table() -> List<Int> { return [3,7*3,255,0,-57] }
fn getter(i: Int) -> Int { return table()[i] }
fn length() -> Int { return len([true,false,true]) }
fn strict() -> Int { return [8,4/0][0] }
fn total() -> Int {
    values = table()
    var acc = 0
    var i = 0
    while i < len(values) { set acc = acc + values[i] set i = i + 1 }
    return acc
}
fn snapshot() -> Int {
    var values = [1,2,3]
    saved = values
    set values = put(values,1,7)
    return saved[1] * 10 + values[1]
}
GI
equal false ./hellfire call "$backend_source" bits 8
equal true ./hellfire call "$backend_source" bits 9
reject Bounds ./hellfire call "$backend_source" bits 10
reject Bounds ./hellfire call "$backend_source" getter -1
equal 255 ./hellfire call "$backend_source" u8 2
equal -128 ./hellfire call "$backend_source" s8 0
equal 65535 ./hellfire call "$backend_source" u16 2
equal -32768 ./hellfire call "$backend_source" s16 0
equal 4294967295 ./hellfire call "$backend_source" u32 2
equal -2147483648 ./hellfire call "$backend_source" s32 0
equal -9223372036854775808 ./hellfire call "$backend_source" wide 0
equal 9223372036854775807 ./hellfire call "$backend_source" wide 2
equal 21 ./hellfire call "$backend_source" getter 1
equal 3 ./hellfire call "$backend_source" length
reject DivideByZero ./hellfire call "$backend_source" strict
equal 222 ./hellfire call "$backend_source" total
equal 27 ./hellfire call "$backend_source" snapshot
./hellfire emit "$backend_source" >"$backend_asm"
grep -Fxq '.byte 153,2' "$backend_asm" || failed 'Missing packed bits'
sed -n '/^_g_total:/,/^_g_snapshot:/p' "$backend_asm" >"$sandbox/array.s"
if grep -Eq '^bl |\[sp|\[x29|_gi_bounds' "$sandbox/array.s"; then
    failed 'A bounded scan over a constant array retained calls, spills or a redundant check'
fi
for entry in u8 length; do
    ./hellfire emit "$backend_source" "$entry" --profile bare >"$sandbox/bare-$entry.s"
    if grep -q '^\.section' "$sandbox/bare-$entry.s"; then failed 'Hosted data in a bare entry'; fi
done
passed

cat >"$backend_source" <<'GI'
fn rising(i: Int) -> Int { return [-14, -9, -4, 1, 6, 11, 16, 21][i] }
fn falling(i: Int) -> Int {
    values = [0, -1152921504606846975, -2305843009213693950, -3458764513820540925,
              -4611686018427387900, -5764607523034234875, -6917529027641081850, -8070450532247928825]
    return values[i]
}
fn combined(i: Int) -> Int { return rising(i) + falling(i) }
fn residue(n: Int) -> Int { return (n * n + 5) % 256 }
fn ceiling(n: Int) -> Int { return n * n + 5928526806 }
fn beyond(n: Int) -> Int { return n * n + 5928526807 }
GI
./hellfire emit "$backend_source" --library >"$backend_asm"
if grep -Eq '^\.byte |^sdiv ' "$backend_asm"; then failed 'Missed a shifted progression or a nonnegative remainder'; fi
equal -8070450532247928804 ./hellfire call "$backend_source" combined 7
reject Bounds ./hellfire call "$backend_source" rising -1
reject Bounds ./hellfire call "$backend_source" falling 8
equal 46 ./hellfire call "$backend_source" residue -3037000499
reject Overflow ./hellfire call "$backend_source" residue -3037000500
equal 9223372036854775807 ./hellfire call "$backend_source" ceiling 3037000499
reject Overflow ./hellfire call "$backend_source" beyond 3037000499
./hellfire emit "$backend_source" --target windows-x64 --entry combined >"$sandbox/strides.c"
xcrun clang -Os -std=c11 -fsanitize=undefined -fno-sanitize-recover=all "$sandbox/strides.c" -licucore -o "$sandbox/strides"
equal -14 "$sandbox/strides" 0
equal -8070450532247928804 "$sandbox/strides" 7
reject Bounds "$sandbox/strides" 8
printf '%s\n' 'fn irregular(i: Int) -> Int { return [-14, -9, -4, 1, 7, 11, 16, 21][i] }' >>"$backend_source"
equal 7 ./hellfire call "$backend_source" irregular 4

# Exercise the stack evaluator with a short call and a wide call in one body.
awk 'BEGIN {
    print "fn sum(a: Int, b: Int) -> Int { return a + b }"
    print "fn ninth(a: Int,b: Int,c: Int,d: Int,e: Int,f: Int,g: Int,h: Int,i: Text) -> Int {"
    print "    return a + b + c + d + e + f + g + h + byte_count(i) }"
    print "fn main(x: Int) -> Int { var total = 0"
    for (i = 1; i <= 300; i++) print "    set total = sum(total, x)"
    print "    return ninth(total,2,3,4,5,6,7,8,text(x)) }"
}' >"$backend_source"
equal 636 ./hellfire run "$backend_source" 2
reject Overflow ./hellfire run "$backend_source" 9223372036854775807
./hellfire emit "$backend_source" --entry main >"$backend_asm"
grep -q '^bl _g_sum$' "$backend_asm" || failed 'Missing call from the stack evaluator'
if grep -B2 '^bl _g_sum$' "$backend_asm" | grep -q '^ldr x1, \[sp\], #16$'; then
    failed 'Saved and reloaded the last argument to a short call'
fi
passed

# Large bodies can use registers for short expressions. A deep left-associated
# tree still needs the separate expression limit.
awk 'BEGIN {
    print "record Inner { value: Int } record Outer { inner: Inner, check: Int }"
    print "fn wide(n: Int) -> Int {"
    printf "table = ["
    for (i = 0; i < 600; i++) printf "%d,", i % 7
    print "0] row = Outer(Inner(table[n]), 100 / n) base = row.inner.value"
    for (i = 0; i < 182; i++) print "a" i " = base + " i
    printf "return row.check"
    for (i = 0; i < 182; i++) printf " + a%d", i
    print " }"
    printf "fn deep(n: Int) -> Int { return n"
    for (i = 0; i < 560; i++) printf " - 1"
    print " }"
}' >"$backend_source"
equal 16885 ./hellfire call "$backend_source" wide 2
reject Bounds ./hellfire call "$backend_source" wide -1
reject DivideByZero ./hellfire call "$backend_source" wide 0
equal -559 ./hellfire call "$backend_source" deep 1
./hellfire emit "$backend_source" >"$backend_asm"
if sed -n '/^_g_wide:/,/^_g_deep:/p' "$backend_asm" | grep -Fq 'mov sp, x29'; then failed 'Short expressions lost register lowering'; fi
sed -n '/^_g_deep:/,$p' "$backend_asm" | grep -Fq 'mov sp, x29' || failed 'Deep left-associated tree bypassed the expression limit'
passed

awk 'BEGIN {
    printf "fn long_table() -> List<Int> { return ["
    for (i = 0; i < 132000; i++) printf "1-"
    print "1] }"
    print "fn main() -> Int { return long_table()[0] }"
}' >"$backend_source"
equal -131999 ./hellfire run "$backend_source"

cat >"$backend_source" <<'GI'
fn unused(n: Int) -> Int {
    var i = 0
    while i < n { set i = i + 1 }
    return i
}
fn main(n: Int) -> Int {
    checked = 10 / n
    if checked != checked { return unused(n) }
    while false { fail("dead literal") }
    if true or unused(n) > 0 { return 12 }
    return unused(n)
}
GI
equal 12 ./hellfire run "$backend_source" 2
reject DivideByZero ./hellfire run "$backend_source" 0
./hellfire emit "$backend_source" main >"$backend_asm"
if grep -Eq '^_g_unused:|^literal_|_gi_fail' "$backend_asm"; then
    failed 'A discarded path retained code or data in the executable'
fi
passed

cat >"$backend_source" <<'GI'
fn crowded(s: Text, n: Int) -> Int {
    a = n + 1 b = n + 2 c = n + 3 d = n + 4 e = n + 5
    f = n + 6 g = n + 7 h = n + 8 i = n + 9 j = n + 10
    k = n + 11 l = n + 12 m = n + 13 o = n + 14 p = n + 15
    q = n + 16 r = n + 17 t = n + 18 u = n + 19
    var pos = 0
    var total = 0
    while pos < n {
        set total = total + len(s)
        set pos = pos + 1
    }
    return a + b + c + d + e + f + g + h + i + j + k + l + m + o + p + q + r + t + u + total
}
GI
equal 253 ./hellfire call "$backend_source" crowded 猫e 3
equal 190 ./hellfire call "$backend_source" crowded '' 0
./hellfire emit "$backend_source" >"$backend_asm"
grep -Fq 'bl _gi_borrow_len' "$backend_asm" || failed 'Missing borrowed UTF-8 length call'
grep -Fq '[sp, #72]' "$backend_asm" || failed 'Expected a live value spilled past the saved registers'
sed -n '/^Lir.*_at[0-9][0-9]*:$/,/^Lir.*_at[0-9][0-9]*end:$/p' "$backend_asm" >"$sandbox/crowded-loop.s"
grep -Fq 'bl _gi_borrow_len' "$sandbox/crowded-loop.s" || failed 'Expected a loop across a call'
if grep -Fq '[sp' "$sandbox/crowded-loop.s"; then
    failed 'Spilling a loop counter instead of a cold value'
fi
passed

cat >"$backend_source" <<'GI'
fn dispatch(x: Int, y: Int, mode: Int) -> Int {
    if mode == 1 { return before(y, x) }
    if mode == 2 { return after(x, y) }
    return before(x, y)
}
fn before(x: Int, y: Int) -> Int { return x - y }
fn after(x: Int, y: Int) -> Int { return x + y }
fn choose_side(a: Int, b: Int, right: Bool) -> Int {
    var value = a
    if right { set value = b }
    return value
}
fn route(x: Int, y: Int, mode: Int) -> Int {
    if mode == 7 or mode == 8 { return choose_side(y, x, mode == 7) }
    if mode >= 10 and mode <= 12 { return choose_side(x, y, mode == 12) }
    return -1
}
GI
equal -3 ./hellfire call "$backend_source" dispatch 5 2 1
equal 7 ./hellfire call "$backend_source" dispatch 5 2 2
equal 3 ./hellfire call "$backend_source" dispatch 5 2 3
equal 5 ./hellfire call "$backend_source" route 5 2 7
equal 2 ./hellfire call "$backend_source" route 5 2 8
equal -1 ./hellfire call "$backend_source" route 5 2 9
equal 5 ./hellfire call "$backend_source" route 5 2 11
equal 2 ./hellfire call "$backend_source" route 5 2 12
equal -1 ./hellfire call "$backend_source" route 5 2 -9223372036854775808
./hellfire emit "$backend_source" >"$backend_asm"
grep -q '^b _g_choose_side$' "$backend_asm" || failed 'Missing register-only tail branch'
if grep -Eq '^st(r|p) x(19|2[0-7]),' "$backend_asm"; then
    failed 'Terminal calls should not force live arguments in other branches into saved registers'
fi
passed

cat >"$backend_source" <<'GI'
fn scale(size: Int, n: Int) -> Int {
    var value = -65536
    if n > 0 { set value = -1 }
    return value + size
}
fn wrapper(s: Text, n: Int) -> Int { return scale(byte_count(s), n) }
fn main(s: Text, n: Int) -> Int { return wrapper(s, n) + 1 }
GI
equal -65532 ./hellfire run "$backend_source" 猫 0
equal 3 ./hellfire run "$backend_source" 猫 1
./hellfire emit "$backend_source" main >"$backend_asm"
grep -Eq '^movn x[0-9]+, #65535$' "$backend_asm" || failed 'Missing short negative immediate'
grep -Fxq 'bl _g_scale' "$backend_asm" || failed 'Missing target after wrapper inlining'
if grep -Fq '_g_wrapper' "$backend_asm"; then
    failed 'A forwarding wrapper survived in the executable'
fi
passed

cat >"$backend_source" <<'GI'
fn weighted(a: Int, b: Int, c: Int, d: Int, e: Int, f: Int, g: Int, h: Int, i: Int, j: Int, k: Int, l: Int, m: Int, n: Int, o: Int, p: Int, q: Int, r: Int, s: Text) -> Int {
    return len(s) + a + 2 * b + 3 * c + 4 * d + 5 * e + 6 * f + 7 * g + 8 * h + 9 * i + 10 * j + 11 * k + 12 * l + 13 * m + 14 * n + 15 * o + 16 * p + 17 * q + 18 * r
}
fn main() -> Int {
    return weighted(1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, "猫e")
}
GI
equal 2111 ./hellfire run "$backend_source"
equal 2111 ./hellfire call "$backend_source" weighted 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 猫e
./hellfire emit "$backend_source" >"$backend_asm"
if grep -Fq '[x29, #-' "$backend_asm"; then
    failed 'Stack arguments should use the register allocator'
fi
passed

cat >"$backend_source" <<'GI'
fn sum(xs: List<Int>) -> Int {
    var i = 0
    var result = 0
    while i < len(xs) {
        set result = result + xs[i]
        set i = i + 1
    }
    return result
}
fn widths(xs: List<Text>) -> Int {
    var i = 0
    var result = 0
    while len(xs) > i {
        set result = result + byte_count(xs[i])
        set i = i + 1
    }
    return result
}
fn reverse_sum(xs: List<Int>) -> Int {
    var i = len(xs)
    var result = 0
    while i > 0 {
        set i = i - 1
        set result = result + xs[i]
    }
    return result
}
fn snapshots(count: Int, position: Int) -> Int {
    var xs: List<Int> = []
    while len(xs) < count { set xs = append(xs, len(xs)) }
    other = put(xs, position, 1000)
    return sum(xs) + reverse_sum(other)
}
fn references(count: Int) -> Int {
    var xs: List<Text> = []
    while len(xs) < count { set xs = append(xs, "x") }
    other = put(xs, count - 1, "猫")
    return widths(xs) + widths(other)
}
fn patch(xs: List<Int>) -> Int {
    other = put(xs, 0, 7)
    return other[0]
}
fn reload(xs: List<Int>) -> Int {
    var i = 0
    var result = 0
    while i < len(xs) {
        if i == 0 { set result = patch(xs) }
        set result = result + xs[i]
        set i = i + 1
    }
    return result
}
fn promoted(count: Int) -> Int {
    var xs: List<Int> = []
    while len(xs) < count { set xs = append(xs, len(xs)) }
    return reload(xs)
}
fn negative(xs: List<Int>, change: Bool) -> Int {
    var i = 0
    while i < len(xs) {
        if change { set i = -1 }
        return xs[i]
    }
    return 0
}
fn guard(change: Bool) -> Int { return negative([41], change) }
fn past_end(s: Text) -> Int {
    var i = 0
    while i < byte_count(s) or i == byte_count(s) {
        current = byte_at(s, i)
        set i = i + 1
    }
    return i
}
GI
equal 1004 ./hellfire call "$backend_source" snapshots 3 2
equal 289001000 ./hellfire call "$backend_source" snapshots 17001 17000
equal 289017833 ./hellfire call "$backend_source" snapshots 17001 167
equal 1402 ./hellfire call "$backend_source" references 700
equal 523783 ./hellfire call "$backend_source" promoted 1024
equal 41 ./hellfire call "$backend_source" guard false
reject Bounds ./hellfire call "$backend_source" guard true
reject Bounds ./hellfire call "$backend_source" past_end abc
./hellfire emit "$backend_source" >"$backend_asm"
sed -n '/^_g_sum:/,/^_g_reverse_sum:/p' "$backend_asm" >"$sandbox/loops.s"
if grep -Ev '^bl _gi_tree_block$' "$sandbox/loops.s" | grep -Eq '\[sp|_gi_borrow_at|_gi_bounds|^bl '; then
    failed 'Proven loop indexes should read directly without repeated bounds checks'
fi
[ "$(grep -c '^bl _gi_tree_block$' "$sandbox/loops.s")" -eq 2 ] || failed 'Missing reusable tree blocks for scalar and reference scans'
awk '/^_g_/ { hot=1 } /^ret$/ { hot=0 } hot && /^bl / { exit 1 }' "$sandbox/loops.s" || failed 'List call in the flat loop'
grep -Fq 'lsl #4' "$sandbox/loops.s" || failed 'Missing direct indexed list loads'
passed

cat >"$backend_source" <<'GI'
record Row { title: Text, pos: Int }
fn label(i: Int) -> Text { return "row" + text(i) }
fn moved(i: Int) -> Row {
    name = label(i)
    return Row(name, i)
}
fn rows(n: Int) -> List<Row> {
    var result: List<Row> = []
    while len(result) < n {
        i = len(result)
        set result = append(result, Row(label(i), i))
    }
    return result
}
fn reverse(items: List<Row>) -> List<Text> {
    var labels: List<Text> = reserve([], len(items))
    var i = len(items)
    while i > 0 {
        set i = i - 1
        item = items[i]
        set labels = append(labels, text(len(labels)) + "/" + item.title + "=" + text(item.pos))
    }
    return labels
}
fn report(n: Int) -> Text { return text_join(reverse(rows(n)), ",") }
fn snapshot(n: Int) -> List<Int> {
    var values = [10, 20]
    set values = append(values, values[0] + n)
    saved = values
    set values = put(values, 0, values[1] + n)
    if n < 0 { return saved }
    return append(values, saved[0])
}
fn digits(n: Int) -> Int {
    result = snapshot(n)
    return result[0] * 100 + result[len(result) - 1]
}
fn replaced(n: Int) -> List<Text> {
    names = [label(n)]
    previous = names[0]
    latest = put(names, 0, label(n + 1))
    return append(latest, previous)
}
fn main(n: Int) -> Text {
    item = moved(n)
    return item.title + ":" + text_join(replaced(n), "/")
}
GI
equal '0/row2=2,1/row1=1,2/row0=0' ./hellfire call "$backend_source" report 3
equal '' ./hellfire call "$backend_source" report 0
equal 23010 ./hellfire call "$backend_source" digits 210
equal 1007 ./hellfire call "$backend_source" digits -3
equal 'row5:row6/row5' ./hellfire run "$backend_source" 5
./hellfire emit "$backend_source" >"$backend_asm"
sed -n '/^_g_moved:/,/^_g_rows:/p' "$backend_asm" >"$sandbox/moved.s"
if grep -Eq 'bl _gi_(retain|drop)' "$sandbox/moved.s"; then
    failed 'Single-use owned locals should move directly into the result'
fi
sed -n '/^_g_rows:/,/^_g_report:/p' "$backend_asm" >"$sandbox/builders.s"
for helper in _gi_append_record8 _gi_reserve _gi_concat _gi_append; do
    grep -Fxq "bl $helper" "$sandbox/builders.s" || failed "Lost builder operation $helper"
done
if grep -Eq '\[x29, #-|bl _gi_borrow_at' "$sandbox/builders.s"; then
    failed 'Builders should keep loop variables and direct row reads in registers'
fi
passed

cat >"$backend_source" <<'GI'
record Cursor { pos: Int, cap: Int, selected: Bool }
record Panel { title: Text, cursor: Cursor }
record Names { left: Text, right: Text }
fn placed(p: Panel, c: Cursor) -> Panel { return Panel(p.title, c) }
fn advance(p: Panel, amount: Int) -> Panel {
    if amount == 0 { return p }
    c = p.cursor
    position = (c.pos + amount) % c.cap
    return placed(p, Cursor(position, c.cap, not c.selected))
}
fn forward(p: Panel) -> Panel { return advance(p, 2) }
fn same_panel(p: Panel, other: Panel) -> Panel { return other }
fn swapped(pair: Names) -> Names { return Names(pair.right, pair.left) }
fn copied(pair: Names) -> Names { return Names(pair.right, pair.right) }
fn snapshots(count: Int) -> Text {
    var p = Panel("a" + text(count), Cursor(1, 23, false))
    before = p
    set p = advance(p, 0)
    set p = advance(p, 3)
    child = p.cursor
    var i = 0
    while i < count {
        set p = forward(p)
        set i = i + 1
    }
    positions = text(before.cursor.pos) + ":" + text(child.pos) + ":" + text(p.cursor.pos)
    set p = same_panel(p, before)
    var names = Names(p.title, "b" + text(count))
    old = names
    set names = swapped(names)
    title = names.left
    set names = copied(names)
    return positions + ":" + old.left + ":" + title + ":" + names.left + ":" + names.right
}
GI
equal '1:4:4:a0:b0:a0:a0' ./hellfire call "$backend_source" snapshots 0
equal '1:4:12:a50:b50:a50:a50' ./hellfire call "$backend_source" snapshots 50
./hellfire emit "$backend_source" >"$backend_asm"
sed -n '/^_go_advance:/,/^_g_forward:/p' "$backend_asm" >"$sandbox/transfer.s"
grep -Fq 'bl _gi_update_member' "$sandbox/transfer.s" || failed 'Missing shared record path'
grep -Eq '^stp x[0-9]+, x[0-9]+, \[x9, #32\]' "$sandbox/transfer.s" || failed 'Missing direct unique record stores'
if grep -Eq 'bl _g_placed|\[x29, #-' "$sandbox/transfer.s"; then
    failed 'Compact member replacement should keep calculations in registers'
fi
passed

cat >"$backend_source" <<'GI'
record Page { start: Int, title: Text, end: Int, active: Bool, tags: List<Text> }
fn adjust(p: Page, amount: Int) -> Page {
    return Page(p.end + amount, p.title, p.start - amount, not p.active, p.tags)
}
fn strict(p: Page, divisor: Int) -> Page {
    return Page(1 / divisor, p.title, 9223372036854775807 + divisor, p.active, p.tags)
}
fn checked(divisor: Int) -> Int {
    return strict(Page(1, "x", 2, true, []), divisor).start
}
fn main(amount: Int) -> Text {
    var p = Page(5, "a" + text(amount), 10, true, ["b" + text(amount)])
    saved = p
    set p = adjust(p, amount)
    set p = adjust(p, amount + 1)
    return text(saved.start) + text(saved.end) + text(saved.active) + p.title + text(p.start) + text(p.end) + text(p.active) + p.tags[0]
}
GI
equal '510truea469trueb4' ./hellfire run "$backend_source" 4
reject DivideByZero ./hellfire call "$backend_source" checked 0
reject Overflow ./hellfire call "$backend_source" checked 1
./hellfire emit "$backend_source" >"$backend_asm"
sed -n '/^_go_adjust:/,/^_g_strict:/p' "$backend_asm" >"$sandbox/patch.s"
grep -Fq 'bl _gi_unique_record' "$sandbox/patch.s" || failed 'Missing copy for shared record'
grep -Eq '^stp x[0-9]+, x[0-9]+, \[x9, #48\]' "$sandbox/patch.s" || failed 'Missing adjacent scalar stores'
if grep -Eq 'bl _gi_(retain|drop|update_record|pack_record)' "$sandbox/patch.s"; then
    failed 'Updating scalars should leave unchanged reference fields in place'
fi
passed

cat >"$backend_source" <<'GI'
fn rendered(s: Text) -> Text {
    var out = ""
    var i = 0
    while i < byte_count(s) {
        if byte_at(s, i) == 33 { return s }
        if i > 0 { set out = out + "," }
        set out = out + text(i)
        set out = out + slice(s, i, i + 1)
        set i = i + 1
    }
    return out
}
fn wrap(s: Text) -> Text {
    var result = "["
    if s == "" { return result + "]" }
    return result + slice(s, 1, byte_count(s))
}
fn repeat_self(n: Int) -> Text {
    var out = "i" + text(n)
    set out = out + slice(out, 0, byte_count(out))
    saved = out
    set out = out + slice(saved, 1, byte_count(saved))
    return out + slice(out, 0, 2)
}
fn from_temp(n: Int) -> Text {
    var out = "="
    return out + slice(text(n), 0, 1)
}
fn same(a: Text, b: Text) -> Bool { return a == b }
GI
equal '0a,1b,2c' ./hellfire call "$backend_source" rendered abc
equal 'ab!' ./hellfire call "$backend_source" rendered 'ab!'
equal '' ./hellfire call "$backend_source" rendered ''
reject Utf8Boundary ./hellfire call "$backend_source" rendered 猫
equal true ./hellfire call "$backend_source" same 猫 猫
equal false ./hellfire call "$backend_source" same a b
equal '[]' ./hellfire call "$backend_source" wrap ''
equal '[bc' ./hellfire call "$backend_source" wrap abc
reject Utf8Boundary ./hellfire call "$backend_source" wrap 猫
equal 'i4i44i4i4' ./hellfire call "$backend_source" repeat_self 4
equal '=5' ./hellfire call "$backend_source" from_temp 53
./hellfire emit "$backend_source" >"$backend_asm"
grep -Fxq 'b _gi_borrow_text_equal' "$backend_asm" || failed 'Missing direct return to typed text equality'
for helper in _gi_add_slice _gi_add_borrowed_slice _gi_add_int; do
    grep -Fq "bl $helper" "$backend_asm" || failed "Lost specialized operation $helper"
done
if grep -Eq '\[x29, #-|bl? _gi_(borrow_equal|bounds|slice)' "$backend_asm"; then
    failed 'Expected a direct byte walk with a proven index and typed text equality'
fi
passed

cat >"$backend_source" <<'GI'
fn main(input: Text) -> Text {
    return "<" + slice(input, 1, byte_count(input))
}
GI
./hellfire emit "$backend_source" main >"$backend_asm"
grep -Fxq 'b _gi_add_borrowed_slice' "$backend_asm" || failed 'Missing borrowed slice append'
if grep -Exq 'bl? _gi_add_slice' "$backend_asm"; then
    failed 'Expected an executable using only the borrowed slice path'
fi
./hellfire build "$backend_source" -o "$sandbox/borrowed-only"
equal '<hello' "$sandbox/borrowed-only" xhello
equal '<猫' "$sandbox/borrowed-only" x猫
equal '<' "$sandbox/borrowed-only" x
reject Bounds "$sandbox/borrowed-only" ''
reject Utf8Boundary "$sandbox/borrowed-only" 猫

cat >"$backend_source" <<'GI'
fn part(n: Int) -> Text {
    if n < 0 { fail("negative " + text(n)) }
    return "v" + text(n)
}
fn pair(n: Int) -> List<Int> { return [n, n + 1] }
fn ordered(n: Int) -> Int { return byte_at(part(n), 1 / (n + 1)) }
fn nested(n: Int) -> Int {
    return text_find_from(part(n), part(n), 0) + len(pair(n)) + pair(n)[1] + byte_count(part(len(part(n))))
}
fn pressure(a: Int, b: Int, c: Int, d: Int, e: Int, f: Int, g: Int, h: Int, i: Int) -> Int {
    if pair(i) != pair(a) and part(g) != part(b) {
        return a + b + c + d + e + f + g + h + i
    }
    return 0
}
GI
equal 48 ./hellfire call "$backend_source" ordered 0
reject 'negative -1' ./hellfire call "$backend_source" ordered -1
reject Overflow ./hellfire call "$backend_source" ordered 9223372036854775807
equal 47 ./hellfire call "$backend_source" nested 42
equal 45 ./hellfire call "$backend_source" pressure 1 2 3 4 5 6 7 8 9
equal 0 ./hellfire call "$backend_source" pressure 1 2 3 4 5 6 -1 8 1
./hellfire emit "$backend_source" >"$backend_asm"
if grep -Fq 'mov sp, x29' "$backend_asm"; then failed 'Scalar reads of temporary values fell back to stack evaluation'; fi
passed

# Failed borrowing and projection probes must not recursively recompile a prefix.
awk 'BEGIN {
    print "record Cell { n: Int } record Box { name: Text }"
    print "fn id(t: Text) -> Text { return t }"
    print "fn add(n: Int, t: Text) -> Int { return n + len(t) }"
    print "fn increment(c: Cell) -> Int { var v = c.n return v + 1 }"
    print "fn box(n: Int) -> Box { var t = text(n) return Box(t) }"
    print "fn width(t: Text) -> Int { return len(t) }"
    a = b = c = d = e = f = g = h = "n"
    for (i = 0; i < 32; i++) {
        a = "len(id(text(" a ")))"
        b = "add(" b ", text(n))"
        c = "increment(Cell(" c "))"
        d = "add(0, box(" d ").name)"
        e = "width(box(" e ").name + \"x\")"
        f = "len(text_filter([\"08\", \"01\"], box(" f ").name))"
        g = "len(box(" g ").name)"
        h = "width(id(box(" h ").name))"
    }
    print "fn first(n: Int) -> Int { return " a " }"
    print "fn second(n: Int) -> Int { return " b " }"
    print "fn third(n: Int) -> Int { return " c " }"
    print "fn fourth(n: Int) -> Int { return " d " }"
    print "fn fifth(n: Int) -> Int { return " e " }"
    print "fn sixth(n: Int) -> Int { return " f " }"
    print "fn seventh(n: Int) -> Int { return " g " }"
    print "fn eighth(n: Int) -> Int { return " h " }"
    print "fn main(n: Int) -> Int { return first(n) + second(n) + third(n) + fourth(n) + fifth(n) + sixth(n) + seventh(n) + eighth(n) }"
}' >"$backend_source"
equal 87 ./hellfire run "$backend_source" 8

cat >"$backend_source" <<'GI'
record Reply { owner: Text, number: Int }
host fn signal(value: Text, order: Int) -> Reply
host fn mark(value: Text, order: Int) -> Text
fn observe(value: Text, skip: Bool) -> Bool { return skip or mark(value, 1) == mark(value, 2) }
fn wrap(value: Text) -> List<Text> { return [value] }
fn escape(value: Text) -> Text { return wrap(mark(value, 3))[0] }
fn add(n: Int, t: Text) -> Int { return n + len(t) }
fn staged(value: Text) -> Int { return add(len(mark(value, 4)), mark(value, 5)) }
fn readback(value: Text) -> Int { return signal(value, 6).number + signal(value, 7).number }
fn owner(value: Text) -> Text { return signal(value, 8).owner }
fn measure(value: Text) -> Int { return add(len(signal(value, 9).owner), wrap(mark(value, 10))[0]) }
fn prefix(value: Text) -> Int { return add(len(slice(signal(value, 11).owner, 0, 2)), wrap(mark(value, 12))[0]) }
GI
./hellfire emit "$backend_source" --library >"$backend_asm"
for name in readback owner escape measure prefix; do
    if sed -n "/^_g_$name:/,/^ret$/p" "$backend_asm" | grep -q 'mov sp, x29'; then
        failed "Temporary projection in $name fell back to stack evaluation"
    fi
done
./hellfire build "$backend_source" --library -o "$sandbox/temporary.o" >/dev/null
cat >"$sandbox/temporary.c" <<'C'
#include <assert.h>
#include <stdint.h>

typedef int64_t *Text;
extern Text gi_string(const char *, int64_t), g_escape(Text), g_owner(Text);
extern int64_t g_measure(Text), g_prefix(Text);
extern int64_t g_observe(Text, int64_t), g_staged(Text), g_readback(Text);
extern Text gi_empty(void), gi_append(Text, int64_t, int64_t);
extern void gi_drop(Text);
static int64_t calls;

Text g_mark(Text value, int64_t order) {
    assert(order == ++calls && value[0] >= 2);
    return value;
}

Text g_signal(Text value, int64_t order) {
    Text held = g_mark(value, order);
    return gi_append(gi_append(gi_empty(), (int64_t)held, 1), order, 0);
}

int main(void) {
    Text input = gi_string("abc", 3);
    assert(g_observe(input, 1) && calls == 0 && input[0] == 1);
    assert(g_observe(input, 0) && calls == 2 && input[0] == 1);
    Text result = g_escape(input);
    assert(calls == 3 && result == input && input[0] == 2);
    gi_drop(result);
    assert(g_staged(input) == 6 && calls == 5 && input[0] == 1);
    assert(g_readback(input) == 13 && calls == 7 && input[0] == 1);
    Text owner = g_owner(input);
    assert(calls == 8 && owner == input && input[0] == 2);
    gi_drop(owner);
    assert(g_measure(input) == 6 && calls == 10 && input[0] == 1);
    assert(g_prefix(input) == 5 && calls == 12 && input[0] == 1);
    gi_drop(input);
}
C
xcrun clang -O2 -Wall -Wextra -Werror -Wl,-dead_strip "$sandbox/temporary.c" "$sandbox/temporary.o" "$cached/values.o" "$cached/host.o" -o "$sandbox/temporary"
equal '' "$sandbox/temporary"

cat >"$backend_source" <<'GI'
record Cell { x: Int, y: Int, active: Bool }
record Label { name: Text }
record Row { a: Int, b: Int, c: Int, d: Int, e: Int, f: Int, g: Int, h: Int }
fn weight(cell: Cell, a: Int, b: Int) -> Int {
    var value = a * 1000 + b * 100
    if cell.active { set value = value + cell.x * 10 + cell.y }
    return value
}
fn direct(a: Int, b: Int) -> Int { return weight(Cell(a, b, true), b, a) }
fn nested(n: Int) -> Int {
    return weight(Cell(weight(Cell(2, n, true), 0, 0), n, true), 1, n)
}
fn combine(first: Cell, second: Cell) -> Int {
    var value = first.x * 10
    return value + second.y
}
fn multiple(a: Int, b: Int) -> Int {
    return combine(Cell(a, b, true), Cell(a, b, false))
}
fn middle(a: Int, cell: Cell, b: Int) -> Int {
    var result = cell.x
    return a + result + b
}
fn ordered(n: Int) -> Int {
    return middle(12 / n, Cell(5, 9223372036854775807 + (n + 1), true), 12 / (n - 1))
}
fn sum(a: Int, b: Int, c: Int, row: Row, d: Int, e: Int, f: Int, g: Int) -> Int {
    var result = row.a + row.b + row.c + row.d + row.e + row.f + row.g + row.h
    return result + a + b + c + d + e + f + g
}
fn pressure(a: Int, b: Int, c: Int, d: Int, e: Int, f: Int, g: Int, h: Int, i: Int) -> Int {
    value = sum(h, g, f, Row(a + 1, b + 2, c + 3, d + 4, e + 5, f + 6, g + 7, h + 8), e, d, c, i)
    return value + a + b + c + d + e + f + g + h + i
}
fn copy(cell: Cell) -> List<Cell> { return [cell] }
fn escape(n: Int) -> Int {
    rows = copy(Cell(n, 2, true))
    return rows[0].x
}
fn changed(cell: Cell) -> Cell { return Cell(cell.x + 1, cell.y, false) }
fn move(n: Int) -> Cell { return changed(Cell(n, 2, true)) }
fn read_move(n: Int) -> Int {
    var row = move(n)
    return row.x
}
fn width(label: Label) -> Int {
    var value = byte_count(label.name)
    return value
}
fn reference(n: Int) -> Int { return width(Label(text(n))) }
fn replace(cell: Cell, other: Cell) -> Cell {
    return Cell(cell.x + other.x, cell.y, other.active)
}
fn update(cell: Cell, n: Int) -> Cell { return replace(cell, Cell(n, 2, true)) }
fn read_update(n: Int) -> Int {
    var row = update(Cell(5, 0, false), n)
    return row.x
}
GI
./hellfire check "$backend_source" --entry direct --no-alloc direct --no-alloc nested --no-alloc pressure --json >"$sandbox/stack-records.json"
equal 2112 ./hellfire call "$backend_source" direct 1 2
equal 1533 ./hellfire call "$backend_source" nested 3
equal 42 ./hellfire call "$backend_source" multiple 4 2
equal 159 ./hellfire call "$backend_source" pressure 1 2 3 4 5 6 7 8 9
equal 91 ./hellfire call "$backend_source" escape 91
equal 9 ./hellfire call "$backend_source" read_move 8
equal 4 ./hellfire call "$backend_source" reference 4213
equal 42 ./hellfire call "$backend_source" read_update 37
equal -13 ./hellfire call "$backend_source" ordered -1
reject DivideByZero ./hellfire call "$backend_source" ordered 0
reject Overflow ./hellfire call "$backend_source" ordered 1
./hellfire emit "$backend_source" >"$backend_asm"
awk '/^_go?_/ { name=$1 } /^movk x15, #16384, lsl #48$/ { print name }' "$backend_asm" >"$sandbox/record-sites"
equal 2 grep -c '^_g_nested:$' "$sandbox/record-sites"
equal 1 grep -c '^_g_multiple:$' "$sandbox/record-sites"
equal 1 grep -c '^_go_update:$' "$sandbox/record-sites"
if grep -Eq '^_g_(escape|move|reference):$' "$sandbox/record-sites"; then failed 'Unsafe stack record lifetime'; fi
build/hellfirec - @ >"$backend_asm" <<'GI'
record Ticket { id: Int }
host fn hold(ticket: Ticket) -> Int
fn deliver(n: Int) -> Int { return hold(Ticket(n)) }
GI
grep -Fq 'bl _gi_pack_fields' "$backend_asm" || failed 'Host argument lost its owned record layout'
passed
cat >"$sandbox/final-writes.hellfire" <<'GI'
fn previous(value: Int) -> Int {
    var count = value
    old = count
    set count = 42
    return old
}
fn discard(value: Int, divisor: Int) -> Int {
    var spare = 0
    set spare = value / divisor
    return value
}
fn carried(n: Int) -> Int {
    var increment = 1
    var count = 0
    var i = 0
    while i < n {
        set count = count + increment
        set increment = increment + 2
        set i = i + 1
    }
    return count
}
GI
equal 7 ./hellfire call "$sandbox/final-writes.hellfire" previous 7
equal 49 ./hellfire call "$sandbox/final-writes.hellfire" carried 7
reject DivideByZero ./hellfire call "$sandbox/final-writes.hellfire" discard 7 0
reject Overflow ./hellfire call "$sandbox/final-writes.hellfire" discard -9223372036854775808 -1
./hellfire emit "$sandbox/final-writes.hellfire" --library --entry previous >"$sandbox/previous.s"
if grep -q '^movz .*#42$' "$sandbox/previous.s"; then failed 'Materialized an unused final write'; fi
passed

printf 'PASS     Registers, spills, checked loops, text builders, snapshots and compact records\n'
