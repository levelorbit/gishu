guide="$sandbox/guide"
mkdir "$guide"
awk -v dir="$guide" '
    /^```hellfire$/   { out = dir "/" ++n ".gi"; next }
    /^```console$/ { out = dir "/calls"; ++transcripts; next }
    /^```$/        { out = ""; next }
    /^\$ \.\/hellfire call / && out == dir "/calls" { ++calls }
    out != ""     { print > out }
    END           { if (out != "" || n != 3 || transcripts < 2 || calls < 3) exit 1 }
' README.md || failed 'Check the Hellfire examples in README.md'

cmp -s "$guide/1.gi" examples/add.gi || failed 'README addition differs from examples/add.gi'
grep -Fq '`ImpureRead`' README.md || failed 'Missing documented model diagnostic'
expect_status 2 '"code":"ImpureRead"' ./hellfire check "$guide/2.gi" --json
sed -n '/^optimize dispatch {$/,/^}$/p' examples/routes.gi >"$guide/dispatch.gi"
cmp -s "$guide/3.gi" "$guide/dispatch.gi" || failed 'README plan differs from examples/routes.gi'

# Console blocks pair simple calls with one output line. Never evaluate Markdown as shell.
set -f
while read -r prompt tool action file arguments; do
    case "$prompt $tool $action $file" in
        '$ ./hellfire call examples/'*.gi|'$ ./hellfire call std/'*.gi) ;;
        *) failed 'Expected a Hellfire call in the README transcript' ;;
    esac
    IFS= read -r output || failed 'Missing expected output in the README transcript'
    equal "$output" ./hellfire call "$file" $arguments </dev/null
done <"$guide/calls"
set +f

./hellfire check std/core.gi --library --strict --json >"$guide/check.json"
./hellfire docs --json >"$guide/outline.json"
equal "$(plutil -extract declarations raw -o - "$guide/check.json")" plutil -extract outline raw -o - "$guide/outline.json"
equal "$(plutil -extract program_id raw -o - "$guide/check.json")" plutil -extract program_id raw -o - "$guide/outline.json"
cp std/core.gi "$guide/copy.gi"
LC_ALL=tr_TR.UTF-8 ./hellfire trace "$guide/copy.gi" --outline --json >"$guide/copy.json"
cmp -s "$guide/outline.json" "$guide/copy.json" || failed 'Path or locale changed the API outline'
./hellfire --help | grep -Fq 'hellfire docs [FILE] [--json]' || failed 'Missing docs help'
./hellfire trace std/core.gi --outline >"$guide/stdlib.txt"
mkdir "$guide/std"
cp examples/add.gi "$guide/std/core.gi"
cp examples/routes.gi "$guide/local model.gi"
(
    cd "$guide"
    "$root/hellfire" docs >api.txt
    "$root/hellfire" docs --json >api.json
    cmp stdlib.txt api.txt
    cmp outline.json api.json
    for format in '' --json; do
        "$root/hellfire" docs 'local model.gi' $format >actual
        "$root/hellfire" trace 'local model.gi' --outline $format >expected
        cmp expected actual
        "$root/hellfire" docs $format std/core.gi >actual
        "$root/hellfire" trace std/core.gi --outline $format >expected
        cmp expected actual
    done
)
passed
expect_status 2 '"code":"ImpureRead"' ./hellfire docs "$guide/2.gi" --json
expect_status 2 '"code":"Arguments"' ./hellfire docs examples/add.gi examples/grid.gi --json
expect_status 0 '"title":"parse_int"' ./hellfire docs examples/calculator.gi --std --json
expect_status 0 '"title":"rotate"' ./hellfire docs examples/robot.gi --with examples/cube.gi --json
expect_status 0 '"name":"minimum","kind":"Call"' ./hellfire trace std/core.gi clamp --json
grep -Fq '"name":"maximum","kind":"Call"' "$sandbox/report.json" || failed 'Missing clamp dependency'
expect_status 0 '"range":{"low":0,"high":4}' ./hellfire trace examples/routes.gi --outline --json
grep -Fq '"name":"route","type":"Route"' "$sandbox/report.json" || failed 'Missing step parameter domain'
expect_status 0 '"passed":1' ./hellfire verify examples/bindings.gi --json
expect_status 0 '"passed":1' ./hellfire verify examples/grid.gi --json
expect_status 0 '"status":"PASS"' ./hellfire explore examples/repaired.gi --json
expect_status 1 '"code":"InvariantFailed"' ./hellfire explore examples/receipts.gi --models examples/receipts.json --require-model reply --json
printf 'PASS     Guide examples, diagnostics, checked signatures and model fixtures\n'
