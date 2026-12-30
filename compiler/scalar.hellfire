record ScalarRecord {
    target: Int,
    cells: List<IrTerm>,
    argument: Int
}

fn scalar_field(local: ScalarRecord, term: IrTerm) -> IrTerm {
    if term.op == "field" and cache_named(term.args[0], local.argument) {
        return IrTerm(term.kind, "local", term.start, term.after, local.cells[term.number].start, 0, [])
    }
    if cache_named(term, local.argument) or local.argument != local.target and (term.op == "call" or not scalar(term.kind)) {
        return IrTerm("", "", 0, 0, -1, 0, [])
    }
    if len(term.args) == 0 {
        return term
    }
    var args: List<IrTerm> = []
    while len(args) < len(term.args) {
        child = scalar_field(local, term.args[len(args)])
        if child.kind == "" {
            return child
        }
        set args = append(args, child)
    }
    return IrTerm(term.kind, term.op, term.start, term.after, term.target, term.number, args)
}

fn scalar_append(first: List<IrStatement>, rest: List<IrStatement>) -> List<IrStatement> {
    var out = first
    var i = 0
    while i < len(rest) {
        set out = append(out, rest[i])
        set i = i + 1
    }
    return out
}

fn scalar_write(local: ScalarRecord, value: IrTerm) -> IrBody {
    if cache_named(value, local.argument) {
        return IrBody(0, [])
    }
    if value.op != "record" {
        return IrBody(-1, [])
    }
    var reads: List<IrStatement> = []
    var writes: List<IrStatement> = []
    var i = 0
    while i < len(value.args) {
        part = scalar_field(local, value.args[i])
        if part.kind == "" {
            return IrBody(-1, [])
        }
        cell = local.cells[i].start
        if not cache_named(part, cell) {
            set reads = append(reads, IrStatement("bind", part.start, part.start, part, [], []))
            replacement = IrTerm(part.kind, "local", part.start, part.after, part.start, 0, [])
            set writes = append(writes, IrStatement("set", part.start, cell, replacement, [], []))
        }
        set i = i + 1
    }
    return IrBody(0, scalar_append(reads, writes))
}

fn scalar_choice(local: ScalarRecord, lines: List<IrStatement>, first: Int) -> IrBody {
    if first >= len(lines) {
        return IrBody(-1, [])
    }
    line = lines[first]
    last = first + 1 == len(lines)
    if line.op == "return" and last {
        return scalar_write(local, line.value)
    }
    if line.op != "if" or last != (len(line.no) > 0) {
        return IrBody(-1, [])
    }
    test = scalar_field(local, line.value)
    yes = scalar_choice(local, line.yes, 0)
    if test.kind == "" or yes.after < 0 {
        return IrBody(-1, [])
    }
    var rest = lines
    var start_at = first + 1
    if last {
        set rest = line.no
        set start_at = 0
    }
    no = scalar_choice(local, rest, start_at)
    return IrBody(no.after, [IrStatement("if", line.start, -1, test, yes.lines, no.lines)])
}

fn scalar_update(program: Program, d: Definition, local: ScalarRecord, value: IrTerm) -> IrBody {
    if value.op != "call" {
        return scalar_write(local, value)
    }
    file = program.file
    name = word(file, value.start)
    helper = program.definitions[native_lookup(program, name)]
    if helper.body == helper.end or helper.start == d.start or not ir_body_fits(file, helper) {
        return IrBody(-1, [])
    }
    outer = local.argument == local.target
    var i = d.body + 1
    var end = d.end
    var arg = -1
    if not outer {
        set i = 0
        set end = len(file.tokens) - 1
        set arg = local.argument
    }
    while i < end {
        if i != value.start and i != helper.start + 1 and word(file, i) == name and word(file, i + 1) == "(" {
            return IrBody(-1, [])
        }
        set i = i + 1
    }
    var inputs: List<IrStatement> = []
    set i = 0
    while i < len(value.args) {
        part = value.args[i]
        id = helper.fields[i].position
        if cache_named(part, local.target) and arg < 0 {
            set arg = id
        } else {
            actual = scalar_field(local, part)
            if not scalar(actual.kind) {
                return IrBody(-1, [])
            }
            set inputs = append(inputs, IrStatement("bind", part.start, id, actual, [], []))
        }
        set i = i + 1
    }
    if arg < 0 {
        return IrBody(-1, [])
    }
    mapped = ScalarRecord(local.target, local.cells, arg)
    body = backend_body(program, helper).lines
    if outer and len(body) == 1 and body[0].op == "return" and body[0].value.op == "call" {
        forwarded = scalar_update(program, d, mapped, body[0].value)
        return IrBody(forwarded.after, scalar_append(inputs, forwarded.lines))
    }
    updates = scalar_choice(mapped, body, 0)
    return IrBody(updates.after, scalar_append(inputs, updates.lines))
}

fn scalar_block(program: Program, d: Definition, local: ScalarRecord, lines: List<IrStatement>) -> IrBody {
    var out: List<IrStatement> = []
    var i = 0
    while i < len(lines) {
        line = lines[i]
        if line.target == local.target and line.op == "var" {
            var j = 0
            while j < len(line.value.args) {
                cell = line.value.args[j]
                if not scalar(cell.kind) {
                    return IrBody(-1, [])
                }
                set out = append(out, IrStatement("var", cell.start, cell.start, cell, [], []))
                set j = j + 1
            }
        } else if line.target == local.target and line.op == "set" {
            changes = scalar_update(program, d, local, line.value)
            if changes.after < 0 {
                return changes
            }
            set out = scalar_append(out, changes.lines)
        } else {
            item = scalar_field(local, line.value)
            if item.kind == "" {
                return IrBody(-1, [])
            }
            if len(line.yes) == 0 and len(line.no) == 0 {
                set out = append(out, IrStatement(line.op, line.start, line.target, item, [], []))
            } else {
                yes = scalar_block(program, d, local, line.yes)
                no = scalar_block(program, d, local, line.no)
                if yes.after < 0 or no.after < 0 {
                    return IrBody(-1, [])
                }
                set out = append(out, IrStatement(line.op, line.start, line.target, item, yes.lines, no.lines))
            }
        }
        set i = i + 1
    }
    return IrBody(0, out)
}

fn scalar_candidates(lines: List<IrStatement>, initial: List<ScalarRecord>) -> List<ScalarRecord> {
    var out = initial
    var i = 0
    while i < len(lines) {
        line = lines[i]
        if line.op == "var" and line.value.op == "record" and len(line.value.args) > 0 and len(line.value.args) <= 8 {
            set out = append(out, ScalarRecord(line.target, line.value.args, line.target))
        } else if line.op == "while" or line.op == "if" {
            set out = scalar_candidates(line.yes, out)
            if len(line.no) > 0 {
                set out = scalar_candidates(line.no, out)
            }
        }
        set i = i + 1
    }
    return out
}

fn scalar_records(program: Program, d: Definition, body: IrBody) -> IrBody {
    candidates = scalar_candidates(body.lines, [])
    var lines = body.lines
    var i = 0
    while i < len(candidates) {
        expanded = scalar_block(program, d, candidates[i], lines)
        if expanded.after >= 0 {
            set lines = expanded.lines
        }
        set i = i + 1
    }
    return IrBody(body.after, lines)
}
