layout="$sandbox/layout"
mkdir "$layout"
awk 'BEGIN {
    print "fn shifted(i: Int) -> Int {"
    printf "    a = ["
    for (i=0;i<64;i++) printf "%s100000000%02d", i?", ":"", (7*i%31)
    print "]"
    print "    return a[i] - 10000000000 + len(a)\n}"
    print "fn lookup(i: Int) -> Int {"
    printf "    a = ["
    for (i=0;i<64;i++) printf "%s%s",i?", ":"",i%2?"9223372036854775807":"-9223372036854775807 - 1"
    print "]"
    print "    return a[i]\n}"
    print "fn main(i: Int) -> Int {"
    print "    if i < 32 { return shifted(i) }"
    print "    return lookup(i)\n}"
}' >"$layout/arrays.hellfire"
./hellfire emit "$layout/arrays.hellfire" --variant compact --show-source >"$layout/packed.hellfire"
expect_status 0 MATCH ./hellfire compare "$layout/arrays.hellfire" "$layout/packed.hellfire" --arg i=-1..64 --json
./hellfire build "$layout/arrays.hellfire" --variant compact -o "$layout/packed"
equal 71 "$layout/packed" 1
equal -9223372036854775808 "$layout/packed" 32
equal 9223372036854775807 "$layout/packed" 63
reject Bounds "$layout/packed" 64
reject Bounds "$layout/packed" -1
grep -q '10000000000)' "$layout/packed.hellfire" || failed 'Missing offset decoding'
grep -q 'values\[a\[' "$layout/packed.hellfire" || failed 'Missing dictionary decoding'
sed 's/return a\[i\]/other = a return other[i]/' "$layout/arrays.hellfire" >"$layout/escapes.hellfire"
reject NoTransformation ./hellfire emit "$layout/escapes.hellfire" --variant compact --show-source

cat >"$layout/capacity.hellfire" <<'GI'
fn main(width: Int) -> Int {
    var values: List<Int> = []
    var i = 0
    while i < (width) {
        set values = append(values, 100 / (width - 9223372036854775807))
        set i = i + 1
    }
    return len(values)
}
GI
./hellfire emit "$layout/capacity.hellfire" --variant capacity --show-source >"$layout/reserved.hellfire"
grep -q 'reserve(values, width)' "$layout/reserved.hellfire" || failed 'Missing checked capacity hint'
expect_status 0 MATCH ./hellfire compare "$layout/capacity.hellfire" "$layout/reserved.hellfire" --arg width=-1..12 --json
./hellfire build "$layout/capacity.hellfire" --variant capacity -o "$layout/reserved"
equal 0 "$layout/reserved" -9223372036854775808
equal 0 "$layout/reserved" 0
equal 65537 "$layout/reserved" 65537
reject DivideByZero "$layout/reserved" 9223372036854775807
sed 's/width: Int/n: Int/; /var values/i\
    var width = n
/set values/a\
        set width = width - 1
' "$layout/capacity.hellfire" >"$layout/mutated.hellfire"
reject NoTransformation ./hellfire emit "$layout/mutated.hellfire" --variant capacity --show-source
cat >"$layout/fields.hellfire" <<'GI'
record Dimensions { width: Int }
record Settings { size: Dimensions }
fn main(n: Int) -> Int {
    config = Settings(Dimensions(n))
    var values: List<Int> = []
    var i = 0
    while ((config.size).width) > (i) {
        set values = append(values, 100 / (n - 7))
        set i = 1 + i
    }
    return len(values)
}
GI
./hellfire emit "$layout/fields.hellfire" --variant capacity --show-source >"$layout/scoped.hellfire"
grep -q 'reserve(values, config.size.width)' "$layout/scoped.hellfire" || failed 'Missing scoped capacity hint'
expect_status 0 MATCH ./hellfire compare "$layout/fields.hellfire" "$layout/scoped.hellfire" --arg n=-1..12 --json
json_value original_failures 1
sed 's/((config.size).width)/read_value(config.size.width)/' "$layout/fields.hellfire" >"$layout/callback.hellfire"
printf '\nhost fn read_value(width: Int) -> Int\n' >>"$layout/callback.hellfire"
reject NoTransformation ./hellfire emit "$layout/callback.hellfire" --library --entry main --variant capacity --show-source

{
    sed 's/fn main(/fn read_array(/' "$layout/arrays.hellfire"
    sed 's/return len(values)/return len(values) + read_array(width)/' "$layout/capacity.hellfire"
} >"$layout/combined.hellfire"
for variant in compact+capacity capacity+compact; do
    ./hellfire emit "$layout/combined.hellfire" --variant "$variant" --show-source >"$layout/both.hellfire"
    expect_status 0 MATCH ./hellfire compare "$layout/combined.hellfire" "$layout/both.hellfire" --arg width=-1..35 --json
done
awk 'BEGIN {
    print "fn main(x: Int) -> Int { return x }"
    print "fn unused(n: Int) -> Int { var xs: List<Int> = [] var i = 0"
    printf "    while i < n { set xs = append(xs, i"
    for (j = 0; j < 512; j++) printf " + i"
    print ") set i = i + 1 } return len(xs) }"
}' >"$layout/large.hellfire"
reject NoTransformation ./hellfire emit "$layout/large.hellfire" --variant capacity --show-source
expect_status 0 MEASURED ./hellfire optimize "$layout/large.hellfire" --arg x=5 --json
expect_status 0 '"allow_tradeoffs":true' ./hellfire optimize - --arg 's=abc' --allow-tradeoffs --json <<'GI'
fn main(s: Text) -> Int {
    empty: List<Text> = []
    return byte_count(slice(s, 0, 0)) + byte_count(text_repeat(s, 0)) + byte_count(text_join(empty, s))
}
GI
json_value candidates.0.allocations 0
json_value candidates.0.heap_requested_bytes 0
printf 'PASS     Offset and dictionary encoding, bounded capacity hints and shared empty text\n'
