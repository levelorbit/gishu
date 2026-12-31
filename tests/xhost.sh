#!/bin/sh
# Optional reference caller. Run tests/xhost.sh [HELLFIRE [NEW_DIRECTORY]].
# To test clean guests, copy xhost-test to Linux and xhost-test.exe to
# Windows and run each by explicit path with no arguments.
set -eu
export LC_ALL=C
root=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
compiler=${1:-"$root/build/hellfire"}
clang=${CLANG:-clang}
destination=${2:-}
if [ "$#" -gt 2 ]; then
    printf 'Usage: tests/xhost.sh [HELLFIRE [NEW_DIRECTORY]]\n' >&2
    exit 2
fi
if ! command -v "$clang" >/dev/null; then
    printf 'Set CLANG to a compiler supporting x64 Linux and Windows.\n' >&2
    exit 77
fi
work=$(mktemp -d "${TMPDIR:-/tmp}/hellfire-xhost.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
mkdir "$work/empty"
/bin/sh "$root/tests/xlink.sh" "$compiler" "$work"

# The reference caller supplies gs_tool, gs_error and a tiny test bundle.
for target in linux-x64 windows-x64; do
    case "$target" in
        linux-x64)
            binary=xhost-test
            set -- -target x86_64-linux-gnu -fPIC -fvisibility=hidden \
                -fno-asynchronous-unwind-tables -fno-unwind-tables ;;
        windows-x64)
            binary=xhost-test.exe
            set -- -target x86_64-pc-windows-msvc -mno-incremental-linker-compatible \
                -funwind-tables ;;
    esac
    for pass in first second; do
        caller="$work/$pass-$target.o"
        "$clang" "$@" -std=c17 -O2 -ffreestanding -fno-stack-protector \
            -ffunction-sections -fdata-sections -fno-ident -fno-jump-tables -fno-addrsig \
            -Wall -Wextra -Werror -c "$root/tests/xhost.c" -o "$caller"
        lists="$work/$pass-$target-lists.o"
        PATH="$work/empty" "$compiler" build "$root/tests/xhost_lists.hellfire" --target "$target" --library -o "$lists"
        PATH="$work/empty" "$work/link.exe" "$target" "$caller" "$work/$pass-$binary" "$lists"
    done
    cmp "$work/first-$binary" "$work/second-$binary"
    mv "$work/first-$binary" "$work/$binary"
done
printf 'PASS  Reproducible x64 host service tests linked for Linux and Windows\n'

case "$(uname -s):$(uname -m)" in
    Linux:x86_64) native=xhost-test ;;
    MINGW*:x86_64|MSYS*:x86_64) native=xhost-test.exe ;;
    *) native= ;;
esac
if [ -n "$native" ]; then
    scratch="$work/temporary π"
    mkdir "$scratch"
    run() {
        PATH="$work/empty" TMPDIR="$scratch" TMP="$scratch" TEMP="$scratch" "$work/$native" "$@"
    }
    run
    printf 'header\n1234' | run --packet
    rmdir "$scratch"
else
    printf 'SKIP  No native x64 guest execution on this host\n'
fi
if [ -n "$destination" ]; then
    mkdir "$destination"
    cp "$work/xhost-test" "$work/xhost-test.exe" "$destination/"
fi
