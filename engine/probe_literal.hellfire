record PrLiteral {
    source: Text,
    after: Int
}

fn pr_hex(s: Text, pos: Int) -> Int {
    var i = pos
    while i < pos + 4 {
        c = j_char(s, i)
        if not digit(c) and not (c >= 65 and c <= 70) and not (c >= 97 and c <= 102) {
            return -1
        }
        set i = i + 1
    }
    return j_hex(s, pos)
}

fn pr_text_end(s: Text, start: Int) -> Int {
    var i = start + 1
    while i < byte_count(s) {
        c = byte_at(s, i)
        if c == 34 {
            return i + 1
        }
        if c < 32 {
            return -1
        }
        if c == 92 {
            set i = i + 1
            esc = j_char(s, i)
            if esc == 117 {
                value = pr_hex(s, i + 1)
                set i = i + 4
                if value < 0 or value >= 56320 and value < 57344 {
                    return -1
                }
                if value >= 55296 and value < 56320 {
                    low = pr_hex(s, i + 3)
                    if j_char(s, i + 1) != 92 or j_char(s, i + 2) != 117 or low < 56320 or low > 57343 {
                        return -1
                    }
                    set i = i + 6
                }
            } else if escaped(esc) < 0 and esc != 47 and esc != 98 and esc != 102 {
                return -1
            }
        }
        set i = i + 1
    }
    return -1
}

fn pr_literal(s: Text, pos: Int, kind: Text) -> PrLiteral {
    start = j_ws(s, pos)
    first = j_char(s, start)
    bad = PrLiteral("", -1)
    if first < 0 {
        return bad
    }
    if kind == "Int" {
        var i = start
        if first == 45 {
            set i = i + 1
        }
        if j_char(s, i) == 48 and digit(j_char(s, i + 1)) {
            return bad
        }
        while digit(j_char(s, i)) {
            set i = i + 1
        }
        raw = slice(s, start, i)
        if not j_int(raw) or raw == "-0" {
            return bad
        }
        if raw == "-9223372036854775808" {
            return PrLiteral("(-9223372036854775807 - 1)", i)
        }
        return PrLiteral(raw, i)
    }
    if kind == "Bool" {
        if first == 116 and j_char(s, start + 1) == 114 and j_char(s, start + 2) == 117 and j_char(s, start + 3) == 101 {
            return PrLiteral("true", start + 4)
        }
        if first == 102 and j_char(s, start + 1) == 97 and j_char(s, start + 2) == 108 and j_char(s, start + 3) == 115 and j_char(s, start + 4) == 101 {
            return PrLiteral("false", start + 5)
        }
        return bad
    }
    if kind == "Text" and first == 34 {
        after = pr_text_end(s, start)
        if after < 0 {
            return bad
        }
        decoded = j_str(slice(s, start, after))
        var i = 0
        while i < byte_count(decoded) {
            if byte_at(decoded, i) >= 128 and line_break(decoded, i) {
                return bad
            }
            set i = i + 1
        }
        return PrLiteral(ev_quote(decoded), after)
    }
    if list_type(kind) and first == 91 {
        inner = element(kind)
        var i = start + 1
        var entries: List<Text> = []
        while i < byte_count(s) {
            value = pr_literal(s, i, inner)
            if value.after < 0 {
                return bad
            }
            set entries = append(entries, value.source)
            set i = j_ws(s, value.after)
            if j_char(s, i) == 93 {
                return PrLiteral("[" + text_join(entries, ", ") + "]", i + 1)
            }
            if j_char(s, i) != 44 {
                return bad
            }
            set i = i + 1
        }
    }
    return bad
}
