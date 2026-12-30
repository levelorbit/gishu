#!/bin/sh
set -eu
umask 022
export COPYFILE_DISABLE=1 TZ=UTC LC_ALL=C GIT_NO_LAZY_FETCH=1
unset HELLFIRE_KEEP_SYMBOLS HELLFIRE_SIZE_NAME HELLFIRE_SIZE_STD ZIP ZIPOPT UNZIP UNZIPOPT

die() {
    printf '%s\n' "$*" >&2
    exit 1
}

[ "$#" -eq 0 ] || { [ "$#" -eq 1 ] && [ "$1" = --evidence ]; } ||
    die 'Usage  tools/package.sh [--evidence]'

option=${1-}
root=$(dirname "$(dirname "$(realpath "$0")")")
cd "$root"
mkdir -p build dist
work=$(mktemp -d "$root/build/release.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
bundle="$work/files/hellfire"
mkdir -p "$bundle"

manifest() (
    cd "$1"
    find . -type f -exec shasum -a 256 {} + >"$work/hashes"
    sort -k 2 "$work/hashes" >"$2"
)

# Stage only committed inputs, or the verified inventory from an extracted release.
revision=
if [ -e .git ]; then
    changes=$(git status --porcelain)
    [ -z "$changes" ] || die 'Package a clean checkout.'
    revision=$(git rev-parse HEAD)
    git -c tar.umask=0022 archive --format=tar -o "$work/source.tar" "$revision"
else
    [ -s SOURCE.sha256 ] || die 'Use a Git checkout or an extracted Hellfire release.'
    shasum -a 256 -s -c SOURCE.sha256
    cut -c67- SOURCE.sha256 >"$work/paths"
    tar -cf "$work/source.tar" -T "$work/paths"
fi
tar -xf "$work/source.tar" -C "$bundle"
[ -s "$bundle/LICENSE" ] || die 'The license is required.'
for page in README.md docs/guide.md docs/development.md; do
    [ -s "$bundle/$page" ] || die "Missing required documentation file $page."
done
manifest "$bundle" SOURCE.sha256
if [ -z "$revision" ]; then
    cmp SOURCE.sha256 "$bundle/SOURCE.sha256" || die 'Source inventory changed.'
fi
version=$("$bundle/hellfire" --version | awk '{ print $2 }')
name="hellfire-$version"

archive() (
    cd "$work/files"
    find "$2" -type f -perm -100 -exec chmod 755 {} +
    find "$2" -type f ! -perm -100 -exec chmod 644 {} +
    find "$2" -type f -exec touch -t 198001010000.00 {} +
    find "$2" -type f >"$work/paths"
    sort "$work/paths" | /usr/bin/zip -Xq9 "$work/$name-$1.zip" -@
    /usr/bin/unzip -tq "$work/$name-$1.zip"
)

archive source hellfire
(cd "$bundle" && ./hellfire bootstrap) >"$work/bootstrap.log" ||
    { cat "$work/bootstrap.log" >&2; exit 1; }
cat "$work/bootstrap.log"
archive macos-arm64 hellfire
native="$name-macos-arm64.zip"
set -- "$native" "$name-source.zip"
(cd "$work" && shasum -a 256 "$@" >SHA256SUMS)
if [ "$option" = --evidence ]; then
    evidence="$work/files/$name-evidence"
    mkdir "$evidence"
    /usr/bin/unzip -q "$work/$native" -d "$work/verify"
    (
        cd "$work/verify/hellfire"
        shasum -a 256 -s -c SOURCE.sha256
        cp LICENSE "$evidence/"
        ./hellfire test >"$work/tests.log" || { tail -20 "$work/tests.log" >&2; exit 1; }
        {
            ./hellfire --version
            if [ -n "$revision" ]; then printf 'Git commit  %s\n' "$revision"; fi
            shasum -a 256 SOURCE.sha256 bootstrap/hellfirec
            cat "$work/bootstrap.log"
            tail -1 "$work/tests.log"
        } >"$evidence/release.txt"
        ./hellfire docs >"$evidence/stdlib.txt"
        ./hellfire docs --json >"$evidence/stdlib.json"
        ./tools/benchmark.sh "$evidence/bench"
    )
    cp "$work/SHA256SUMS" "$evidence/packages.sha256"
    manifest "$evidence" SHA256SUMS
    archive evidence "$name-evidence"
    (cd "$work" && shasum -a 256 "$name-evidence.zip" >>SHA256SUMS)
    set -- "$@" "$name-evidence.zip"
elif [ -e "dist/$name-evidence.zip" ]; then
    /usr/bin/unzip -p "dist/$name-evidence.zip" "$name-evidence/packages.sha256" >"$work/previous" &&
        cmp -s "$work/previous" "$work/SHA256SUMS" ||
        die 'These packages differ from the recorded build. Move the old release aside or rerun with --evidence.'
    (cd dist && shasum -a 256 -c SHA256SUMS)
    exit 0
fi
(cd "$work" && shasum -a 256 -c SHA256SUMS)
for file in "$@" SHA256SUMS; do
    mv -f "$work/$file" dist/
done
