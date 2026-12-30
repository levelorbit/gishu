record FusionRange {
    low: Int,
    high: Int
}

fn fusion_range(node: IrTerm, counter: Int, high: Int) -> FusionRange {
    maximum = 9223372036854775807
    if node.op == "int" {
        return FusionRange(node.number, node.number)
    }
    if cache_named(node, counter) {
        return FusionRange(0, high)
    }
    unknown = FusionRange(1, 0)
    var a = FusionRange(0, 0)
    var op = node.op
    if op == "neg" {
        set op = "-"
    } else if gs_has(["+", "-", "*", "/", "%"], op) {
        set a = fusion_range(node.args[0], counter, high)
    } else {
        return FusionRange(-maximum - 1, maximum)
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
        value = ev_safe(op, left[i / 2], right[i % 2])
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

fn fusion_total(program: Program, d: Definition, term: IrTerm, counter: Int, limit: IrTerm) -> Bool {
    file = program.file
    if term.op == "int" or term.op == "bool" or term.op == "text" {
        return true
    }
    if term.op == "local" {
        return term.target == counter or term.target < d.body
    }
    if term.op == "index" or cache_builtin(file, term, "byte_at") {
        var bound = "len"
        if term.op == "builtin" {
            set bound = "byte_count"
        }
        return cache_builtin(file, limit, bound) and limit.args[0].op == "local" and cache_named(term.args[0], limit.args[0].target) and cache_named(term.args[1], counter)
    }
    if term.op == "call" {
        callee = program.definitions[native_lookup(program, word(file, term.start))]
        if len(native_substring(program, callee)) == 0 {
            return false
        }
    } else if term.op == "builtin" {
        if not gs_has(["len", "byte_count", "text_find"], word(file, term.start)) {
            return false
        }
    } else if gs_has(["neg", "+", "-", "%", "/", "*"], term.op) {
        var high = 9223372036854775806
        if limit.op == "int" and limit.number > 0 {
            set high = limit.number - 1
        }
        range = fusion_range(term, counter, high)
        if range.low > range.high {
            return false
        }
    } else if not gs_has(["field", "not", "and", "or", "==", "!=", "<", ">", "<=", ">="], term.op) {
        return false
    }
    var i = 0
    while i < len(term.args) {
        if not fusion_total(program, d, term.args[i], counter, limit) {
            return false
        }
        set i = i + 1
    }
    return true
}

fn fusion_rewrite(program: Program, d: Definition) -> Text {
    file = program.file
    if d.shape or d.body == d.end or word(file, d.body + 1) != "var" or not cache_budget(file, d) {
        return ""
    }
    lines = backend_body(program, d).lines
    if len(lines) < 6 or lines[0].op != "var" or lines[1].op != "var" {
        return ""
    }
    var writer = lines[0]
    var items = lines[1]
    if writer.value.op == "list" {
        set writer = lines[1]
        set items = lines[0]
    }
    if not cache_integer(writer.value, 0) or items.value.op != "list" or len(items.value.args) != 0 {
        return ""
    }
    loop = lines[2]
    index = writer.target
    producer = app_induction(loop)
    if len(producer) == 0 or producer[0].target != index or len(loop.yes) != 2 {
        return ""
    }
    limit = producer[1]
    if not fusion_total(program, d, limit, -1, limit) {
        return ""
    }
    choice = loop.yes[0]
    var push_row = choice
    if choice.op == "if" {
        if len(choice.yes) != 1 or len(choice.no) != 0 or not fusion_total(program, d, choice.value, index, limit) {
            return ""
        }
        set push_row = choice.yes[0]
    }
    addition = push_row.value
    if push_row.op != "set" or push_row.target != items.target or not native_forwards(program, addition, "append") or not cache_named(addition.args[0], items.target) {
        return ""
    }
    projected = addition.args[1]
    if not fusion_total(program, d, projected, index, limit) {
        return ""
    }
    var at = 3
    while at < len(lines) and lines[at].op == "var" {
        local = lines[at].value
        if not fusion_total(program, d, local, -1, limit) and (local.op != "list" or len(local.args) != 0) {
            return ""
        }
        set at = at + 1
    }
    if at + 1 >= len(lines) {
        return ""
    }
    consumer = lines[at]
    reading = app_induction(consumer)
    if len(reading) == 0 or not cache_builtin(file, reading[1], "len") or not cache_named(reading[1].args[0], items.target) {
        return ""
    }
    reader = reading[0].target
    var declaration = 3
    while declaration < at and lines[declaration].target != reader {
        set declaration = declaration + 1
    }
    if declaration >= at or not cache_integer(lines[declaration].value, 0) {
        return ""
    }
    advance = consumer.yes[len(consumer.yes) - 1]
    var projected_expression = word(file, index)
    var projected_binding = ""
    if not cache_named(projected, index) {
        set projected_expression = cache_prefix(file) + "row"
        set projected_binding = projected_expression + " = " + gs_span(file, addition.args[0].after + 1, projected.after) + "\n"
    }
    buffer = word(file, items.target)
    position = word(file, reader)
    var read = false
    var keep_index = false
    var body = ""
    var start = consumer.yes[0].start
    var i = start
    while i < d.end {
        token = word(file, i)
        if token == word(file, index) or i < advance.start and token == "set" and word(file, i + 1) == position {
            return ""
        }
        if token == buffer {
            if i >= advance.start or word(file, i - 1) == "." or not fusion_match(file, i + 1, ["[", position, "]"]) {
                return ""
            }
            set body = body + gs_span(file, start, i) + " " + projected_expression + " "
            set read = true
            set i = i + 4
            set start = i
        } else {
            if token == position and (i < advance.start or i >= advance.value.after) {
                set keep_index = true
            }
            set i = i + 1
        }
    }
    if not read {
        return ""
    }
    var code = gs_span(file, d.start, d.body + 1) + "\n" + gs_span(file, writer.start, writer.value.after) + "\n"
    set i = 3
    while i < at {
        if i != declaration or keep_index {
            set code = code + gs_span(file, lines[i].start, lines[i].value.after) + "\n"
        }
        set i = i + 1
    }
    set code = code + gs_span(file, loop.start, push_row.start) + "\n" + projected_binding + body + gs_span(file, start, advance.start) + "\n"
    if keep_index {
        set code = code + gs_span(file, advance.start, advance.value.after) + "\n"
    }
    set code = code + gs_span(file, addition.after, lines[3].start) + "\n" + gs_span(file, advance.value.after + 1, d.end)
    return gs_trim(fmt_native_source(code))
}
