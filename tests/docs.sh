guide="$sandbox/guide"
mkdir "$guide"
awk -v dir="$guide" '
    FNR == 1 && out != "" { exit 1 }
    /^```$/ { if (out == "") exit 1; out = ""; next }
    /^```/ {
        if (out != "") exit 1
        if ($0 == "```sh") out = dir "/commands"
        else if (FILENAME == "README.md" && $0 == "```hellfire") out = dir "/dispatch.hellfire"
        else if (FILENAME == "README.md" && $0 == "```text") out = dir "/frontier"
        else if (FILENAME == "docs/guide.md" && $0 == "```hellfire") out = dir "/" ++n ".hellfire"
        else if (FILENAME == "docs/guide.md" && $0 == "```console") out = dir "/calls"
        else exit 1
        next
    }
    out != "" {
        if (out == dir "/calls" && /^\$ /) ++calls
        if (out == dir "/commands" && FILENAME != "README.md") {
            for (i = 1; i <= NF; i++) {
                if ($i ~ /^(examples|std)\//) print $i > (dir "/inputs")
            }
        }
        print > out
        next
    }
    {
        while (match($0, /\]\([^)]+\)/)) {
            print FILENAME, substr($0, RSTART + 2, RLENGTH - 3) > (dir "/links")
            $0 = substr($0, RSTART + RLENGTH)
        }
    }
    END { if (out != "" || n != 2 || calls < 3) exit 1 }
' README.md docs/guide.md docs/development.md docs/verification.md || failed 'Check documentation code blocks'

sh -n "$guide/commands" || failed 'Invalid shell example'
while read -r input; do
    [ -s "$input" ] || failed "Missing example input $input"
done <"$guide/inputs"
while read -r page link; do
    case "$link" in https://*) continue ;; esac
    target="$(dirname "$page")/${link%%#*}"
    [ -e "$target" ] || failed "Broken link in $page to $link"
    case "$link" in
        *#*) awk '/^#+ / { sub(/^#+ /, ""); gsub(/ /, "-"); print tolower($0) }' "$target" |
            grep -Fxq "${link#*#}" || failed "Missing heading in $link" ;;
    esac
done <"$guide/links"

sed -n '/^optimize dispatch {$/,/^}$/p' examples/routes.hellfire >"$guide/plan"
cmp -s "$guide/dispatch.hellfire" "$guide/plan" || failed 'README plan differs from examples/routes.hellfire'
grep -Fxq './hellfire optimize examples/routes.hellfire --prove' README.md || failed 'Missing dispatch command'
grep -Fxq './hellfire optimize examples/routes.gi --prove' README.md || failed 'Missing published dispatch command'
./hellfire optimize examples/routes.hellfire --prove >"$guide/report"
sed -n '/^Pareto frontier /,/^$/p' "$guide/report" | sed '/^$/d' >"$guide/result"
cmp -s "$guide/frontier" "$guide/result" || failed 'README frontier differs from the optimizer output'
passed

cmp -s "$guide/1.hellfire" examples/add.hellfire || failed 'Guide addition differs from examples/add.hellfire'
grep -Fq '`ImpureRead`' docs/guide.md || failed 'Missing documented model diagnostic'
expect_status 2 '"code":"ImpureRead"' ./hellfire check "$guide/2.hellfire" --json

# Console blocks pair simple calls with one output line. Never evaluate Markdown as shell.
set -f
while read -r prompt tool action file arguments; do
    case "$prompt $tool $action $file" in
        '$ ./hellfire call examples/'*.hellfire|'$ ./hellfire call std/'*.hellfire) ;;
        *) failed 'Expected a Hellfire call in the guide transcript' ;;
    esac
    IFS= read -r output || failed 'Missing expected output in the guide transcript'
    equal "$output" ./hellfire call "$file" $arguments </dev/null
done <"$guide/calls"
set +f

./hellfire check std/core.hellfire --library --strict --json >"$guide/check.json"
./hellfire docs --json >"$guide/outline.json"
./hellfire docs - --json <std/core.hellfire >"$guide/stdin.json"
cmp -s "$guide/outline.json" "$guide/stdin.json" || failed 'Standard input changed the API outline'
equal "$(plutil -extract declarations raw -o - "$guide/check.json")" plutil -extract outline raw -o - "$guide/outline.json"
equal "$(plutil -extract program_id raw -o - "$guide/check.json")" plutil -extract program_id raw -o - "$guide/outline.json"
cp std/core.hellfire "$guide/copy.hellfire"
LC_ALL=tr_TR.UTF-8 ./hellfire trace "$guide/copy.hellfire" --outline --json >"$guide/copy.json"
cmp -s "$guide/outline.json" "$guide/copy.json" || failed 'Path or locale changed the API outline'
./hellfire --help | grep -Fq 'hellfire docs [FILE] [--json]' || failed 'Missing docs help'
./hellfire trace std/core.hellfire --outline >"$guide/stdlib.txt"
mkdir "$guide/std"
cp examples/add.hellfire "$guide/std/core.hellfire"
cp examples/routes.hellfire "$guide/local model.hellfire"
(
    cd "$guide"
    "$root/hellfire" docs >api.txt
    "$root/hellfire" docs --json >api.json
    cmp stdlib.txt api.txt
    cmp outline.json api.json
    for format in '' --json; do
        "$root/hellfire" docs 'local model.hellfire' $format >actual
        "$root/hellfire" trace 'local model.hellfire' --outline $format >expected
        cmp expected actual
        "$root/hellfire" docs $format std/core.hellfire >actual
        "$root/hellfire" trace std/core.hellfire --outline $format >expected
        cmp expected actual
    done
)
passed
expect_status 2 '"code":"ImpureRead"' ./hellfire docs "$guide/2.hellfire" --json
cp examples/add.hellfire "$guide/old.gi"
expect_status 2 '"code":"Arguments"' ./hellfire docs "$guide/old.gi" --json
expect_status 2 '"code":"Arguments"' ./hellfire docs examples/add.hellfire examples/grid.hellfire --json
expect_status 0 '"title":"parse_int"' ./hellfire docs examples/calculator.hellfire --std --json
expect_status 0 '"title":"rotate"' ./hellfire docs examples/robot.hellfire --with examples/cube.hellfire --json
expect_status 0 '"name":"minimum","kind":"Call"' ./hellfire trace std/core.hellfire clamp --json
grep -Fq '"name":"maximum","kind":"Call"' "$sandbox/report.json" || failed 'Missing clamp dependency'
expect_status 0 '"range":{"low":0,"high":4}' ./hellfire trace examples/routes.hellfire --outline --json
grep -Fq '"name":"route","type":"Route"' "$sandbox/report.json" || failed 'Missing step parameter domain'
expect_status 0 '"passed":1' ./hellfire verify examples/bindings.hellfire --json
expect_status 0 '"passed":1' ./hellfire verify examples/grid.hellfire --json
expect_status 0 '"status":"PASS"' ./hellfire explore examples/repaired.hellfire --json
expect_status 1 '"code":"InvariantFailed"' ./hellfire explore examples/receipts.hellfire --models examples/receipts.json --require-model reply --json
printf 'PASS     Guide examples, diagnostics, checked signatures and model fixtures\n'
