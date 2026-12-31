#!/bin/sh
set -eu

root=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
cli=${1:-"$root/hellfire"}
case "$cli" in
    /*) ;;
    *) cli="$PWD/$cli" ;;
esac
box=$(mktemp -d "${TMPDIR:-/tmp}/hellfire-providers.XXXXXXXX")
trap 'rm -rf "$box"' EXIT
cd "$box"

failed() {
    printf 'FAIL  %s\n' "$*" >&2
    exit 1
}

equal() {
    expected=$1
    shift
    actual=$("$@") || failed "Command failed: $*"
    [ "$actual" = "$expected" ] || failed "Expected '$expected' from $*, got '$actual'"
}

reject() {
    expected=$1
    shift
    if "$@" >out 2>err; then failed "Accepted $*"; fi
    grep -Fq -- "$expected" out err || { cat out err >&2; failed "Expected '$expected' from $*"; }
}

example=$root/examples/providers.hellfire
with_fakes() {
    action=$1
    shift
    "$cli" "$action" --with "$root/examples/provider_fakes.hellfire" "$@"
}

printf 'real file\n' >original
cp original notes
for pass in 1 2; do
    equal 'kept original' with_fakes run --provide os_now=fixed_clock --provide os_read=stored --provide os_save=decline "$example" notes
    cmp original notes || failed 'Test providers changed a real file'
done
equal 42 with_fakes call --provide os_now=fixed_clock "$example" stamp
reject 'main -> os_save' with_fakes run --provide os_now=fixed_clock --provide os_read=stored "$example" notes
cmp original notes || failed 'An omitted provider fell back to a real write'
reject 'main -> stamp -> os_now' with_fakes run --provide os_save=decline --provide os_read=stored "$example" notes
if with_fakes run --json --provide os_save=decline --provide os_read=stored "$example" notes >out 2>err; then
    failed 'Ran a test with an unbound clock'
fi
grep -Fq '"code":"MissingProvider"' out && grep -Fq '"path":["main","stamp","os_now"]' out && [ ! -s err ] ||
    { cat out err >&2; failed 'Missing provider path in JSON'; }
reject DuplicateProvider with_fakes call --provide os_now=fixed_clock --provide os_now=fixed_clock "$example" stamp
reject InvalidProvider with_fakes call --provide os_now "$example" stamp
reject InvalidProvider with_fakes call --provide stamp=fixed_clock "$example" stamp
reject InvalidProvider with_fakes call --provide os_now=missing "$example" stamp
reject ProviderSignature with_fakes call --provide os_now=stored "$example" stamp
reject ProviderSignature with_fakes call --provide os_now=os_now "$example" stamp
reject --provide with_fakes build --provide os_now=fixed_clock "$example" -o deployed
[ ! -e deployed ] || failed 'Built a deployable program with a test provider'

cat >clock.hellfire <<'GI'
host fn os_now() -> Int
record Reading { os_now: Int }
fn indirect() -> Int { return os_now() }
fn hidden() -> Int { return indirect() }
fn repeated(n: Int) -> Int { if n == 0 { return 0 } return indirect() + repeated(n - 1) }
fn other_failure() -> Int { fail(OtherError, "clock failed") }
fn untyped() -> Int { fail("ClockError  not typed") }
fn main() -> Text { return "os_now() = " + text(Reading(indirect()).os_now) }
fn count(n: Int) -> Int {
    var values: List<Int> = []
    var i = 0
    while i < n {
        set values = append(values, i)
        set i = i + 1
    }
    return len(values)
}
GI
printf 'fn answer() -> Int pure { return 73 }\n' >test_clock.hellfire
equal 'os_now() = 73' "$cli" run --with test_clock.hellfire --provide os_now=answer clock.hellfire
equal 'os_now() = 73' "$cli" run --variant series --with test_clock.hellfire --provide os_now=answer clock.hellfire
equal 219 "$cli" call --with test_clock.hellfire --provide os_now=answer clock.hellfire repeated 3
reject 'hidden -> indirect -> os_now' "$cli" run --provide os_now=hidden clock.hellfire
reject ProviderEffect "$cli" run --provide os_now=other_failure clock.hellfire
reject UnknownEffect "$cli" run --provide os_now=untyped clock.hellfire
printf 'fn read_failure(path: Text) -> Text fails(FileError) { fail(FileError, path) }\n' >failure.hellfire
reject 'FileError  notes' with_fakes run --with failure.hellfire --provide os_now=fixed_clock --provide os_read=read_failure --provide os_save=decline "$example" notes
printf 'fn hidden_clock() -> Int pure { return indirect() }\n' >>clock.hellfire
reject 'hidden_clock -> indirect -> os_now' "$cli" call --with test_clock.hellfire --provide os_now=answer clock.hellfire hidden_clock

cat >nested.hellfire <<'GI'
host fn fixture() -> Int pure
host fn os_now() -> Int
fn relay() -> Int { return fixture() }
fn main() -> Int { return os_now() }
GI
reject 'main -> relay -> fixture' "$cli" run --provide os_now=relay nested.hellfire
equal 73 "$cli" run --with test_clock.hellfire --provide os_now=relay --provide fixture=answer nested.hellfire
printf 'fn amount() -> Int pure { return total(73) }\n' >amounts.hellfire
cat "$root/examples/totals.hellfire" >>amounts.hellfire
equal 2628 "$cli" run --variant series --with amounts.hellfire --provide os_now=relay --provide fixture=amount nested.hellfire
equal 2628 "$cli" call --variant stream+series --with amounts.hellfire --provide os_now=relay --provide fixture=amount nested.hellfire main
reject 'main -> relay -> fixture' "$cli" run --variant stream --with amounts.hellfire --provide os_now=relay nested.hellfire
reject ExpectedDeclaration "$cli" build --variant series --with amounts.hellfire nested.hellfire -o deployed
sed 's/ pure$//' nested.hellfire >unknown.hellfire
reject UnknownEffect "$cli" run --json --provide os_now=relay unknown.hellfire
grep -Fq '"evidence":"unverified"' out && grep -Fq '"path":["relay","fixture"]' out ||
    { cat out err >&2; failed 'Expected an unverified provider with its call path'; }

cat >save.hellfire <<'GI'
host fn os_save(path: Text, data: Text, replace: Bool) -> Bool
fn main(path: Text, replace: Bool) -> Bool uses(filesystem) fails(FileError) {
    return os_save(path, text_repeat("new", 1024), replace)
}
GI
sed 's/ fails(FileError)//' save.hellfire >unbounded.hellfire
reject UndeclaredFailure "$cli" build unbounded.hellfire -o invalid
"$cli" build save.hellfire -o save
mkdir disk
cp original disk/file
ln disk/file pinned
unchanged() {
    cmp original disk/file || failed 'A failed save damaged the original'
    [ "$(find disk ! -type d)" = disk/file ] || failed 'A failed save leaked a staging file'
}

equal false ./save disk/file false
unchanged
printf 'disk/file\000suffix' >bad-path
reject FileError ./save - true <bad-path
unchanged
equal false /bin/sh -c 'trap "" XFSZ; ulimit -f 1 && exec ./save disk/file true'
unchanged
equal true ./save disk/file true
awk 'BEGIN { for (i = 0; i < 1024; i++) printf "new" }' >expected
cmp expected disk/file || failed 'A successful save did not publish the complete file'
cmp original pinned || failed 'Replacement modified the original inode'
printf 'PASS     Deterministic service providers, isolation and failed atomic saves\n'
