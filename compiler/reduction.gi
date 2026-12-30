record ReductionSource {
    body: Int,
    input: Int,
    index: Int,
    alias: Int
}

fn reduction_total(file: File, source: ReductionSource, term: IrTerm) -> Bool {
    op = term.op
    if op == "int" or op == "bool" or op == "text" {
        return true
    }
    if op == "local" {
        return term.target < source.body or term.target == source.index or term.target == source.alias
    }
    if op == "index" or cache_builtin(file, term, "byte_at") {
        return source.input >= 0 and cache_named(term.args[0], source.input) and cache_named(term.args[1], source.index)
    }
    if op == "+" {
        return cache_named(term.args[0], source.index) and cache_integer(term.args[1], 1)
    }
    if op == "%" or op == "/" {
        if term.args[1].op != "int" or term.args[1].number <= 0 {
            return false
        }
    } else if op == "builtin" {
        if not cache_builtin(file, term, "len") and not cache_builtin(file, term, "byte_count") and not cache_builtin(file, term, "text_find") {
            return false
        }
    } else if comparison_operator(op) {
        if not scalar(term.args[0].kind) and term.args[0].kind != "Text" {
            return false
        }
    } else if op != "field" and op != "and" and op != "or" and op != "not" {
        return false
    }
    var i = 0
    while i < len(term.args) {
        if not reduction_total(file, source, term.args[i]) {
            return false
        }
        set i = i + 1
    }
    return true
}

fn reduction_progress(loop: IrStatement, writer: IrStatement) -> Bool {
    if writer.op != "var" or loop.op != "while" or loop.value.op != "<" {
        return false
    }
    if not cache_named(loop.value.args[0], writer.target) or len(loop.yes) < 2 {
        return false
    }
    advance = loop.yes[len(loop.yes) - 1]
    return native_advances(advance, writer.target)
}

fn reduction_loop(loop: IrStatement, writer: IrStatement) -> Bool {
    return cache_integer(writer.value, 0) and reduction_progress(loop, writer)
}

fn reduction_fuse(body: IrBody, writer: IrStatement, seed: IrStatement, updates: List<IrStatement>, result: IrTerm) -> IrBody {
    loop = body.lines[2]
    slot = len(loop.yes) - 2
    choice = loop.yes[slot]
    var steps: List<IrStatement> = []
    if slot == 1 {
        set steps = [loop.yes[0]]
    }
    if choice.op == "if" {
        set steps = append(steps, IrStatement("if", choice.start, -1, choice.value, updates, []))
    } else {
        var i = 0
        while i < len(updates) {
            set steps = append(steps, updates[i])
            set i = i + 1
        }
    }
    fused = IrStatement("while", loop.start, -1, loop.value, append(steps, loop.yes[slot + 1]), [])
    last = body.lines[len(body.lines) - 1]
    return IrBody(body.after, [seed, writer, fused, IrStatement("return", last.start, -1, result, [], [])])
}

fn reduction_at(reader: IrStatement, item: IrTerm) -> Bool {
    return item.op == "index" and cache_named(item.args[0], reader.value.args[1].args[0].target) and cache_named(item.args[1], reader.value.args[0].target)
}

fn reduction_scalar(file: File, source: ReductionSource, reader: IrStatement, term: IrTerm, fields: List<IrTerm>) -> List<IrTerm> {
    if not scalar(term.kind) {
        return []
    }
    op = term.op
    if op == "field" and len(fields) > 0 and (cache_named(term.args[0], source.alias) or reduction_at(reader, term.args[0])) {
        return [IrTerm(term.kind, "local", term.start, term.after, fields[term.number].start, 0, [])]
    }
    if precedence(op) == 0 and op != "not" and op != "neg" {
        if reduction_total(file, source, term) {
            return [term]
        }
        return []
    }
    if (op == "/" or op == "%") and (term.args[1].op != "int" or term.args[1].number <= 0) {
        return []
    }
    var args: List<IrTerm> = []
    var i = 0
    while i < len(term.args) {
        part = reduction_scalar(file, source, reader, term.args[i], fields)
        if len(part) == 0 {
            return []
        }
        set args = append(args, part[0])
        set i = i + 1
    }
    return [IrTerm(term.kind, op, term.start, term.after, term.target, term.number, args)]
}

fn reduction_assignment(line: IrStatement) -> IrStatement {
    if line.op == "if" and len(line.yes) == 1 and len(line.no) == 0 {
        return line.yes[0]
    }
    return line
}

fn reduction_fields(file: File, source: ReductionSource, fields: List<IrTerm>, seed: Int, reader: IrStatement) -> List<IrStatement> {
    width = len(reader.yes)
    var alias = -1
    if width == 3 {
        first = reader.yes[0]
        if first.op != "bind" or not reduction_at(reader, first.value) {
            return []
        }
        set alias = first.target
    } else if width != 2 {
        return []
    }
    var steps: List<IrStatement> = []
    var i = 0
    while i < len(fields) {
        field = fields[i]
        value = reduction_scalar(file, source, reader, field, [])
        if len(value) == 0 {
            return []
        }
        set steps = append(steps, IrStatement("bind", field.start, field.start, field, [], []))
        set i = i + 1
    }
    use = ReductionSource(source.body, -1, seed, alias)
    choice = reader.yes[width - 2]
    update = reduction_assignment(choice)
    if update.op != "set" or update.target != seed {
        return []
    }
    folded = reduction_scalar(file, use, reader, update.value, fields)
    if len(folded) == 0 {
        return []
    }
    store = IrStatement("set", update.start, seed, folded[0], [], [])
    if choice.op == "if" {
        guard = reduction_scalar(file, use, reader, choice.value, fields)
        if len(guard) == 0 {
            return []
        }
        return append(steps, IrStatement("if", choice.start, -1, guard[0], [store], []))
    }
    return append(steps, store)
}

fn reduction_order(term: IrTerm, target: Int) -> IrTerm {
    if term.kind == "Int" and (term.op == "+" or term.op == "*") and cache_named(term.args[1], target) {
        return IrTerm(term.kind, term.op, term.start, term.after, term.target, term.number, [term.args[1], term.args[0]])
    }
    return term
}

fn reduction_body(file: File, d: Definition, body: IrBody) -> IrBody {
    lines = body.lines
    n = len(lines)
    if body.after != d.end or n != 4 and n != 7 or lines[n - 1].op != "return" {
        return body
    }
    if d.result != "Int" and not list_type(d.result) {
        return body
    }
    var buffer = 0
    if lines[1].value.op == "list" {
        set buffer = 1
    }
    items = lines[buffer]
    writer = lines[1 - buffer]
    loop = lines[2]
    if items.op != "var" or items.value.op != "list" or len(items.value.args) != 0 or not reduction_loop(loop, writer) {
        return body
    }
    limit = loop.value.args[1]
    var input = -1
    if cache_builtin(file, limit, "len") or cache_builtin(file, limit, "byte_count") {
        arg = limit.args[0]
        if arg.op != "local" or arg.target >= d.body or arg.kind == "Text" and not cache_builtin(file, limit, "byte_count") {
            return body
        }
        set input = arg.target
    } else if n != 7 or limit.op != "local" or limit.kind != "Int" or limit.target >= d.body {
        return body
    }
    width = len(loop.yes)
    var alias = -1
    if width == 3 {
        set alias = loop.yes[0].target
    } else if width != 2 {
        return body
    }
    source = ReductionSource(d.body, input, writer.target, alias)
    if width == 3 and (loop.yes[0].op != "bind" or not reduction_total(file, source, loop.yes[0].value)) {
        return body
    }
    choice = loop.yes[width - 2]
    if choice.op == "if" and not reduction_total(file, source, choice.value) {
        return body
    }
    push_row = reduction_assignment(choice)
    addition = push_row.value
    if push_row.op != "set" or push_row.target != items.target or not cache_builtin(file, addition, "append") or not cache_named(addition.args[0], items.target) {
        return body
    }
    projected = addition.args[1]
    if (n != 7 or projected.op != "record") and not reduction_total(file, source, projected) {
        return body
    }
    last = lines[n - 1]
    if list_type(d.result) {
        if n != 4 or limit.args[0].kind == "Text" or choice.op == "if" or not cache_named(last.value, items.target) {
            return body
        }
        sized = IrTerm(items.value.kind, "reserve", items.value.start, items.value.after, -1, 0, [items.value, limit])
        initial = IrStatement("var", items.start, items.target, sized, [], [])
        return IrBody(body.after, [initial, writer, loop, last])
    }
    if n == 4 {
        if not cache_builtin(file, last.value, "len") or not cache_named(last.value.args[0], items.target) {
            return body
        }
        if choice.op != "if" {
            return IrBody(body.after, [IrStatement("return", last.start, -1, limit, [], [])])
        }
        count = IrStatement("var", items.start, items.target, writer.value, [], [])
        value = IrTerm("Int", "local", items.target, items.target + 1, items.target, 0, [])
        unit = IrTerm("Int", "int", choice.start, choice.start + 1, -1, 1, [])
        increment = IrTerm("Int", "+", addition.start, addition.after, -1, 0, [value, unit])
        return reduction_fuse(body, writer, count, [IrStatement("set", choice.start, count.target, increment, [], [])], value)
    }
    reader = lines[5]
    var init = 3
    if cache_named(last.value, lines[4].target) {
        set init = 4
    }
    seed = lines[init]
    cursor = lines[7 - init]
    if seed.op != "var" or not cache_named(last.value, seed.target) or not ir_simple(seed.value) {
        return body
    }
    if seed.value.op == "local" and seed.value.target >= d.body {
        return body
    }
    reset = cursor.op == "set" and cursor.target == writer.target and cache_integer(cursor.value, 0)
    if not reduction_loop(reader, cursor) and not (reset and reduction_loop(reader, writer)) {
        return body
    }
    size = reader.value.args[1]
    if not cache_builtin(file, size, "len") or not cache_named(size.args[0], items.target) {
        return body
    }
    if projected.op == "record" {
        steps = reduction_fields(file, source, projected.args, seed.target, reader)
        if len(steps) == 0 {
            return body
        }
        return reduction_fuse(body, writer, seed, steps, last.value)
    }
    if len(reader.yes) != 2 {
        return body
    }
    consume = reader.yes[0]
    result = reduction_order(consume.value, seed.target)
    if consume.op != "set" or consume.target != seed.target or precedence(result.op) < 5 {
        return body
    }
    item = result.args[1]
    if not cache_named(result.args[0], seed.target) or not reduction_at(reader, item) {
        return body
    }
    update = IrTerm("Int", result.op, result.start, result.after, -1, 0, [result.args[0], projected])
    return reduction_fuse(body, writer, seed, [IrStatement("set", choice.start, seed.target, update, [], [])], last.value)
}

record ReductionSum {
    parameter: Int,
    first: Int,
    period: Int
}

fn reduction_factor(sum: ReductionSum) -> Int {
    if sum.period == 0 {
        return sum.first
    }
    return sum.period / 2 * (sum.period - 1 + sum.period % 2)
}

fn reduction_ascending(loop: IrStatement) -> IrStatement {
    test = loop.value
    if loop.op == "while" and test.op == ">" and test.args[1].op == "local" {
        less = IrTerm(test.kind, "<", test.start, test.after, test.target, test.number, [test.args[1], test.args[0]])
        return IrStatement(loop.op, loop.start, loop.target, less, loop.yes, loop.no)
    }
    return loop
}

fn reduction_sum(d: Definition, body: IrBody) -> List<ReductionSum> {
    lines = body.lines
    if d.result != "Int" or body.after != d.end or len(lines) != 4 or lines[3].op != "return" {
        return []
    }
    var seed = lines[0]
    var index = lines[1]
    if cache_named(lines[3].value, index.target) {
        set seed = lines[1]
        set index = lines[0]
    }
    if seed.op != "var" or not cache_integer(seed.value, 0) or not cache_named(lines[3].value, seed.target) {
        return []
    }
    loop = reduction_ascending(lines[2])
    if not reduction_progress(loop, index) or index.value.op != "int" or index.value.number < 0 {
        return []
    }
    limit = loop.value.args[1]
    if limit.op != "local" or limit.kind != "Int" or limit.target >= d.body {
        return []
    }
    width = len(loop.yes)
    update = loop.yes[width - 2]
    change = reduction_order(update.value, seed.target)
    if update.op != "set" or update.target != seed.target or change.op != "+" or not cache_named(change.args[0], seed.target) {
        return []
    }
    var term = change.args[1]
    if width == 3 {
        alias = loop.yes[0]
        if alias.op != "bind" or not cache_named(term, alias.target) {
            return []
        }
        set term = alias.value
    } else if width != 2 {
        return []
    }
    var first = index.value.number
    if first == 1 {
        set first = 0
    }
    var period = 0
    if term.op == "%" and first == 0 and term.args[1].op == "int" and term.args[1].number > 0 {
        if term.args[1].number <= 4294967296 {
            set period = term.args[1].number
        }
        set term = term.args[0]
    }
    if not cache_named(term, index.target) {
        return []
    }
    var parameter = 0
    while parameter < len(d.fields) and d.fields[parameter].position != limit.target {
        set parameter = parameter + 1
    }
    if parameter == len(d.fields) {
        return []
    }
    if lines[2].value.op == ">" and (first > 0 or period > 1) {
        return []
    }
    return [ReductionSum(parameter, first, period)]
}

fn reduction_counter(lines: List<IrStatement>, at: Int) -> Int {
    if at < 2 {
        return -1
    }
    line = reduction_ascending(lines[at])
    if line.op != "while" or line.value.op != "<" or line.value.args[0].op != "local" {
        return -1
    }
    width = len(line.yes)
    if width != 2 and (width != 3 or line.yes[0].op != "bind") {
        return -1
    }
    guard = line.yes[width - 2]
    if guard.op != "if" or len(guard.yes) != 1 or len(guard.no) != 0 {
        return -1
    }
    a = lines[at - 1]
    b = lines[at - 2]
    if a.op != "var" or b.op != "var" or not cache_integer(a.value, 0) or not cache_integer(b.value, 0) {
        return -1
    }
    cursor = line.value.args[0].target
    counter = guard.yes[0].target
    if not (a.target == cursor and b.target == counter or b.target == cursor and a.target == counter) or not native_advances(guard.yes[0], counter) or not native_advances(line.yes[width - 1], cursor) {
        return -1
    }
    return counter
}

record Frequency {
    parameter: Int,
    period: Int,
    first: Int,
    width: Int,
    inverse: Bool
}

fn reduction_frequency(d: Definition, body: IrBody) -> List<Frequency> {
    lines = body.lines
    if d.result != "Int" or body.after != d.end or len(lines) != 4 or lines[3].op != "return" {
        return []
    }
    counter = reduction_counter(lines, 2)
    if counter < 0 or not cache_named(lines[3].value, counter) {
        return []
    }
    loop = reduction_ascending(lines[2])
    limit = loop.value.args[1]
    if limit.op != "local" or limit.target >= d.body {
        return []
    }
    var parameter = 0
    while parameter < len(d.fields) and d.fields[parameter].position != limit.target {
        set parameter = parameter + 1
    }
    steps = loop.yes
    var test = steps[len(steps) - 2].value
    predicate = len(steps) == 3 and cache_named(test, steps[0].target)
    if predicate {
        set test = steps[0].value
    }
    if parameter == len(d.fields) or not comparison_operator(test.op) {
        return []
    }
    var op = test.op
    var source = test.args[0]
    var bound = test.args[1]
    if source.op == "int" {
        set source = bound
        set bound = test.args[0]
        set op = reverse_comparison(op)
    }
    if len(steps) == 3 and not predicate {
        if not cache_named(source, steps[0].target) {
            return []
        }
        set source = steps[0].value
    }
    var period = 9223372036854775807
    if source.op == "%" and source.args[1].op == "int" and source.args[1].number > 0 {
        set period = source.args[1].number
        set source = source.args[0]
    }
    if bound.op != "int" or not cache_named(source, loop.value.args[0].target) {
        return []
    }
    cut = ir_min(period, bound.number)
    if op == "==" or op == "!=" {
        var width = 0
        if cut < period {
            set width = 1
        }
        return [Frequency(parameter, period, cut, width, op == "!=")]
    }
    var width = cut
    if cut < period and (op == "<=" or op == ">") {
        set width = cut + 1
    }
    return [Frequency(parameter, period, 0, width, op == ">" or op == ">=")]
}
