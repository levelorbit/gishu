influence_source="$sandbox/influence.hellfire"
influence_old="$sandbox/influence baseline.hellfire"
influence_library="$sandbox/influence library.hellfire"

cat >"$influence_source" <<'GI'
record Pair { first: Int, spare: Int }
fn passthrough(v: Int) -> Int { return v }
fn take(p: Pair) -> Int { return p.first }
fn unused() -> Int { return 17 }
fn main(value: Int, noise: Int, route: Bool) -> Int {
    copied = passthrough(noise)
    zero = copied * 0
    var kept = zero
    set kept = noise
    set kept = value
    set kept = kept
    built = [kept, noise]
    pair = Pair(kept, noise)
    if route { return take(pair) } else { return take(pair) }
}
GI
expect_status 0 '"kind":"static"' ./hellfire check "$influence_source" --json
json_value analysis.entry main
json_value analysis.blocking 0
for finding in UnobservedField IneffectiveFunction UnreachableDefinition IneffectiveParameter IneffectiveBinding DeadStore RedundantStore UnusedAllocation IdenticalBranches; do
    grep -Fq "\"code\":\"$finding\"" "$sandbox/report.json" || failed "Missing influence finding $finding"
    passed
done
grep -Fq '"symbol":"main.noise"' "$sandbox/report.json" || failed 'Ignored constructor arguments kept a fake parameter live'
if grep -Fq '"symbol":"main.value"' "$sandbox/report.json"; then failed 'Lost an observable constructor argument'; fi
passed
expect_status 1 '"blocking":true' ./hellfire check "$influence_source" --strict --json
expect_status 1 'IdenticalBranches' ./hellfire check "$influence_source" --strict
expect_status 0 '"influence":"possible"' ./hellfire explain "$influence_source" --why take.p --json
json_value path.0 main
json_value path.1 take
expect_status 0 'main -> take' ./hellfire explain "$influence_source" --why Pair.first
expect_status 0 '"influence":"ineffective"' ./hellfire explain "$influence_source" --why Pair.spare --json
expect_status 0 '"influence":"ineffective"' ./hellfire explain "$influence_source" --why passthrough --json
expect_status 0 '"influence":"unreachable"' ./hellfire explain "$influence_source" --why unused --json
expect_status 0 '"influence":"entry"' ./hellfire explain "$influence_source" --entry unused --why unused --json
expect_status 2 UnknownName ./hellfire explain "$influence_source" --why unknown --json
expect_status 2 Arguments ./hellfire explain "$influence_source" --json
expect_status 2 MissingEntry ./hellfire check "$influence_source" --entry Pair --json
expect_status 2 MissingEntry ./hellfire check "$influence_source" --no-alloc missing --json
expect_status 2 Arguments ./hellfire check "$influence_source" --strict=true --json
expect_status 2 Arguments ./hellfire check "$influence_source" --entry= --json
expect_status 0 OBSERVED ./hellfire explain "$influence_source" --why Pair.first --challenge --save-witnesses "$sandbox/field impact" --json
json_value analysis.entry main
json_value analysis.path.1 take
json_value mutation.kind mask_field
json_value mutation.sites 1
json_value experiment.status DIFFERENT
json_value experiment.proven false
json_value experiment.counterexample.expected.result 1
json_value experiment.counterexample.actual.result 0
expect_status 0 '"match":true' ./hellfire replay "$sandbox/field impact/original.gtrace" --json
expect_status 0 '"match":true' ./hellfire replay "$sandbox/field impact/candidate.gtrace" --json
expect_status 0 NO_DIFFERENCE ./hellfire explain "$influence_source" --why Pair.spare --inputs 7,1,true --json
json_value analysis.influence ineffective
json_value experiment.checked 1
json_value experiment.allocation_sample.allocations.delta 0
expect_status 3 INCOMPLETE ./hellfire explain "$influence_source" --why Pair.spare --challenge --cases 3 --json
json_value experiment.checked 3
json_value experiment.complete false
json_value experiment.proven false
expect_status 0 OBSERVED ./hellfire explain "$influence_source" --why take.p --inputs=7,1,true --json
json_value mutation.replacement 'Pair(0, 0)'
expect_status 0 OBSERVED ./hellfire explain "$influence_source" --why main.kept --challenge --json
json_value mutation.kind mask_reads
json_value mutation.sites 3
expect_status 0 'Assignments still run' ./hellfire explain "$influence_source" --why main.value --arg value=-2..3 --arg noise=7 --arg route=false
expect_status 0 NO_DIFFERENCE ./hellfire explain "$influence_source" --why passthrough --inputs 7,1,true --json
json_value mutation.kind forward_argument
json_value mutation.replacement v
expect_status 0 OBSERVED ./hellfire explain "$influence_source" --why take --challenge --json
json_value mutation.kind replace_body
expect_status 2 UnknownName ./hellfire explain "$influence_source" --why main.missing --challenge --json
expect_status 2 UnsupportedMutation ./hellfire explain "$influence_source" --why Pair --challenge --json
expect_status 2 UnsupportedBypass ./hellfire explain "$influence_source" --why main --challenge --json
expect_status 2 NoMutation ./hellfire explain "$influence_source" --why main.built --challenge --json
expect_status 2 UnreachableHelper ./hellfire explain "$influence_source" --why unused --challenge --json
expect_status 2 Arguments ./hellfire explain "$influence_source" --why Pair.spare --challenge --library --json
expect_status 2 Arguments ./hellfire explain "$influence_source" --why Pair.spare --cases 1 --json
expect_status 2 Arguments ./hellfire explain "$influence_source" --why Pair.spare --challenge --arg value=1 --json
expect_status 2 Arguments ./hellfire explain examples/battery.hellfire --why charge --challenge --json

cat >"$influence_source" <<'GI'
fn one(n: Int) -> Int { return n + 1 }
fn two(m: Int) -> Int { return 1 + m }
fn three(k: Int) -> Int { return k + 2 }
GI
expect_status 1 DuplicateFunction ./hellfire check "$influence_source" --strict --json
json_value analysis.blocking 1
json_value analysis.advisory 1
json_value lints.0.notes.0.span.start 3
json_value lints.1.code SimilarFunction
json_value lints.1.evidence advisory
expect_status 1 UnreachableDefinition ./hellfire check "$influence_source" --entry one --strict --json
expect_status 0 SimilarFunction ./hellfire check - --strict --json <<'GI'
fn plus(x: Int) -> Int { return x + 1 }
fn more(x: Int) -> Int { return x + 2 }
GI
expect_status 1 DuplicateFunction ./hellfire check - --strict --json <<'GI'
fn sum(a: Int, b: Int) -> Int { start = a return start + b }
fn combined(x: Int, y: Int) -> Int { return y + x }
GI
expect_status 1 DuplicateFunction ./hellfire check - --strict --json <<'GI'
fn twice(x: Int) -> Int { return x + x }
fn scale(y: Int) -> Int { return 2 * y }
fn reverse(z: Int) -> Int { return -z }
fn opposite(t: Int) -> Int { return 0 - t }
fn first(ok: Bool, x: Int) -> Int { if ok { v = x + 1 return v } v = x + 2 return v }
fn second(flag: Bool, n: Int) -> Int { if flag { a = n + 1 return a } b = n + 2 return b }
GI
json_value analysis.blocking 3
expect_status 1 DuplicateFunction ./hellfire check - --library --strict --json <<'GI'
fn pick(a: Int, b: Int) -> Int { if a < b { return a } return b }
fn reversed(x: Int, y: Int) -> Int { if y > x { return x } else { return y } }
fn inverse(x: Int, y: Int) -> Int { if x >= y { return y } return x }
fn delegate(x: Int, y: Int) -> Int { return pick(x,y) }
fn compare_values(x: Int, y: Int) -> Bool { return x < y }
fn explicit(x: Int, y: Int) -> Bool { if x >= y { return false } else { return true } }
GI
json_value analysis.blocking 4
expect_status 0 '"proven":0' ./hellfire check - --library --strict --json <<'GI'
host fn debit(x: Int) -> Int
host fn credit(x: Int) -> Int
fn ordinary(x: Int, y: Int) -> Int { if x < y { return x } return y }
fn checked(x: Int, y: Int) -> Int { if x < y { return x + 0 * (1 / y) } return y }
fn overflow(x: Int, y: Int) -> Int { if x + 1 <= y { return x } return y }
fn call_debit(x: Int, y: Int) -> Int { if x < y { return debit(x) } return y }
fn call_credit(x: Int, y: Int) -> Int { if x < y { return credit(x) } return y }
fn backwards(a: Int, b: Int) -> Int { return ordinary(b,a) }
GI
expect_status 1 IdenticalBranches ./hellfire check - --strict --json <<'GI'
fn main(x: Int, flag: Bool) -> Int { if flag { return x * 2 } return x + x }
GI
json_value lints.0.symbol main.flag
expect_status 0 '"lints":[]' ./hellfire check - --library --strict --json <<'GI'
host fn reading() -> Int
fn sample(flag: Bool) -> Int { if flag { return reading() * 2 } return reading() + reading() }
GI
cat >"$influence_source" <<'GI'
fn checked(x: Int) -> Int { return 0 * (1 / x) + (x + x) }
fn scaled(x: Int) -> Int { return 2 * x }
fn main(x: Int, flag: Bool) -> Int { if flag { return checked(x) } return scaled(x) }
GI
expect_status 0 IneffectiveOperand ./hellfire check "$influence_source" --strict --json
json_value analysis.proven 0
reject DivideByZero ./hellfire run "$influence_source" 0 true
equal 0 ./hellfire run "$influence_source" 0 false
printf 'fn main(x: Int) -> Int { return (x + x) - (2 * x) }\n' >"$influence_source"
expect_status 0 IneffectiveOperand ./hellfire check "$influence_source" --strict --json
json_value analysis.proven 0
reject Overflow ./hellfire run "$influence_source" 4611686018427387904
equal 0 ./hellfire run "$influence_source" -4611686018427387904

expect_status 0 '"lints":[]' ./hellfire check - --strict --json <<'GI'
record Cell { tag: Int, metadata: Text }
fn main(a: Cell, b: Cell) -> Bool { return [a] == [b] }
GI
expect_status 0 '"lints":[]' ./hellfire check - --strict --json <<'GI'
record Cell { tag: Int, metadata: Text }
record Row { cells: List<Cell> }
fn main(a: Int, b: Text) -> Row { return Row([Cell(a, b)]) }
GI
expect_status 1 '"symbol":"main.padding"' ./hellfire check - --strict --json <<'GI'
record Parts { data: Int, noise: Int }
fn pack(a: Int, b: Int) -> Parts { return Parts(a, b) }
fn main(n: Int, padding: Int) -> Int { return pack(n, padding).data }
GI
expect_status 1 '"symbol":"main.seed"' ./hellfire check - --strict --json <<'GI'
fn f(a: Int, ignored: Int) -> Int { return a }
fn main(n: Int, seed: Int) -> Int { return f(n, seed) }
GI
expect_status 1 ConstantBranch ./hellfire check - --strict --json <<'GI'
fn main(n: Int) -> Int { if n == n { return 1 } else { return 0 } }
GI
expect_status 1 ConstantBranch ./hellfire check - --strict --json <<'GI'
fn main(x: Int, noise: Int) -> Int {
    if x <= 0 { return 1 }
    if x > 0 { return 2 }
    return noise
}
GI
json_value lints.0.symbol main.noise
expect_status 1 ConstantBranch ./hellfire check - --strict --json <<'GI'
fn main(x: Int, y: Int) -> Int {
    if x < y { return 1 }
    if y > x { return 2 }
    return 3
}
GI
expect_status 1 IneffectiveOperand ./hellfire check - --strict --json <<'GI'
fn main(flag: Bool) -> Int { if flag and flag { return 1 } return 2 }
GI
expect_status 1 IneffectiveParameter ./hellfire check - --strict --json <<'GI'
fn main(flag: Bool) -> Bool { return flag or not flag }
GI
expect_status 1 IneffectiveOperand ./hellfire check - --strict --json <<'GI'
fn main(x: Int, y: Int) -> Bool { return x < y and y <= x }
GI
json_value analysis.proven 3
expect_status 1 ConstantBranch ./hellfire check - --strict --json <<'GI'
fn main(x: Int, y: Int, fake: Int) -> Int {
    same = x == y
    if same or y != x { return 7 }
    return fake
}
GI
json_value lints.2.symbol main.fake
expect_status 0 '"lints":[]' ./hellfire check - --strict --json <<'GI'
fn main(x: Int, y: Int) -> Bool { return x < y or y < x }
GI
expect_status 0 '"lints":[]' ./hellfire check - --strict --library --json <<'GI'
host fn reading() -> Int
fn main() -> Bool { return reading() == 0 or reading() != 0 }
GI
expect_status 0 '"proven":0' ./hellfire check - --strict --json <<'GI'
fn main(n: Int) -> Bool { return 1 / n < 0 or 1 / n >= 0 }
GI
expect_status 1 RedundantOperation ./hellfire check - --strict --json <<'GI'
fn main(n: Int, flag: Bool, label: Text) -> Text {
    if flag == true { return "" + label }
    return text(n / 1)
}
GI
json_value analysis.proven 3
expect_status 0 RedundantOperation ./hellfire check - --strict --json <<'GI'
fn main(n: Int) -> Int { return (1 / n) + 0 }
GI
json_value analysis.proven 0
expect_status 0 '"lints":[]' ./hellfire check - --strict --json <<'GI'
fn main(n: Int, flag: Bool) -> Int { if flag { return 0 - n } return 1 / n }
GI
expect_status 1 ConstantBranch ./hellfire check - --strict --json <<'GI'
fn main(a: Bool, b: Bool, noise: Int) -> Int {
    if a and b { if not b { return noise } return 1 }
    return 0
}
GI
json_value lints.0.symbol main.noise
expect_status 0 '"lints":[]' ./hellfire check - --strict --json <<'GI'
fn main(first: Int, second: Int) -> Int {
    var k = first
    if k <= 0 { return 1 }
    set k = second
    if k > 0 { return 2 }
    return 3
}
GI
expect_status 1 ConstantBranch ./hellfire check - --strict --json <<'GI'
fn main(limit: Int) -> Int {
    var i = 0
    while i < limit { set i = i + 1 }
    if i < limit { return 33 }
    return 7
}
GI
expect_status 1 IneffectiveOperand ./hellfire check - --strict --json <<'GI'
fn difference(x: Int, y: Int) -> Int { return x - y }
fn main(n: Int) -> Int { return difference(n, n) }
GI
json_value lints.0.symbol main.n
cat >"$influence_source" <<'GI'
fn has_error(code: Int) -> Bool { return code < 0 }
fn report(enabled: Bool, flagged: Bool) -> Bool {
    ready = enabled
    if ready { return flagged } else { return false }
}
fn main(code: Int) -> Bool { return not report(false, has_error(code)) }
GI
sed 's/report(false/report(true/' "$influence_source" >"$influence_old"
expect_status 0 '"lints":[]' ./hellfire check "$influence_old" --strict --json
expect_status 1 IneffectiveFunction ./hellfire check "$influence_source" --against "$influence_old" --strict --json
json_value analysis.introduced 3
json_value lints.0.symbol has_error
json_value lints.1.symbol main.code
json_value lints.2.code IneffectiveOperand
expect_status 0 '"influence":"ineffective"' ./hellfire explain "$influence_source" --why has_error --json
expect_status 0 '"introduced":0' ./hellfire check "$influence_source" --against "$influence_source" --strict --json
expect_status 1 IneffectiveOperand ./hellfire check - --strict --json <<'GI'
fn delta(a: Int, b: Int) -> Int { left = a right = b return left - right }
fn main(n: Int) -> Int { return delta(n, n) }
GI
json_value lints.0.symbol main.n
expect_status 1 IneffectiveOperand ./hellfire check - --strict --json <<'GI'
fn select(flag: Bool, a: Text, b: Text) -> Text { if flag { return a } return b }
fn main(flag: Bool, name: Text) -> Text { return select(flag, name, name) }
GI
json_value lints.0.symbol main.flag
expect_status 0 '"lints":[]' ./hellfire check - --strict --json <<'GI'
fn select(flag: Bool, a: Text, b: Text) -> Text { if flag { return a } return b }
fn main(flag: Bool, a: Text, b: Text) -> Text { return select(flag, a, b) }
GI
expect_status 0 '"lints":[]' ./hellfire check - --entry pick_result --strict --json <<'GI'
fn pick_result(x: Int, y: Int) -> Int { return first(x, y) }
fn first(a: Int, b: Int) -> Int { if a < b { return a } return b }
GI
expect_status 1 DuplicateFunction ./hellfire check - --library --strict --json <<'GI'
fn pick_result(x: Int, y: Int) -> Int { return first(x, y) }
fn first(a: Int, b: Int) -> Int { if a < b { return a } return b }
GI
json_value analysis.blocking 1
expect_status 1 DuplicateFunction ./hellfire check - --entry pick_result --strict --json <<'GI'
fn pick_result(x: Int, y: Int) -> Int { return forward(x,y) }
fn forward(x: Int, y: Int) -> Int { return first(x,y) }
fn first(a: Int, b: Int) -> Int { if a < b { return a } return b }
GI
json_value analysis.blocking 1
cat >"$influence_source" <<'GI'
fn gate(enabled: Bool, number: Int) -> Int { if enabled { return number } return 0 }
fn main(divisor: Int) -> Int { return gate(false, 1 / divisor) }
GI
expect_status 0 '"lints":[]' ./hellfire check "$influence_source" --strict --json
reject DivideByZero ./hellfire run "$influence_source" 0
expect_status 0 '"lints":[]' ./hellfire check - --strict --json <<'GI'
fn branch(flag: Bool, n: Int) -> Int { if flag { return 1 / n } return 0 }
fn main(n: Int) -> Int { return branch(true, n) }
GI
expect_status 0 '"lints":[]' ./hellfire check - --library --entry main --strict --json <<'GI'
host fn read_value(code: Int) -> Bool
fn report(enabled: Bool, flagged: Bool) -> Bool { if enabled { return flagged } return false }
fn main(code: Int) -> Bool { return report(false, read_value(code)) }
GI
expect_status 0 '"lints":[]' ./hellfire check - --strict --json <<'GI'
fn again(code: Int) -> Bool { return again(code) }
fn report(enabled: Bool, flagged: Bool) -> Bool { if enabled { return flagged } return false }
fn main(code: Int) -> Bool { return report(false, again(code)) }
GI
expect_status 1 DuplicateFunction ./hellfire check - --strict --json <<'GI'
fn first(x: Int) -> Int { return x + 1 }
fn second(y: Int) -> Int { return first(y) }
fn third(z: Int) -> Int { return second(z) }
GI
json_value analysis.blocking 2
expect_status 0 IneffectiveOperand ./hellfire check - --strict --json <<'GI'
fn checked(x: Int) -> Int { return 1 / x }
fn main(x: Int) -> Int { return checked(x) - checked(x) }
GI
json_value analysis.proven 0
expect_status 0 '"lints":[]' ./hellfire check - --strict --library --json <<'GI'
fn count() -> Text { return text(1) }
fn ready() -> Text { return text(true) }
fn main(flag: Bool) -> Text { if flag { return ready() } return count() }
GI
cat >"$influence_source" <<'GI'
fn boom() -> Bool { return 1 / 0 == 1 / 0 }
fn safe() -> Bool { return 1 == 1 }
fn main(flag: Bool) -> Bool {
    if flag { return 1 / 0 == 1 / 0 }
    return [1][3] == [1][3]
}
GI
expect_status 0 IneffectiveOperand ./hellfire check "$influence_source" --strict --library --json
json_value analysis.proven 0
reject DivideByZero ./hellfire run "$influence_source" true
reject Bounds ./hellfire run "$influence_source" false
expect_status 1 IneffectiveBranch ./hellfire check - --strict --json <<'GI'
fn main(flag: Bool) -> Int { if flag { unobserved = 42 } return 3 }
GI
expect_status 0 '"lints":[]' ./hellfire check - --strict --json <<'GI'
fn main(flag: Bool) -> Int {
    var selected = 0
    if flag { set selected = 1 } else { set selected = 2 }
    return selected
}
GI
expect_status 0 OverwrittenInitializer ./hellfire check - --strict --json <<'GI'
fn main(flag: Bool) -> Int {
    var items = [1, 2, 3]
    if flag { set items = [4] } else { set items = [5] }
    return items[0]
}
GI
json_value analysis.proven 0
expect_status 0 DiscardedResult ./hellfire check - --strict --json <<'GI'
fn main(n: Int) -> Int {
    var selected = 1 / n
    set selected = 4
    return selected
}
GI
json_value analysis.proven 0
expect_status 1 DeadStore ./hellfire check - --strict --json <<'GI'
fn main() -> Int { var x = 0 set x = 1 set x = 2 return x }
GI
json_value analysis.proven 1
expect_status 0 '"lints":[]' ./hellfire check - --strict --json <<'GI'
fn main(limit: Int) -> Int {
    var previous = 1
    var current = 2
    var i = 0
    while i < limit {
        set previous = current
        set current = i
        set i = i + 1
    }
    return previous
}
GI
expect_status 1 '"symbol":"main.spare"' ./hellfire check - --strict --json <<'GI'
fn main(n: Int, spare: Int) -> Int {
    var i = 0
    while i < n {
        fake = spare
        copy = fake
        set i = i + 1
    }
    return i
}
GI

cat >"$influence_source" <<'GI'
fn first(value: Int, _ignored: Int) -> Int { return value }
fn main(n: Int) -> Int {
    ignored = 1 / n
    return first(10, n + 1)
}
GI
expect_status 0 DiscardedResult ./hellfire check "$influence_source" --strict --json
json_value analysis.proven 0
json_value analysis.advisory 1
reject DivideByZero ./hellfire run "$influence_source" 0
reject Overflow ./hellfire run "$influence_source" 9223372036854775807
expect_status 0 '"analysis"' ./hellfire check - --strict --json <<'GI'
fn main(n: Int) -> Bool { return (1 / n == 0) and false }
GI
json_value analysis.proven 0
expect_status 0 '"lints":[]' ./hellfire check - --strict --json <<'GI'
fn main(n: Int) -> Int { if n < 0 { fail("negative") } return 1 }
GI
expect_status 0 DiscardedResult ./hellfire check - --strict --json <<'GI'
fn again(n: Int) -> Int { return loopback(n) }
fn loopback(n: Int) -> Int { return again(n) }
fn main(n: Int) -> Int { discard = again(n) return 7 }
GI
expect_status 0 DiscardedResult ./hellfire check - --strict --json <<'GI'
fn main(xs: List<Int>, i: Int) -> Int { checked = xs[i] return 2 }
GI
expect_status 2 UnknownName ./hellfire check - --strict --json <<'GI'
fn main() -> Int { if false { return unknown } return 1 }
GI

# Discarding a case conversion must preserve the input and possible Unicode or size faults.
for conversion in text_lower text_upper text_fold text_nfc text_nfd text_nfkc text_nfkd; do
    printf 'fn main(value: Text) -> Int { unused = %s(value) return 7 }\n' "$conversion" >"$influence_source"
    expect_status 0 DiscardedResult ./hellfire check "$influence_source" --strict --json
    json_value analysis.proven 0
done

# Resource checks inspect the actual emitted calls. Both paths must reject the same span and cause.
influence_diagnostic() {
    printf '%s\n' "$2" >"$influence_source"
    expect_status 2 "\"code\":\"$1\"" ./hellfire check "$influence_source" --library --json
    cp "$sandbox/report.json" "$sandbox/ordinary.json"
    expect_status 2 "\"code\":\"$1\"" ./hellfire check "$influence_source" --library --no-alloc main --json
    cmp -s "$sandbox/ordinary.json" "$sandbox/report.json" || failed "Resource checking changed the $1 diagnostic"
    passed
}
influence_diagnostic IntegerOutOfRange 'fn main() -> Int { return 9223372036854775808 }'
influence_diagnostic TypeMismatch 'fn main() -> Int { xs = [1] if false { return xs[false] } return 0 }'
influence_diagnostic TypeMismatch 'fn main() -> Int { var xs = [1] set xs = append(xs, true) return len(xs) }'
influence_diagnostic TypeMismatch 'fn main() -> Int { var xs = [1] set xs = put(xs, true, 1) return len(xs) }'
influence_diagnostic TypeMismatch 'fn main() -> Text { var s = "" set s = s + 3 return s }'
influence_diagnostic UnknownElementType 'fn main() -> Bool { return [] == [] }'
influence_diagnostic UnknownField 'record Cell { item: Int } fn main() -> Int { cell = Cell(1) return cell.absent }'
influence_diagnostic Arity 'host fn read(x: Int) -> Int fn main() -> Int { return read() }'
influence_diagnostic Arity 'fn main() -> Int { return text_find("a") }'
influence_diagnostic MissingReturn 'fn main(flag: Bool) -> Int { if flag { return 1 } else if not flag { fail("x") } }'
influence_diagnostic Unreachable 'fn main(flag: Bool) -> Int { if flag { return 1 } else { fail("x") } return 2 }'

# The direct length of a fixed list is one expression even at the depth limit.
deep_length=$(awk 'BEGIN { for (i=0;i<128;i++) printf "("; printf "len(xs)"; for (i=0;i<128;i++) printf ")" }')
printf 'fn main() -> Int { xs = ["a", "b"] return %s }\n' "$deep_length" >"$influence_source"
expect_status 0 '"status":"PASS"' ./hellfire check "$influence_source" --json
expect_status 0 '"allocation_free":true' ./hellfire check "$influence_source" --no-alloc main --json
influence_diagnostic NestingLimit "fn main() -> Int { xs = [1, 2] return ($deep_length) }"

cat >"$influence_source" <<'GI'
fn render(n: Int) -> Text { return text(n) }
fn caption(n: Int) -> Text { return render(n) }
fn same(a: Text, b: Text) -> Bool { return a == b }
fn grouped(a: List<Text>, b: List<Text>) -> Bool { return a == b }
GI
expect_status 0 '"allocation_free":true' ./hellfire check "$influence_source" --no-alloc same --json
expect_status 1 AllocationPossible ./hellfire check "$influence_source" --no-alloc same --no-alloc caption --json
json_value analysis.resources.0.allocation_free true
json_value analysis.resources.1.allocation_free false
json_value analysis.resources.1.path.0 caption
json_value analysis.resources.1.path.1 render
json_value analysis.unverified 1
expect_status 1 AllocationPossible ./hellfire check "$influence_source" --no-alloc grouped --json
expect_status 0 '"allocation_free":true' ./hellfire check examples/handshakes.hellfire --no-alloc handshakes --strict --json
expect_status 0 '"allocation_free":true' ./hellfire check examples/totals.hellfire --no-alloc total --strict --json
expect_status 0 '"allocation_free":true' ./hellfire check - --no-alloc empty --no-alloc lookup --strict --json <<'GI'
fn empty() -> List<Int> { return [] }
fn lookup(key: Text) -> Int {
    if key == "aa" { return 1 }
    if key == "bb" { return 2 }
    if key == "cc" { return 3 }
    if key == "dd" { return 4 }
    if key == "ee" { return 5 }
    if key == "ff" { return 6 }
    if key == "gg" { return 7 }
    if key == "hh" { return 8 }
    if key == "ii" { return 9 }
    if key == "jj" { return 10 }
    if key == "kk" { return 11 }
    if key == "ll" { return 12 }
    return -1
}
GI
json_value analysis.resources.1.allocation_free true

printf 'fn a(x:Int)->Int{return x+1} fn b(x:Int)->Int{return x+1}\n' >"$influence_old"
printf 'fn b(x:Int)->Int{return x+1} fn a(x:Int)->Int{return x+1}\n' >"$influence_source"
expect_status 0 '"introduced":0' ./hellfire check "$influence_source" --against "$influence_old" --strict --json
json_value analysis.proven 1
printf 'fn one(x:Int)->Int{return x+x} fn two(y:Int)->Int{return 2*y}\n' >"$influence_old"
printf 'fn two(y:Int)->Int{return 2*y} fn one(x:Int)->Int{return x+x} fn third(n:Int)->Int{return n*2}\n' >"$influence_source"
expect_status 1 '"introduced":1' ./hellfire check "$influence_source" --against "$influence_old" --strict --json
json_value analysis.blocking 1
json_value lints.1.symbol third
json_value lints.1.new true
expect_status 0 '"introduced":0' ./hellfire check "$influence_old" --against "$influence_source" --strict --json
printf 'fn one(x:Int)->Int{return x*3} fn two(y:Int)->Int{return 3*y}\n' >"$influence_source"
expect_status 1 '"introduced":1' ./hellfire check "$influence_source" --against "$influence_old" --strict --json

printf 'fn main(x: Int) -> Int { return x * 0 }\n' >"$influence_old"
printf '\n\nfn main(x:Int)->Int{return x*0}\n' >"$influence_source"
expect_status 0 '"new":false' ./hellfire check "$influence_source" --against "$influence_old" --strict --json
json_value analysis.introduced 0
printf 'fn main(x: Int) -> Int { another = x return x * 0 }\n' >"$influence_source"
expect_status 1 '"new":true' ./hellfire check "$influence_source" --against "$influence_old" --json
json_value analysis.introduced 1
json_value analysis.blocking 1
printf 'fn main(a:Int,b:Int)->Int{temp=a return 1}\n' >"$influence_old"
printf '\n\nfn main(b:Int,c:Int)->Int{scratch=b return 1}\n' >"$influence_source"
expect_status 0 '"new":false' ./hellfire check "$influence_source" --against "$influence_old" --strict --json
json_value analysis.proven 3
json_value analysis.introduced 0
printf 'fn renamed(input:Int,value:Int)->Int{copy=input return 1}\n' >"$influence_source"
expect_status 0 '"introduced":0' ./hellfire check "$influence_source" --library --against "$influence_old" --strict --json
printf 'fn main(a:Int,b:Int)->Int{return a}\n' >"$influence_old"
printf 'fn main(a:Int,b:Int)->Int{return b}\n' >"$influence_source"
expect_status 1 '"introduced":1' ./hellfire check "$influence_source" --against "$influence_old" --strict --json
json_value lints.0.symbol main.a
printf 'fn main(a:Bool,b:Bool)->Bool{return (a == true) and b}\n' >"$influence_old"
printf 'fn main(a:Bool,b:Bool)->Bool{return a and (b == true)}\n' >"$influence_source"
expect_status 1 RedundantOperation ./hellfire check "$influence_source" --against "$influence_old" --strict --json
json_value analysis.introduced 1
printf 'fn main(a:Bool,b:Bool)->Bool{return b and (a == true)}\n' >"$influence_source"
expect_status 0 '"introduced":0' ./hellfire check "$influence_source" --against "$influence_old" --strict --json
printf 'fn main(x:Bool,y:Bool)->Bool{return y and (x == true)}\n' >"$influence_source"
expect_status 0 '"introduced":0' ./hellfire check "$influence_source" --against "$influence_old" --strict --json
printf 'fn main(x:Bool,y:Bool)->Bool{return x and (y == true)}\n' >"$influence_source"
expect_status 1 '"introduced":1' ./hellfire check "$influence_source" --against "$influence_old" --strict --json
printf 'fn main(foo:Int,value:Int)->Int{return value*0+1}\n' >"$influence_old"
printf 'fn main(other:Int,count:Int)->Int{return count*0+3}\n' >"$influence_source"
expect_status 0 '"introduced":0' ./hellfire check "$influence_source" --against "$influence_old" --strict --json
json_value analysis.proven 3
printf 'fn main(i:Int)->Int{if i==1{return 3}if i==2{return 3}return 3}\n' >"$influence_old"
printf 'fn main(j:Int)->Int{if j==2{return 3}return 3}\n' >"$influence_source"
expect_status 0 '"introduced":0' ./hellfire check "$influence_source" --against "$influence_old" --strict --json
printf 'fn main(j:Int)->Int{if j==4{return 3}return 3}\n' >"$influence_source"
expect_status 1 '"introduced":1' ./hellfire check "$influence_source" --against "$influence_old" --strict --json
printf 'fn main(_x:Int)->Text{return "steady"}\n' >"$influence_old"
printf 'fn main(_x:Int)->Text{return text(_x)}\n' >"$influence_source"
expect_status 1 AllocationRegression ./hellfire check "$influence_source" --against "$influence_old" --json
expect_status 2 Arguments ./hellfire check "$influence_source" --against examples/battery.hellfire --json
expect_status 2 Arguments ./hellfire check examples/battery.hellfire --no-alloc main --json
# Compare distinct emitted sites, including a helper reached on a loop path.
cat >"$influence_old" <<'GI'
fn render(n: Int) -> Text { if n < 0 { return "" } return text(n) }
fn main(n: Int) -> Text { return render(n) }
GI
head -n 1 "$influence_old" | sed 's/render/main/' >"$influence_source"
expect_status 0 '"introduced":0' ./hellfire check "$influence_source" --against "$influence_old" --strict --json
expect_status 0 '"introduced":0' ./hellfire check "$influence_old" --against "$influence_source" --strict --json
head -n 1 "$influence_old" >"$influence_source"
cat >>"$influence_source" <<'GI'
fn main(n: Int) -> Text {
    var i = 0
    while i < n {
        if i == 5 { return render(n) }
        set i = i + 1
    }
    return render(n)
}
GI
expect_status 0 '"introduced":0' ./hellfire check "$influence_source" --against "$influence_old" --strict --json
head -n 1 "$influence_old" >"$influence_source"
cat >>"$influence_source" <<'GI'
fn label(n: Int) -> Text { if n == 0 { return "0" } return render(n) }
fn main(n: Int) -> Text {
    if n <= 0 { return render(n) }
    var i = 0
    var value = ""
    while i < n {
        set i = i + 1
        set value = label(i)
    }
    return value
}
GI
expect_status 1 "repeating paths from 'main' grew from 0 to 1" ./hellfire check "$influence_source" --against "$influence_old" --json
json_value lints.0.code AllocationRegression
expect_status 0 MATCH ./hellfire compare "$influence_old" "$influence_source" --inputs 6 --json
json_value allocation_sample.allocations.original 1
json_value allocation_sample.allocations.candidate 6
sed '2s/return render(n)/return text(n)/' "$influence_source" >"$influence_library"
expect_status 1 "reachable from 'main' grew from 1 to 2" ./hellfire check "$influence_library" --against "$influence_old" --json
# Counts describe distinct sites. A removed site can offset a new one.
printf '%s\n' 'fn score(n:Int)->Int{return len(text(n))}' >"$influence_old"
cat >"$influence_source" <<'GI'
fn score(n: Int) -> Int {
    own = len(text(n))
    if n > 0 {
        prior = score(n - 1)
        if prior < 0 { return prior }
    }
    return own
}
GI
expect_status 1 "repeating paths from 'score' grew from 0 to 1" ./hellfire check "$influence_source" --entry score --against "$influence_old" --json
sed 's/prior = score/prior = other/' "$influence_source" >"$influence_library"
printf '%s\n' 'fn other(n:Int)->Int{return score(n)}' >>"$influence_library"
expect_status 1 AllocationRegression ./hellfire check "$influence_library" --entry score --against "$influence_old" --json
expect_status 0 '"introduced":0' ./hellfire check "$influence_library" --entry score --against "$influence_source" --json
cat >"$influence_source" <<'GI'
fn terminal(n: Int, x: Int) -> Int {
    if n <= 0 { return len(text(x)) }
    return terminal(n-1,x)
}
fn score(n: Int) -> Int { return terminal(n,n) }
GI
expect_status 0 '"introduced":0' ./hellfire check "$influence_source" --entry score --against "$influence_old" --json
sed 's/return terminal(n-1,x)/a=terminal(n-1,x) if a<0{return a} return terminal(n-1,x)/' "$influence_source" >"$influence_library"
expect_status 1 AllocationRegression ./hellfire check "$influence_library" --entry score --against "$influence_old" --json

expect_status 1 UnusedLocal ./hellfire check - --strict --json <<'GI'
step idle(n: Int) {}
GI
printf 'fn unused()->Int{return 1}\n' >"$influence_source"
printf 'fn main()->Int{return 2}\n' >"$influence_library"
expect_status 1 UnreachableDefinition ./hellfire check "$influence_source" --with "$influence_library" --strict --json
json_value analysis.entry main
reject UnreachableDefinition ./hellfire build "$influence_source" --with "$influence_library" --strict -o "$sandbox/unused"
expect_status 0 '"entry":null' ./hellfire check "$influence_source" --with "$influence_library" --library --strict --json
printf 'fn main(n:Int)->Int{return aid(n)}\n' >"$influence_source"
printf 'fn aid(x:Int)->Int{return x+1} fn unrelated()->Int{return 1}\n' >"$influence_library"
expect_status 0 '"lints":[]' ./hellfire check "$influence_source" --with "$influence_library" --strict --json
expect_status 0 '"lints":[]' ./hellfire check "$influence_source" --with - --strict --json <"$influence_library"
expect_status 0 '"lints":[]' ./hellfire check "$influence_source" --with "$influence_library" --library --strict --json
expect_status 0 '"introduced":0' ./hellfire check "$influence_source" --with "$influence_library" --against "$influence_source" --strict --json
printf 'fn main(n:Int)->Int{return 1+n}\n' >"$influence_old"
expect_status 1 DuplicateFunction ./hellfire check "$influence_old" --with "$influence_library" --against "$influence_source" --strict --json
json_value analysis.introduced 1
expect_status 0 '"new":false' ./hellfire check - --with "$influence_library" --against "$influence_old" --strict --json <<'GI'

fn main(input: Int) -> Int { return 1 + input }
GI
json_value analysis.introduced 0
expect_status 1 DuplicateFunction ./hellfire check --with "$influence_library" - --strict --json <<'GI'
fn extra(n: Int) -> Int { return aid(n) }
fn main(n: Int) -> Int { return 3 * extra(n) }
GI
json_value lints.0.symbol extra
expect_status 0 '"lints":[]' ./hellfire check --std - --entry exposed --strict --json <<'GI'
fn exposed(a: Text, b: Text) -> Bool { return starts_with(a, b) }
GI
expect_status 0 '"lints":[]' ./hellfire check --std examples/calculator.hellfire --strict --json
expect_status 1 DuplicateFunction ./hellfire check --std - --strict --json <<'GI'
fn lesser(x: Int, y: Int) -> Int {
    if x < y { return x }
    return y
}
GI
json_value lints.0.symbol lesser
json_value lints.0.notes.0.message 'Matching implementation in shared source'
printf 'fn render(a: Int) -> Int { return a + 1 } fn same(b: Int) -> Int { return b + 1 }\n' >"$influence_library"
expect_status 0 '"lints":[]' ./hellfire check --with "$influence_library" - --strict --json <<'GI'
fn main(x: Int) -> Int { return x }
GI
expect_status 1 DuplicateFunction ./hellfire check --with "$influence_library" - --strict --json <<'GI'
fn main(x: Int) -> Int { return 1 + x }
GI
json_value analysis.blocking 1
expect_status 0 SimilarFunction ./hellfire check --with "$influence_library" - --strict --json <<'GI'
fn main(x: Int) -> Int { return x + 2 }
GI

cat >"$influence_old" <<'GI'
host fn read_value(key: Text) -> Int
fn fetch(key: Text) -> Int { return read_value(key) }
fn main(key: Text) -> Int { return fetch(key) + 1 }
GI
cat >"$influence_source" <<'GI'
host fn read_block(key: Text) -> Int
fn load_item(key: Text) -> Int { return read_block(key) }
fn main(key: Text) -> Int { return load_item(key) + 1 }
GI
expect_status 0 '"lints":[]' ./hellfire check "$influence_source" --library --entry main --against "$influence_old" --strict --json
json_value analysis.introduced 0
json_value analysis.no_new_hosts false
json_value analysis.changes.added_functions.0 load_item
json_value analysis.changes.removed_functions.0 fetch
json_value analysis.changes.new_hosts.0.name read_block
json_value analysis.changes.new_hosts.0.signature '(Text) -> Int'
json_value analysis.changes.new_hosts.0.path.0 main
json_value analysis.changes.new_hosts.0.path.1 load_item
json_value analysis.changes.new_hosts.0.path.2 read_block
json_value analysis.changes.removed_hosts.0.name read_value
expect_status 0 'Added functions  load_item' ./hellfire check "$influence_source" --library --entry main --against "$influence_old"
grep -Fq 'Removed functions  fetch' "$sandbox/report.json" || failed 'Missing removed function in change summary'
grep -Fq 'New host dependency  read_block(Text) -> Int via main -> load_item -> read_block' "$sandbox/report.json" || failed 'Missing host dependency path'
grep -Fq 'Removed host dependency  read_value(Text) -> Int' "$sandbox/report.json" || failed 'Missing removed host dependency'
passed
expect_status 1 NewHostDependency ./hellfire check "$influence_source" --library --entry main --against "$influence_old" --no-new-hosts --json
json_value analysis.introduced 1
json_value analysis.blocking 1
json_value analysis.no_new_hosts true
json_value lints.0.symbol read_block
json_value lints.0.blocking true
expect_status 2 Arguments ./hellfire check "$influence_source" --library --no-new-hosts --json
expect_status 2 Arguments ./hellfire check "$influence_source" --library --against "$influence_old" --no-new-hosts=false --json
expect_status 2 Arguments ./hellfire check examples/battery.hellfire --against examples/battery.hellfire --no-new-hosts --json
expect_status 2 Arguments ./hellfire explain "$influence_source" --why main --no-new-hosts --json
expect_status 0 '"new_hosts":[]' ./hellfire check - --library --against "$influence_old" --no-new-hosts --strict --json <<'GI'
fn main(field: Text) -> Int {
    a = 1
    data = fetch(field)
    return data + a
}
fn fetch(name: Text) -> Int { return read_value(name) }
host fn read_value(input: Text) -> Int
GI
json_value analysis.introduced 0
expect_status 1 NewHostDependency ./hellfire check - --library --against "$influence_old" --no-new-hosts --json <<'GI'
host fn read_value(key: Text, version: Int) -> Int
fn fetch(key: Text) -> Int { return read_value(key, 1) }
fn main(key: Text) -> Int { return fetch(key) + 1 }
GI
json_value analysis.changes.new_hosts.0.signature '(Text, Int) -> Int'
json_value analysis.changes.removed_hosts.0.signature '(Text) -> Int'
cat >"$influence_old" <<'GI'
record Meta { id: Int }
record Packet { data: Text, meta: List<Meta>, children: List<Packet> }
host fn publish(rows: List<Packet>) -> Bool
fn main(items: List<Packet>) -> Bool { return publish(items) }
GI
expect_status 0 '"new_hosts":[]' ./hellfire check - --library --entry main --against "$influence_old" --no-new-hosts --json <<'GI'
record Packet { data: Text, meta: List<Meta>, children: List<Packet> }
record Meta { id: Int }
host fn publish(values: List<Packet>) -> Bool
fn main(items: List<Packet>) -> Bool { return publish(items) }
GI
sed 's/id: Int/id: Int, extra: Text/' "$influence_old" >"$influence_source"
expect_status 1 NewHostDependency ./hellfire check "$influence_source" --library --entry main --against "$influence_old" --no-new-hosts --json
json_value analysis.changes.new_hosts.0.signature '(List<Packet>) -> Bool where Packet {data: Text, meta: List<Meta>, children: List<Packet>}, Meta {id: Int, extra: Text}'
json_value analysis.changes.removed_hosts.0.signature '(List<Packet>) -> Bool where Packet {data: Text, meta: List<Meta>, children: List<Packet>}, Meta {id: Int}'
cat >"$influence_old" <<'GI'
host fn enough(n: Int) -> Int
host fn send_out(n: Int) -> Int
fn main(n: Int) -> Int {
    if false { return send_out(n) }
    return enough(n)
}
GI
sed 's/if false/if n < 0/' "$influence_old" >"$influence_source"
expect_status 1 NewHostDependency ./hellfire check "$influence_source" --library --entry main --against "$influence_old" --no-new-hosts --json
json_value analysis.changes.new_hosts.0.name send_out
json_value analysis.introduced 1
printf 'host fn before(n: Int) -> Int\nhost fn after(n: Int) -> Int\n' >"$influence_library"
printf 'fn main(n:Int)->Int{return before(n)}\n' >"$influence_old"
printf 'fn main(n:Int)->Int{return after(n)}\n' >"$influence_source"
expect_status 1 NewHostDependency ./hellfire check "$influence_source" --library --with "$influence_library" --entry main --against "$influence_old" --no-new-hosts --json
json_value analysis.changes.new_hosts.0.name after
json_value analysis.changes.removed_hosts.0.name before
json_value lints.0.span.start 27

cat >"$influence_source" <<'GI'
record Outgoing { data: Int, metadata: Text }
record Packet { parts: List<Outgoing> }
record Incoming { data: Int, extra: Text }
host fn publish(packet: Packet) -> Int
host fn incoming() -> List<Incoming>
host fn decide(x: Int) -> Bool
fn send(packet: Packet) -> Int { return publish(packet) }
fn main(x: Int, note: Text) -> Int {
    if decide(x) { _sent = send(Packet([Outgoing(x, note)])) }
    if decide(x) { return incoming()[0].data }
    return 0
}
GI
expect_status 2 ExpectedDeclaration ./hellfire check "$influence_source" --json
expect_status 0 '"lints":[]' ./hellfire check "$influence_source" --library --entry main --strict --json
expect_status 0 '"influence":"possible"' ./hellfire explain "$influence_source" --library --entry main --why Outgoing.metadata --json
json_value path.2 publish
expect_status 0 '"influence":"possible"' ./hellfire explain "$influence_source" --library --entry main --why Incoming.extra --json
expect_status 0 '"influence":"unknown"' ./hellfire explain "$influence_source" --library --entry main --why publish.packet --json
json_value resources.allocation_free false
expect_status 1 AllocationPossible ./hellfire check "$influence_source" --library --no-alloc send --no-alloc publish --json
json_value analysis.unverified 2
json_value analysis.resources.0.path.1 publish
json_value analysis.resources.0.path.2 'host implementation'
expect_status 2 MissingEntry ./hellfire check "$influence_source" --library --entry publish --json
expect_status 0 '"lints":[]' ./hellfire check "$influence_source" --library --against "$influence_source" --json
expect_status 2 Arguments ./hellfire check examples/battery.hellfire --library --json
cat >"$influence_source" <<'GI'
fn main(x: Int) -> Int { return x }
fn alternate() -> Int { return 11 }
GI
expect_status 0 '"entry":null' ./hellfire check "$influence_source" --library --strict --json
expect_status 1 UnreachableDefinition ./hellfire check "$influence_source" --library --entry main --strict --json
printf 'host fn orphan(key: Int) -> Int\n' >"$influence_source"
expect_status 0 '"lints":[]' ./hellfire check "$influence_source" --library --strict --json
printf 'fn main() -> Int { return 1 }\n' >>"$influence_source"
expect_status 1 UnreachableDefinition ./hellfire check "$influence_source" --library --strict --json
expect_status 0 'No exported Hellfire function refers' ./hellfire explain "$influence_source" --library --why orphan --json
printf 'fn another(n: Int) -> Int { return orphan(n) }\n' >"$influence_library"
expect_status 0 '"lints":[]' ./hellfire check "$influence_source" --library --with "$influence_library" --strict --json
expect_status 1 UnreachableDefinition ./hellfire check "$influence_source" --library --with "$influence_library" --entry main --strict --json
expect_status 0 '"lints":[]' ./hellfire check - --library --strict --json <<'GI'
fn stopped() -> Int { return 0 }
fn english() -> Int { return 0 }
fn disabled() -> Int { return -1 }
fn missing() -> Int { return -1 }
fn key_a() -> Text { return "a" }
fn key_b() -> Text { return "b" }
GI
expect_status 0 '"lints":[]' ./hellfire check - --library --strict --json <<'GI'
fn animal(i: Int) -> Text { if i == 1 { return "cat" } if i == 2 { return "dog" } return "owl" }
fn planet(i: Int) -> Text { if i == 1 { return "Earth" } if i == 2 { return "Mars" } return "Venus" }
GI
cat >"$influence_source" <<'GI'
host fn publish(value: Int) -> Int
fn emit_value(n: Int) -> Int { return publish(n) }
fn main(x: Int) -> Int {
    logged = publish(x)
    forwarded = emit_value(x)
    return 7
}
GI
expect_status 0 '"lints":[]' ./hellfire check "$influence_source" --library --entry main --strict --json
expect_status 0 'preserve it for external effects' ./hellfire explain "$influence_source" --library --entry main --why main.logged --json
expect_status 0 'preserve it for external effects' ./hellfire explain "$influence_source" --library --entry main --why main.forwarded --json
expect_status 1 AllocationPossible ./hellfire check "$influence_source" --library --no-alloc main --json

cat >"$influence_source" <<'GI'
fn smaller(a: Int, b: Int) -> Int {
    if a < b { return a }
    return b
}

fn larger(a: Int, b: Int) -> Int {
    if a > b { return a }
    return b
}

fn bound(value: Int, lo: Int, hi: Int) -> Int {
    return smaller(hi, larger(lo, value))
}
GI
expect_status 1 GuardedAlternative ./hellfire check --std "$influence_source" --entry bound --strict --json
json_value analysis.blocking 2
expect_status 0 DIFFERENT ./hellfire compare --std "$influence_source" --entry bound --candidate-entry clamp --challenge --expect-difference --json
json_value candidate_function clamp
json_value expectation_met true
json_value counterexample.inputs.2 0
json_value counterexample.expected.result 0
expect_status 0 MATCH ./hellfire compare --std "$influence_source" --entry smaller --candidate-entry minimum --arg a=-1..2 --arg b=-2..3 --json
json_value checked 24
json_value proven false
expect_status 1 InvalidRange ./hellfire compare --std "$influence_source" --entry bound --candidate-entry clamp --inputs 0,1,0 --save-witnesses "$sandbox/different entry" --json
expect_status 0 '"match":true' ./hellfire replay "$sandbox/different entry/original.gtrace" --json
expect_status 0 '"match":true' ./hellfire replay "$sandbox/different entry/candidate.gtrace" --json
expect_status 0 MATCH ./hellfire compare --std "$influence_source" --entry bound --candidate-entry clamp --inputs -5,0,10 --max-slowdown-percent 1000000000 --json
json_value timing.measured 1
expect_status 2 IncompatibleCandidate ./hellfire compare "$influence_source" --entry bound --candidate-entry larger --challenge --json
expect_status 2 Arguments ./hellfire compare "$influence_source" --candidate-entry smaller --without larger --challenge --json
expect_status 2 MissingEntry ./hellfire compare "$influence_source" --entry bound --candidate-entry missing --challenge --json
expect_status 2 Arguments ./hellfire compare examples/battery.hellfire --candidate-entry missing --json
printf 'fn low(x: Int, y: Int) -> Int { if x < y { return x } return y }\n' >"$influence_old"
expect_status 0 MATCH ./hellfire compare "$influence_old" "$influence_source" --entry low --candidate-entry smaller --inputs 42,-7 --json
expect_status 0 MATCH ./hellfire compare "$influence_source" --against "$influence_old" --entry low --candidate-entry smaller --inputs 42,-7 --json
json_value function low
json_value candidate_function smaller

cat >"$influence_source" <<'GI'
record Ticket { tags: List<Text>, weight: Int }
fn _input() -> Int { return 0 }
fn main(n: Int, label: Text) -> Bool {
    hellfire_cache_mask = [label, "β"]
    a = Ticket(hellfire_cache_mask, (1 + Ticket([label, label], (n + 4)).weight) * 2)
    b = Ticket([label, "β"], 0)
    return a == b
}
optimize speed { maximize throughput preserve behavior }
GI
printf '%s\n' '[[1,"ø"],[2,"t"]]'>"$sandbox/field.json"
expect_status 0 OBSERVED ./hellfire explain "$influence_source" --why Ticket.weight --workloads="$sandbox/field.json" --json
json_value mutation.sites 3
json_value experiment.counterexample.expected.result false
json_value experiment.counterexample.actual.result true
expect_status 0 NO_DIFFERENCE ./hellfire explain "$influence_source" --why Ticket.tags --workloads "$sandbox/field.json" --json
json_value mutation.replacement '[]'
json_value experiment.checked 2
expect_status 0 NO_DIFFERENCE ./hellfire explain "$influence_source" --why main.label --workloads "$sandbox/field.json" --json
json_value mutation.sites 4
expect_status 2 UnknownName ./hellfire explain "$influence_source" --why plan.speed --json
cat >"$influence_source" <<'GI'
record Box { label: Text, code: Int }
fn checked(value: Text) -> Text {
    if value == "⚡" { fail("Rejected") }
    return value
}
fn main(s: Text, divisor: Int) -> Text {
    temp = Box(checked(s), 10 / divisor)
    return temp.label
}
GI
expect_status 0 OBSERVED ./hellfire explain "$influence_source" --why checked --challenge --json
json_value experiment.counterexample.inputs.0 '⚡'
json_value experiment.counterexample.actual.result '⚡'
expect_status 0 NO_DIFFERENCE ./hellfire explain "$influence_source" --why Box.code --inputs ok,0 --json
json_value experiment.original_failures 1
expect_status 0 NO_DIFFERENCE ./hellfire explain "$influence_source" --why Box.label --inputs ⚡,1 --json
json_value experiment.original_failures 1
expect_status 0 OBSERVED ./hellfire explain "$influence_source" --why Box.label --inputs test,1 --json
json_value experiment.counterexample.expected.result test
json_value experiment.counterexample.actual.result ''
expect_status 3 INCOMPLETE ./hellfire explain "$influence_source" --why Box.label --inputs ok,1 --timeout 0ms --json
cat >"$influence_source" <<'GI'
fn main(enabled: Bool) -> Int {
    if enabled { score = 1 return score }
    score = 3
    return score
}
GI
expect_status 2 AmbiguousName ./hellfire explain "$influence_source" --why main.score --challenge --json
expect_status 0 OBSERVED ./hellfire explain "$influence_source" --why main.enabled --challenge --json
json_value experiment.counterexample.inputs.0 true
json_value experiment.complete true

cat >"$influence_source" <<'GI'
fn main(n: Int) -> Text {
    if n < 0 { fail("Negative") }
    return text(n > 0)
}
GI
expect_status 0 '"allocation_free":true' ./hellfire check "$influence_source" --no-alloc main --strict --json
./hellfire build "$influence_source" --no-alloc main --strict -o "$sandbox/truth" >/dev/null
equal true "$sandbox/truth" 1
equal false "$sandbox/truth" 0
reject Negative "$sandbox/truth" -1
expect_status 1 AllocationPossible ./hellfire check - --no-alloc main --json <<'GI'
fn main(n: Int) -> Bool { if n < 0 { fail(text(n)) } return n > 0 }
GI
json_value analysis.resources.0.path.1 _gi_text_int
expect_status 0 '"kind":"impact"' ./hellfire explain examples/search.hellfire --why main.rename --workloads examples/search.json --json
json_value experiment.checked 3
json_value experiment.counterexample.expected.result 219033562
json_value experiment.counterexample.actual.result 851945223
if grep -q '_gi_fail' "$sandbox/report.json"; then failed 'Literal failure reported as a Hellfire allocation'; fi
passed

influence_packet() {
    printf 'Content-Length: %s\r\n\r\n%s' "${#1}" "$1"
}
{
    influence_packet '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}'
    influence_packet '{"jsonrpc":"2.0","method":"initialized","params":{}}'
    influence_packet '{"jsonrpc":"2.0","method":"textDocument/didOpen","params":{"textDocument":{"uri":"file:///influence.hellfire","text":"fn main(noise:Int)->Int{return noise-noise}","version":1}}}'
    influence_packet '{"jsonrpc":"2.0","method":"textDocument/didChange","params":{"textDocument":{"uri":"file:///influence.hellfire","version":2},"contentChanges":[{"text":"fn main(x:Int)->Int{ignore=1/x return 2}"}]}}'
    influence_packet '{"jsonrpc":"2.0","method":"textDocument/didChange","params":{"textDocument":{"uri":"file:///influence.hellfire","version":3},"contentChanges":[{"text":"fn main(x:Int)->Int{return x}"}]}}'
    influence_packet '{"jsonrpc":"2.0","id":2,"method":"shutdown","params":null}'
    influence_packet '{"jsonrpc":"2.0","method":"exit"}'
} | ./hellfire lsp >"$sandbox/influence-lsp"
for field in '"code":"IneffectiveParameter"' '"severity":2' '"severity":3' '"code":"DiscardedResult"' '"version":3,"diagnostics":[]'; do
    grep -Fq "$field" "$sandbox/influence-lsp" || failed "Missing influence diagnostic $field"
    passed
done
printf 'PASS     Native influence, checked failures, allocation contracts, regressions and editor diagnostics\n'
