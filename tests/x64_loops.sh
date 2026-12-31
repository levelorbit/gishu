#!/bin/sh
set -eu
cli=${1:-./hellfire}
box=$(mktemp -d "${TMPDIR:-/tmp}/hellfire-x64-loops.XXXXXXXX")
trap 'rm -rf "$box"' EXIT

cat >"$box/loops.hellfire" <<'GI'
fn forward(first: Int, limit: Int) -> Int {
    var i = first
    while i < limit { set i = 1 + i }
    return i
}

fn backward(first: Int, limit: Int) -> Int {
    var i = first
    while limit < i { set i = i - 1 }
    return i
}

fn rewritten(first: Int, limit: Int) -> Int {
    var i = first
    while i < limit {
        if i == 0 { set i = 9223372036854775807 }
        set i = i + 1
    }
    return i
}

fn inclusive(first: Int, limit: Int) -> Int {
    var i = first
    while i <= limit { set i = i + 1 }
    return i
}

fn moving(n: Int) -> Int {
    var stop = n
    var i = 0
    while i < stop {
        if i % 3 == 0 { set stop = stop - 1 }
        set i = i + 1
    }
    return i
}

fn counted(n: Int) -> Int {
    var total = 0
    var i = 0
    while i < n {
        alias = i
        if alias % 7 == 0 {
            set total = total + alias
        } else if 0 != alias % 4 {
            set total = total - 1
        }
        set i = i + 1
    }
    return total
}

fn copied_index(n: Int, seed: Int) -> Int {
    var copy = seed
    var i = 0
    while i < n {
        set copy = i
        if copy % 3 == 0 { set copy = copy + seed }
        else { set copy = copy - seed }
        set i = i + 1
    }
    return copy
}

fn reentry(n: Int, limit: Int, value: Int) -> Int {
    var x = n
    if x >= 0 {
        while x - 1 < limit {
            set x = value
        }
    }
    return x
}

fn upper_period(limit: Int, seed: Int) -> Int {
    var total = seed
    var i = 9223372036854775805
    while i < limit {
        if i % 5 == 0 {
            set total = total + 1
        } else {
            set total = total - 2
        }
        set i = i + 1
    }
    return total
}

fn shortening(n: Int) -> Int {
    var stop = n
    var total = 0
    var i = 0
    while i < stop {
        if i % 5 == 0 {
            set stop = stop - 3
        } else {
            if i > n { return -1 }
            set total = total + 1
        }
        set i = i + 1
    }
    return total * 100 + i
}

fn affine(n: Int) -> Int {
    var value = -1
    var i = 0
    while i < n {
        set value = i * 4611686018427387903 + 1
        set i = i + 1
    }
    return value
}

fn carried(n: Int) -> Int {
    var product = 0
    var value = 0
    var i = 0
    while n > i {
        set product = i * 17
        set value = product + 8
        set i = i + 1
    }
    return product + value
}

fn forwarded(n: Int, limit: Int) -> Int {
    var running = 2
    var total = 0
    var i = 0
    while i < n {
        set running = running + i
        set total = running + total
        if i == limit { return running }
        set i = i + 1
    }
    return total + running
}

GI
cat "$(dirname "$0")/simulation/compiler/intermittent.hellfire" >>"$box/loops.hellfire"
cat >>"$box/loops.hellfire" <<'GI'

record Saved {
    values: List<Int>
}

fn local_list(n: Int, index: Int) -> Int {
    var values = [1, 2, 3]
    set values = put(values, index, n)
    return values[0] + values[1] + values[2]
}

fn local_range(n: Int, index: Int) -> Int {
    var values: List<Int> = []
    var i = 0
    while i < n {
        set values = append(values, i)
        set i = i + 1
    }
    set values = put(values, index, 7)
    return values[index]
}

fn local_fill(n: Int, index: Int) -> Int {
    var values: List<Int> = []
    while len(values) < n { set values = append(values, 3) }
    set values = put(values, index, values[index] + 8)
    return values[index]
}

record Capture { cells: List<Int>, key: Int }

fn history(n: Int, key: Int) -> Int {
    var cells = [10, 20]
    var rows: List<Capture> = []
    var i = 0
    while i < n {
        set rows = append(rows, Capture(cells, key))
        set cells = put(cells, key, 100 / (key + 1) + i)
        set i = i + 1
    }
    var total = 0
    set i = len(rows)
    while i > 0 {
        set i = i - 1
        row = rows[i]
        set total = total + cells[row.key] - row.cells[row.key]
        set cells = row.cells
    }
    return total
}

fn snapshot(n: Int, index: Int) -> Int {
    var values = [1, 2, 3]
    copy = values
    set values = put(values, index, n)
    return copy[index] * 100 + values[index]
}

fn escaped(n: Int, index: Int) -> Int {
    var values = [1, 2, 3]
    copy = Saved(values)
    set values = put(values, index, n)
    return copy.values[index] * 100 + values[index]
}

fn strings(n: Int, index: Int) -> Int {
    var values = ["one", "two"]
    set values = put(values, index, text(n))
    return byte_count(values[index])
}

fn hazards(n: Int, index: Int) -> Int {
    var values = [1, 2, 3]
    set values = put(values, index, 7 / n)
    return values[0]
}

fn dividends(n: Int, b: Int, c: Int) -> Int {
    return n / 7 + b * 3 + n % 17 - c
}

fn balance(n: Int) -> Int {
    var value = 0
    var i = 0
    while i < n {
        if i % 7 == 0 { set value = value + 1 }
        else { set value = value - 1 }
        set i = 1 + i
    }
    return value
}

fn skipped(n: Int) -> Int {
    var count = 0
    var i = 0
    while i < n {
        set count = count + 1
        if count % 2 == 0 { set i = i + 1 }
    }
    return count
}

fn reset(limit: Int, seed: Int) -> Int {
    var value = 0
    var i = 9223372036854775805
    while i < limit {
        if i % 5 == 0 { set value = seed }
        else if seed >= 0 { set value = value + 1 }
        else { set value = value - 1 }
        set i = i + 1
    }
    return value
}

fn shared_bound(limit: Int, x: Int) -> Int {
    var value = 0
    var i = 0
    while i < limit {
        if i == 0 { set value = x / limit }
        else { set value = x % limit }
        set i = i + 1
    }
    return value
}

fn reused_limit(n: Int, x: Int) -> Int {
    var value = 0
    if n > -4 {
        limit = n + 4
        var i = 0
        while i < limit {
            if i == 0 { set value = x / limit }
            set i = i + 1
        }
    }
    limit = n + 1
    var i = -2
    while i < limit {
        if i == -2 { return x % limit }
        set i = i + 1
    }
    return value
}

fn negative_index(limit: Int, x: Int) -> Int {
    var i = -2
    while i < limit {
        if i < 0 { return x % limit }
        set i = i + 1
    }
    return 0
}

fn inclusive_limit(limit: Int, x: Int) -> Int {
    var i = 0
    while i <= limit {
        if i == 0 { return x / limit }
        set i = i + 1
    }
    return 0
}

fn changed_limit(replacement: Int, x: Int) -> Int {
    var limit = 2
    var value = 0
    var i = 0
    while i < limit {
        if i == 0 { set limit = replacement }
        set value = x / limit
        set i = i + 1
    }
    return value
}

fn main(mode: Int, n: Int, limit: Int) -> Int {
    if mode == 31 { return history(n, limit) }
    if mode == 0 { return forward(n, limit) }
    if mode == 1 { return backward(n, limit) }
    if mode == 2 { return rewritten(n, limit) }
    if mode == 3 { return inclusive(n, limit) }
    if mode == 4 { return moving(n) }
    if mode == 5 { return counted(n) }
    if mode == 6 { return n % 65535 }
    if mode == 7 { return n % 65537 }
    if mode == 8 { return n % limit }
    if mode == 9 { return n / limit }
    if mode == 10 {
        if (n + 1) % 4 == 0 { return 1 }
        return 0
    }
    if mode == 12 { return affine(n) }
    if mode == 13 { return carried(n) }
    if mode == 14 { return local_list(n, limit) }
    if mode == 15 { return local_range(n, limit) }
    if mode == 16 { return local_fill(n, limit) }
    if mode == 17 { return snapshot(n, limit) }
    if mode == 18 { return escaped(n, limit) }
    if mode == 19 { return strings(n, limit) }
    if mode == 20 { return hazards(n, limit) }
    if mode == 21 { return intermittent(n) }
    if mode == 22 { return upper_period(n, limit) }
    if mode == 23 { return shortening(n) }
    if mode == 24 { return n - -1 }
    if mode == 25 { return n + -1 }
    if mode == 26 { return dividends(n, limit, n - limit) }
    if mode == 27 { return balance(n) }
    if mode == 28 { return skipped(n) }
    if mode == 29 { return reset(n, limit) }
    if mode == 30 { return copied_index(n, limit) }
    if mode == 32 { return forwarded(n, limit) }
    if mode == 33 { return reentry(n, 0, limit) }
    if mode == 34 { return shared_bound(n, limit) }
    if mode == 35 { return negative_index(n, limit) }
    if mode == 36 { return inclusive_limit(n, limit) }
    if mode == 37 { return changed_limit(n, limit) }
    if mode == 38 { return reused_limit(n, limit) }
    a = 0 == n % 12
    b = n % 3 != 0
    if a { return 1 }
    if b { return 2 }
    return 3
}
GI

cat >"$box/shadow.hellfire" <<'GI'
fn main(limit: Int) -> Int {
    var i = 0
    while i < limit {
        limit = 0
        if i == 0 { return i / limit }
        set i = i + 1
    }
    return i
}
GI

for target in linux-x64 windows-x64; do
    if "$cli" check "$box/shadow.hellfire" --target "$target" >"$box/err" 2>&1; then
        echo "Expected a shadowed loop bound to be rejected" >&2
        exit 1
    fi
    grep -q Shadowing "$box/err"
    # Keep guards for modified or inclusive counters, and copy when a list may be shared.
    for entry in forward backward balance skipped reset rewritten inclusive reentry shared_bound negative_index reused_limit inclusive_limit changed_limit local_list local_range local_fill snapshot escaped strings history; do
        case "$entry" in
            forward|backward|balance) symbol=gi_overflow; expected=no ;;
            rewritten|inclusive|skipped|reset|reentry) symbol=gi_overflow; expected=yes ;;
            snapshot|escaped|strings) symbol=gi_put; expected=yes ;;
            history) symbol=gi_at; expected=no ;;
            shared_bound) symbol='gi_(div|mod)'; expected=no ;;
            negative_index|reused_limit) symbol=gi_mod; expected=yes ;;
            inclusive_limit|changed_limit) symbol=gi_div; expected=yes ;;
            *) symbol=gi_put; expected=no ;;
        esac
        obj="$box/$target-$entry.o"
        "$cli" build "$box/loops.hellfire" --library --entry "$entry" --target "$target" -o "$obj" >/dev/null
        found=no
        if LC_ALL=C grep -Eq "$symbol" "$obj"; then found=yes; fi
        if [ "$found" != "$expected" ]; then
            echo "Unexpected dependency on $symbol for $target $entry (expected $expected, found $found)" >&2
            exit 1
        fi
    done
    "$cli" build "$box/loops.hellfire" --target "$target" -o "$box/$target.exe" >/dev/null
done

host=$("$cli" --version | awk '{print $NF}')
program="$box/$host.exe"
if [ ! -f "$program" ]; then
    "$cli" build "$box/loops.hellfire" -o "$program" >/dev/null
fi

check() {
    expected=$1
    shift
    reply=$("$program" "$@") || exit 1
    [ "$(printf '%s' "$reply" | tr -d '\r')" = "$expected" ] ||
        { echo "Expected $expected from $*, got $reply" >&2; exit 1; }
}

reject() {
    expected=$1
    shift
    if "$program" "$@" >"$box/out" 2>"$box/err"; then
        echo "Expected $expected from $*" >&2
        exit 1
    fi
    test ! -s "$box/out"
    grep -q "$expected" "$box/err"
}

max=9223372036854775807
min=-9223372036854775808
check "$max" 0 9223372036854775806 "$max"
check "$min" 1 -9223372036854775807 "$min"
check 3 0 3 0
check 50 4 67 0
check 272 5 67 0
check 0 5 -1 0
check -32768 6 "$min" 0
check -32769 7 "$min" 0
check 32767 6 "$max" 0
check 32768 7 "$max" 0
check -2 8 -17 -5
check 3 9 -17 -5
check 1 11 -24 0
check 2 11 "$min" 0
check 3 11 -9 0
check -1 12 0 0
check 1 12 1 0
check "$max" 12 3 0
check 76 13 3 0
# A forwarded operand remains live on both the exit and loop edges.
check 26 32 4 -1
check 5 32 4 2
# An inner back edge must recheck subtraction after the outer condition no longer holds.
check 1 33 1 42
check 42 33 0 42
reject Overflow 33 0 "$min"
# Only a strict, stable bound above a nonnegative counter rules out 0 and -1.
check 0 34 0 "$min"
check 0 34 -1 "$min"
check "$min" 34 1 "$min"
check -2 34 3 "$min"
reject DivideByZero 35 0 7
reject Overflow 35 -1 "$min"
reject DivideByZero 36 0 7
reject DivideByZero 37 0 7
reject Overflow 37 -1 "$min"
# The second loop reuses both slots after the first bound goes out of scope.
check 7 38 -3 7
check -1 38 1 -7
reject DivideByZero 38 -1 7
reject Overflow 38 -2 "$min"
check 12 14 8 1
check 7 15 50 49
check 11 16 31 16
check 208 17 8 1
check 308 18 8 2
check 5 19 12345 0
check 60 21 3 0
# The private next multiple crosses MaxInt. The next iteration misses and both arms still trap.
check 8 22 9223372036854775805 8
check 9 22 9223372036854775806 8
check 7 22 "$max" 8
reject Overflow 22 "$max" "$max"
reject Overflow 22 "$max" "$min"
# A shrinking bound can fall below the counter without ever equaling it.
check 406 23 10 0
check 1 23 2 0
check -6 24 -7 0
check -8 25 -7 0
reject Overflow 24 "$max" 0
reject Overflow 25 "$min" 0
# Win64 passes b in RDX and System V passes c in RDX. Both must survive division.
check 116 26 -97 11
check -39 26 101 8
# A count starts at zero and moves by at most one in each direction per iteration.
# Skipping the induction step or resetting to an unknown value invalidates the bound.
check -4 27 8 0
check 6 28 3 0
check 6 29 "$max" 5
reject Overflow 29 "$max" "$max"
reject Overflow 29 "$max" "$min"
# The gate copies the index into a mutable variable that remains live after the loop.
check 41 30 0 41
check 44 30 4 41
check -37 30 5 41
reject Overflow 30 4 "$max"
reject Bounds 14 8 -1
reject Bounds 14 8 3
reject Bounds 15 0 0
reject Bounds 16 0 0
reject DivideByZero 20 0 4
# A missing snapshot cell is a placeholder until the program actually reads it.
check 0 31 0 -1
check 31 31 2 1
check 92 31 3 0
reject DivideByZero 31 1 -1
reject Bounds 31 1 2
reject Overflow 31 1 "$max"
reject Overflow 2 0 1
reject Overflow 3 "$max" "$max"
reject Overflow 8 "$min" -1
reject Overflow 9 "$min" -1
reject DivideByZero 8 7 0
reject DivideByZero 9 7 0
reject Overflow 10 "$max" 0
reject Overflow 12 4 0
printf 'PASS     x64 loop guards, signed residues and list ownership, execution on %s\n' "$host"
