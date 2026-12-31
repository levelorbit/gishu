#!/bin/sh
set -eu

root=$(dirname "$(dirname "$(realpath "$0")")")
sandbox=$(mktemp -d "${TMPDIR:-/tmp}/hellfire-tests.XXXXXXXX")
trap 'rm -rf "$sandbox"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
suite="$sandbox/Hellfire Native"
mkdir -p "$suite/build"
cp "$root/hellfire" "$suite/checkout"
cp "$root/tools/reference.sh" "$suite/hellfire"
cp -R "$root/README.md" "$root/LICENSE" "$root/docs" "$root/editors" "$root/std" "$root/compiler" \
    "$root/runtime" "$root/engine" "$root/tools" "$root/examples" "$root/tests" "$suite"
(
    cd "$root"
    . ./tools/verified-seed.sh
    verified_seed "$suite/build/hellfirec" "${HELLFIRE_SEED:-}"
)
cd "$suite"
root=$suite
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
checks=0

failed() {
    printf 'FAIL  %s\n' "$*" >&2
    exit 1
}

passed() {
    checks=$((checks + 1))
}

equal() {
    wanted=$1
    shift
    if ! actual=$("$@"); then failed "$* exited unsuccessfully"; fi
    [ "$wanted" = "$actual" ] || failed "$* expected '$wanted', got '$actual'"
    passed
}

reject() {
    wanted=$1
    shift
    if "$@" >"$sandbox/out" 2>"$sandbox/err"; then failed "$* accepted $wanted"; fi
    if ! grep -Fq "$wanted" "$sandbox/err"; then
        cat "$sandbox/err" >&2
        failed "Expected $wanted from $*"
    fi
    [ ! -s "$sandbox/out" ] || failed "Unexpected standard output for $wanted"
    passed
}

invalid() {
    printf '%s\n' "$2" >"$sandbox/bad.hellfire"
    reject "$1" ./hellfire check "$sandbox/bad.hellfire"
}

program() {
    printf '%s\n' "$2" >"$sandbox/program.hellfire"
    equal "$1" ./hellfire run "$sandbox/program.hellfire"
}

# The checkout's reference driver must verify its own seed and keep the
# standalone compiler and the installed SDK compiler intact.
cp build/hellfirec "$sandbox/verified"
printf '%s\n' '#!/bin/sh' 'touch used-invalid-seed' 'exit 1' >build/hellfire
chmod +x build/hellfire
if HELLFIRE_SEED="$suite/build/hellfire" ./checkout reference call examples/add.hellfire add 19 23 >"$sandbox/out" 2>"$sandbox/err"; then
    failed "Reference driver accepted an invalid seed"
fi
[ ! -e used-invalid-seed ] || failed "Reference driver ran an unverified seed"
equal 42 env HELLFIRE_SEED="$sandbox/verified" ./checkout reference call examples/add.hellfire add 19 23
reject 'Refusing to overwrite the standalone compiler' ./checkout reference build examples/add.hellfire --entry add -o build/hellfire
cmp "$sandbox/verified" build/hellfirec || failed "Reference bootstrap changed the installed compiler"
[ ! -e used-invalid-seed ] || failed "Reference driver invoked the standalone compiler"
passed

LC_ALL=C ./hellfire rebuild
cmp build/hellfirec build/reference/hellfirec || failed "Reference compilers differ"
cmp build/hellfire-engine build/reference/hellfire-engine || failed "Reference engines differ"
passed
LC_ALL=C; export LC_ALL
version=$(./hellfire --version | awk '{ print $2 }')
case "$version" in
    *-unstable) ;;
    *) failed "Unstable builds must identify themselves" ;;
esac
grep -Fq "return \"$version\"" engine/common.hellfire || failed "Compiler and command versions differ"
grep -Fq "**$version**" "$suite/README.md" || failed "README and command versions differ"
passed
cat compiler/*.hellfire >"$sandbox/compiler.hellfire"
build/hellfirec - main <"$sandbox/compiler.hellfire" >"$sandbox/self.s"
./hellfire emit "$sandbox/compiler.hellfire" main >"$sandbox/public.s"
cmp "$sandbox/self.s" "$sandbox/public.s" || failed "Driver changed compiler output"
passed
./hellfire check "$sandbox/compiler.hellfire" --entry main --strict --json >"$sandbox/compiler-audit.json"
cat "$sandbox/compiler.hellfire" engine/*.hellfire >"$sandbox/tools.hellfire"
./hellfire check "$sandbox/tools.hellfire" --library --strict --json >"$sandbox/tools-audit.json"
passed

cp build/hellfirec "$sandbox/previous"
reject 'Missing or non-executable bootstrap/hellfirec' ./hellfire bootstrap
mkdir bootstrap
cp "$sandbox/previous" bootstrap/hellfirec
shasum -a 256 bootstrap/hellfirec >bootstrap/SHA256SUMS
mkdir "$sandbox/failed-digest"
printf '%s\n' '#!/bin/sh' 'cat bootstrap/SHA256SUMS' 'exit 1' >"$sandbox/failed-digest/shasum"
chmod +x "$sandbox/failed-digest/shasum"
reject 'Cannot verify bootstrap/hellfirec' env PATH="$sandbox/failed-digest:$PATH" ./hellfire bootstrap
reject 'Refusing to overwrite the bootstrap compiler' ./hellfire build examples/add.hellfire --entry add -o bootstrap/hellfirec
chmod -x bootstrap/hellfirec
reject 'Missing or non-executable bootstrap/hellfirec' ./hellfire bootstrap
chmod +x bootstrap/hellfirec
printf 'changed' >>bootstrap/hellfirec
reject 'Cannot verify bootstrap/hellfirec' ./hellfire bootstrap
cmp build/hellfirec "$sandbox/previous" || failed "Failed bootstrap damaged the installed compiler"
passed

cp compiler/hellfire.hellfire "$sandbox/source"
printf '\nfn broken() -> Int { return false }\n' >>compiler/hellfire.hellfire
if ./hellfire rebuild >"$sandbox/log" 2>&1; then failed "Installed an invalid compiler"; fi
grep -q TypeMismatch "$sandbox/log" || failed "Missing compiler error"
cmp build/hellfirec "$sandbox/previous" || failed "Invalid rebuild damaged the compiler"
mv "$sandbox/source" compiler/hellfire.hellfire
passed

cached=build/runtime-arm64-macos14
cp "$cached/values.o" "$sandbox/pristine.o"
mkdir "$sandbox/without-as"
cat >"$sandbox/without-as/xcrun" <<'SH'
#!/bin/sh
if [ "${1-}" = --find ] && [ "${2-}" = as ]; then
    printf 'Asked for the external assembler\n' >&2
    exit 1
fi
exec /usr/bin/xcrun "$@"
SH
chmod +x "$sandbox/without-as/xcrun"
limited="$sandbox/without-as:$PATH"
equal 42 env PATH="$limited" ./hellfire call examples/add.hellfire add 19 23
cp build/hellfire-asm build/hellfire-engine "$sandbox/"
env PATH="$limited" LC_ALL=de_DE.UTF-8 ./hellfire rebuild >"$sandbox/warm.log"
for tool in hellfire-asm hellfire-engine; do
    cmp "build/$tool" "$sandbox/$tool" || failed "Locale changed $tool"
    passed
done
cmp build/hellfirec "$sandbox/previous" || failed "The self-assembled compiler changed"
passed
printf 'stale' >>"$cached/values.o"
reject 'Asked for the external assembler' env PATH="$limited" ./hellfire call examples/add.hellfire add 19 23
equal 42 ./hellfire call examples/add.hellfire add 19 23
cmp "$cached/values.o" "$sandbox/pristine.o" || failed "Failed to replace a damaged runtime object"
passed
cp runtime/values.s "$sandbox/unchanged.s"
printf '\n' >>runtime/values.s
reject 'Asked for the external assembler' env PATH="$limited" ./hellfire call examples/add.hellfire add 19 23
mv "$sandbox/unchanged.s" runtime/values.s
equal 42 env PATH="$limited" ./hellfire call examples/add.hellfire add 19 23

for source in compiler/*.hellfire engine/*.hellfire examples/*.hellfire std/*.hellfire tests/*.hellfire tools/*.hellfire; do
    ./hellfire fmt --check "$source" >/dev/null || failed "Formatting changed $source"
done
passed
{
    printf '%s\n' 'fn main() -> Int { return helper_1(helper_40(1)) }'
    n=1
    while [ "$n" -le 80 ]; do
        printf 'fn helper_%s(x: Int) -> Int { return x + %s }\n' "$n" "$n"
        n=$((n + 1))
    done
} >"$sandbox/names.hellfire"
equal 42 ./hellfire run "$sandbox/names.hellfire"
equal 42 ./hellfire run "$sandbox/names.hellfire" --variant inline
equal 42 ./hellfire "$sandbox/names.hellfire" --variant inline
equal 42 ./hellfire run - <"$sandbox/names.hellfire"
./hellfire build "$sandbox/names.hellfire" >/dev/null
equal 42 "$sandbox/names"
for other in "$sandbox/old.gi" "$sandbox/no-extension" "$sandbox/wrong.hellfire.txt"; do
    cp "$sandbox/names.hellfire" "$other"
    reject "Unknown command" ./hellfire "$other"
    reject 'Expected a .hellfire source file' ./hellfire run "$other"
    reject 'Expected a .hellfire source file' ./hellfire build "$other" -o "$sandbox/rejected"
done
reject 'Expected a .hellfire source file' ./hellfire emit --with "$sandbox/old.gi" examples/add.hellfire
names=$(cat "$sandbox/names.hellfire")
invalid DuplicateName "$names
fn helper_1() -> Int { return 0 }"
invalid Shadowing "$names
fn first(helper_1: Int) -> Int { return helper_1 }"
invalid Shadowing "$names
fn last() -> Int { helper_80 = 0 return helper_80 }"
invalid UnknownType "$names
fn miss(v: Unknown) -> Int { return 0 }"
invalid ExpectedDeclaration 'host fn extension() -> Int fn main() -> Int {return extension()}'
invalid TypeMismatch 'fn main() -> Bool {return true or 5}'
invalid UnknownName 'fn main() -> Int {if false {return missing} return 0}'
program true 'fn main() -> Bool {return true or (1 / 0 == 1)}'
program false 'fn main() -> Bool {return false and ((-9223372036854775807 - 1) / -1 == 0)}'
program -9223372036854775808 'fn main() -> Int {return (-4611686018427387904) * 2}'
program 42 'fn main() -> Int {while false {return 1 / 0} if -5 % 3 == -2 {return (1 + 5) * 7} else {return 0}}'
printf '%s\n' 'fn answer() -> Int {return (1 + 5) * 7}' >"$sandbox/constant.hellfire"
./hellfire build "$sandbox/constant.hellfire" --profile bare --entry answer --format flat -o "$sandbox/answer.bin"
equal 8 stat -f '%z' "$sandbox/answer.bin"
equal 42 ./hellfire call "$sandbox/constant.hellfire" answer
printf '%s\n' 'fn main() -> Int {return 0 * (5 / 0)}' >"$sandbox/fault.hellfire"
reject DivideByZero ./hellfire run "$sandbox/fault.hellfire"
printf '%s\n' 'fn main() -> Int {return (-9223372036854775807 - 1) % -1}' >"$sandbox/fault.hellfire"
reject Overflow ./hellfire run "$sandbox/fault.hellfire"
printf '%s\n' 'fn main() -> Bool {return (5 / 0 == 2) and false}' >"$sandbox/fault.hellfire"
reject DivideByZero ./hellfire run "$sandbox/fault.hellfire"

equal 5 ./hellfire call examples/add.hellfire add 2 3
equal -9223372036854775808 ./hellfire call examples/add.hellfire add -9223372036854775808 0
reject Overflow ./hellfire call examples/add.hellfire add 9223372036854775807 1
reject Arity ./hellfire call examples/add.hellfire add 4
reject 'Expected Int' ./hellfire call examples/add.hellfire add 3 2x
reject MissingEntry ./hellfire run examples/add.hellfire
./hellfire emit examples/add.hellfire >"$sandbox/add.s"
grep -q '^adds x0, x0, x1$' "$sandbox/add.s" || failed "Lost direct register addition"
if grep -Eq '_main|\[sp|_gi_(retain|drop|empty)' "$sandbox/add.s"; then failed "Unexpected runtime in add"; fi
passed

./hellfire build --std examples/calculator.hellfire -o "$sandbox/my calculator"
calc="$sandbox/my calculator"
equal 42 "$calc" '6 * 7'
equal -2 "$calc" '-7 / 3'
equal -1 "$calc" '-7 % 3'
equal 7 "$calc" '12 - 5'
equal -9223372036854775808 "$calc" '-9223372036854775808 + 0'
reject Overflow "$calc" '-9223372036854775808 / -1'
reject Overflow "$calc" '-9223372036854775808 % -1'
reject Overflow "$calc" '3037000500 * 3037000500'
reject Overflow "$calc" '-9223372036854775808 - 1'
reject DivideByZero "$calc" '4 / 0'
reject 'Expected Int' "$calc" 'abc + 1'
equal 'Average 20' ./hellfire run --std examples/readings.hellfire
equal 'Average 20' ./hellfire run --with std/core.hellfire examples/readings.hellfire
reject UnknownFunction ./hellfire check examples/readings.hellfire
reject 'overwrite the source' ./hellfire build examples/readings.hellfire -o examples/readings.hellfire
reject 'already exists' ./hellfire build examples/readings.hellfire -o "$sandbox/self.s"
printf 'fn main() -> Int {return mystery()}\n' >"$sandbox/no.hellfire"
reject UnknownFunction ./hellfire build "$sandbox/no.hellfire" -o "$calc"
equal 5 "$calc" '2 + 3'
printf 'fn main() -> Int {return 1}\n' >"$sandbox/program.hellfire"
printf 'fn oops() -> Text {\n    return 32\n}\n' >"$sandbox/broken library.hellfire"
reject 'broken library.hellfire:2:12' ./hellfire check --with std/core.hellfire --with "$sandbox/broken library.hellfire" "$sandbox/program.hellfire"
reject 'broken library.hellfire:2:12' ./hellfire check "$sandbox/program.hellfire" --std --with "$sandbox/broken library.hellfire" --strict
reject 'broken library.hellfire:2:12' ./hellfire check --std --with "$sandbox/broken library.hellfire" - <"$sandbox/program.hellfire"
if ./hellfire check --std --with "$sandbox/broken library.hellfire" "$sandbox/program.hellfire" --json >"$sandbox/locations.json"; then
    failed 'Expected an invalid shared definition to fail'
fi
equal "$sandbox/broken library.hellfire:2:12" plutil -extract location raw -o - "$sandbox/locations.json"

program 720 'fn main() -> Int { return factorial(6) }
fn factorial(n: Int) -> Int { if n <= 1 {return 1} return n * factorial(n - 1) }'
program 23 'fn main() -> Int { var total = 0 var n = 1 while n <= 5 { n2 = n * 2 if n != 3 { set total = total + n2 } else { set total = total - 1 } set n = n + 1 } return total }'
program true 'fn main() -> Bool { return true or 1 / 0 == 0 }'
program false 'fn main() -> Bool { return false and 1 / 0 == 0 }'
program 1 'fn main() -> Int { return 1 + 6 / 3 - 2 * 1 }'
program 0 'fn main() -> Int { xs: List<List<Int>> = [[1]] ys = append(xs, []) return len(ys[1]) }'
program 0 'fn main() -> Int { var xs: List<List<Int>> = [[1]] set xs = put(xs, 0, []) return len(xs[0]) }'
program 0 'fn main() -> Int { xs: List<Int> = ([[], [1]])[0] return len(xs) }'
program 1 'fn main() -> Int { xs: List<Int> = [[1], [2]][0] return xs[0] }'
program 2 'fn f(x: List<Int>) -> Int { return x[0] } fn main() -> Int { return f([[1], [2]][1]) }'
program true 'fn main() -> Bool { xs: List<Int> = [] return [] == xs and xs == [] }'
program true 'record Box { items: List<Text> }
fn main() -> Bool { var xs = ["a"] snapshot = Box(xs) set xs = append(xs, xs[0]) set xs = put(xs, 0, "b") return snapshot == Box(["a"]) and xs == ["b", "a"] }'
program true 'record Node { value: Int, children: List<Node> }
fn main() -> Bool { var a = Node(1, []) var b = Node(1, []) var i = 0 while i < 200 { set a = Node(i, [a, a]) set b = Node(i, [b, b]) set i = i + 1 } return a == b }'
program 'hi42ok' 'fn many(a:Int,b:Int,c:Int,d:Int,e:Int,f:Int,g:Int,h:Int,i:Text,j:Int,k:Text)->Text{return i + text(j) + k}
fn main()->Text{return many(1,2,3,4,5,6,7,8,"hi",42,"ok")}'
program 'https://example.org/*data*/#' 'fn main()->Text {return "https://example.org/*data*/#"}'
program 'café' 'fn main()->Text {return slice("猫café",3,8)}'
program 2 'fn main()->Int {return len("猫🌍")}'
program 'aaaa' 'fn main()->Text { var a="a" set a=a+a set a=a+a return a }'
printf '%s\n' 'fn main(value: Text) -> Text {return join(split(value, "🍎"), "|")}' >"$sandbox/fruit.hellfire"
equal '|猫|✓|' ./hellfire run --std "$sandbox/fruit.hellfire" '🍎猫🍎✓🍎'
printf '%s\n' 'fn main(value: Text) -> Text {return value}' >"$sandbox/echo.hellfire"
./hellfire build "$sandbox/echo.hellfire" -o "$sandbox/echo"
printf 'a\0b🌏' >"$sandbox/binary"
printf 'a\0b🌏\n' >"$sandbox/want"
"$sandbox/echo" - <"$sandbox/binary" >"$sandbox/got"
cmp "$sandbox/want" "$sandbox/got" || failed "Embedded NUL or Unicode changed"
passed
printf '\300\200' >"$sandbox/binary"
reject InvalidUtf8 "$sandbox/echo" - <"$sandbox/binary"

invalid CommentsUnsupported 'fn main() -> Int { return 1 } // prose'
invalid CommentsUnsupported '/* prose */ fn main() -> Int { return 1 }'
invalid UnexpectedCharacter '# prose'
invalid UnexpectedCharacter 'fn main()->Int {return 1;}'
invalid InvalidEscape 'fn main() -> Text {return "\q"}'
invalid IntegerOutOfRange 'fn main() -> Int {return 9223372036854775808}'
invalid UnknownType 'fn main(x: Ghost) -> Int { return 1 }'
invalid DuplicateName 'fn x()->Int{return 1} fn x()->Int{return 2}'
invalid Shadowing 'fn main()->Int{a=1 a=2 return a}'
invalid ReservedName 'fn main()->Int{ state=3 return state }'
invalid ReservedName 'record Count { n:Int } fn read(state:Count)->Int{return state.n}'
reject ReservedName ./hellfire fmt "$sandbox/bad.hellfire" --stdout
invalid TypeMismatch 'fn main()->Int{return true}'
invalid TypeMismatch 'fn main()->Int{ xs=[1,"a"] return len(xs) }'
invalid TypeMismatch 'fn main()->Int{ if 1 { return 2 } return 3 }'
invalid TypeMismatch 'fn main()->Bool{return false and 2}'
invalid MissingReturn 'fn main()->Int{ if true {return 0} }'
invalid ImmutableBinding 'fn main()->Int{a=1 set a=2 return a}'
invalid UnknownElementType 'fn main()->Int{xs=[] return 0}'
invalid UnknownName 'fn main()->Int{ if true {a=2} return a}'
invalid UnknownField 'record Pair { x:Int } fn main()->Int{return Pair(1).y}'
invalid ChainedComparison 'fn main()->Bool{return 0 < 1 < 2}'
invalid Unreachable 'fn main()->Int{return 1 return 2}'
invalid Arity 'fn main()->Int {return len(1,2)}'
invalid '2:8' "$(printf 'fn main()->Int{\342\200\250return missing}')"
invalid '2:8' "$(printf 'fn main()->Int{\r\nreturn missing}')"

printf '%s\n' 'fn main()->Int{return [1][3]}' >"$sandbox/program.hellfire"
reject Bounds ./hellfire run "$sandbox/program.hellfire"
printf '%s\n' 'fn main()->Text{return slice("猫",0,1)}' >"$sandbox/program.hellfire"
reject Utf8Boundary ./hellfire run "$sandbox/program.hellfire"
printf '%s\n' 'fn die(message:Text)->Int{fail(message)} fn main()->Int{return put([1], -1, die("SECOND"))[0]}' >"$sandbox/program.hellfire"
reject SECOND ./hellfire run "$sandbox/program.hellfire"
printf '%s\n' 'fn main()->Int{return main()}' >"$sandbox/program.hellfire"
reject StackLimit ./hellfire run "$sandbox/program.hellfire"
. "$root/tests/plans.sh"
. "$root/tests/spec.sh"
expect_status 0 '"mode":"solution"' ./hellfire examples/routes.hellfire --json
expect_status 2 '"code":"Arguments"' ./hellfire check "$sandbox/old.gi" --json
expect_status 2 '"code":"Arguments"' ./hellfire check examples/add.hellfire --with "$sandbox/old.gi" --json
expect_status 2 '"code":"Arguments"' ./hellfire compare "$sandbox/names.hellfire" "$sandbox/old.gi" --json
. "$root/tests/docs.sh"
. "$root/tests/backend.sh"
. "$root/tests/memory.sh"
. "$root/tests/experiments.sh"
. "$root/tests/storage.sh"
. "$root/tests/builders.sh"
. "$root/tests/transfer.sh"
. "$root/tests/unicode.sh"
. "$root/tests/workloads.sh"
. "$root/tests/filter.sh"
. "$root/tests/lowering.sh"
. "$root/tests/arithmetic.sh"
. "$root/tests/counters.sh"
. "$root/tests/reductions.sh"
. "$root/tests/tables.sh"
. "$root/tests/size.sh"
. "$root/tests/portable.sh"
. "$root/tests/influence.sh"
. "$root/tests/explore_native.sh"
. "$root/tests/specialize.sh"
. "$root/tests/specialization.sh"
. "$root/tests/layout.sh"
. "$root/tests/probe.sh"
. "$root/tests/lsp.sh"
printf 'PASS     %s native checks\n' "$checks"
