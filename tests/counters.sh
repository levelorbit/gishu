counters="$sandbox/counters"
mkdir -p "$counters"
cat >"$counters/counters.hellfire" <<'GI'
fn tally(n: Int, limit: Int) -> Int {
    var below = 0
    var above = 0
    var i = 0
    while i < n {
        if i < limit { set below = below + 1 }
        else { set above = above + 1 }
        set i = i + 1
    }
    return below * 10 + above
}

record Pool { available: Int, used: Int, empty: Int }
fn take(p: Pool) -> Pool {
    if p.available == 0 { return Pool(0, p.used, p.empty + 1) }
    return Pool(p.available - 1, p.used + 1, p.empty)
}

fn consume(n: Int, initial: Int) -> Int {
    var pool = Pool(initial, 0, 0)
    var last = 0
    var i = 0
    while i < n {
        old = pool.available
        set pool = take(pool)
        set last = old
        set i = i + 1
    }
    if n == 1 { return last }
    return pool.used * 17 + pool.empty + pool.available
}

fn classify(n: Int, active: Bool) -> Int {
    var yes = 0
    var no = 0
    var i = 0
    while i < n {
        if active and i % 3 == 0 { set yes = yes + 1 }
        else { set no = no + 1 }
        set i = i + 1
    }
    return yes * 10 + no
}

fn restart(n: Int, seed: Int) -> Int {
    var yes = 0
    var no = 0
    var i = 0
    while i < n {
        if i != 0 { set yes = yes + 1 }
        else { set no = no + 1 }
        if i == 0 { set yes = seed }
        set i = i + 1
    }
    return yes - no
}

fn faults(n: Int, seed: Int) -> Int {
    var left = seed
    var yes = 0
    var no = 0
    var i = 0
    while i < n {
        if left != 0 { set left = left - 1 set yes = yes + 1 }
        else { set no = no + 1 }
        set left = left / i
        set i = i + 1
    }
    return yes + no + left
}

fn main() -> Bool {
    high = 9223372036854775807
    low = -high - 1
    return tally(7, 3) == 34 and tally(7, low) == 7 and tally(7, high) == 70 and consume(5, 2) == 37 and consume(3, -2) == 46 and consume(0, low) == low and consume(1, high) == high and classify(7, true) == 34 and classify(7, false) == 7 and restart(2, 4) == 4
}
GI
equal true ./hellfire run "$counters/counters.hellfire"
for item in tally consume classify restart faults; do
    ./hellfire emit "$counters/counters.hellfire" --library --entry "$item" >"$counters/$item.s"
done
for item in tally consume faults; do
    equal 2 grep -c '^cinc ' "$counters/$item.s"
done
for item in classify restart; do
    if grep -q '^cinc ' "$counters/$item.s"; then failed "Unsafe conditional counts in $item"; fi
done
reject Overflow ./hellfire call "$counters/counters.hellfire" restart 2 9223372036854775807
reject Overflow ./hellfire call "$counters/counters.hellfire" faults 1 -9223372036854775808
reject DivideByZero ./hellfire call "$counters/counters.hellfire" faults 1 0
reject Overflow ./hellfire call "$counters/counters.hellfire" consume 1 -9223372036854775808

for extra in 'set yes = yes + 1' 'set i = i + 1' 'var j = 0 while j < i { set yes = yes + 1 set j = j + 1 }'; do
    cat >"$counters/change.hellfire" <<GI
fn change(n: Int) -> Int {
    var yes = 0
    var no = 0
    var i = 0
    while i < n {
        if i < 7 { set yes = yes + 1 }
        else { set no = no + 1 }
        $extra
        set i = i + 1
    }
    return yes - no
}
GI
    ./hellfire emit "$counters/change.hellfire" --library >"$counters/change.s"
    if grep -q '^cinc ' "$counters/change.s"; then failed "Counter proof ignored $extra"; fi
done

cat >"$counters/hits.hellfire" <<'GI'
fn hits(n: Int, seed: Int) -> Int {
    var amount = seed
    var i = 0
    while i < n {
        if i % 11 == 0 { set amount = amount + 7 }
        else { set amount = amount - 1 }
        set i = i + 1
    }
    return amount
}

fn shifted(n: Int) -> Int {
    var amount = 0
    var i = 3
    while i < n {
        tick = i
        if 4 != tick % 7 { set amount = amount + 5 }
        else { set amount = amount - 2 }
        set i = 1 + i
    }
    return amount
}

fn skipped(n: Int) -> Int {
    var amount = 0
    var i = 0
    while i < n {
        if i > 0 and i % 7 == 0 { set amount = amount + i }
        set i = i + 1
    }
    return amount
}

fn changed(n: Int) -> Int {
    var amount = 0
    var i = 0
    while i < n {
        if i % 3 == 0 { set amount = amount + 2 }
        if i == 2 { set i = i + 4 }
        set i = i + 1
    }
    return amount
}

fn signed(n: Int) -> Int {
    var amount = 0
    var i = -10
    while i < n {
        if i % 7 == 1 { set amount = amount + 5 }
        set i = i + 1
    }
    return amount
}

fn main() -> Bool {
    return hits(-1, 4) == 4 and hits(27, 0) == -3 and shifted(17) == 56 and skipped(16) == 21 and changed(16) == 8 and signed(9) == 10
}
GI
./hellfire emit "$counters/hits.hellfire" --library >"$counters/hits.s"
if sed -n '/^_g_hits:/,/^_g_skipped:/p' "$counters/hits.s" | grep -q '^sdiv '; then
    failed 'Expected unit-step periodic tests to avoid division'
fi
equal true ./hellfire run "$counters/hits.hellfire"
reject Overflow ./hellfire call "$counters/hits.hellfire" hits 1 9223372036854775807
