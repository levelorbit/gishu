fn j_char(s: Text, i: Int) -> Int {
    if i < 0 or i >= byte_count(s) {
        return -1
    }
    return byte_at(s, i)
}

fn j_quote(s: Text) -> Text {
    hex = "0123456789abcdef"
    var out = "\""
    var i = 0
    var start = 0
    while i < byte_count(s) {
        c = byte_at(s, i)
        if c < 32 or c == 34 or c == 92 {
            set out = out + slice(s, start, i)
            set start = i + 1
            if c == 34 or c == 92 {
                set out = out + "\\" + slice(s, i, start)
            } else if c == 10 {
                set out = out + "\\n"
            } else if c == 13 {
                set out = out + "\\r"
            } else if c == 9 {
                set out = out + "\\t"
            } else if c == 8 {
                set out = out + "\\b"
            } else if c == 12 {
                set out = out + "\\f"
            } else {
                set out = out + "\\u00" + slice(hex, c / 16, c / 16 + 1) + slice(hex, c % 16, c % 16 + 1)
            }
        }
        set i = i + 1
    }
    set out = out + slice(s, start, i)
    return out + "\""
}

fn j_ws(s: Text, start: Int) -> Int {
    var i = start
    while i < byte_count(s) {
        c = byte_at(s, i)
        if c != 32 and c != 9 and c != 10 and c != 13 {
            return i
        }
        set i = i + 1
    }
    return i
}

fn j_hex(s: Text, start: Int) -> Int {
    var v = 0
    var i = start
    while i < start + 4 {
        c = j_char(s, i)
        set v = v * 16
        if digit(c) {
            set v = v + c - 48
        } else if c >= 97 and c <= 102 {
            set v = v + c - 87
        } else if c >= 65 and c <= 70 {
            set v = v + c - 55
        } else {
            fail("InvalidJson  Expected four hexadecimal digits")
        }
        set i = i + 1
    }
    return v
}

fn j_string_after(s: Text, start: Int) -> Int {
    if j_char(s, start) != 34 {
        fail("InvalidJson  Expected a quoted string")
    }
    var i = start + 1
    while i < byte_count(s) {
        c = byte_at(s, i)
        if c == 34 {
            return i + 1
        }
        if c < 32 {
            fail("InvalidJson  Unexpected control character")
        }
        if c == 92 {
            set i = i + 1
            esc = j_char(s, i)
            if esc == 117 {
                value = j_hex(s, i + 1)
                set i = i + 4
                if value >= 55296 and value < 56320 {
                    if j_char(s, i + 1) != 92 or j_char(s, i + 2) != 117 {
                        fail("InvalidJson  Missing low surrogate")
                    }
                    low = j_hex(s, i + 3)
                    if low < 56320 or low > 57343 {
                        fail("InvalidJson  Invalid low surrogate")
                    }
                    set i = i + 6
                } else if value >= 56320 and value < 57344 {
                    fail("InvalidJson  Unpaired low surrogate")
                }
            } else if escaped(esc) < 0 and esc != 47 and esc != 98 and esc != 102 {
                fail("InvalidJson  Unknown escape sequence")
            }
        }
        set i = i + 1
    }
    fail("InvalidJson  Unterminated string")
}

fn j_str(raw: Text) -> Text {
    if j_char(raw, 0) != 34 {
        return ""
    }
    after = j_string_after(raw, 0)
    var i = 1
    var start = i
    var out = ""
    while i < after - 1 {
        if byte_at(raw, i) == 92 {
            set out = out + slice(raw, start, i)
            c = byte_at(raw, i + 1)
            set i = i + 2
            if c == 117 {
                var point = j_hex(raw, i)
                set i = i + 4
                if point >= 55296 and point < 56320 {
                    set point = 65536 + (point - 55296) * 1024 + j_hex(raw, i + 2) - 56320
                    set i = i + 6
                }
                set out = out + os_scalar(point)
            } else if c == 47 {
                set out = out + "/"
            } else if c == 98 {
                set out = out + os_scalar(8)
            } else if c == 102 {
                set out = out + os_scalar(12)
            } else {
                set out = out + os_scalar(escaped(c))
            }
            set start = i
        } else {
            set i = i + 1
        }
    }
    return out + slice(raw, start, i)
}

fn j_digits(s: Text, start: Int) -> Int {
    var i = start
    while i < byte_count(s) and digit(byte_at(s, i)) {
        set i = i + 1
    }
    if i == start {
        fail("InvalidJson  Expected a decimal digit")
    }
    return i
}

fn j_end(s: Text, start: Int, level: Int) -> Int {
    if level > 256 {
        fail("InvalidJson  Too many levels of nesting")
    }
    c = j_char(s, start)
    if c == 34 {
        return j_string_after(s, start)
    }
    if c == 91 or c == 123 {
        var i = j_ws(s, start + 1)
        if j_char(s, i) == c + 2 {
            return i + 1
        }
        while i < byte_count(s) {
            if c == 123 {
                set i = j_ws(s, j_string_after(s, i))
                if j_char(s, i) != 58 {
                    fail("InvalidJson  Missing colon in object")
                }
                set i = j_ws(s, i + 1)
            }
            set i = j_ws(s, j_end(s, i, level + 1))
            if j_char(s, i) == c + 2 {
                return i + 1
            }
            if j_char(s, i) != 44 {
                fail("InvalidJson  Expected a comma or closing delimiter")
            }
            set i = j_ws(s, i + 1)
        }
        fail("InvalidJson  Unexpected end of input")
    }
    if c == 110 or c == 116 or c == 102 {
        var token = "null"
        if c == 116 {
            set token = "true"
        }
        if c == 102 {
            set token = "false"
        }
        var k = 0
        while k < byte_count(token) {
            if j_char(s, start + k) != byte_at(token, k) {
                fail("InvalidJson  Invalid literal")
            }
            set k = k + 1
        }
        return start + k
    }
    var i = start
    if c == 45 {
        set i = i + 1
    }
    if j_char(s, i) == 48 {
        set i = i + 1
    } else {
        set i = j_digits(s, i)
    }
    if j_char(s, i) == 46 {
        set i = j_digits(s, i + 1)
    }
    if j_char(s, i) == 101 or j_char(s, i) == 69 {
        set i = i + 1
        if j_char(s, i) == 45 or j_char(s, i) == 43 {
            set i = i + 1
        }
        set i = j_digits(s, i)
    }
    return i
}

fn j_parse(s: Text) -> Text {
    start = j_ws(s, 0)
    after = j_end(s, start, 0)
    if j_ws(s, after) != byte_count(s) {
        fail("InvalidJson  Trailing data after value")
    }
    return slice(s, start, after)
}

fn j_int(raw: Text) -> Bool {
    negative = j_char(raw, 0) == 45
    var i = 0
    if negative {
        set i = 1
    }
    if i == byte_count(raw) {
        return false
    }
    var v = 0
    while i < byte_count(raw) {
        c = byte_at(raw, i)
        if not digit(c) or v < -922337203685477580 or v == -922337203685477580 and (c > 56 or c == 56 and not negative) {
            return false
        }
        set v = v * 10 - (c - 48)
        set i = i + 1
    }
    return true
}

fn j_num(raw: Text) -> Int {
    if raw == "" or raw == "null" {
        return 0
    }
    if not j_int(raw) {
        fail("InvalidInteger  Expected an Int in the signed 64-bit range")
    }
    negative = byte_at(raw, 0) == 45
    var i = 0
    if negative {
        set i = 1
    }
    var v = 0
    while i < byte_count(raw) {
        set v = v * 10 - (byte_at(raw, i) - 48)
        set i = i + 1
    }
    if negative {
        return v
    }
    return -v
}

fn j_array(raw: Text) -> List<Text> {
    var items: List<Text> = []
    if j_char(raw, 0) != 91 {
        return items
    }
    var i = j_ws(raw, 1)
    while j_char(raw, i) != 93 {
        after = j_end(raw, i, 0)
        set items = append(items, slice(raw, i, after))
        set i = j_ws(raw, after)
        if j_char(raw, i) == 44 {
            set i = j_ws(raw, i + 1)
        } else if j_char(raw, i) != 93 {
            fail("InvalidJson  Expected a comma or closing bracket")
        }
    }
    return items
}

fn j_keys(raw: Text) -> List<Text> {
    var keys: List<Text> = []
    if j_char(raw, 0) != 123 {
        return keys
    }
    var i = j_ws(raw, 1)
    while j_char(raw, i) != 125 {
        after = j_string_after(raw, i)
        key = j_str(slice(raw, i, after))
        var k = 0
        while k < len(keys) {
            if keys[k] == key {
                fail("InvalidJson  Duplicate object key '" + key + "'")
            }
            set k = k + 1
        }
        set keys = append(keys, key)
        set i = j_ws(raw, after)
        if j_char(raw, i) != 58 {
            fail("InvalidJson  Expected a colon")
        }
        set i = j_ws(raw, j_end(raw, j_ws(raw, i + 1), 0))
        if j_char(raw, i) == 44 {
            set i = j_ws(raw, i + 1)
        } else if j_char(raw, i) != 125 {
            fail("InvalidJson  Expected a comma or closing brace")
        }
    }
    return keys
}

fn j_get(obj: Text, key: Text) -> Text {
    if j_char(obj, 0) != 123 {
        return ""
    }
    var i = j_ws(obj, 1)
    while j_char(obj, i) != 125 {
        after = j_string_after(obj, i)
        name = j_str(slice(obj, i, after))
        set i = j_ws(obj, after)
        if j_char(obj, i) != 58 {
            fail("InvalidJson  Expected a colon")
        }
        set i = j_ws(obj, i + 1)
        stop = j_end(obj, i, 0)
        if name == key {
            return slice(obj, i, stop)
        }
        set i = j_ws(obj, stop)
        if j_char(obj, i) != 44 {
            return ""
        }
        set i = j_ws(obj, i + 1)
    }
    return ""
}

fn j_join(parts: List<Text>) -> Text {
    var out = "["
    var i = 0
    while i < len(parts) {
        if i > 0 {
            set out = out + ","
        }
        set out = out + parts[i]
        set i = i + 1
    }
    return out + "]"
}

fn j_equal(a: Text, b: Text) -> Bool {
    if a == b {
        return true
    }
    c = j_char(a, 0)
    if j_char(b, 0) != c {
        return false
    }
    if c == 34 {
        return j_str(a) == j_str(b)
    }
    if c == 91 {
        left = j_array(a)
        right = j_array(b)
        if len(left) != len(right) {
            return false
        }
        var i = 0
        while i < len(left) {
            if not j_equal(left[i], right[i]) {
                return false
            }
            set i = i + 1
        }
        return true
    }
    if c == 123 {
        keys = j_keys(a)
        if len(keys) != len(j_keys(b)) {
            return false
        }
        var i = 0
        while i < len(keys) {
            if not j_equal(j_get(a, keys[i]), j_get(b, keys[i])) {
                return false
            }
            set i = i + 1
        }
        return true
    }
    return false
}
