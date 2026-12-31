#!/bin/sh
# Development-only ABI checks against the 0.6.0 seed and Apple's tools.
set -eu
root=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
seed=${1:-"$root/build/independence/seed"}
case "$seed" in /*) ;; *) seed="$PWD/$seed" ;; esac

digest() {
    shasum -a 256 "$1" | awk '{print $1}'
}

if [ "$(digest "$seed")" != 3a5e1c2bb083b1f08344b45fe61cffd8706e10d52801957505679639f719412a ]; then
    echo "Expected the verified 0.6.0 macOS ARM64 hellfirec." >&2
    exit 1
fi

work=$(mktemp -d "${TMPDIR:-/tmp}/hellfire-darwin.XXXXXXXX")
case "$work" in /*) ;; *) work="$PWD/$work" ;; esac
trap 'rm -rf "$work"' EXIT
cd "$work"
export MACOSX_DEPLOYMENT_TARGET=14.0
cat "$root/engine/native_system.hellfire" >probe.hellfire
cat >>probe.hellfire <<'GI'
host fn os_read(path: Text) -> Text
host fn os_save(path: Text, data: Text, replace: Bool) -> Bool
host fn os_child() -> Bool
host fn os_child_status() -> Int

fn os_read_bytes(path: Text) -> List<Int> {
    return os_read_prefix(path, 9223372036854775807)
}

fn gs_tool() -> Int {
    parent = os_temp()
    if not os_save(parent, "owned", false) { return 2 }
    if os_child() { return 0 }
    if os_child_status() != 0 or not os_exists(parent) { return 3 }
    if os_child() {
        if os_remove(parent) or not os_save(os_temp(), "child", false) { return 4 }
        fail("child")
    }
    if os_child_status() != 17 * 256 or not os_exists(parent) { return 5 }
    fail("parent")
}

fn gs_error(msg: Text) -> Int {
    if msg == "child" { return 17 }
    if msg == "parent" { return 23 }
    return 1
}

fn hex(data: List<Int>) -> Text {
    digits = "0123456789abcdef"
    var s = ""
    var i = 0
    while i < len(data) {
        a = data[i] / 16
        b = data[i] % 16
        set s = s + slice(digits, a, a + 1) + slice(digits, b, b + 1)
        set i = i + 1
    }
    return s
}

fn capture(path: Text, arg: Text) -> Text {
    app = os_temp()
    input = os_temp()
    out = os_temp()
    err = os_temp()
    if not os_publish(app, os_read_bytes(path), true) or not os_save(input, "saved ", false) { fail("stage") }
    code = os_run_capture(app, ["echo", "-", arg], input, out, err)
    if code != 0 or os_read(err) != "" { fail("capture") }
    if os_run_capture(app, [], "", out, err) != -1 { fail("reused output") }
    result = os_read(out)
    if not os_remove(input) or not os_remove(out) or not os_remove(app) or not os_remove(err) { fail("cleanup") }
    if os_remove(app) or os_remove(path) or not os_exists(path) { fail("unexpected removal") }
    return result
}

fn main(task: Text, a: Text, b: Text) -> Text {
    if task == "echo" { return a + b }
    if task == "abandon" { return text(os_save(os_temp(), "unused", false)) }
    if task == "capture" { return capture(a, b) }
    if task == "run" { return text(os_run(a, [])) }
    if task == "same" { return text(os_same_file(a, b)) }
    if task == "copy" or task == "object" { return text(os_publish(b, os_read_bytes(a), task == "copy")) }
    if task == "save" { return text(os_save(b, os_read(a), true)) }
    if task == "bundle" { return os_target() + " " + hex(os_bundle(0, os_bundle_size())) }
    if task == "range" { return hex(os_bundle(2, 2)) + hex(os_bundle(5, 0)) }
    if task == "prefix" { return hex(os_read_prefix(a, 2)) }
    if task == "empty-prefix" { return hex(os_read_prefix(a, 0)) }
    if task == "negative-prefix" { return hex(os_read_prefix(a, -1)) }
    if task == "overrun" { return hex(os_bundle(4, 2)) }
    if task == "negative" { return hex(os_bundle(-1, 1)) }
    if task == "overflow" { return hex(os_bundle(1, 9223372036854775807)) }
    data = os_read_bytes(a)
    if task == "utf8" { return os_utf8(data, 0, len(data)) }
    if task == "wide" { return hex(os_sha_binary([4294967296], 0, 1, true)) }
    if task == "negative-word" { return hex(os_sha_binary([-1], 0, 1, true)) }
    if task == "words" {
        edits = put(put(data, 127, 4294967295), 4095, 4286578944)
        if not os_publish_binary(b, edits, false, true) { fail("pack") }
        return hex(os_sha_binary(edits, 126, 4096, true)) + " " + hex(os_sha_bytes(data, 0, len(data)))
    }
    if task == "patch" {
        edited = put(put(data, 127, 255), 4095, 0)
        return hex(os_sha_bytes(edited, 126, 4096)) + " " + hex(os_sha_bytes(data, 0, len(data)))
    }
    return hex(os_sha_bytes(data, 0, len(data)))
}
GI
cat >payload.s <<'ASM'
.section __TEXT,__const
.p2align 3
.globl _gi_bundle
_gi_bundle:
    .quad 5
    .byte 0,1,128,255,42
ASM
"$seed" - @main <probe.hellfire >probe.s
"$seed" - '@!gs_tool,gs_error' <probe.hellfire >cleanup.s
for part in host service darwin engine; do
    xcrun as -arch arm64 "$root/runtime/$part.s" -o "$part.o"
done
{ printf '.set GS_ENGINE, 1\n'; cat "$root/runtime/host.s"; } | xcrun as -arch arm64 - -o io.o
cat "$root/runtime/values.s" "$root/runtime/filter.s" | xcrun as -arch arm64 - -o values.o
xcrun as -arch arm64 probe.s -o probe.o
xcrun as -arch arm64 cleanup.s -o cleanup.o
xcrun as -arch arm64 payload.s -o payload.o
sdk=$(xcrun --show-sdk-path)
xcrun ld -arch arm64 -syslibroot "$sdk" -platform_version macos 14.0 14.0 \
    -dead_strip -lSystem -o probe probe.o host.o values.o service.o darwin.o payload.o
xcrun ld -arch arm64 -syslibroot "$sdk" -platform_version macos 14.0 14.0 \
    -dead_strip -lSystem -o cleanup cleanup.o engine.o io.o values.o service.o darwin.o payload.o

expect() {
    want=$1
    shift
    got=$(./probe "$@")
    if [ "$got" != "$want" ]; then
        printf 'Expected "%s", got "%s" from %s\n' "$want" "$got" "$*" >&2
        exit 1
    fi
}

mkdir 'temp space'
export TMPDIR="$PWD/temp space"
expect "macos-arm64 000180ff2a" bundle "" ""
expect "80ff" range "" ""
expect "cffa" prefix probe ""
expect "" empty-prefix probe ""
printf a >short
expect "61" prefix short ""
for task in overrun negative overflow negative-prefix; do
    if ./probe "$task" "" "" >out 2>err; then exit 1; fi
    grep -q 'Bounds' err
done
expect true same probe ""
ln probe alias
expect true same alias probe
expect false same probe probe.s
expect true copy probe 'copy ü'
cmp probe 'copy ü'
codesign -v 'copy ü'
expect true object 'copy ü' data.o
cmp probe data.o
[ ! -x data.o ]
chmod 0400 data.o
expect false copy "$seed" data.o
cmp probe data.o
expect 1 run 'copy ü' "" 2>diagnostic
grep -q Arity diagnostic
expect -1 run missing ""
literal='$(echo unchanged) * "two words"'
expect "saved $literal" capture 'copy ü' "$literal"
expect true abandon "" ""
status=0
./cleanup || status=$?
[ "$status" = 23 ]
[ -z "$(ls -A "$TMPDIR")" ]

: >empty
expect "$(digest empty)" hash empty ""
printf 'é😀' >utf8
expect 'é😀' utf8 utf8 ""
printf '\377' >invalid
if ./probe utf8 invalid "" 2>diagnostic; then exit 1; fi
grep -q InvalidUtf8 diagnostic
cat "$seed" >modified
printf '\377' | dd of=modified bs=1 seek=127 conv=notrunc 2>/dev/null
printf '\000' | dd of=modified bs=1 seek=4095 conv=notrunc 2>/dev/null
dd if=modified of=span bs=1 skip=126 count=4096 2>/dev/null
expect "$(digest span) $(digest "$seed")" patch "$seed" ""
for task in wide negative-word; do
    if ./probe "$task" empty "" >out 2>err; then exit 1; fi
    grep -q 'Bounds' err
done
dd if=/dev/zero of=zeros bs=4222 count=1 2>/dev/null
dd if=/dev/zero of=words bs=16888 count=1 2>/dev/null
printf '\377\377\377\377' | dd of=words bs=1 seek=508 conv=notrunc 2>/dev/null
printf '\000\001\200\377' | dd of=words bs=1 seek=16380 conv=notrunc 2>/dev/null
dd if=words of=span bs=4 skip=126 count=4096 2>/dev/null
expect "$(digest span) $(digest zeros)" words zeros packed
cmp words packed

long=$(printf '%0255d' 1)
expect true copy probe "$long"
ln -s "$long" link
expect false copy "$seed" link
[ -L link ]
(
    trap '' XFSZ
    ulimit -f 1
    expect false copy "$seed" "$long"
    expect false save probe.hellfire "$long"
)
cmp probe "$long"
[ -z "$(find . -name '.hellfire.*' -print)" ]
printf 'PASS     Darwin binary services, atomic replacement and child processes\n'
