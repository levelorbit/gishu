unicode_root="$sandbox/Unicode"
mkdir -p "$unicode_root"
cat >"$unicode_root/forms.hellfire" <<'GI'
fn main(value: Text) -> Bool {
    composed = text_nfc(value)
    compatibility = text_nfkc(value)
    if text_nfc(text_nfd(value)) != composed or text_nfkc(text_nfkd(value)) != compatibility { return false }
    if text_nfd(composed) != text_nfd(value) or text_nfkd(compatibility) != text_nfkd(value) { return false }
    if text_lower("İΟΣ") != "i̇ος" or text_fold("İΟΣ") != "i̇οσ" { return false }
    if text_fold("STRASSE") != text_fold("Straße") or text_upper("Straße") != "STRASSE" { return false }
    if text_nfc("é") != "é" or text_nfd("각") != "각" { return false }
    if text_nfkc("ⓐＡxﬀ") != "aAxff" or text_nfkd("ℌÉ") != "HÉ" { return false }
    if text_nfkd("ﷺ") != "صلى الله عليه وسلم" { return false }
    var n = 0
    while n <= 63 {
        left = text_repeat("a", n)
        right = text_repeat("Z", n)
        if text_upper(left + "i" + right) != text_repeat("A", n) + "I" + right { return false }
        if text_lower(left + "Ω" + right) != left + "ω" + text_repeat("z", n) { return false }
        if text_nfc(left + "Å" + right) != left + "Å" + right { return false }
        set n = n + 1
    }
    return true
}
GI
./hellfire build "$unicode_root/forms.hellfire" -o "$unicode_root/mac" >/dev/null
./hellfire emit "$unicode_root/forms.hellfire" --target windows-x64 --entry main >"$unicode_root/forms.c"
xcrun clang -O2 -Wall -Wextra -Werror -pedantic -std=c11 "$unicode_root/forms.c" -licucore -o "$unicode_root/portable"
for program_path in "$unicode_root/mac" "$unicode_root/portable"; do
    for value in '' 'simple' '𝒜Å𝐁' 'ǅ,﬈각' '😄ÅİΒΣßςᾈﬁأ' 'ﷺéÅİℌẞſ･ﭏﬄßµ'; do
        equal true "$program_path" "$value"
    done
done
invalid TypeMismatch 'fn main() -> Text { return text_nfkc(true) }'
invalid Arity 'fn main() -> Text { return text_fold("x", 2) }'
cat >"$unicode_root/scalars.hellfire" <<'GI'
fn forward(t: Text, i: Int) -> Int { return next_scalar(t, i) }
fn back(t: Text, i: Int) -> Int { return previous_scalar(t, i) }
fn read(t: Text, i: Int) -> Int { return scalar_at(t, i) }
fn main() -> Bool {
    value = "aé漢🤍é"
    points = [97,233,28450,129293,101,769]
    var i = 0
    var n = 0
    while i < byte_count(value) {
        if read(value, i) != points[n] { return false }
        j = forward(value, i)
        if i != back(value, j) { return false }
        set n = n + 1
        set i = j
    }
    return n == len(points) and forward(value, i) == i and back(value, 0) == 0
}
GI
equal true ./hellfire run --std "$unicode_root/scalars.hellfire"
for method in forward back read; do
    reject Utf8Boundary ./hellfire call --std "$unicode_root/scalars.hellfire" "$method" '日' 1
    reject Bounds ./hellfire call --std "$unicode_root/scalars.hellfire" "$method" '日' 4
    reject Bounds ./hellfire call --std "$unicode_root/scalars.hellfire" "$method" '日' -1
done
reject Bounds ./hellfire call --std "$unicode_root/scalars.hellfire" read '' 0
./hellfire build --std "$unicode_root/scalars.hellfire" -o "$unicode_root/scalars" >/dev/null
if xcrun otool -L "$unicode_root/scalars" | grep -q icucore; then failed 'Unicode normalization linked into byte navigation'; fi
passed
printf 'PASS     Unicode normalization, case folding, UTF-8 scalar navigation and link isolation\n'
