fn native_list_edit(file: File, value: IrTerm) -> Bool {
    return cache_builtin(file, value, "append") or cache_builtin(file, value, "put") or cache_builtin(file, value, "reserve")
}

fn ir_list_edits(file: File, lines: List<IrStatement>, first: Int, id: Int) -> IrBody {
    invalid = IrBody(-1, [])
    if first >= len(lines) {
        return invalid
    }
    line = lines[first]
    last = first + 1 == len(lines)
    if line.op == "return" and last {
        value = line.value
        if cache_named(value, id) {
            return IrBody(0, [])
        }
        if native_list_edit(file, value) and cache_named(value.args[0], id) {
            return IrBody(1, [IrStatement("set", line.start, id, value, [], [])])
        }
        return invalid
    }
    if line.op == "bind" and scalar(line.value.kind) {
        tail = ir_list_edits(file, lines, first + 1, id)
        if tail.after <= 0 {
            return invalid
        }
        return IrBody(tail.after, scalar_append([line], tail.lines))
    }
    if line.op != "if" or last != (len(line.no) > 0) {
        return invalid
    }
    yes = ir_list_edits(file, line.yes, 0, id)
    if yes.after < 0 {
        return invalid
    }
    var no = invalid
    if last {
        set no = ir_list_edits(file, line.no, 0, id)
    } else {
        set no = ir_list_edits(file, lines, first + 1, id)
    }
    if no.after < 0 {
        return invalid
    }
    return IrBody(yes.after + no.after, [IrStatement("if", line.start, -1, line.value, yes.lines, no.lines)])
}

fn native_prior_value(file: File, edit: IrTerm, arg: IrTerm, adjacent: Bool) -> Bool {
    if cache_builtin(file, arg, "len") {
        return true
    }
    if arg.op != "index" {
        return false
    }
    subscript = arg.args[1]
    if adjacent and cache_builtin(file, edit, "append") {
        growth_limit = (9223372036854775807 - 32) / (2 * 16)
        return subscript.op == "int" and subscript.number < growth_limit and (edit.args[1].op == "text" or ir_simple(edit.args[1]))
    }
    if not cache_builtin(file, edit, "put") or not ir_simple(edit.args[2]) {
        return false
    }
    at = edit.args[1]
    return at.op == "local" and cache_named(subscript, at.target) or at.op == "int" and cache_integer(subscript, at.number)
}

fn native_edit_chain(program: Program, line: IrStatement) -> IrStatement {
    var term = line.value
    var edits: List<IrTerm> = []
    var first = term
    while term.op == "builtin" or term.op == "call" {
        set first = native_forwarded(program, term)
        if not native_list_edit(program.file, first) {
            return line
        }
        set edits = append(edits, term)
        set term = term.args[0]
    }
    if len(edits) < 2 or not cache_named(term, line.target) {
        return line
    }
    var steps: List<IrStatement> = []
    var i = 0
    while i + 1 < len(edits) {
        edit = edits[i]
        var args = edit.args
        var j = 1
        while j < len(args) {
            arg = args[j]
            if native_reads(arg, line.target) {
                adjacent = j == 1 and i + 2 == len(edits)
                if not native_prior_value(program.file, first, arg, adjacent) or not cache_named(arg.args[0], line.target) {
                    return line
                }
                set steps = append(steps, IrStatement("bind", arg.start, arg.start, arg, [], []))
                prior = IrTerm(arg.kind, "local", arg.start, arg.after, arg.start, 0, [])
                set args = put(args, j, prior)
            }
            set j = j + 1
        }
        changed = IrTerm(edit.kind, edit.op, edit.start, edit.after, edit.target, edit.number, put(args, 0, term))
        set edits = put(edits, i, changed)
        set i = i + 1
    }
    set i = len(edits)
    while i > 0 {
        set i = i - 1
        edit = edits[i]
        set steps = append(steps, IrStatement("set", edit.start, line.target, edit, [], []))
    }
    return IrStatement("edits", line.start, line.target, line.value, steps, [])
}
