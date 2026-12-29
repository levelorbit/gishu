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
    var result = ""
    var i = 0
    while i < len(parts) {
        if i > 0 {
            set result = result + separator
        }
        set result = result + parts[i]
        set i = i + 1
    }
    return result
}

fn matches_at(value: Text, part: Text, offset: Int) -> Bool {
    if offset < 0 or offset > byte_count(value) - byte_count(part) {
        return false
    }
    var i = 0
    while i < byte_count(part) {
        if byte_at(value, offset + i) != byte_at(part, i) {
            return false
        }
        set i = i + 1
    }
    return true
}

fn starts_with(value: Text, prefix: Text) -> Bool {
    return matches_at(value, prefix, 0)
}

fn ends_with(value: Text, suffix: Text) -> Bool {
    return matches_at(value, suffix, byte_count(value) - byte_count(suffix))
}

fn split(value: Text, separator: Text) -> List<Text> {
    if separator == "" {
        fail("EmptySeparator")
    }
    var parts: List<Text> = []
    var i = 0
    var start = 0
    while i <= byte_count(value) - byte_count(separator) {
        if matches_at(value, separator, i) {
            set parts = append(parts, slice(value, start, i))
            set i = i + byte_count(separator)
            set start = i
        } else {
            set i = i + 1
        }
    }
    return append(parts, slice(value, start, byte_count(value)))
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
