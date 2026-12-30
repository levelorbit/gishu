fn syn_width(c: Int) -> Int {
    if c < 128 {
        return 1
    }
    if c < 224 {
        return 2
    }
    if c < 240 {
        return 3
    }
    return 4
}

fn syn_bad_token(source: Text, start: Int, after: Int, code: Text, message: Text, recover: Bool) -> Int {
    if not recover {
        file = File(source, [slice(source, start, after)], [start])
        fail(syn_error(file, 0, 1, code, message))
    }
    var i = start
    while i < byte_count(source) and not line_break(source, i) {
        set i = i + 1
    }
    return -1 - i
}

fn syn_text_end(source: Text, start: Int, recover: Bool) -> Int {
    var i = start + 1
    size = byte_count(source)
    while i < size {
        c = byte_at(source, i)
        if c == 34 {
            return i + 1
        }
        if line_break(source, i) {
            return syn_bad_token(source, start, i, "UnterminatedString", "text cannot span lines. Use `\\n` for a newline", recover)
        }
        if c == 92 {
            set i = i + 1
            if i == size {
                return syn_bad_token(source, i - 1, size, "InvalidEscape", "missing escape after backslash", recover)
            }
            bad = byte_at(source, i)
            if escaped(bad) < 0 {
                return syn_bad_token(source, i - 1, i + syn_width(bad), "InvalidEscape", "invalid escape. Expected \\\", \\\\, \\n, \\r or \\t", recover)
            }
        }
        set i = i + 1
    }
    return syn_bad_token(source, start, size, "UnterminatedString", "expected a closing double quote", recover)
}

fn syn_character_code(ch: Text) -> Int {
    size = byte_count(ch)
    if size == 1 {
        return byte_at(ch, 0)
    }
    var code = byte_at(ch, 0)
    if size == 2 {
        set code = code - 192
    } else if size == 3 {
        set code = code - 224
    } else {
        set code = code - 240
    }
    var i = 1
    while i < size {
        set code = code * 64 + byte_at(ch, i) % 64
        set i = i + 1
    }
    return code
}

fn syn_character_escape(code: Int) -> Text {
    if code == 0 {
        return "\\0"
    }
    hex = "0123456789abcdef"
    var out = ""
    var n = code
    while n > 0 {
        digit_value = n % 16
        set out = slice(hex, digit_value, digit_value + 1) + out
        set n = n / 16
    }
    return "\\u{" + out + "}"
}

fn syn_character(ch: Text) -> Text {
    if ch == ";" {
        return "unexpected `;` in Hellfire source. Statements need no semicolon"
    }
    if ch == "." {
        return "unexpected `.`. Use `..` for an inclusive choice range"
    }
    if ch == "!" {
        return "unexpected `!`. Use `not` for negation or `!=` for inequality"
    }
    if ch == "&" {
        return "unexpected `&`. Use `and` for conjunction"
    }
    if ch == "|" {
        return "unexpected `|`. Use `or` for disjunction"
    }
    if ch == "'" {
        return "unexpected single quote. Enclose text in double quotes"
    }
    if ch == "\\" {
        return "unexpected character '\\\\'"
    }
    code = syn_character_code(ch)
    if code < 32 or code >= 127 and code < 160 or code == 173 or code >= 8203 and code <= 8207 or code >= 8234 and code <= 8238 or code == 65279 {
        return "unexpected character '" + syn_character_escape(code) + "'"
    }
    if code >= 192 and code < 8192 and code != 215 and code != 247 or code >= 12353 and code < 55296 or code >= 63744 and code < 65024 or code >= 131072 and code <= 205743 {
        return "unexpected character `" + ch + "`. Identifiers use ASCII letters, digits and underscores"
    }
    return "unexpected character '" + ch + "'"
}

fn syn_symbol_end(source: Text, i: Int, allow_dot: Bool, recover: Bool) -> Int {
    a = byte_at(source, i)
    var b = -1
    if i + 1 < byte_count(source) {
        set b = byte_at(source, i + 1)
    }
    if a == 47 and (b == 47 or b == 42) or a == 42 and b == 47 {
        return syn_bad_token(source, i, i + 2, "CommentsUnsupported", "Hellfire has no comments. Express a rule with an invariant or an example with a scenario.", recover)
    }
    if a == 46 and b == 46 or a == 58 and b == 61 {
        return i + 2
    }
    if (allow_dot or a != 46) and (single_symbol(a) or a == 33 and b == 61) {
        return symbol_end(source, i)
    }
    after = i + syn_width(a)
    return syn_bad_token(source, i, after, "UnexpectedCharacter", syn_character(slice(source, i, after)), recover)
}

fn syn_tokens(source: Text, allow_dot: Bool, recover: Bool) -> File {
    var tokens: List<Text> = []
    var offsets: List<Int> = []
    var i = 0
    size = byte_count(source)
    var recent = token_cache(size)
    while i < size {
        spaces = space_width(source, i)
        if spaces > 0 {
            set i = i + spaces
        } else {
            start = i
            c = byte_at(source, i)
            if letter(c) {
                set i = i + 1
                while i < size and (letter(byte_at(source, i)) or digit(byte_at(source, i))) {
                    set i = i + 1
                }
            } else if digit(c) {
                set i = i + 1
                while i < size and digit(byte_at(source, i)) {
                    set i = i + 1
                }
            } else if c == 34 {
                set i = syn_text_end(source, i, recover)
            } else {
                set i = syn_symbol_end(source, i, allow_dot, recover)
            }
            if i < 0 {
                set i = -1 - i
            } else {
                var prior = -1
                if len(recent) > 0 {
                    width = i - start
                    slot = token_slot(c, byte_at(source, i - 1), width, len(recent))
                    at = recent[slot]
                    if at >= 0 and byte_count(tokens[at]) == width and native_prefix_at(source, start, tokens[at]) {
                        set prior = at
                    } else {
                        set recent = put(recent, slot, len(tokens))
                    }
                }
                if prior < 0 {
                    set tokens = append(tokens, slice(source, start, i))
                } else {
                    set tokens = append(tokens, tokens[prior])
                }
                set offsets = append(offsets, start)
            }
        }
    }
    set tokens = append(tokens, "")
    set offsets = append(offsets, size)
    return File(source, tokens, offsets)
}

fn syn_scan(source: Text, allow_dot: Bool) -> File {
    return syn_tokens(source, allow_dot, false)
}

fn syn_native_value(s: Text) -> Bool {
    if s == "" {
        return false
    }
    if s == ")" or s == "]" or s == "true" or s == "false" or digit(byte_at(s, 0)) or byte_at(s, 0) == 34 {
        return true
    }
    return syn_is_name(s) and not reserved(s)
}
