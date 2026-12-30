fn native_progression(program: Program, loop: IrStatement) -> List<Int> {
    body = loop.yes
    test = loop.value
    if len(body) < 2 or len(body) > 3 or test.op != "<" or test.args[0].op != "local" {
        return []
    }
    index = test.args[0].target
    last = body[len(body) - 1]
    if not native_advances(last, index) {
        return []
    }
    pushed = body[len(body) - 2]
    if pushed.op != "set" or not native_forwards(program, pushed.value, "append") or not cache_named(pushed.value.args[0], pushed.target) or not cache_named(pushed.value.args[1], index) {
        return []
    }
    var upper = test.args[1]
    var indirect = 0
    if cache_builtin(program.file, upper, "len") {
        set upper = upper.args[0]
        if not list_type(upper.kind) {
            return []
        }
        set indirect = 1
    }
    if upper.op != "local" or upper.target == pushed.target or upper.target == index {
        return []
    }
    return [pushed.target, index, upper.target, indirect]
}

fn native_range(program: Program, d: Definition) -> Bool {
    if d.result != "List<Int>" or len(d.fields) != 1 or d.fields[0].kind != "Int" or word(program.file, d.body + 1) != "var" {
        return false
    }
    lines = backend_body(program, d).lines
    if len(lines) != 4 or lines[2].op != "while" or len(lines[2].yes) != 2 or lines[3].op != "return" {
        return false
    }
    terms = native_progression(program, lines[2])
    if len(terms) != 4 or terms[2] != d.fields[0].position or not cache_named(lines[3].value, terms[0]) {
        return false
    }
    var i = 0
    while i < 2 {
        line = lines[i]
        if line.op != "var" {
            return false
        }
        if line.target == terms[0] {
            if line.value.op != "list" or len(line.value.args) != 0 {
                return false
            }
        } else if line.target != terms[1] or not cache_integer(line.value, 0) {
            return false
        }
        set i = i + 1
    }
    return true
}

fn native_last_match(loop: IrStatement, terms: List<Int>, guard: IrTerm) -> List<Int> {
    branch = loop.yes[0]
    if len(terms) != 4 or terms[3] != 1 or len(branch.yes) != 1 or branch.value.op != "and" or branch.value.args[0].start != guard.start {
        return []
    }
    test = branch.value.args[1]
    if test.op != "==" or test.args[0].op != "field" or test.args[0].kind != "Int" or test.args[1].op != "local" {
        return []
    }
    member = test.args[0]
    row = member.args[0]
    if row.op != "index" or not cache_named(row.args[0], terms[2]) or not cache_named(row.args[1], terms[1]) {
        return []
    }
    key = test.args[1].target
    change = branch.yes[0]
    if change.op != "set" or not cache_named(change.value, terms[1]) or change.target == terms[1] or change.target == key or key == terms[1] {
        return []
    }
    return [change.target, key, member.number]
}

fn native_last_match_code(program: Program, locals: List<Binding>, match: List<Int>, bound: Int, fallback: Text, suffix: Text) -> Text {
    value = slot_of(locals, word(program.file, match[1]))
    cursor = slot_of(locals, word(program.file, match[0]))
    if value < 0 or cursor < 0 {
        return ""
    }
    layout = program.definitions[native_lookup(program, element(locals[bound].kind))]
    offset = native_field_offset(layout, match[2])
    if offset >= 32768 {
        return ""
    }
    retry = "Lmatch" + suffix
    done = "Lrange" + suffix
    setup = access("ldr", value) + "mov x11, x0\n" + access("ldr", bound)
    test = "ldr x8, [x0, #8]\ncmp x8, #1\nb.ne " + fallback + "ldr x12, [x0, #16]\nadd x10, x0, #32\n"
    scan_code = retry + ":\ncbz x12, " + done + "\nsub x12, x12, #1\nadd x8, x10, x12, lsl #4\nldr x8, [x8]\n"
    found = "ldr x8, [x8, #" + text(offset) + "]\ncmp x8, x11\nb.ne " + retry + "\nmov x0, x12\n" + access("str", cursor)
    return setup + test + scan_code + found + done + ":\n"
}

fn native_range_loop(program: Program, d: Definition, locals: List<Binding>, start: Int, stock: Text) -> Text {
    file = program.file
    if word(file, start + 2) != "<" {
        return stock
    }
    var at = start + 5
    if word(file, start + 3) == "len" {
        set at = at + 3
    }
    if word(file, at) != "if" and (word(file, at) != "set" or word(file, at + 3) != "append") {
        return stock
    }
    loop = ir_control(IrScope(program, d.result, locals, []), start).lines[0]
    terms = native_progression(program, loop)
    if len(terms) == 0 {
        return stock
    }
    items = slot_of(locals, word(file, terms[0]))
    index = slot_of(locals, word(file, terms[1]))
    bound = slot_of(locals, word(file, terms[2]))
    if items < 0 or index < 0 or bound < 0 or locals[bound].width != 0 or locals[items].width != 0 {
        return stock
    }
    fallback = "Lloop" + text(start) + "\n"
    done = "Lend" + text(start) + "\n"
    var code = access("ldr", index) + "cbnz x0, " + fallback
    set code = code + access("ldr", items) + "ldr x8, [x0, #16]\ncbnz x8, " + fallback
    if len(loop.yes) == 3 {
        checks = cache_guard(loop.yes, loop, 1)
        if len(checks) != 1 or checks[0].args[1].number > 4095 {
            return stock
        }
        guard = checks[0]
        slot = slot_of(locals, word(file, guard.args[0].target))
        if slot < 0 {
            return stock
        }
        set code = code + access("ldr", slot) + "cmp x0, #" + text(guard.args[1].number) + "\n"
        match = native_last_match(loop, terms, guard)
        if len(match) > 0 {
            scan_code = native_last_match_code(program, locals, match, bound, fallback, text(start))
            if scan_code == "" {
                return stock
            }
            set code = code + "b." + condition_code(ir_inverse(guard.op)) + " Lrange" + text(start) + "\n" + scan_code
        } else {
            set code = code + "b." + condition_code(guard.op) + " " + fallback
        }
    }
    set code = code + access("ldr", bound)
    if terms[3] == 1 {
        set code = code + "ldr x0, [x0, #16]\n"
    }
    set code = code + "cmp x0, #0\nb.le " + done + access("str", index) + "bl _gi_range\n"
    set code = code + "mov x1, x0\n" + access("ldr", items) + "mov x2, x0\nmov x0, x1\n" + access("str", items) + "mov x0, x2\nbl _gi_drop\n"
    return code + "b " + done + stock
}
