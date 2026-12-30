fn minimum(a: Int, b: Int) -> Int {
    if a < b {
        return a
    }
    return b
}

fn maximum(a: Int, b: Int) -> Int {
    if a > b {
        return a
    }
    return b
}

fn clamp(value: Int, lower: Int, upper: Int) -> Int {
    if lower > upper {
        fail("InvalidRange")
    }
    return minimum(upper, maximum(lower, value))
}

fn sum(values: List<Int>) -> Int {
    var total = 0
    var i = 0
    while i < len(values) {
        set total = total + values[i]
        set i = i + 1
    }
    return total
}

fn join(parts: List<Text>, separator: Text) -> Text {
    return text_join(parts, separator)
}

fn matches_at(value: Text, part: Text, offset: Int) -> Bool {
    return text_matches_at(value, part, offset)
}

fn starts_with(value: Text, prefix: Text) -> Bool {
    return matches_at(value, prefix, 0)
}

fn ends_with(value: Text, suffix: Text) -> Bool {
    return matches_at(value, suffix, byte_count(value) - byte_count(suffix))
}

fn next_scalar(value: Text, offset: Int) -> Int {
    if offset == byte_count(value) {
        return offset
    }
    lead = byte_at(value, offset)
    if lead < 128 {
        return offset + 1
    }
    if lead < 192 {
        fail("Utf8Boundary")
    }
    if lead < 224 {
        return offset + 2
    }
    if lead < 240 {
        return offset + 3
    }
    return offset + 4
}

fn previous_scalar(value: Text, offset: Int) -> Int {
    if offset == 0 {
        return 0
    }
    if offset != byte_count(value) and byte_at(value, offset) / 64 == 2 {
        fail("Utf8Boundary")
    }
    var i = offset - 1
    while byte_at(value, i) / 64 == 2 {
        set i = i - 1
    }
    return i
}

fn scalar_at(value: Text, offset: Int) -> Int {
    lead = byte_at(value, offset)
    if lead < 128 {
        return lead
    }
    if lead < 192 {
        fail("Utf8Boundary")
    }
    second = byte_at(value, offset + 1) - 128
    if lead < 224 {
        return (lead - 192) * 64 + second
    }
    third = byte_at(value, offset + 2) - 128
    if lead < 240 {
        return (lead - 224) * 4096 + second * 64 + third
    }
    return (lead - 240) * 262144 + second * 4096 + third * 64 + byte_at(value, offset + 3) - 128
}

fn split(value: Text, separator: Text) -> List<Text> {
    if separator == "" {
        fail("EmptySeparator")
    }
    var parts: List<Text> = []
    var start = 0
    var i = text_find(value, separator)
    while i >= 0 {
        set parts = append(parts, slice(value, start, i))
        set start = i + byte_count(separator)
        set i = text_find_from(value, separator, start)
    }
    return append(parts, slice(value, start, byte_count(value)))
}

fn replace_all(value: Text, part: Text, replacement: Text) -> Text {
    if part == "" {
        fail("EmptySeparator")
    }
    var i = text_find(value, part)
    if i < 0 {
        return value
    }
    var result = ""
    var start = 0
    while i >= 0 {
        set result = result + slice(value, start, i)
        set result = result + replacement
        set start = i + byte_count(part)
        set i = text_find_from(value, part, start)
    }
    set result = result + slice(value, start, byte_count(value))
    return result
}

fn parse_int(value: Text) -> Int {
    negative = byte_count(value) > 0 and byte_at(value, 0) == 45
    var i = 0
    if negative {
        set i = 1
    }
    if i == byte_count(value) {
        fail("Expected Int")
    }
    var number = 0
    while i < byte_count(value) {
        decimal = byte_at(value, i) - 48
        if decimal < 0 or decimal > 9 {
            fail("Expected Int")
        }
        set number = number * 10 - decimal
        set i = i + 1
    }
    if negative {
        return number
    }
    return -number
}
