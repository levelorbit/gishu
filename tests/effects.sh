#!/bin/sh
set -eu

root=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
cli=${1:-"${HELLFIRE:-$root/hellfire}"}
case "$cli" in
    /*) ;;
    *) cli="$PWD/$cli" ;;
esac
box=$(mktemp -d "${TMPDIR:-/tmp}/hellfire-effects.XXXXXXXX")
trap 'rm -rf "$box"' EXIT
cd "$box"

failed() {
    cat out err >&2
    printf 'FAIL  %s\n' "$*" >&2
    exit 1
}

expect() {
    expected=$1
    shift
    result=0
    "$cli" "$@" >out 2>err || result=$?
    [ "$result" = "$expected" ] || failed "Expected exit $expected from $*, got $result"
}

has() {
    grep -Fq -- "$1" out err || failed "Expected $1"
}

absent() {
    if grep -Fq -- "$1" out err; then failed "Unexpected $1"; fi
}

month=$root/examples/effects.hellfire
expect 0 fmt --check "$month"
expect 0 check "$month" --strict --json
[ "$(wc -l <out)" -eq 1 ] && [ ! -s err ] || failed "Expected one complete check response"
has '"failures":["InvalidMonth"]'
has '"path":["main","require_month"]'
expect 0 run "$month" 6
has 'month 6'
expect 1 run "$month" 13 --json
has '"code":"InvalidMonth"'
has 'Expected a month from 1 to 12'
expect 0 docs "$month"
has 'valid_month(value: Int) -> Bool pure'
has 'failure InvalidMonth via main -> require_month'
expect 0 docs "$month" --json
cp out outline
expect 0 trace "$month" --outline --json
cmp outline out || failed "Docs and the native outline must agree"
expect 2 trace "$month" --outline --inputs 1 --json
has '"code":"ConflictingInputs"'
sed 's/-> Text fails(InvalidMonth)/-> Text pure/' "$month" >month.hellfire
expect 1 check month.hellfire --json
has '"code":"UndeclaredFailure"'
has '"path":["main","require_month"]'
absent '"code":"UndeclaredEffect"'
expect 1 report month.hellfire
has 'static checks FAIL'
absent '"effects":'
expect 1 report month.hellfire --json
has '"static_checks":"FAIL"'
has '"path":["main","require_month"]'
printf '%s\n' 'fn main() -> Int { return 42 }' >simple.hellfire
for action in check docs; do
    expect 0 "$action" simple.hellfire --json
    has '"basis":"inferred","contract":null'
    has '"services":[],"failures":[],"unknown":false'
done

cat >clock.hellfire <<'GI'
host fn os_now() -> Int
fn helper() -> Int { return os_now() }
fn main() -> Int pure { return helper() }
GI
for action in check docs; do
    expect 1 "$action" clock.hellfire
    has 'service clock via main -> helper -> os_now'
    has 'failure ClockError via main -> helper -> os_now'
    expect 1 "$action" clock.hellfire --json
    has '"code":"UndeclaredEffect"'
    has '"code":"UndeclaredFailure"'
    has '"path":["main","helper","os_now"]'
    has '"spans":[{"start":'
    has '"blocking":true'
done
contract_failure() {
    expect 1 "$@"
    has "FAIL  UndeclaredEffect"
    has 'main -> helper -> os_now'
    has "'helper' calls 'os_now'"
    expect 1 "$@" --json
    has '"category":"Contract","code":"UndeclaredEffect"'
    has '"path":["main","helper","os_now"]'
    has '"notes":[{"span":'
}
contract_failure run clock.hellfire
contract_failure build clock.hellfire -o invalid
contract_failure check clock.hellfire --profile bare
contract_failure build clock.hellfire --profile bare --target macos-arm64 -o invalid
sed 's/main()/main(n: Int)/;s/return helper()/return helper() + n/' clock.hellfire >input.hellfire
printf '%s\n' 'fn main(n: Int) -> Int pure { return n }' >safe.hellfire
contract_failure optimize input.hellfire --inputs 1
contract_failure compare input.hellfire safe.hellfire --inputs 1
contract_failure compare safe.hellfire input.hellfire --inputs 1
[ ! -e invalid ] || failed 'Emitted a program with a broken contract'
sed 's/ pure / uses(clock) fails(ClockError) /' clock.hellfire >allowed.hellfire
expect 0 check allowed.hellfire --strict --json
has '"contract":{"services":["clock"],"failures":["ClockError"]}'
sed 's/ pure / uses(clock) /' clock.hellfire >partial.hellfire
expect 1 check partial.hellfire --json
has '"code":"UndeclaredFailure"'
absent '"code":"UndeclaredEffect"'
sed '1s/$/ pure/' allowed.hellfire >lie.hellfire
expect 1 check lie.hellfire --json
has '"code":"UndeclaredEffect"'
head -2 clock.hellfire >helper.hellfire
tail -1 clock.hellfire >app.hellfire
expect 1 check app.hellfire --with helper.hellfire --json
has '"path":["main","helper","os_now"]'
printf '%s\n' 'fn main() -> Int pure { if false { return helper() } return 5 }' >conditional.hellfire
expect 1 check conditional.hellfire --with helper.hellfire --json
has '"code":"UndeclaredEffect"'
has '"path":["main","helper","os_now"]'

cat >recursive.hellfire <<'GI'
host fn oracle() -> Int uses(network) fails(Offline)
fn first(n: Int) -> Int { return second(n - 1) }
fn second(n: Int) -> Int { if n <= 0 { return oracle() } return first(n) }
fn main(n: Int) -> Int pure { return first(n) }
GI
expect 1 check recursive.hellfire --library --json
has '"basis":"host_contract"'
has '"path":["main","first","second","oracle"]'
has '"services":["network"],"failures":["Offline"]'
sed 's/return first(n) }$/return first(n) + oracle() }/' recursive.hellfire >shorter.hellfire
expect 1 docs shorter.hellfire --json
has '"path":["main","oracle"]'
absent '"path":["main","first","second","oracle"]'

cat >unknown.hellfire <<'GI'
host fn oracle() -> Int
fn main() -> Int { return oracle() }
GI
expect 0 check unknown.hellfire --library --strict --json
has '"unknown":true'
has '"path":["main","oracle"]'
sed 's/ { return/ uses(clock) fails(Offline) { return/' unknown.hellfire >bounded.hellfire
expect 1 check bounded.hellfire --library --json
has '"code":"UnknownEffect"'
has '"evidence":"unverified"'
absent 'RedundantEffect'
printf '%s\n' 'fn main() -> Int fails(Offline) { fail("Offline  untyped") }' >untyped.hellfire
expect 1 check untyped.hellfire --json
has '"code":"UnknownEffect"'
has '"kind":"unknown","name":"fail"'
absent 'RedundantEffect'

printf '%s\n' 'fn main() -> Int uses(clock) fails(Typo) { return 1 }' >redundant.hellfire
expect 0 check redundant.hellfire
has 'RedundantEffect'
has "service 'clock'"
has "failure 'Typo'"
expect 1 check redundant.hellfire --strict --json
has '"code":"RedundantEffect"'
has '"path":["main"],"blocking":true'
expect 0 docs redundant.hellfire --json
has '"code":"RedundantEffect"'
has '"blocking":false'

printf '%s\n' 'fn main() -> Int uses(clock) { return 7 }' >prior.hellfire
for clause in 'uses(filesystem)' 'fails(clock)'; do
    sed "s/uses(clock)/$clause/" prior.hellfire >changed.hellfire
    expect 1 check changed.hellfire --against prior.hellfire --strict --json
    has '"introduced":1'
    has '"blocking":true,"new":true'
done
sed 's/main/renamed/' prior.hellfire >renamed.hellfire
expect 0 check renamed.hellfire --against prior.hellfire --library --strict --json
has '"introduced":0'
sed 's/uses(clock)/uses(clock, filesystem)/' allowed.hellfire >prior.hellfire
sed 's/clock, filesystem/filesystem, clock/' prior.hellfire >changed.hellfire
expect 0 check changed.hellfire --against prior.hellfire --strict --json
has '"code":"RedundantEffect"'
has '"blocking":false,"new":false'
printf '%s\n' 'fn main() -> Int uses(clock, filesystem) fails(clock, Disk) { return 7 }' >prior.hellfire
sed 's/clock, filesystem/filesystem, clock/; s/clock, Disk/Disk, clock/' prior.hellfire >changed.hellfire
expect 0 check changed.hellfire --against prior.hellfire --strict --json
has '"introduced":0'
printf '%s\n' 'host fn oracle() -> Int uses(clock)' 'fn main() -> Int pure { return oracle() }' >prior.hellfire
sed 's/clock/network/' prior.hellfire >changed.hellfire
expect 1 check changed.hellfire --against prior.hellfire --library --json
has '"code":"UndeclaredEffect"'
has '"introduced":1'

printf '%s\n' 'host fn os_now(x: Bool) -> Int' >bad.hellfire
expect 2 check bad.hellfire --json
has '"code":"HostSignature"'
printf '%s\n' 'fn main() -> Int uses(clock, clock) { return 1 }' >bad.hellfire
expect 2 check bad.hellfire --json
has '"code":"DuplicateEffect"'
printf '%s\n' 'fn main() -> Int pure uses(clock) { return 1 }' >bad.hellfire
expect 2 check bad.hellfire --json
has '"code":"InvalidContract"'
printf '%s\n' 'fn main() -> Int fails(Bad) { fail(Bad, false) }' >bad.hellfire
expect 2 check bad.hellfire --json
has '"code":"TypeMismatch"'
printf '%s\n' 'state charge = 10' 'fn read() -> Int pure { return charge }' >model.hellfire
expect 2 check model.hellfire --json
has '"code":"ImpureRead"'
printf '%s\n' 'state charge = 10' 'fn read(n: Int) -> Int pure { return n }' 'value := read(charge)' >model.hellfire
expect 0 docs model.hellfire --json
has '"basis":"model"'
has '"unknown":false'

printf 'PASS     Service and failure contracts, recursive paths, host boundaries and model purity\n'
