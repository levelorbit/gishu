record FusionRange {
    low: Int,
    high: Int
}

fn fusion_range(node: Term, counter: Text, high: Int) -> FusionRange {
    maximum = 9223372036854775807
    if node.tag == "int" {
        return FusionRange(node.number, node.number)
    }
    if node.tag == "name" or node.tag == "index" {
        if node.op == counter {
            return FusionRange(0, high)
        }
        return FusionRange(-maximum - 1, maximum)
    }
    if node.tag == "group" {
        return fusion_range(node.args[0], counter, high)
    }
    unknown = FusionRange(1, 0)
    var a = FusionRange(0, 0)
    if node.tag == "binary" {
        set a = fusion_range(node.args[0], counter, high)
    } else if node.tag != "unary" {
        return unknown
    }
    b = fusion_range(node.args[len(node.args) - 1], counter, high)
    if a.low > a.high or b.low > b.high {
        return unknown
    }
    if node.op == "%" {
        if b.low <= 0 {
            return unknown
        }
        if a.low >= 0 {
            return FusionRange(0, b.high - 1)
        }
        return FusionRange(1 - b.high, b.high - 1)
    }
    if node.op == "/" and b.low <= 0 {
        return unknown
    }
    var low = maximum
    var upper = -maximum - 1
    left = [a.low, a.high]
    right = [b.low, b.high]
    var i = 0
    while i < 4 {
        value = ev_safe(node.op, left[i / 2], right[i % 2])
        if value.tag != 1 {
            return unknown
        }
        if value.num < low {
            set low = value.num
        }
        if value.num > upper {
            set upper = value.num
        }
        set i = i + 1
    }
    return FusionRange(low, upper)
}

fn fusion_match(file: File, start: Int, pattern: List<Text>) -> Bool {
    var i = 0
    while i < len(pattern) {
        if word(file, start + i) != pattern[i] {
            return false
        }
        set i = i + 1
    }
    return true
}

fn fusion_item(file: File, d: Definition, start: Int, after: Int, counter: Text, bound: Text, reader: Text, input: Text) -> Text {
    if after <= start or after - start > 96 {
        return ""
    }
    var item = ""
    var i = start
    while i < after {
        var s = word(file, i)
        if s == counter {
            set s = reader
        } else if s == input and fusion_match(file, i + 1, ["[", counter, "]"]) {
            set s = input + "[" + reader + "]"
            set i = i + 3
        } else if s != "(" and s != ")" and precedence(s) < 5 and not series_scalar(d, s) {
            return ""
        }
        set item = item + s + " "
        set i = i + 1
    }
    var high = 9223372036854775806
    if j_int(bound) {
        set high = j_num(bound) - 1
    }
    expr = syn_expr(file, start, 1)
    values = fusion_range(expr, counter, high)
    if expr.after != after or values.low > values.high {
        return ""
    }
    return item
}

fn fusion_rewrite(file: File, d: Definition) -> Text {
    if d.shape or d.body == d.end {
        return ""
    }
    var start = d.body + 1
    var writer = series_local(file, start)
    if writer.after != 0 {
        set start = writer.after
    }
    buffer = word(file, start + 1)
    if not fusion_match(file, start, ["var", buffer, ":", "List", "<", "Int", ">", "=", "[", "]"]) {
        return ""
    }
    var loop = start + 10
    if writer.after == 0 {
        set writer = series_local(file, loop)
        set loop = writer.after
    }
    if writer.initial != "0" or not fusion_match(file, loop, ["while", writer.name, "<"]) {
        return ""
    }
    var bound = word(file, loop + 3)
    var input = ""
    var open = loop + 4
    if bound == "len" {
        set input = word(file, loop + 5)
        slot = slot_of(d.fields, input)
        if slot < 0 or d.fields[slot].kind != "List<Int>" or not fusion_match(file, open, ["(", input, ")"]) {
            return ""
        }
        set open = open + 3
        set bound = "len(" + input + ")"
    } else if not series_scalar(d, bound) {
        return ""
    }
    if not fusion_match(file, open, ["{", "set", buffer, "=", "append", "(", buffer, ","]) {
        return ""
    }
    first = open + 8
    var end = first
    while end < d.end and word(file, end) != "set" {
        set end = end + 1
    }
    if not fusion_match(file, end - 1, [")", "set", writer.name, "=", writer.name, "+", "1", "}"]) {
        return ""
    }
    locals = end + 7
    var consumer = locals
    var zero: List<Text> = []
    while word(file, consumer) == "var" {
        local = series_local(file, consumer)
        if local.after == 0 or local.initial == buffer or local.initial == writer.name {
            return ""
        }
        if local.initial == "0" {
            set zero = append(zero, local.name)
        }
        set consumer = local.after
    }
    reader = word(file, consumer + 1)
    if not gs_has(zero, reader) or not fusion_match(file, consumer, ["while", reader, "<", "len", "(", buffer, ")", "{"]) {
        return ""
    }
    item = fusion_item(file, d, first, end - 1, writer.name, bound, reader, input)
    if item == "" {
        return ""
    }
    body = consumer + 8
    var nesting = 1
    var close = body
    while nesting > 0 and close < d.end {
        if word(file, close) == "{" {
            set nesting = nesting + 1
        } else if word(file, close) == "}" {
            set nesting = nesting - 1
        }
        set close = close + 1
    }
    increment = close - 7
    if increment < body or not fusion_match(file, increment, ["set", reader, "=", reader, "+", "1"]) {
        return ""
    }
    var code = gs_span(file, d.start, d.body + 1) + "\n" + gs_span(file, locals, consumer)
    set code = code + "\nwhile " + reader + " < " + bound + " {\n" + buffer + " = " + item + "\n"
    var saved = body
    var i = body
    while i < d.end {
        s = word(file, i)
        if s == writer.name or i < increment and s == "set" and word(file, i + 1) == reader {
            return ""
        }
        if s == buffer {
            if i >= increment or word(file, i - 1) == "." or not fusion_match(file, i + 1, ["[", reader, "]"]) {
                return ""
            }
            set code = code + gs_span(file, saved, i + 1) + " "
            set i = i + 4
            set saved = i
        } else {
            set i = i + 1
        }
    }
    if saved == body {
        return ""
    }
    return gs_trim(fmt_native_source(code + gs_span(file, saved, d.end)))
}
