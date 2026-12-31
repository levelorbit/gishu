# Build the test entry point in a scratch copy of the compiler. This lets
# independent C callers exercise the same object readers and linkers.
set -eu
root=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
cli=$1
work=$2
mkdir "$work/compiler" "$work/engine" "$work/runtime" "$work/std" "$work/tools"
cp "$root"/compiler/*.hellfire "$work/compiler/"
cp "$root"/engine/*.hellfire "$work/engine/"
cp "$root"/runtime/*.[sch] "$root/runtime/x64.sha256" "$work/runtime/"
cp -R "$root/runtime/linux-x64" "$root/runtime/windows-x64" "$work/runtime/"
cp "$root/std/core.hellfire" "$work/std/"
cp "$root/tools/compiler.sources" "$work/tools/"
sed 's/^fn gs_tool(/fn gs_original_tool(/' "$root/engine/standalone.hellfire" >"$work/engine/standalone.hellfire"
printf '\n' >>"$work/engine/standalone.hellfire"
cat "$root/tests/xhost.hellfire" >>"$work/engine/standalone.hellfire"
PATH="$work/empty" "$cli" rebuild --root "$work" -o "$work/link.exe"
