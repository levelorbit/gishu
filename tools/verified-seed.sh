# Sourced by the two macOS developer checks. Copy before hashing so the
# exact file verified is the one that will execute.
verified_seed() {
    dest=$1
    requested=${2-}
    expected=3a5e1c2bb083b1f08344b45fe61cffd8706e10d52801957505679639f719412a
    archive=dist/hellfire-0.6.0-unstable-macos-arm64.zip
    if [ -n "$requested" ]; then
        cp "$requested" "$dest"
    elif [ -f "$archive" ]; then
        printf '%s  %s\n' 07b8c85f05b9b9ebc2c93651f84e4f5f5346dedcf70c33529e84ebbe7e96697b "$archive" | shasum -a 256 -c -
        unzip -p "$archive" hellfire/build/hellfirec >"$dest"
    elif [ -f build/hellfirec ]; then
        cp build/hellfirec "$dest"
    else
        echo 'Supply the macOS ARM64 0.6.0-unstable hellfire/build/hellfirec seed.' >&2
        return 2
    fi
    printf '%s  %s\n' "$expected" "$dest" | shasum -a 256 -c -
    chmod 700 "$dest"
}
