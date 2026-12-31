#!/bin/sh
# One-time transition from the authenticated macOS 0.6 compiler.
set -eu
export LC_ALL=C MACOSX_DEPLOYMENT_TARGET=14.0
[ "$#" -le 1 ] || { echo 'Usage  tools/transition.sh [PATH_TO_VERIFIED_0.6_HELLFIREC]' >&2; exit 2; }
if [ "$#" = 1 ]; then
    case "$1" in /*) ;; *) set -- "$PWD/$1" ;; esac
fi
cd "$(dirname "$0")/.."
mkdir -p build
work=$(mktemp -d "$PWD/build/transition.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
. ./tools/verified-seed.sh
verified_seed "$work/seed" "${1-}"
printf '%s\n' compiler/*.hellfire engine/*.hellfire | cmp tools/compiler.sources -
(cd runtime && shasum -a 256 -s -c x64.sha256)
cat compiler/*.hellfire engine/*.hellfire | "$work/seed" - '@!gs_tool,gs_error' >"$work/tool.s"
xcrun as -arch arm64 "$work/tool.s" -o "$work/tool.o"
for part in arena measure trial service darwin; do
    xcrun as -arch arm64 "runtime/$part.s" -o "$work/$part.o"
done
{ echo '.set GS_ENGINE, 1'; cat runtime/host.s; } | xcrun as -arch arm64 - -o "$work/io.o"
{ echo '.set GS_ARENA, 1'; cat runtime/values.s runtime/filter.s; } | xcrun as -arch arm64 - -o "$work/pooled.o"
{ cat runtime/engine.s; printf '\n.section __TEXT,__const\n.p2align 3\n.globl _gi_bundle\n_gi_bundle: .quad 0\n'; } | xcrun as -arch arm64 - -o "$work/engine.o"
xcrun ld -arch arm64 -syslibroot "$(xcrun --show-sdk-path)" -platform_version macos 14.0 14.0 -dead_strip -lSystem -licucore -o "$work/transition" "$work/tool.o" "$work/engine.o" "$work/io.o" "$work/pooled.o" "$work/arena.o" "$work/measure.o" "$work/trial.o" "$work/service.o" "$work/darwin.o"
mkdir "$work/empty"
offline() {
    env -i HOME="$work" PATH="$work/empty" TMPDIR="$work" "$@"
}
offline "$work/transition" rebuild -o "$work/one"
offline "$work/one" rebuild -o "$work/two"
offline "$work/two" rebuild -o "$work/three"
shasum -a 256 "$work/one" "$work/two" "$work/three"
cmp "$work/one" "$work/two"
cmp "$work/two" "$work/three"
codesign --verify --strict "$work/three"
mv -f "$work/three" build/hellfire
build/hellfire --version
