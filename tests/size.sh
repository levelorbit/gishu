sizes="$sandbox/size reports"
mkdir -p "$sizes"
simple="$sizes/program.hellfire"
printf '%s\n' 'fn main(n: Int) -> Int { return n + 1 }' >"$simple"
expect_status 0 '"status":"PASS"' ./hellfire size "$simple" --json
json_value target macos-arm64
json_value code_breakdown.standard_library 0
json_value code_breakdown.simulation 0
grep -Fq '"name":"_main","category":"function","origin":"generated"' "$sandbox/report.json" || failed 'Missing generated entry wrapper'
grep -Fq '"name":"_g_main","category":"function","origin":"application"' "$sandbox/report.json" || failed 'Missing source entry function'
json_value resource_bytes 0
machine=$(/usr/bin/plutil -extract code_bytes raw -o - "$sandbox/report.json")
bytes=$(/usr/bin/plutil -extract file_bytes raw -o - "$sandbox/report.json")
functions=$(/usr/bin/plutil -extract function_code_bytes raw -o - "$sandbox/report.json")
runtime_code=$(/usr/bin/plutil -extract runtime_code_bytes raw -o - "$sandbox/report.json")
covered=0
for origin in application standard_library shared generated simulation runtime platform unattributed; do
    amount=$(/usr/bin/plutil -extract "code_breakdown.$origin" raw -o - "$sandbox/report.json")
    covered=$((covered + amount))
done
[ "$covered" = "$machine" ] || failed 'Linked symbol groups do not add up to code bytes'
passed
constants=$(/usr/bin/plutil -extract constant_bytes raw -o - "$sandbox/report.json")
other=$(/usr/bin/plutil -extract other_bytes raw -o - "$sandbox/report.json")
[ "$functions" -gt 0 ] && [ "$runtime_code" -gt 0 ] && [ "$((functions + runtime_code))" -le "$machine" ] || failed 'Linked symbols do not fit in the text section'
[ "$((machine + constants + other))" -eq "$bytes" ] || failed 'Sections do not add up to file size'
passed
json_value literal_bytes 0
expect_status 0 '"status":"PASS"' env HELLFIRE_KEEP_SYMBOLS=1 ./hellfire size "$simple" --json
json_value code_bytes "$machine"
with_symbols=$(/usr/bin/plutil -extract file_bytes raw -o - "$sandbox/report.json")
[ "$with_symbols" -gt "$bytes" ] || failed 'Standalone symbol stripping did not reduce file size'
passed
expect_status 0 '"violations":[]' ./hellfire size "$simple" --max-bytes "$bytes" --max-code-bytes "$machine" --json
expect_status 1 'Machine code exceeds' ./hellfire size "$simple" --max-code-bytes "$((machine - 1))" --json
expect_status 1 'Executable exceeds' ./hellfire size "$simple" --max-bytes "$((bytes - 1))" --json
expect_status 0 'Largest linked symbols' ./hellfire size "$simple" --max-bytes 9223372036854775807
reject InvalidLimit ./hellfire size "$simple" --max-bytes 9223372036854775808
reject InvalidLimit ./hellfire size "$simple" --max-code-bytes 2K
reject InvalidLimit ./hellfire size "$simple" --max-growth -1
reject 'with --against' ./hellfire size "$simple" --max-growth 1
reject 'Duplicate --max-bytes' ./hellfire size "$simple" --max-bytes 1 --max-bytes 2
reject 'linked executable' ./hellfire size "$simple" --profile bare
expect_status 0 '"delta_code_bytes":0' ./hellfire size "$simple" --against "$simple" --max-growth 0 --json
json_value delta_bytes 0
json_value delta_code_breakdown.application 0
long_name="$sizes/An executable with a longer code signing identifier"
expect_status 0 'File 0 bytes' ./hellfire build "$simple" --against "$simple" --max-growth 0 -o "$long_name"
equal 42 "$long_name" 41
expect_status 0 '"status":"PASS"' ./hellfire size examples/calculator.hellfire --std --json
[ "$(/usr/bin/plutil -extract code_breakdown.standard_library raw -o - "$sandbox/report.json")" -gt 0 ] || failed 'Missing linked standard library symbols'
passed
literal_bytes=$(/usr/bin/plutil -extract literal_bytes raw -o - "$sandbox/report.json")
[ "$literal_bytes" -gt 0 ] && [ "$literal_bytes" -le "$(/usr/bin/plutil -extract constant_bytes raw -o - "$sandbox/report.json")" ] || failed 'Literal symbols missing from constants'
passed
expect_status 0 'Largest linked symbols' ./hellfire build "$simple" --report-size -o "$sizes/program"
cp "$sizes/program" "$sizes/prior"
reject SizeLimit ./hellfire build "$simple" --max-code-bytes 0 -o "$sizes/program"
cmp "$sizes/prior" "$sizes/program" || failed 'Size limit replaced an existing build'
reject SizeLimit ./hellfire build "$simple" --max-bytes 1 -o "$sizes/oversize"
[ ! -e "$sizes/oversize" ] || failed 'Size limit left an oversize executable'
equal 42 "$sizes/program" 41

strict_source="$sizes/strict.hellfire"
printf '%s\n' 'fn main(n: Int) -> Text { return text(n) }' >"$strict_source"
reject AllocationPossible ./hellfire build "$strict_source" --no-alloc main -o "$sizes/program"
reject 'ordinary ARM64' ./hellfire build "$strict_source" --target windows-x64 --no-alloc main -o "$sizes/program"
reject 'ordinary ARM64' ./hellfire build "$strict_source" --no-alloc main --variant register -o "$sizes/program"
reject 'ordinary ARM64' ./hellfire build "$strict_source" --profile bare --no-alloc main -o "$sizes/program"
printf '%s\n' 'fn one(n:Int)->Int{return n+1} fn two(n:Int)->Int{return 1+n} fn main(n:Int)->Int{return one(n)+two(n)}' >"$strict_source"
reject DuplicateFunction ./hellfire build "$strict_source" --strict -o "$sizes/program"
reject DuplicateFunction ./hellfire build "$strict_source" --strict --against "$simple" -o "$sizes/program"
cmp "$sizes/prior" "$sizes/program" || failed 'Source checks replaced an existing build'
equal 42 "$sizes/program" 41
expect_status 0 'Built ' ./hellfire build "$strict_source" --strict --against "$strict_source" --no-alloc one --no-alloc two -o "$sizes/checked"
equal 42 "$sizes/checked" 20
equal "Built  $sizes/clean" ./hellfire build --std "$simple" --no-alloc main --strict -o "$sizes/clean"
equal 42 "$sizes/clean" 41

./hellfire build "$simple" --library --entry main -o "$sizes/main.o" >/dev/null
object_bytes=$(stat -f '%z' "$sizes/main.o")
equal "Built  $sizes/check.o" ./hellfire build "$simple" --library --entry main --max-bytes "$object_bytes" -o "$sizes/check.o"
reject SizeLimit ./hellfire build "$simple" --library --entry main --max-bytes "$((object_bytes - 1))" -o "$sizes/check.o"
cmp "$sizes/main.o" "$sizes/check.o" || failed 'Size limit replaced an existing object'
printf '%s\n' 'host fn service(n: Int) -> Int' 'fn main(n: Int) -> Int { return service(n) }' >"$strict_source"
reject 'with --against' ./hellfire build "$strict_source" --library --no-new-hosts -o "$sizes/check.o"
reject NewHostDependency ./hellfire build "$strict_source" --library --against "$simple" --no-new-hosts -o "$sizes/check.o"
cmp "$sizes/main.o" "$sizes/check.o" || failed 'Dependency gate replaced an existing object'
expect_status 0 'Built ' ./hellfire build "$strict_source" --library --against "$strict_source" --no-new-hosts -o "$sizes/import.o"
for format in macos-arm64 windows-x64; do
    reject 'linked executable' ./hellfire build "$simple" --target "$format" --library --report-size
    reject 'linked executable' ./hellfire build "$simple" --target "$format" --library --max-code-bytes 1
done

project="$sizes/local checkout"
mkdir -p "$project/app"
cp examples/calculator.hellfire "$project/app/calculator.hellfire"
change="$project/app/main.hellfire"
support="$project/app/label.hellfire"
printf '%s\n' 'fn main(n: Int) -> Int { return len(label(n)) }' >"$change"
printf '%s\n' 'fn label(n: Int) -> Text { if n == 0 { return "zero" } return "a" }' >"$support"
(
    cd "$project"
    export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
    git init -q -b main
    git add app
    git -c user.name=Hellfire -c user.email=hellfire@example.invalid -c core.hooksPath=/dev/null commit -qm base
)
expect_status 0 '"baseline":"main"' ./hellfire check "$change" --with "$support" --against main --strict --json
expect_status 0 '"delta_bytes":0' ./hellfire size --with "$support" "$change" --against main --max-growth 0 --json
expect_status 0 '"delta_bytes":0' ./hellfire size "$project/app/calculator.hellfire" --with "$support" --std --against main --json
json_value delta_code_breakdown.standard_library 0
json_value delta_code_breakdown.shared 0
expect_status 0 MATCH ./hellfire compare --entry main "$change" --against main --with "$support" --arg n=0..4 --json
json_value checked 5
expect_status 0 MATCH ./hellfire compare --against="$simple" --arg n=0..2 "$simple" --json
reject 'Choose either' ./hellfire compare "$change" --without label --against main
reject 'one source file' ./hellfire compare "$change" "$change" --against main
reject 'own source' ./hellfire compare - --against -
reject 'Cannot read' ./hellfire compare "$change" --against invalid
printf '%s\n' 'fn label(n: Int) -> Text { return text(n) }' >"$support"
expect_status 1 DIFFERENT ./hellfire compare --with="$support" --against main --entry main --arg n=0 --json "$change"
json_value counterexample.expected.result 4
json_value counterexample.actual.result 1
expect_status 1 AllocationRegression ./hellfire check --with "$support" "$change" --against main --json
printf 'fn label(n: Int) -> Text { return "%40000s" + text(n) }\n' x >"$support"
expect_status 1 'Executable growth exceeds' ./hellfire size "$change" --with "$support" --against main --max-growth 0 --json
reject SizeLimit ./hellfire build --with "$support" "$change" --against main --max-growth 0 -o "$sizes/program"
equal 42 "$sizes/program" 41
reject 'Cannot read' ./hellfire size "$change" --with "$support" --against absent
cat >"$sizes/windows.map" <<'MAP'
Address  Size     Align Out     In      Symbol
00001000 00000040  4096 .text
00001000 00000011    16         unit.obj:(.text)
00001000 00000000     0                 g_square
00001000 00000000     0                 g_same
00001020 0000000a    16         unit.obj:(.text)
00001020 00000000     0                 gi_fail
00001030 00000008    16         unit.obj:(.text)
00001030 00000000     0                 main
00002000 00000050  4096 .rdata
00002000 00000030    16         unit.obj:(.rdata)
00002000 00000000     0                 s12
00002030 00000010    16         unit.obj:(.rdata)
00002030 00000000     0                 __xmm
MAP
expect_status 0 '"status":"PASS"' build/hellfire-engine @size "$sizes/windows.map" 1536 1536 64 -1 "" yes sample.exe ""
json_value code_bytes 64
json_value function_code_bytes 25
json_value code_breakdown.application 17
json_value code_breakdown.generated 8
json_value runtime_code_bytes 10
json_value code_breakdown.runtime 10
json_value code_breakdown.unattributed 29
json_value constant_bytes 80
json_value literal_bytes 48
json_value other_bytes 1392
expect_status 1 'Machine code exceeds' build/hellfire-engine @size "$sizes/windows.map" 1536 -1 63 -1 "" yes sample.exe ""
sed 's/00000040  4096/00000001  4096/' "$sizes/windows.map" >"$sizes/bad.map"
reject InvalidLinkMap build/hellfire-engine @size "$sizes/bad.map" 1536 -1 -1 -1 "" no sample.exe ""

printf 'PASS     Linked size, symbol accounting, atomic budgets and Git baselines with shared source\n'
