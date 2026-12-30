#!/bin/sh
set -eu
umask 022
unset ZIP ZIPOPT UNZIP UNZIPOPT

root=$(dirname "$(dirname "$(realpath "$0")")")
cd "$root"
version=$(./hellfire --version | awk '{ print $2 }')
name="hellfire-$version"
mkdir -p build dist
work=$(mktemp -d "$root/build/release.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
export COPYFILE_DISABLE=1 TZ=UTC LC_ALL=C
bundle="$work/files/hellfire"
mkdir -p "$bundle/bootstrap"
cp hellfire README.md LICENSE .gitignore "$bundle"
for source in compiler engine examples runtime std tools tests; do
    mkdir "$bundle/$source"
    for file in "$source"/*.gi "$source"/*.sh "$source"/*.s "$source"/*.c "$source"/*.h "$source"/*.json; do
        [ -f "$file" ] || continue
        cp "$file" "$bundle/$source/"
    done
done
cp bootstrap/hellfirec bootstrap/SHA256SUMS "$bundle/bootstrap/"
archive() {
    kind=$1
    shift
    (
        cd "$work/files"
        find "$@" -type f -exec touch -t 198001010000.00 {} +
        find "$@" -type f | sort | /usr/bin/zip -Xq9 "$work/$name-$kind.zip" -@
    )
    /usr/bin/unzip -tq "$work/$name-$kind.zip"
}
archive source hellfire
(cd "$bundle" && ./hellfire bootstrap)
archive macos-arm64 hellfire
for kind in source macos-arm64; do
    mv -f "$work/$name-$kind.zip" dist/
done
(
    cd dist
    shasum -a 256 "$name-macos-arm64.zip" "$name-source.zip" >"$work/SHA256SUMS"
    mv -f "$work/SHA256SUMS" SHA256SUMS
    shasum -a 256 -c SHA256SUMS
)
