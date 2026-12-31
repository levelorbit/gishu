#!/bin/sh
set -eu

root=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
cli=${1:-"$root/hellfire"}
case "$cli" in
    /*) ;;
    *) cli="$PWD/$cli" ;;
esac
box=$(mktemp -d "${TMPDIR:-/tmp}/hellfire-run.XXXXXXXX")
trap 'rm -rf "$box"' EXIT
cd "$box"
export TMPDIR="$PWD/private runs"
mkdir "$TMPDIR"
printf 'pre-existing\n' >original
cp original "$TMPDIR/resident"

failed() {
    cat out err >&2
    printf 'FAIL  %s\n' "$*" >&2
    exit 1
}

check_run() {
    expected=$1
    shift
    status=0
    "$@" >out 2>err || status=$?
    [ "$status" = "$expected" ] || failed "Expected exit $expected from $*, got $status"
    [ "$(find "$TMPDIR" -mindepth 1)" = "$TMPDIR/resident" ] || failed "Leaked temporary files after $*"
    cmp original "$TMPDIR/resident" || failed "Touched an unrelated file after $*"
}

json() {
    code=$1
    shift
    check_run "$code" "$cli" "$@" --json
    [ ! -s err ] || failed "Unexpected standard error from $*"
}

has() {
    grep -Fq -- "$1" out || failed "Expected $1 in standard output"
}

cat >app.hellfire <<'GI'
host fn os_read(path: Text) -> Text
fn main(left: Text, right: Text) -> Text { return left + "|" + right }
fn identity(n: Int) -> Int { return n }
fn invert(b: Bool) -> Bool { return not b }
fn label(s: Text, n: Int) -> Text { return s + text(n) }
fn divide(n: Int) -> Int { return 100 / n }
fn decode(s: Text) -> Int fails(BadValue) { fail(BadValue, s) }
fn wrapper(s: Text) -> Int fails(BadValue) { return decode(s) }
fn mixed(untyped: Bool) -> Int {
    if untyped { fail("BadValue  untyped") }
    return decode("typed")
}
fn read_stdin() -> Text uses(filesystem) fails(FileError) { return os_read("-") }
fn read_file(path: Text) -> Text uses(filesystem) fails(FileError) { return os_read(path) }
fn fake(path: Text) -> Text fails(FileError) { fail(FileError, path) }
GI

printf 'a\000"\\café\n' >input
printf '\377' >invalid
check_run 0 "$cli" run app.hellfire - 'two words' <input
{ cat input; printf '|two words\n'; } >expected
cmp expected out && [ ! -s err ] || failed 'Plain run changed standard streams'
json 0 run app.hellfire - - <input
has '"status":"PASS","program_id":"sha256:'
has '"function":"main","arguments":["a\u0000\"\\café\n",""],"result":"a\u0000\"\\café\n|"}'
json 0 call app.hellfire read_stdin <input
has '"arguments":[],"result":"a\u0000\"\\café\n"}'
json 0 call app.hellfire identity -9223372036854775808
has '"arguments":[-9223372036854775808],"result":-9223372036854775808}'
json 0 call app.hellfire identity 0004
has '"arguments":[4],"result":4}'
json 0 call app.hellfire invert true
has '"arguments":[true],"result":false}'

json 2 run app.hellfire too-few
has '"code":"Arity"'
json 2 call app.hellfire identity 9223372036854775808
has '"code":"InvalidArgument"'
json 2 call app.hellfire invert TRUE
has '"code":"InvalidArgument"'
json 2 call app.hellfire label - invalid <invalid
has '"code":"InvalidArgument"'
json 2 run app.hellfire - valid <invalid
has '"code":"FileError"'

check_run 1 "$cli" call app.hellfire wrapper detail
printf 'BadValue  detail\n' >expected
cmp expected err && [ ! -s out ] || failed 'Plain failure changed standard streams'
json 1 call app.hellfire wrapper detail
has '"status":"FAIL"'
has '"category":"Execution","code":"BadValue"'
has '"path":["wrapper","decode"]'
json 1 call app.hellfire mixed true
has '"code":"FunctionFailed"'
if grep -Fq '"path":' out; then failed 'Attributed an untyped failure to a typed call'; fi
json 1 call app.hellfire divide 0
has '"code":"DivideByZero"'
json 1 call app.hellfire read_stdin <invalid
has '"code":"FileError"'
has '"path":["read_stdin","os_read"]'
for path in invalid . missing; do
    json 1 call app.hellfire read_file "$path"
    has '"code":"FileError"'
    has '"path":["read_file","os_read"]'
done
json 1 call --provide os_read=fake app.hellfire read_stdin <input
has '"code":"FileError"'
has '"path":["read_stdin","fake"]'

# The executable exceeds this limit. Even a failed write must release all four paths.
check_run 2 /bin/sh -c 'trap "" XFSZ; ulimit -f 1 && exec "$@"' sh "$cli" run app.hellfire - valid --json <input
has '"code":"FileError"'
printf 'PASS     Native run and call streams, JSON, typed failures and cleanup\n'
