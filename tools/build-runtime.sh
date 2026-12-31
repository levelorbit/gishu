#!/bin/sh
# Regeneration of the x64 value and OS runtime for bootstrap maintainers.
# Ordinary builds and self-compilation use Hellfire and the checked-in assembly.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
output=${1:-build/independence/assembly}
mkdir -p "$output"
temp=$(mktemp -d "$output/reference.XXXXXXXX")
trap 'rm -rf "$temp"' EXIT
(cd runtime && shasum -a 256 x64.c x64.h portable.c portable.h xhost.c xhost_linux.h xhost_windows.h xhost_sha.h xmeasure.c xmain.c)
for target in linux-x64 windows-x64; do
    case "$target" in
        linux-x64) set -- -target x86_64-linux-gnu -fPIC -fvisibility=hidden \
            -fno-asynchronous-unwind-tables -fno-unwind-tables ;;
        windows-x64) set -- -target x86_64-pc-windows-msvc -mno-incremental-linker-compatible \
            -funwind-tables ;;
    esac
    mkdir -p "$output/$target"
    for part in x64 xhost xmeasure xmain; do
        "${CLANG:-clang}" "$@" -std=c17 -O2 -ffreestanding -fno-stack-protector \
            -ffunction-sections -fdata-sections -fno-ident -fno-jump-tables -fno-addrsig \
            -Wall -Wextra -Werror -fno-verbose-asm -S "runtime/$part.c" -o "$temp/component.s"
        python3 tools/runtime_source.py "$temp/component.s" "$output/$target/$part.s"
        (cd "$output" && shasum -a 256 "$target/$part.s")
    done
done
