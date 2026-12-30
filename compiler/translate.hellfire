fn native_literal_byte(file: File, lines: List<IrStatement>, argument: Int, value: Int) -> Int {
    var i = 0
    while i < len(lines) {
        line = lines[i]
        term = line.value
        if line.op == "return" and term.op == "text" {
            token = word(file, term.start)
            if byte_count(token) != 3 {
                return -2
            }
            return byte_at(token, 1)
        }
        if line.op != "if" or term.op != "<" or not cache_named(term.args[0], argument) or term.args[1].op != "int" {
            return -2
        }
        var arm = line.no
        if value < term.args[1].number {
            set arm = line.yes
        }
        result = native_literal_byte(file, arm, argument, value)
        if result != -1 {
            return result
        }
        set i = i + 1
    }
    return -1
}

fn native_ascii_table(program: Program, term: IrTerm, byte: Int, low: Int, high: Int) -> Int {
    file = program.file
    var offset = -1
    if cache_builtin(file, term, "slice") and term.args[0].op == "text" {
        left = term.args[1]
        right = term.args[2]
        if left.op != "-" or not cache_named(left.args[0], byte) or left.args[1].op != "int" or left.args[1].number > low {
            return -1
        }
        bias = left.args[1].number
        if right.op != "-" or not cache_named(right.args[0], byte) or not cache_integer(right.args[1], bias - 1) {
            return -1
        }
        table = word(file, term.args[0].start)
        if byte_count(table) < high - bias + 3 {
            return -1
        }
        var i = 0
        while i <= high - bias {
            c = byte_at(table, 1 + i)
            if c >= 128 or c == 92 {
                return -1
            }
            if i == low - bias {
                set offset = c
            }
            if i >= low - bias and c != offset + (i - (low - bias)) {
                return -1
            }
            set i = i + 1
        }
    } else if term.op == "call" and len(term.args) == 1 and cache_named(term.args[0], byte) {
        d = program.definitions[native_lookup(program, word(file, term.start))]
        if d.body == d.end or d.end - d.body > 2048 {
            return -1
        }
        tree = backend_body(program, d).lines
        var i = low
        while i <= high {
            c = native_literal_byte(file, tree, d.fields[0].position, i)
            if i == low {
                set offset = c
            }
            if c < 0 or c >= 128 or c != offset + (i - low) {
                return -1
            }
            set i = i + 1
        }
    }
    return offset
}

fn native_incremented(line: IrStatement, target: Int) -> Bool {
    rhs = line.value
    if line.op != "set" or rhs.op != "+" {
        return false
    }
    return cache_named(rhs.args[0], target) and cache_integer(rhs.args[1], 1) or cache_named(rhs.args[1], target) and cache_integer(rhs.args[0], 1)
}

fn native_advances(line: IrStatement, target: Int) -> Bool {
    return line.target == target and native_incremented(line, target)
}

fn native_translation(program: Program, loop: IrStatement) -> List<Int> {
    file = program.file
    if loop.op != "while" or loop.value.op != "<" or loop.value.args[0].op != "local" or len(loop.yes) != 2 {
        return []
    }
    pos = loop.value.args[0].target
    bound = loop.value.args[1]
    read = loop.yes[0]
    if read.op != "bind" or not cache_builtin(file, read.value, "byte_at") or read.value.args[0].op != "local" or not cache_named(read.value.args[1], pos) {
        return []
    }
    source = read.value.args[0].target
    if bound.op != "local" and (not cache_builtin(file, bound, "byte_count") or not cache_named(bound.args[0], source)) {
        return []
    }
    byte = read.target
    ascii = loop.yes[1]
    test = ascii.value
    if ascii.op != "if" or test.op != "<" or not cache_named(test.args[0], byte) or not cache_integer(test.args[1], 128) or len(ascii.yes) != 2 {
        return []
    }
    advance = ascii.yes[1]
    if not native_advances(advance, pos) {
        return []
    }
    replace = ascii.yes[0]
    if replace.op != "if" or replace.value.op != "and" or len(replace.no) != 0 or len(replace.yes) != 3 {
        return []
    }
    lo = replace.value.args[0]
    hi = replace.value.args[1]
    if lo.op != ">=" or hi.op != "<=" or not cache_named(lo.args[0], byte) or not cache_named(hi.args[0], byte) or lo.args[1].op != "int" or hi.args[1].op != "int" {
        return []
    }
    lower = lo.args[1].number
    upper = hi.args[1].number
    if lower > upper or upper >= 128 {
        return []
    }
    pending = replace.yes[2]
    if not native_incremented(pending, pos) or pending.target == pos or cache_named(bound, pending.target) or cache_named(bound, pos) {
        return []
    }
    gap = replace.yes[0]
    if gap.op != "if" or len(gap.yes) != 1 or len(gap.no) != 0 or gap.value.op != "<" or not cache_named(gap.value.args[0], pending.target) or not cache_named(gap.value.args[1], pos) {
        return []
    }
    copy = gap.yes[0]
    out = replace.yes[1]
    if copy.op != "set" or out.op != "set" or copy.target != out.target or source == out.target or copy.value.op != "+" or out.value.op != "+" {
        return []
    }
    if not cache_named(copy.value.args[0], out.target) or not cache_named(out.value.args[0], out.target) {
        return []
    }
    part = copy.value.args[1]
    if not cache_builtin(file, part, "slice") or not cache_named(part.args[0], source) or not cache_named(part.args[1], pending.target) or not cache_named(part.args[2], pos) {
        return []
    }
    replacement = native_ascii_table(program, out.value.args[1], byte, lower, upper)
    if replacement < 0 {
        return []
    }
    return [out.target, source, pos, pending.target, lower, upper, replacement]
}

fn ir_translation(scope: IrContext, code: List<IrAction>, line: IrStatement, tag: Text, done: Text, loop: Int) -> IrResult {
    match = native_translation(scope.program, line)
    if len(match) == 0 or match[0] != scope.builder {
        return ir_stop()
    }
    output = ir_slot(scope, match[0])
    source = ir_slot(scope, match[1])
    index = ir_slot(scope, match[2])
    pending = ir_slot(scope, match[3])
    if output < 0 or source < 0 or index < 0 or pending < 0 {
        return ir_stop()
    }
    read = line.yes[0]
    branch = line.yes[1]
    byte = ir_lower(scope, code, read.value)
    if byte.slot < 0 {
        return ir_stop()
    }
    child = IrContext(scope.program, append(scope.locals, IrLocal(read.target, byte.slot, false)), scope.prefix, scope.caller, scope.fuel, scope.builder)
    other = tag + "scalar"
    test = ir_jump(child, byte.code, branch.value, false, other)
    if test.slot < 0 {
        return ir_stop()
    }
    limit = ir_lower(scope, test.code, line.value.args[1])
    if limit.slot < 0 {
        return ir_stop()
    }
    config = ir_const(limit.code, match[4] + 256 * match[5] + 65536 * match[6])
    run = ir_call(config.code, "_gi_translate", [output, source, index, limit.slot, pending, config.slot])
    var ops = append(run.code, ir_unknown("set", [output, run.slot], 0, "", false))
    for_index = ir_add(ops, IrAction("readback", [], 1, "", 0, 9223372036854775807, false))
    set ops = append(for_index.code, ir_unknown("set", [index, for_index.slot], 0, "", false))
    for_pending = ir_add(ops, ir_unknown("readback", [], 2, "", false))
    set ops = append(for_pending.code, ir_unknown("set", [pending, for_pending.slot], 0, "", false))
    set ops = append(ops, ir_marker("jump", tag + "next", 0))
    set ops = append(ops, ir_marker("label", other, loop))
    fallback = ir_statements(child, ops, branch.no)
    if fallback.slot < 0 {
        return ir_stop()
    }
    set ops = append(fallback.code, ir_marker("label", tag + "next", loop))
    set ops = append(ops, ir_marker("back", tag, loop))
    return ir_add(ops, ir_marker("label", done, loop))
}
