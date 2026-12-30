fn ir_reads_field(term: IrTerm, target: Int, field: Int) -> Bool {
    if field >= 0 and term.op == "field" and cache_named(term.args[0], target) {
        return term.number == field
    }
    if cache_named(term, target) {
        return true
    }
    var i = 0
    while i < len(term.args) {
        if ir_reads_field(term.args[i], target, field) {
            return true
        }
        set i = i + 1
    }
    return false
}

fn ir_uses_field(lines: List<IrStatement>, first: Int, end: Int, target: Int, field: Int, earlier: Bool) -> Bool {
    var i = first
    while i < end {
        line = lines[i]
        if (not earlier or line.op != "return" and not scalar(line.value.kind)) and ir_reads_field(line.value, target, field) {
            return true
        }
        if ir_uses_field(line.yes, 0, len(line.yes), target, field, earlier) or ir_uses_field(line.no, 0, len(line.no), target, field, earlier) {
            return true
        }
        set i = i + 1
    }
    return false
}

fn ir_inspects(program: Program, callee: Definition, parameter: Int, field: Int, nested: Bool) -> Bool {
    if callee.end == callee.body or not ir_body_fits(program.file, callee) {
        return true
    }
    body = backend_body(program, callee)
    if body.after != callee.end {
        return true
    }
    target = callee.fields[parameter].position
    if not nested {
        return ir_uses_field(body.lines, 0, len(body.lines), target, field, false)
    }
    lines = snapshot_lines(body.lines, [])
    var i = 0
    while i < len(lines) {
        value = lines[i].value
        if lines[i].op == "return" and native_nested(program, value, target) == field {
            return true
        }
        if ir_reads_field(value, target, field) {
            if value.op != "call" {
                return true
            }
            nested_call = program.definitions[native_lookup(program, word(program.file, value.start))]
            var j = 0
            while j < len(value.args) {
                part = value.args[j]
                if cache_named(part, target) {
                    if j == 0 and native_consumes(program, nested_call) or ir_inspects(program, nested_call, j, field, false) {
                        return true
                    }
                } else if ir_reads_field(part, target, field) {
                    return true
                }
                set j = j + 1
            }
        }
        set i = i + 1
    }
    return false
}

record IrCapture {
    term: IrTerm,
    saved: List<IrStatement>
}

fn ir_capture(file: File, term: IrTerm, root: Int, field: Int, saved: List<IrStatement>) -> IrCapture {
    leaf = term.op == "field" and scalar(term.kind) and ir_local_field(term.args[0], root, field)
    width = cache_builtin(file, term, "byte_count") and term.args[0].op == "local"
    size = cache_builtin(file, term, "len") and list_type(term.args[0].kind) and ir_local_field(term.args[0], root, field)
    if leaf or width or size {
        line = IrStatement("bind", term.start, term.start, term, [], [])
        return IrCapture(column_local(term.kind, term.start), append(saved, line))
    }
    var prior = saved
    var args = term.args
    var i = 0
    while i < len(args) {
        part = ir_capture(file, args[i], root, field, prior)
        if len(part.saved) > len(prior) {
            set prior = part.saved
            set args = put(args, i, part.term)
        }
        set i = i + 1
    }
    if len(prior) == len(saved) {
        return IrCapture(term, saved)
    }
    return IrCapture(IrTerm(term.kind, term.op, term.start, term.after, term.target, term.number, args), prior)
}

fn ir_move_tail(program: Program, root: Int, field: Int, tail: IrStatement, earlier: IrStatement) -> List<IrStatement> {
    term = tail.value
    if tail.op != "return" or term.op != "call" or len(term.args) == 0 or not cache_named(term.args[0], root) {
        return []
    }
    callee = program.definitions[native_lookup(program, word(program.file, term.start))]
    if not native_consumes(program, callee) or native_nested(program, term, root) == field or ir_inspects(program, callee, 0, field, true) {
        return []
    }
    planned = ir_capture(program.file, term, root, field, [])
    var i = 1
    while i < len(planned.term.args) {
        if ir_reads_field(planned.term.args[i], root, field) {
            return []
        }
        set i = i + 1
    }
    result = IrStatement("return", tail.start, tail.target, planned.term, [], [])
    return append(append(planned.saved, earlier), result)
}

fn ir_last_member(program: Program, d: Definition, lines: List<IrStatement>, at: Int) -> List<IrStatement> {
    line = lines[at]
    term = line.value
    if line.op != "bind" or term.op != "call" or len(term.args) == 0 or len(term.args) > 8 or term.kind != term.args[0].kind {
        return []
    }
    owner = d.fields[0].position
    member = term.args[0]
    if member.op != "field" or not cache_named(member.args[0], owner) {
        return []
    }
    field = member.number
    if ir_uses_field(lines, 0, at, owner, field, true) {
        return []
    }
    var i = 1
    while i < len(term.args) {
        if ir_reads_field(term.args[i], owner, field) {
            return []
        }
        set i = i + 1
    }
    var rewritten = lines
    var captured: List<IrStatement> = []
    if list_type(term.kind) and at + 2 == len(lines) and lines[at + 1].op == "return" {
        tail = lines[at + 1]
        reads = ir_capture(program.file, tail.value, owner, field, [])
        if len(reads.saved) > 0 {
            set captured = reads.saved
            set rewritten = put(lines, at + 1, IrStatement("return", tail.start, tail.target, reads.term, [], []))
        }
    }
    set i = 1
    while i < len(d.fields) {
        if not scalar(d.fields[i].kind) and (d.fields[i].kind != "Text" or native_uses_after(rewritten, at + 1, d.fields[i].position)) {
            return []
        }
        set i = i + 1
    }
    moved = IrTerm(term.kind, "move", term.start, term.after, term.target, term.number, term.args)
    replacement = IrStatement("bind", line.start, line.target, moved, [], [])
    if list_type(term.kind) {
        if not native_edits_list(program, program.definitions[native_lookup(program, word(program.file, term.start))]) or ir_uses_field(rewritten, at + 1, len(rewritten), owner, field, false) {
            return []
        }
        var planned: List<IrStatement> = []
        set i = 0
        while i < at {
            prior = lines[i]
            if prior.op == "bind" and not scalar(prior.value.kind) and native_uses_after(rewritten, at + 1, prior.target) {
                set planned = append(planned, IrStatement("var", prior.start, prior.target, prior.value, [], []))
            } else {
                set planned = append(planned, prior)
            }
            set i = i + 1
        }
        set planned = append(scalar_append(planned, captured), replacement)
        set i = at + 1
        while i < len(rewritten) {
            set planned = append(planned, rewritten[i])
            set i = i + 1
        }
        return planned
    }
    if at != 0 or len(lines) != 2 or not native_consumes(program, program.definitions[native_lookup(program, word(program.file, term.start))]) {
        return []
    }
    return ir_move_tail(program, owner, field, lines[1], replacement)
}

fn ir_member_plan(program: Program, d: Definition, lines: List<IrStatement>) -> List<IrStatement> {
    if native_consumes(program, d) {
        var i = 0
        while i + 1 < len(lines) {
            planned = ir_last_member(program, d, lines, i)
            if len(planned) > 0 {
                return planned
            }
            set i = i + 1
        }
    }
    return []
}

fn ir_move_member(scope: IrContext, code: List<IrAction>, term: IrTerm) -> IrResult {
    source = term.args[0]
    layout = scope.program.definitions[native_lookup(scope.program, source.args[0].kind)]
    at = ir_const(code, native_field_offset(layout, source.number))
    child = ir_call(at.code, "_gi_take_member", [0, at.slot])
    return ir_record_call(scope, child.code, term, true, [child.slot])
}
