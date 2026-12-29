#!/bin/sh
set -eu

root=$(dirname "$(dirname "$(realpath "$0")")")
sandbox=$(mktemp -d "${TMPDIR:-/tmp}/hellfire-tests.XXXXXXXX")
trap 'rm -rf "$sandbox"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
suite="$sandbox/Hellfire Native"
mkdir -p "$suite/build"
cp -R "$root/hellfire" "$root/std" "$root/compiler" "$root/runtime" "$root/tools" "$root/examples" "$suite"
if [ ! -x "$root/build/hellfirec" ]; then "$root/hellfire" bootstrap; fi
cp "$root/build/hellfirec" "$suite/build"
cd "$suite"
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
    printf '%s\n' "$2" >"$sandbox/bad.gi"
    reject "$1" ./hellfire check "$sandbox/bad.gi"
}

program() {
    printf '%s\n' "$2" >"$sandbox/program.gi"
    equal "$1" ./hellfire run "$sandbox/program.gi"
}

./hellfire rebuild
passed
build/hellfirec - main <compiler/hellfire.gi >"$sandbox/self.s"
./hellfire emit compiler/hellfire.gi main >"$sandbox/public.s"
cmp "$sandbox/self.s" "$sandbox/public.s" || failed "Driver changed compiler output"
passed
cp build/hellfirec "$sandbox/previous"
cp compiler/hellfire.gi "$sandbox/source"
printf '\nfn broken() -> Int { return false }\n' >>compiler/hellfire.gi
if ./hellfire rebuild >"$sandbox/log" 2>&1; then failed "Installed an invalid compiler"; fi
grep -q TypeMismatch "$sandbox/log" || failed "Missing compiler error"
cmp build/hellfirec "$sandbox/previous" || failed "Invalid rebuild damaged the compiler"
mv "$sandbox/source" compiler/hellfire.gi
passed

equal 5 ./hellfire call examples/add.gi add 2 3
equal -9223372036854775808 ./hellfire call examples/add.gi add -9223372036854775808 0
reject Overflow ./hellfire call examples/add.gi add 9223372036854775807 1
reject Arity ./hellfire call examples/add.gi add 4
reject 'Expected Int' ./hellfire call examples/add.gi add 3 2x
reject MissingEntry ./hellfire run examples/add.gi
./hellfire emit examples/add.gi >"$sandbox/add.s"
grep -q '^adds x0, x0, x1$' "$sandbox/add.s" || failed "Lost direct register addition"
if grep -Eq '_main|\[sp|_gi_(retain|drop|empty)' "$sandbox/add.s"; then failed "Unexpected runtime in add"; fi
passed

./hellfire build --std examples/calculator.gi -o "$sandbox/my calculator"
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
equal 'Average 20' ./hellfire run --std examples/readings.gi
equal 'Average 20' ./hellfire run --with std/core.gi examples/readings.gi
reject UnknownFunction ./hellfire check examples/readings.gi
reject 'overwrite the source' ./hellfire build examples/readings.gi -o examples/readings.gi
reject 'already exists' ./hellfire build examples/readings.gi -o "$sandbox/self.s"
printf 'fn main() -> Int {return mystery()}\n' >"$sandbox/no.gi"
reject UnknownFunction ./hellfire build "$sandbox/no.gi" -o "$calc"
equal 5 "$calc" '2 + 3'
printf 'fn main() -> Int {return 1}\n' >"$sandbox/program.gi"
printf 'fn oops() -> Text {\n    return 32\n}\n' >"$sandbox/broken library.gi"
reject 'broken library.gi:2:12' ./hellfire check --with std/core.gi --with "$sandbox/broken library.gi" "$sandbox/program.gi"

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
printf '%s\n' 'fn main(value: Text) -> Text {return join(split(value, "🍎"), "|")}' >"$sandbox/fruit.gi"
equal '|猫|✓|' ./hellfire run --std "$sandbox/fruit.gi" '🍎猫🍎✓🍎'
printf '%s\n' 'fn main(value: Text) -> Text {return value}' >"$sandbox/echo.gi"
./hellfire build "$sandbox/echo.gi" -o "$sandbox/echo"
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

printf '%s\n' 'fn main()->Int{return [1][3]}' >"$sandbox/program.gi"
reject Bounds ./hellfire run "$sandbox/program.gi"
printf '%s\n' 'fn main()->Text{return slice("猫",0,1)}' >"$sandbox/program.gi"
reject Utf8Boundary ./hellfire run "$sandbox/program.gi"
printf '%s\n' 'fn die(message:Text)->Int{fail(message)} fn main()->Int{return put([1], -1, die("SECOND"))[0]}' >"$sandbox/program.gi"
reject SECOND ./hellfire run "$sandbox/program.gi"
printf '%s\n' 'fn main()->Int{return main()}' >"$sandbox/program.gi"
reject StackLimit ./hellfire run "$sandbox/program.gi"
. "$root/tests/plans.sh"
printf 'PASS     %s native checks\n' "$checks"
