fixed="$sandbox/specialization"
mkdir "$fixed"
cat >"$fixed/mode.hellfire" <<'GI'
fn integrate(n: Int, order: Int) -> Int {
    var i = 0
    var total = 0
    while i < n {
        if order == 2 {
            set total = total + i * i
        } else if order == 1 {
            set total = total + i
        } else {
            fail("Choose linear or quadratic")
        }
        set i = i + 1
    }
    return total
}

fn main(n: Int) -> Int {
    degree = 1 + 1
    return integrate(n, degree)
}
GI
./hellfire emit "$fixed/mode.hellfire" --variant specialize --show-source >"$fixed/squares.hellfire"
./hellfire emit "$fixed/mode.hellfire" --variant specialize+series --show-source >"$fixed/closed.hellfire"
./hellfire emit "$fixed/mode.hellfire" --variant specialize --entry main >"$fixed/mode.s"
if grep -q '^_g_integrate:' "$fixed/mode.s"; then failed "Closed build retained generic dispatch"; fi
passed
equal 30 ./hellfire call "$fixed/squares.hellfire" main 5
equal 10 ./hellfire call "$fixed/squares.hellfire" integrate 5 1
reject 'Choose linear or quadratic' ./hellfire call "$fixed/squares.hellfire" integrate 1 0
expect_status 0 MATCH ./hellfire compare "$fixed/mode.hellfire" "$fixed/closed.hellfire" --arg n=-1..8 --json
expect_status 0 '"name":"specialize+series"' ./hellfire optimize "$fixed/mode.hellfire" --arg n=-1..2 --inputs 2 --json
json_value allow_tradeoffs false
json_value candidates.0.outcome baseline
reject UnknownVariant ./hellfire emit "$fixed/mode.hellfire" --variant specialize+unknown --show-source

cat >"$fixed/groups.hellfire" <<'GI'
fn positions(data: Text, separator: Text) -> Int {
    var offsets: List<Int> = []
    var i = 0
    while i < byte_count(data) {
        if separator == "field" {
            if byte_at(data, i) == 44 { set offsets = append(offsets, i) }
        } else if separator == "row" {
            if byte_at(data, i) == 10 { set offsets = append(offsets, i) }
        } else { fail("Unknown separator") }
        set i = i + 1
    }
    var j = 0
    var hash = 0
    while j < len(offsets) {
        set hash = (hash * 31 + offsets[j]) % 1000003
        set j = j + 1
    }
    return hash + j
}

fn main(data: Text) -> Int {
    return positions(data, "field") + positions(data, "row") + positions(data, "field")
}

fn dynamic(data: Text, separator: Text) -> Int {
    return positions(data, separator)
}
GI
./hellfire emit "$fixed/groups.hellfire" --variant specialize+stream --show-source >"$fixed/streamed.hellfire"
equal 2 grep -c '^fn .*fixed_' "$fixed/streamed.hellfire"
printf '%s\n' '[["a,b\nc,d"],[""],["東京,猫\n🌲,x"]]' >"$fixed/data.json"
expect_status 0 MATCH ./hellfire compare "$fixed/groups.hellfire" "$fixed/streamed.hellfire" --workloads "$fixed/data.json" --json
json_value allocation_sample.allocations.candidate 0
printf '%s\n' '[["a,b","field"],["a\nb","row"],["x","unknown"]]' >"$fixed/dynamic.json"
expect_status 0 MATCH ./hellfire compare "$fixed/groups.hellfire" "$fixed/streamed.hellfire" --entry dynamic --workloads "$fixed/dynamic.json" --json
json_value original_failures 1
expect_status 0 '"name":"specialize+stream"' ./hellfire optimize "$fixed/groups.hellfire" --workloads "$fixed/data.json" --json
reject NoTransformation ./hellfire emit "$fixed/groups.hellfire" --library --variant specialize --show-source

cat >"$fixed/factors.hellfire" <<'GI'
fn scale(n: Int, up: Bool, factor: Int) -> Int {
    if up { return n * factor }
    return n / factor
}

fn main(n: Int) -> Int {
    return scale(n, true, 3) + scale(n, true, 7) + scale(n, false, 5) + scale(n, false, n)
}
GI
./hellfire emit "$fixed/factors.hellfire" --variant specialize --show-source >"$fixed/factored.hellfire"
equal 2 grep -c '^fn .*fixed_' "$fixed/factored.hellfire"
expect_status 0 MATCH ./hellfire compare "$fixed/factors.hellfire" "$fixed/factored.hellfire" --arg n=-4..4 --json
json_value original_failures 1

cat >"$fixed/constant.hellfire" <<'GI'
fn checksum(data: Text) -> Int {
    var sum = 0
    var i = 0
    while i < byte_count(data) {
        set sum = (sum * 31 + byte_at(data, i)) % 1000003
        set i = i + 1
    }
    return sum
}

fn main(n: Int) -> Int {
    var total = 0
    var i = 0
    while i < n {
        set total = total + (checksum("palette/V2") + i) % 97
        set i = i + 1
    }
    return total
}
GI
./hellfire emit "$fixed/constant.hellfire" --variant specialize --show-source >"$fixed/constant-out.hellfire"
grep -q '919218' "$fixed/constant-out.hellfire" || failed "Did not evaluate a checked, fixed call"
passed
printf '[[8],[128]]\n' >"$fixed/inputs.json"
expect_status 0 '"name":"specialize"' ./hellfire optimize "$fixed/constant.hellfire" --workloads "$fixed/inputs.json" --arg n=-1..2 --rounds 3 --allow-tradeoffs --json
json_value allow_tradeoffs true
json_value workloads.0.allow_tradeoffs true
json_value baseline 0
json_value workloads.1.candidates.0.rounds.2.samples 1000
for field in fastest selected_worst_speedup workloads.0.candidates.0.batch_p99_ns; do
    /usr/bin/plutil -extract "$field" raw -o - "$sandbox/report.json" >/dev/null || failed "Missing $field"
done
cost() {
    /usr/bin/plutil -extract "workloads.0.candidates.0.$1" raw -o - "$sandbox/report.json"
}
equal "$(( $(cost code_bytes) + $(cost constant_bytes) ))" cost code_and_constant_bytes
median=$(for round in 0 1 2; do cost "rounds.$round.peak_process_bytes"; done | sort -n | sed -n 2p)
equal "$median" cost peak_process_bytes
expect_status 2 Arguments ./hellfire compare "$fixed/mode.hellfire" "$fixed/closed.hellfire" --arg n=5 --allow-tradeoffs --json

cat >"$fixed/arguments.hellfire" <<'GI'
fn select(left: Int, mode: Text, right: Int) -> Int {
    if mode == "direct" { return left }
    return left + right
}

fn main(n: Int) -> Int {
    return select(10 / n, "direct", byte_at("ab", n + 2))
}
GI
./hellfire emit "$fixed/arguments.hellfire" --variant specialize --show-source >"$fixed/direct.hellfire"
expect_status 0 MATCH ./hellfire compare "$fixed/arguments.hellfire" "$fixed/direct.hellfire" --arg n=-3..1 --json
equal -10 ./hellfire call "$fixed/direct.hellfire" main -1
reject DivideByZero ./hellfire call "$fixed/direct.hellfire" main 0
reject Bounds ./hellfire call "$fixed/direct.hellfire" main 1

cat >"$fixed/unknown.hellfire" <<'GI'
host fn read_value() -> Int
fn dynamic(n: Int, mode: Bool) -> Int {
    if mode { return n }
    return read_value()
}
fn forever() -> Int { while true {} return 0 }
fn invalid(x: Int) -> Int { return x + 1 }
fn main(n: Int) -> Int {
    var mode = true
    if n < 0 { set mode = false }
    if n == 0 { return forever() }
    if n == 1 { return invalid(9223372036854775807) }
    return dynamic(n, mode)
}
GI
reject NoTransformation ./hellfire emit "$fixed/unknown.hellfire" --variant specialize --library --entry main --show-source

cat >"$fixed/effects.hellfire" <<'GI'
host fn read_value(key: Int) -> Int
fn choose_value(a: Int, left: Bool, b: Int) -> Int {
    if left { return a }
    return b
}
fn process() -> Int {
    return choose_value(read_value(2), true, read_value(3)) + choose_value(read_value(5), false, read_value(7))
}
GI
./hellfire emit "$fixed/effects.hellfire" --library --entry process --variant specialize >"$fixed/effects.s"
equal 4 grep -c '^bl _g_read_value$' "$fixed/effects.s"

awk 'BEGIN {
    print "fn least() -> Int { return -9223372036854775807 - 1 }"
    printf "fn main() -> Int { return "
    for (i = 0; i < 127; i++) printf "("
    printf "least()"
    for (i = 0; i < 127; i++) printf ")"
    print " }"
}' >"$fixed/deep.hellfire"
equal -9223372036854775808 ./hellfire call "$fixed/deep.hellfire" main
reject NoTransformation ./hellfire emit "$fixed/deep.hellfire" --variant specialize --show-source

awk 'BEGIN {
    print "fn invalid() -> Int { return byte_at(\"\", 0) }"
    for (i = 0; i < 39; i++) {
        printf "fn attempt%d() -> Int { return invalid()", i
        for (j = 1; j < 20; j++) printf " + invalid()"
        print " }"
    }
    print "fn eleven() -> Int { return 11 }"
    print "fn main() -> Int { return eleven() }"
}' >"$fixed/budget.hellfire"
reject NoTransformation ./hellfire emit "$fixed/budget.hellfire" --variant specialize --show-source
