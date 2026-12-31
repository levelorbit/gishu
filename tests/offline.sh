#!/bin/sh
# Copy just the executable to an empty working directory. Every Hellfire
# invocation gets an empty tool search path, including the compiler rebuild.
set -eu
root=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
cli=${1:-"$root/build/hellfire"}
case "$cli" in /*) ;; *) cli="$PWD/$cli" ;; esac
scratch=$(mktemp -d "${TMPDIR:-/tmp}/hellfire-offline.XXXXXXXX")
trap 'rm -rf "$scratch"' EXIT
cp "$cli" "$scratch/hellfire"
cd "$scratch"
mkdir empty
offline() {
    env -i HOME="$scratch" TMPDIR="$scratch" PATH="$scratch/empty" "$@"
}
failure() {
    expected=$1
    shift
    result=0
    offline ./hellfire "$@" --json >out 2>err || result=$?
    if [ "$result" -eq 0 ] || [ -s err ] || ! grep -Fq "$expected" out; then
        cat out err >&2
        echo "Unexpected status $result or diagnostic for $*" >&2
        exit 1
    fi
}
header=$(offline ./hellfire --version)
printf '%s\n' "$header"
offline ./hellfire --help >out
grep -Fq 'hellfire bench FILE --scenario NAME' out
offline ./hellfire bench "$root/examples/guarded.hellfire" --scenario exact_limit --json >out
grep -Fq '"samples":1000' out
case "${header##* }" in
    macos-arm64)
        grep -Fq '"os":"macOS ' out
        grep -Fq '"flags":"simulate, arm64, dead_strip,' out ;;
    linux-x64)
        grep -Fq '"os":"Linux ' out
        grep -Fq '"flags":"simulate, linux-x64,' out ;;
    *) exit 1 ;;
esac
printf 'fn main(a: Int, b: Int) -> Int pure { return a + b }\n' >app.hellfire
offline ./hellfire build app.hellfire -o 'my app'
test "$(offline './my app' 20 22)" = 42
test "$(offline ./hellfire run app.hellfire 21 21)" = 42
test "$(offline ./hellfire call app.hellfire main 18 24)" = 42
test "$(offline ./hellfire run "$root/tests/integer_paths.hellfire")" = 28334867789
for pair in '0 -1' '0 2' '1 -9223372036854775808' '1 3' '2 -1' '2 9223372036854775807'; do
    failure Bounds call "$root/tests/integer_paths.hellfire" read_item "${pair% *}" "${pair#* }" ab
done
failure Bounds call "$root/tests/integer_paths.hellfire" read_item 2 1 x
# A typed failure with no detail and a runtime trap can display the same text.
integers="$root/tests/integer_paths.hellfire"
failure Bounds call "$integers" edit_item -1
failure Bounds call "$integers" edit_item 34
failure '"path":["bounds_or_fault","typed_bounds"]' call "$integers" bounds_or_fault 0
failure Bounds call "$integers" bounds_or_fault 1
if grep -Fq '"path":' out; then echo 'Assigned a typed path to a runtime trap' >&2; exit 1; fi
failure '"low":0,"high":0' probe "$integers" bounds_or_fault --arg index=0..1
grep -Fq '"low":1,"high":1,"code":"Bounds","message":"Bounds","site":null}' out
failure Bounds probe "$integers" bounds_or_fault --arg index=1..2 --save-failure bounds.gtrace
offline ./hellfire replay bounds.gtrace --json >out
grep -Fq '"match":true' out
if grep -Fq '"path":' out; then echo 'Assigned a typed path to a replayed trap' >&2; exit 1; fi
if [ "${header##* }" = linux-x64 ]; then
    # Missing ICU is a runtime fault even when another branch declares the same name.
    cat >unicode.hellfire <<'GI'
fn named() -> Text fails(UnicodeError) {
    fail(UnicodeError, "deliberate")
}

fn main(x: Text) -> Text fails(UnicodeError) {
    if x == "stop" { return named() }
    return text_upper(x)
}
GI
    failure '"path":["main","named"]' run unicode.hellfire stop
    if offline ./hellfire run unicode.hellfire é >out 2>err; then
        test "$(cat out)" = É
        test ! -s err
    else
        failure '"code":"UnicodeError"' run unicode.hellfire é
        grep -Fq 'Install the system ICU runtime' out
        if grep -Fq '"path":' out; then echo 'Assigned a typed path to missing ICU' >&2; exit 1; fi
    fi
fi
offline ./hellfire docs --json >api
grep -Fq '"title":"parse_int"' api
failure 'primary source file' docs --with missing.hellfire
failure 'primary source file' docs --std
failure 'Unknown option --library for docs.' docs app.hellfire --library
failure 'Unknown option --library for trace.' trace app.hellfire --outline --library
offline ./hellfire docs "$root/examples/robot.hellfire" --with "$root/examples/cube.hellfire" --json >out
grep -Fq '"title":"rotate"' out
offline ./hellfire build --std "$root/examples/calculator.hellfire" -o calculator
test "$(offline ./calculator '6 * 7')" = 42
cp "$root/examples/calculator.hellfire" prior.hellfire
offline ./hellfire check --std "$root/examples/calculator.hellfire" --against prior.hellfire --no-new-hosts --json >out
grep -Fq '"introduced":0' out
offline ./hellfire build --std "$root/examples/calculator.hellfire" --against prior.hellfire --no-new-hosts --max-growth 0 -o calculator2
cmp calculator calculator2
printf 'fn main() -> Int { return 7 }\n' >current.hellfire
printf 'fn main() -> Text { return "é🐙" }\n' >prior.hellfire
printf 'fn adjust(n: Int) -> Int { return main() }\n' >shared.hellfire
for operation in check size; do
    failure TypeMismatch "$operation" --std --with shared.hellfire current.hellfire --against prior.hellfire
    grep -Fq '"location":"shared.hellfire:1:35"' out
done
failure 'independent sources' size - --against - <app.hellfire
offline ./hellfire check "$root/examples/effects.hellfire" --strict --json >out
grep -Fq '"path":["main","require_month"]' out
offline ./hellfire docs "$root/examples/effects.hellfire" --json >out
grep -Fq '"path":["main","require_month"]' out
failure InvalidMonth probe "$root/examples/effects.hellfire" main --arg value=11..14 --save-failure month.gtrace
grep -Fq '"low":13,"high":14' out
grep -Fq '"path":["main","require_month"],"path_kind":"static"' out
offline ./hellfire replay month.gtrace --json >out
grep -Fq '"match":true' out
grep -Fq '"path":["main","require_month"],"path_kind":"static"' out
failure DivideByZero probe --std "$root/examples/calculator.hellfire" main --arg 'expression=6 / 0' --save-failure calc.gtrace
offline ./hellfire replay --std calc.gtrace --source "$root/examples/calculator.hellfire" --json >out
grep -Fq '"match":true' out
failure ProgramMismatch replay calc.gtrace --source "$root/examples/calculator.hellfire"
failure UnsupportedHistory replay calc.gtrace --at 0
sed 's/DivideByZero/Bounds/' calc.gtrace >drift.gtrace
failure ReplayMismatch replay drift.gtrace
offline ./hellfire probe "$root/examples/effects.hellfire" main --arg value=1..2 --json >out
grep -Fq '"complete":true' out
offline ./hellfire simulate "$root/examples/swap.hellfire" --call 'swap()' --json >out
grep -Fq '"outputs":[1]' out
offline ./hellfire simulate "$root/examples/swap.hellfire" --call 'swap()' --backend bytecode --json >out
grep -Fq '"outputs":[1]' out
printf 'fn invalid() -> Int { return false }\n' >wrong.hellfire
failure TypeMismatch build wrong.hellfire --entry invalid -o 'my app'
test "$(offline './my app' 20 22)" = 42
printf 'keep me\n' >notes
failure OutputConflict build app.hellfire -o notes
test "$(cat notes)" = 'keep me'
failure OutputConflict build app.hellfire -o hellfire
failure OutputConflict build app.hellfire -o app.hellfire
# Both Unix targets default to the same executable and object names.
offline ./hellfire build app.hellfire --target macos-arm64
cp app old-app
failure OutputConflict build app.hellfire --target linux-x64
failure OutputConflict build app.hellfire --target windows-x64 -o app
cmp app old-app
offline ./hellfire build app.hellfire --target linux-x64 --library
cp app.o old-object
failure OutputConflict build app.hellfire --target macos-arm64 --library
cmp app.o old-object
offline ./hellfire build app.hellfire --target windows-x64
cp app.exe old-windows
failure OutputConflict build app.hellfire --target linux-x64 -o app.exe
cmp app.exe old-windows
cp app.hellfire alias.hellfire
ln alias.hellfire tied
failure OutputConflict build alias.hellfire -o tied
printf 'fn helper() -> Int { return 7 }\n' >library.hellfire
failure OutputConflict build app.hellfire --with library.hellfire -o library.hellfire
failure UnsupportedTarget build app.hellfire --target other
failure Arguments build app.hellfire --provide os_now=fake
failure Arguments run app.hellfire --target windows-x64
offline ./hellfire rebuild --root "$root" -o first
offline ./first rebuild --root "$root" -o second
offline ./second rebuild --root "$root" -o third
cmp hellfire first
cmp first second
cmp second third
offline ./third build app.hellfire -o rebuilt
cmp 'my app' rebuilt
test "$(offline ./rebuilt 19 23)" = 42
for target in macos-arm64 linux-x64 windows-x64; do
    offline ./hellfire rebuild --root "$root" --target "$target" -o "$target" --json
    offline ./third rebuild --root "$root" --target "$target" -o "again-$target"
    cmp "$target" "again-$target"
done
cp -R "$root/compiler" "$root/engine" "$root/runtime" "$root/std" .
mkdir tools
cp "$root/tools/compiler.sources" tools
# Use the same compiler tests as the SDK comparison. Only the scratch
# checkout gets a test entry, leaving the ordinary CLI for worker processes.
sed 's/^fn gs_tool(/fn gs_original_tool(/' "$root/engine/standalone.hellfire" >engine/standalone.hellfire
cat "$root/tests/embedded.hellfire" "$root"/tests/simulation/*.hellfire "$root"/tests/simulation/*/observe.hellfire >>engine/standalone.hellfire
while read -r entry file; do
    cat "$root/$file"
done <"$root/tests/unit.sources" >>engine/standalone.hellfire
{
    echo 'fn qa_units() -> Int {'
    echo '    indexed = qa_embedded_index()'
    while read -r entry file; do
        printf '    ran_%s = os_print(1, %s() + "\\n")\n' "$entry" "$entry"
    done <"$root/tests/unit.sources"
    printf '%s\n' '    return os_print(1, "PASS  Compiler unit tests\n")'
    echo '}'
} >>engine/standalone.hellfire
offline ./third rebuild -o units
(cd "$root" && offline "$scratch/units" @tests "$scratch/hellfire" "$scratch")
cp "$root/engine/standalone.hellfire" engine/
# Force an unowned path in a private compiler. A cleanup error must be the
# only JSON response, even after the measurements have completed.
sed 's/os_remove(paths\[i\])/os_remove(paths[i] + ".missing")/' "$root/engine/standalone_trials.hellfire" >engine/standalone_trials.hellfire
offline ./third rebuild -o rejected
status=0
offline ./rejected optimize app.hellfire --inputs 1,2 --json >out 2>err || status=$?
test "$status" -eq 2 && test ! -s err || { cat out err >&2; exit 1; }
test "$(wc -l <out)" -eq 1
grep -Fq '"code":"FileError"' out
grep -Fq 'Cannot remove private trial files' out
cp "$root/engine/standalone_trials.hellfire" engine/
printf '\n' >>runtime/x64.c
failure RuntimeMismatch rebuild -o first
cmp hellfire first
cp "$root/runtime/x64.c" runtime/x64.c
printf '\nfn bad_rebuild() -> Int { return false }\n' >>compiler/hellfire.hellfire
failure TypeMismatch rebuild -o first
cmp hellfire first
printf 'PASS  Offline CLI, application, diagnostics, docs, simulation, protected output and reproducible self-builds\n'
