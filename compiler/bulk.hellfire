fn native_resized(program: Program, lines: List<IrStatement>, start: Int, target: Int) -> Bool {
    var i = start
    while i < len(lines) {
        line = lines[i]
        if line.op == "set" and line.target == target {
            if not native_forwards(program, line.value, "put") or not cache_named(line.value.args[0], target) {
                return true
            }
        }
        if native_resized(program, line.yes, 0, target) or native_resized(program, line.no, 0, target) {
            return true
        }
        set i = i + 1
    }
    return false
}

fn native_line(program: Program, lines: List<IrStatement>, at: Int, ranked: Bool) -> IrStatement {
    file = program.file
    line = lines[at]
    if ranked {
        return IrStatement(line.op, line.start, line.target, line.value.args[0], line.yes, line.no)
    }
    if line.op == "set" and list_type(line.value.kind) and len(line.value.args) > 0 {
        head = line.value.args[0]
        if head.op == "builtin" or head.op == "call" {
            return native_edit_chain(program, line)
        }
    }
    if line.op != "var" or line.value.op != "list" or len(line.value.args) != 0 or at + 1 == len(lines) {
        return line
    }
    loop = lines[at + 1]
    if loop.op != "while" or len(loop.yes) != 1 or loop.value.op != "<" and loop.value.op != ">" {
        return line
    }
    var left = 0
    if loop.value.op == ">" {
        set left = 1
    }
    size = loop.value.args[left]
    count = loop.value.args[1 - left]
    if not cache_builtin(file, size, "len") or not cache_named(size.args[0], line.target) {
        return line
    }
    if count.op != "local" and count.op != "int" {
        if not (cache_builtin(file, count, "len") or cache_builtin(file, count, "byte_count")) or count.args[0].op != "local" or count.args[0].target == line.target {
            return line
        }
    }
    change = loop.yes[0]
    if change.op != "set" or change.target != line.target or not native_forwards(program, change.value, "append") or not cache_named(change.value.args[0], line.target) {
        return line
    }
    value = change.value.args[1]
    if not ir_simple(value) or native_resized(program, lines, at + 2, line.target) {
        return line
    }
    fill = IrTerm(line.value.kind, "fill", line.value.start, change.value.after, -1, 0, [count, value])
    return IrStatement("var", line.start, line.target, fill, [], [])
}

fn ir_bulk_guard(scope: IrContext, code: List<IrAction>, line: IrStatement, terms: List<Int>, guard: IrTerm, slow: Text, index: Int, limit: Int) -> IrResult {
    match = native_last_match(line, terms, guard)
    if len(match) == 0 {
        return ir_jump(scope, code, guard, true, slow)
    }
    target = ir_slot(scope, match[0])
    if target < 0 {
        return ir_stop()
    }
    retry = "Lmatch" + text(line.start)
    end = retry + "end"
    test = ir_jump(scope, code, guard, false, end)
    if test.slot < 0 {
        return ir_stop()
    }
    var ops = append(test.code, ir_unknown("set", [index, limit], 0, "", false))
    loop = len(ops)
    set ops = append(ops, ir_marker("loop", retry, loop))
    set ops = append(ops, ir_unknown("cbz", [index], 0, end, false))
    previous = ir_add(ops, IrAction("-", [index], 1, "", 0, 9223372036854775806, true))
    set ops = append(previous.code, ir_unknown("set", [index, previous.slot], limit, "below", false))
    retry_test = ir_jump(scope, ops, line.yes[0].value.args[1], false, retry)
    if retry_test.slot < 0 {
        return ir_stop()
    }
    set ops = append(retry_test.code, ir_unknown("back", [], loop, retry, true))
    set ops = append(ops, ir_unknown("set", [target, index], 0, "", false))
    return ir_add(ops, ir_marker("label", end, len(code)))
}

fn ir_fresh_loop(code: List<IrAction>, index: Int, output: Int, end: Int) -> Bool {
    start = code[code[index].args[0]]
    var list = code[code[output].args[0]]
    if output == end and list.mark == "_gi_reserve" {
        set list = code[list.args[0]]
    }
    if start.op != "const" or start.number != 0 or list.op != "call" or list.mark != "_gi_empty" {
        return false
    }
    first = ir_min(index, output)
    var labels: List<Text> = []
    var i = end
    while i > first + 1 {
        set i = i - 1
        item = code[i]
        if item.op == "loop" or item.op == "set" and (item.args[0] == index or item.args[0] == output) {
            return false
        }
        if item.op == "label" {
            set labels = append(labels, item.mark)
            if code[i - 1].op == "jump" {
                var prior = i
                while prior > item.number and not ir_marked(labels, code[prior - 1].mark) {
                    set prior = prior - 1
                }
                if prior > item.number {
                    set i = prior
                }
            }
        }
    }
    return true
}

fn ir_reserved_loop(scope: IrContext, code: List<IrAction>, line: IrStatement, index: Int, output: Int) -> Int {
    var at = len(code) - 1
    if index == at {
        set at = at - 1
        if code[index].args[0] == at and code[at].op == "const" {
            set at = at - 1
        }
    }
    if at >= 1 and code[at].op == "set" and code[at].args[0] == output and code[at].args[1] == output {
        set at = at - 1
    }
    if at < 1 {
        return -1
    }
    write = code[at]
    call = code[at - 1]
    if call.op != "call" or call.mark != "_gi_reserve" or len(call.args) != 3 {
        return -1
    }
    if at == output {
        if write.args[0] != at - 1 {
            return -1
        }
    } else if write.op != "set" or write.args[0] != output or write.args[1] != at - 1 or call.args[0] != output {
        return -1
    }
    if ir_lower(scope, code, line.value.args[1]).slot != call.args[1] or not ir_fresh_loop(code, index, output, at) {
        return -1
    }
    return at - 1
}

fn ir_bulk_path(scope: IrContext, code: List<IrAction>, line: IrStatement, tag: Text, done: Text) -> List<IrAction> {
    if line.value.op != "<" or line.value.args[0].op != "local" or len(line.yes) < 2 or len(line.yes) > 3 {
        return code
    }
    var kernel = "_gi_range"
    var params: List<Int> = []
    var guard_body = line.yes
    var extra = len(guard_body) - 2
    var output = -1
    var rows = -1
    terms = native_progression(scope.program, line)
    if len(terms) > 0 {
        set output = ir_slot(scope, terms[0])
    } else {
        sparse = len(line.yes) == 3
        filters = cache_rows(scope.program, line, sparse)
        if len(filters) != 1 {
            return code
        }
        filter = filters[0]
        keys = ir_slot(scope, filter.keys)
        query = ir_slot(scope, filter.query)
        set rows = ir_slot(scope, filter.bound)
        if keys < 0 or query < 0 or rows < 0 or code[rows].op == "directory" {
            return code
        }
        set guard_body = line.yes[len(line.yes) - 2].yes
        set extra = len(guard_body) - 1
        set output = ir_slot(scope, filter.hits)
        set kernel = "_gi_borrow_filter"
        set params = [keys, query]
        if sparse {
            set kernel = "_gi_borrow_filter_rows"
            set params = append(params, rows)
        }
    }
    index = ir_slot(scope, line.value.args[0].target)
    if output < 0 or index < 0 or code[index].op != "var" or code[output].op != "var" {
        return code
    }
    slow = tag + "scalar"
    fresh = ir_fresh_loop(code, index, output, len(code))
    if fresh and len(terms) > 0 and extra == 0 and code[output].args[0] == output - 1 {
        limit = ir_lower(scope, code, line.value.args[1])
        adjacent = output + 1 == len(code) or index + 1 == len(code) and (index == output + 1 or index == output + 2 and code[output + 1].op == "const")
        if adjacent and limit.slot >= 0 and limit.slot < output - 1 and len(limit.code) == len(code) {
            built = put(code, output - 1, ir_unknown("call", [limit.slot], 0, "_gi_range", false))
            size = ir_load(built, output, 16)
            finished = append(size.code, ir_unknown("set", [index, size.slot], 0, "", false))
            return finished
        }
    }
    if not fresh and len(terms) > 0 and extra == 0 {
        reserve_at = ir_reserved_loop(scope, code, line, index, output)
        if reserve_at >= 0 {
            size = code[reserve_at].args[1]
            var built = put(code, reserve_at, ir_unknown("call", [size], 0, "_gi_reserved_range", false))
            if reserve_at == output - 1 {
                set built = put(built, code[reserve_at].args[0], ir_unknown("dead", [], 0, "", true))
            }
            finished = append(built, ir_unknown("set", [index, size], 0, "", false))
            return finished
        }
    }
    if not fresh and len(terms) > 0 and line.yes[len(line.yes) - 2].value.op == "call" {
        return code
    }
    var empty = code
    if not fresh {
        initial = append(code, ir_unknown("cbnz", [index], 0, slow, false))
        length = ir_load(initial, output, 16)
        set empty = append(length.code, ir_unknown("cbnz", [length.slot], 0, slow, false))
    }
    upper = ir_lower(scope, empty, line.value.args[1])
    if upper.slot < 0 {
        return code
    }
    var ops = upper.code
    if len(params) == 0 {
        set params = [upper.slot]
        if terms[3] == 0 {
            set ops = append(ops, ir_unknown("<=", [upper.slot], 0, done, false))
        }
    } else if len(params) == 2 and rows != params[0] {
        count = ir_load(ops, params[0], 16)
        set ops = append(count.code, ir_unknown("!=", [count.slot, upper.slot], 0, slow, false))
    }
    if extra > 0 {
        tests = cache_guard(guard_body, line, extra)
        if len(tests) == 0 {
            return code
        }
        check = ir_bulk_guard(scope, ops, line, terms, tests[0], slow, index, upper.slot)
        if check.slot < 0 {
            return code
        }
        set ops = check.code
    }
    values = ir_call(ops, kernel, params)
    set ops = values.code
    if not fresh {
        set ops = append(ops, ir_drop(output))
    }
    set ops = append(ops, ir_unknown("set", [output, values.slot], 0, "", false))
    set ops = append(ops, ir_unknown("set", [index, upper.slot], 0, "", false))
    set ops = append(ops, ir_marker("jump", done, 0))
    return append(ops, ir_marker("label", slow, len(code)))
}
