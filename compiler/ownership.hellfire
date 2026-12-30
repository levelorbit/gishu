fn native_edits_list(program: Program, d: Definition) -> Bool {
    if d.shape or d.end == d.body or len(d.fields) == 0 or d.result != d.fields[0].kind or not list_type(d.result) or not ir_body_fits(program.file, d) {
        return false
    }
    body = backend_body(program, d)
    return body.after == d.end and ir_list_edits(program.file, body.lines, 0, d.fields[0].position).after > 0
}

fn native_takes(program: Program, d: Definition) -> Bool {
    return native_consumes(program, d) or native_edits_list(program, d)
}

fn native_consumes(program: Program, d: Definition) -> Bool {
    if d.shape or d.body == d.end or len(d.fields) == 0 or d.fields[0].kind != d.result {
        return false
    }
    at = native_lookup(program, d.result)
    return at >= 0 and program.definitions[at].compact
}

fn native_local_record(program: Program, callee: Definition, index: Int, actual: IrTerm) -> Bool {
    if actual.op != "record" or callee.shape or callee.body == callee.end or index < 0 or index >= len(callee.fields) {
        return false
    }
    parameter = callee.fields[index]
    if parameter.kind != actual.kind or index == 0 and native_consumes(program, callee) {
        return false
    }
    layout = program.definitions[native_lookup(program, actual.kind)]
    if not layout.compact or len(layout.fields) < 1 or len(layout.fields) > 8 or len(layout.fields) != len(actual.args) {
        return false
    }
    var i = 0
    while i < len(layout.fields) {
        if not scalar(layout.fields[i].kind) {
            return false
        }
        set i = i + 1
    }
    return native_projections(program.file, parameter.name, callee.body + 1, false, 0)
}

fn native_update_field(program: Program, slot: Int, field: Int, item: Expr) -> Text {
    target = access("ldr", slot) + "mov x1, #" + text(32 + field * 8) + "\n"
    if len(item.parts) > 0 and item.kind != "Text" and not list_type(item.kind) and program.definitions[native_lookup(program, item.kind)].compact {
        return native_pack_words(item.parts, target + "bl _gi_update_member8\n")
    }
    return item.code + "mov x2, x0\n" + target + "mov x3, #" + pointer_flag(item.kind) + "\nbl _gi_set_member\n"
}

fn native_rebuild(program: Program, slot: Int, parts: List<Expr>) -> Text {
    base = access("ldr", slot)
    var changed = -1
    var i = 0
    while i < len(parts) {
        item = parts[i]
        var load = item.loan
        if scalar(item.kind) {
            set load = item.code
        }
        if load != base + "ldr x0, [x0, #" + text(32 + i * 8) + "]\n" {
            if changed >= 0 {
                return native_pack_words(parts, base + "bl _gi_update_record8\n")
            }
            set changed = i
        }
        set i = i + 1
    }
    if changed < 0 {
        return base
    }
    return native_update_field(program, slot, changed, parts[changed])
}

fn native_setter(program: Program, d: Definition, layout: Definition) -> Int {
    file = program.file
    if len(d.fields) != 2 or word(file, d.body + 1) != "return" or word(file, d.body + 2) != layout.name or word(file, d.body + 3) != "(" {
        return -1
    }
    var changed = -1
    var pos = d.body + 4
    var i = 0
    while i < len(layout.fields) {
        if i > 0 {
            if word(file, pos) != "," {
                return -1
            }
            set pos = pos + 1
        }
        if word(file, pos) == d.fields[1].name {
            if changed >= 0 or layout.fields[i].kind != d.fields[1].kind {
                return -1
            }
            set changed = i
            set pos = pos + 1
        } else {
            if word(file, pos) != d.fields[0].name or word(file, pos + 1) != "." or word(file, pos + 2) != layout.fields[i].name {
                return -1
            }
            set pos = pos + 3
        }
        set i = i + 1
    }
    if pos + 2 != d.end or word(file, pos) != ")" {
        return -1
    }
    return changed
}

fn native_transfer(program: Program, locals: List<Binding>, slot: Int, start: Int, value: Expr) -> Text {
    file = program.file
    target = locals[slot]
    if target.borrowed or target.kind != value.kind or word(file, start + 1) != "(" {
        return ""
    }
    at = native_lookup(program, value.kind)
    if at < 0 or not program.definitions[at].compact {
        return ""
    }
    layout = program.definitions[at]
    if word(file, start) == layout.name and len(value.parts) == len(layout.fields) {
        return native_rebuild(program, slot, value.parts)
    }
    if word(file, start + 2) != target.name or word(file, start + 3) != "," and word(file, start + 3) != ")" {
        return ""
    }
    index = native_lookup(program, word(file, start))
    if index < 0 {
        return ""
    }
    d = program.definitions[index]
    if d.result != value.kind or not native_consumes(program, d) {
        return ""
    }
    field = native_setter(program, d, layout)
    if field >= 0 {
        item = expression(program, locals, start + 4, 1, 1, layout.fields[field].kind)
        if item.after + 1 == value.after {
            return native_update_field(program, slot, field, item)
        }
        return ""
    }
    owned = call_expr(program, locals, start, 0, target.kind, true)
    if owned.after != value.after {
        return ""
    }
    return owned.code
}

fn ir_edit_member(scope: IrContext, code: List<IrAction>, term: IrTerm, owner: Int, field: Int, offset: Int) -> IrResult {
    if len(term.args) == 0 or len(term.args) > 8 {
        return ir_stop()
    }
    source = term.args[0]
    if source.op != "field" or source.number != field or not ir_self(scope, source.args[0], owner) {
        return ir_stop()
    }
    name = word(scope.program.file, term.start)
    d = scope.program.definitions[native_lookup(scope.program, name)]
    if not native_consumes(scope.program, d) {
        return ir_stop()
    }
    var ops = code
    var args = [-1]
    while len(args) < len(term.args) {
        argument = term.args[len(args)]
        if not scalar(argument.kind) and argument.kind != "Text" {
            return ir_stop()
        }
        part = ir_lower(scope, ops, argument)
        if part.slot < 0 {
            return ir_stop()
        }
        set ops = part.code
        set args = append(args, part.slot)
    }
    parent = ir_call(ops, "_gi_unique_record", [owner])
    child = ir_load(parent.code, parent.slot, offset)
    changed = ir_call(child.code, "_go_" + name, put(args, 0, child.slot))
    return ir_add(changed.code, ir_unknown("adopt", [parent.slot, changed.slot], offset, "", false))
}

fn ir_receiver(program: Program, term: IrTerm) -> IrTerm {
    var call = term
    while call.args[0].op == "call" {
        first = call.args[0]
        if first.kind != term.kind or len(first.args) == 0 or not ir_record_kind(term.kind) {
            return term.args[0]
        }
        d = program.definitions[native_lookup(program, word(program.file, call.start))]
        if not native_consumes(program, d) {
            return term.args[0]
        }
        var i = 1
        while i < len(call.args) {
            part = call.args[i]
            if part.op != "int" and part.op != "bool" and part.op != "text" and not (part.op == "local" and scalar(part.kind)) {
                return term.args[0]
            }
            set i = i + 1
        }
        set call = first
    }
    return call.args[0]
}

fn native_nested(program: Program, term: IrTerm, move: Int) -> Int {
    if move < 0 {
        return -1
    }
    if term.op == "call" and len(term.args) == 2 and cache_named(term.args[0], move) and term.args[1].op == "record" {
        callee = program.definitions[native_lookup(program, word(program.file, term.start))]
        if native_consumes(program, callee) {
            return native_setter(program, callee, program.definitions[native_lookup(program, term.kind)])
        }
    } else if term.op == "record" {
        var changed = -1
        var i = 0
        while i < len(term.args) {
            if not ir_local_field(term.args[i], move, i) {
                if changed >= 0 or term.args[i].op != "record" {
                    return -1
                }
                set changed = i
            }
            set i = i + 1
        }
        return changed
    }
    return -1
}
