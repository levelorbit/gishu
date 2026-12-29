record VrDivision {
    quotient: Text,
    remainder: Text
}

fn vr_compare(a: Text, b: Text) -> Int {
    if byte_count(a) != byte_count(b) {
        return byte_count(a) - byte_count(b)
    }
    var i = 0
    while i < byte_count(a) {
        delta = byte_at(a, i) - byte_at(b, i)
        if delta != 0 {
            return delta
        }
        set i = i + 1
    }
    return 0
}

fn vr_min(a: Text, b: Text) -> Text {
    if vr_compare(a, b) < 0 {
        return a
    }
    return b
}

fn vr_to_int(a: Text) -> Int {
    var value = 0
    var i = 0
    while i < byte_count(a) {
        set value = value * 10 + (byte_at(a, i) - 48)
        set i = i + 1
    }
    return value
}

fn vr_clean(a: Text) -> Text {
    var i = 0
    while i + 1 < byte_count(a) and byte_at(a, i) == 48 {
        set i = i + 1
    }
    return slice(a, i, byte_count(a))
}

fn vr_sum(a: Text, b: Text) -> Text {
    if b == "0" {
        return a
    }
    if a == "0" {
        return b
    }
    if byte_count(a) < 19 and byte_count(b) < 19 {
        return text(vr_to_int(a) + vr_to_int(b))
    }
    var i = byte_count(a)
    var j = byte_count(b)
    var carry = 0
    var result = ""
    while i > 0 or j > 0 or carry > 0 {
        if i > 0 {
            set i = i - 1
            set carry = carry + (byte_at(a, i) - 48)
        }
        if j > 0 {
            set j = j - 1
            set carry = carry + (byte_at(b, j) - 48)
        }
        set result = text(carry % 10) + result
        set carry = carry / 10
    }
    return result
}

fn vr_diff(a: Text, b: Text) -> Text {
    if b == "0" {
        return a
    }
    if vr_compare(a, b) < 0 {
        return "-" + vr_diff(b, a)
    }
    var i = byte_count(a)
    var j = byte_count(b)
    var borrow = 0
    var result = ""
    while i > 0 {
        set i = i - 1
        var n = byte_at(a, i) - 48 - borrow
        if j > 0 {
            set j = j - 1
            set n = n - (byte_at(b, j) - 48)
        }
        set borrow = 0
        if n < 0 {
            set n = n + 10
            set borrow = 1
        }
        set result = text(n) + result
    }
    return vr_clean(result)
}

fn vr_mul(a: Text, b: Text) -> Text {
    if a == "0" or b == "0" {
        return "0"
    }
    if a == "1" {
        return b
    }
    if b == "1" {
        return a
    }
    if byte_count(a) + byte_count(b) <= 18 {
        return text(vr_to_int(a) * vr_to_int(b))
    }
    var digits: List<Int> = []
    while len(digits) < byte_count(a) + byte_count(b) {
        set digits = append(digits, 0)
    }
    var i = byte_count(a)
    while i > 0 {
        set i = i - 1
        left = byte_at(a, i) - 48
        var j = byte_count(b)
        var carry = 0
        while j > 0 {
            set j = j - 1
            n = left * (byte_at(b, j) - 48) + digits[i + j + 1] + carry
            set digits = put(digits, i + j + 1, n % 10)
            set carry = n / 10
        }
        set digits = put(digits, i, carry)
    }
    var result = ""
    while i < len(digits) {
        if digits[i] != 0 or i != 0 {
            set result = result + text(digits[i])
        }
        set i = i + 1
    }
    return result
}

fn vr_div(a: Text, b: Text) -> VrDivision {
    if vr_compare(a, b) < 0 {
        return VrDivision("0", a)
    }
    if b == "1" {
        return VrDivision(a, "0")
    }
    if byte_count(a) < 19 {
        n = vr_to_int(a)
        divisor = vr_to_int(b)
        return VrDivision(text(n / divisor), text(n % divisor))
    }
    var rest = "0"
    var quotient = ""
    var i = 0
    while i < byte_count(a) {
        if rest == "0" {
            set rest = ""
        }
        set rest = rest + slice(a, i, i + 1)
        var n = 0
        while vr_compare(rest, b) >= 0 {
            set rest = vr_diff(rest, b)
            set n = n + 1
        }
        set quotient = quotient + text(n)
        set i = i + 1
    }
    return VrDivision(vr_clean(quotient), rest)
}

fn vr_magnitude(n: Int) -> Text {
    s = text(n)
    if n < 0 {
        return slice(s, 1, byte_count(s))
    }
    return s
}

fn vr_width(choice: ParamSpec) -> Text {
    bounds = choice.ranges[0]
    if bounds.low < 0 and bounds.high >= 0 {
        return vr_sum(vr_sum(vr_magnitude(bounds.low), text(bounds.high)), "1")
    }
    return vr_sum(text(bounds.high - bounds.low), "1")
}

fn vr_size(choices: List<ParamSpec>) -> Text {
    var total = "1"
    var i = 0
    while i < len(choices) {
        set total = vr_mul(total, vr_width(choices[i]))
        set i = i + 1
    }
    return total
}

fn vr_offset(low: Int, delta: Text) -> Int {
    if low < 0 {
        magnitude = vr_magnitude(low)
        if vr_compare(delta, magnitude) >= 0 {
            return vr_to_int(vr_diff(delta, magnitude))
        }
    }
    return low + vr_to_int(delta)
}

fn vr_first(choices: List<ParamSpec>) -> List<Int> {
    var values: List<Int> = []
    var i = 0
    while i < len(choices) {
        set values = append(values, choices[i].ranges[0].low)
        set i = i + 1
    }
    return values
}

fn vr_pick(choices: List<ParamSpec>, total: Text, i: Int, n: Int) -> List<Int> {
    var tuple = vr_first(choices)
    if i == 0 or n <= 1 {
        return tuple
    }
    product = vr_mul(vr_diff(total, "1"), text(i))
    var ordinal = vr_div(product, text(n - 1)).quotient
    var j = len(choices)
    while j > 0 and ordinal != "0" {
        set j = j - 1
        part = vr_div(ordinal, vr_width(choices[j]))
        set tuple = put(tuple, j, vr_offset(tuple[j], part.remainder))
        set ordinal = part.quotient
    }
    return tuple
}

fn vr_sample(choices: List<ParamSpec>, i: Int, n: Int) -> List<Int> {
    total = vr_size(choices)
    return vr_pick(choices, total, i, vr_to_int(vr_min(total, text(n))))
}

fn vr_group(n: Text) -> Text {
    var result = ""
    var i = 0
    while i < byte_count(n) {
        if i != 0 and (byte_count(n) - i) % 3 == 0 {
            set result = result + ","
        }
        set result = result + slice(n, i, i + 1)
        set i = i + 1
    }
    return result
}

fn vr_count(n: Text) -> Text {
    if vr_compare(n, "18446744073709551615") > 0 {
        return j_quote(n)
    }
    return n
}
