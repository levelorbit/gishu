fn ir_from_parameter(code: List<IrAction>, slot: Int) -> Bool {
    var i = slot
    while code[i].op == "load" or code[i].op == "index" {
        set i = code[i].args[0]
    }
    return code[i].op == "literal" or code[i].op == "arg" and code[i].mark == ""
}

fn ir_lent_result(program: Program, d: Definition, guard: Bool) -> Text {
    if d.shape or d.end == d.body or len(d.fields) == 0 or len(d.fields) > 8 or d.result != "Text" and not list_type(d.result) or d.end - d.body > 72 or word(program.file, d.body + 1) == "return" {
        return ""
    }
    prefix = "Lir" + text(d.start) + "_"
    lowered = ir_function(program, d, 0, prefix, backend_body(program, d))
    if lowered.slot < 0 {
        return ""
    }
    var borrowed = false
    var ops = lowered.code
    var i = 0
    while i < len(ops) {
        if ops[i].op == "ret" {
            result = ops[i].args[0]
            producer = ops[result]
            if producer.op == "call" and producer.mark == "_gi_retain" and i == result + 1 and ir_from_parameter(ops, producer.args[0]) {
                set ops = put(ops, result, ir_unknown("copy", producer.args, 0, "", true))
                set borrowed = true
            } else if producer.op != "literal" {
                return ""
            }
        }
        set i = i + 1
    }
    if not borrowed {
        return ""
    }
    name = "_gb_" + d.name
    var head = native_header(d.name) + "stp x29, x30, [sp, #-16]!\nmov x29, sp\nbl " + name + "\nldp x29, x30, [sp], #16\nb _gi_retain\n" + name + ":\n"
    if guard {
        set head = head + "cmp sp, x28\nb.hs 1f\nb _gi_stack\n1:\n"
    }
    return ir_emit(head, ir_reachable(program, d.start, ir_simplify(ops)), prefix)
}

fn ir_destination(program: Program, d: Definition, guard: Bool) -> Text {
    width = len(d.fields)
    if d.shape or d.end == d.body or width == 0 or width >= 8 or d.result == d.fields[0].kind or not ir_body_fits(program.file, d) {
        return ""
    }
    prefix = "Lir" + text(d.start) + "_"
    parsed = backend_body(program, d)
    if parsed.after != d.end {
        return ""
    }
    body = scalar_records(program, d, native_columns(program, reduction_body(program.file, d, parsed)))
    fields = append(d.fields, native_binding("", d.result, false, d.start))
    helper = Definition(d.name, fields, d.result, false, d.start, d.body, d.end, false)
    result = ir_function(program, helper, 4, prefix, body)
    if result.slot < 0 {
        return ""
    }
    var ops = result.code
    var i = 0
    var found = false
    while i < len(ops) {
        if ops[i].op == "ret" {
            site = ops[i].args[0]
            producer = ops[site]
            if producer.op != "parts" or producer.mark != "_gi_pack_record8" {
                return ""
            }
            var j = site + 1
            while j < i {
                if ops[j].op != "call" or ops[j].mark != "_gi_drop" {
                    return ""
                }
                set j = j + 1
            }
            var args = [width]
            set j = 0
            while j < len(producer.args) {
                set args = append(args, producer.args[j])
                set j = j + 1
            }
            set ops = put(ops, site, ir_unknown("parts", args, producer.number, "_gi_reuse_record8", false))
            set found = true
        }
        set i = i + 1
    }
    if not found {
        return ""
    }
    owned = "_go_" + d.name
    var header = native_header(d.name) + "movz x" + text(width) + ", #0\nb " + owned + "\n" + owned + ":\n"
    if guard {
        set header = header + "cmp sp, x28\nb.hs 1f\nb _gi_stack\n1:\n"
    }
    return ir_emit(header, ir_reachable(program, d.start, ir_simplify(ops)), prefix)
}

fn native_word_cost(code: Text) -> Int {
    var count = 0
    var i = 0
    while i < byte_count(code) {
        first = byte_at(code, i)
        end = native_character(code, i, 10)
        if first >= 97 and first <= 122 and byte_at(code, end - 1) != 58 {
            set count = count + 1
        }
        set i = end + 1
    }
    return count
}

fn native_destinations(program: Program, bodies: List<Text>, guard: Bool) -> List<Text> {
    var entries = program.entries
    var targets: List<Int> = []
    var i = 0
    while i < len(bodies) {
        d = program.definitions[i]
        if bodies[i] != "" and native_consumes(program, d) {
            var j = d.body + 1
            var caller = false
            while j + 2 < d.end {
                if word(program.file, j) == "return" and word(program.file, j + 2) == "(" {
                    id = native_lookup(program, word(program.file, j + 1))
                    if id >= 0 and bodies[id] != "" and program.definitions[id].result == d.result and native_has(bodies[i], "bl _g_" + program.definitions[id].name + "\n") {
                        if entries[id] == "" {
                            entry = ir_destination(program, program.definitions[id], guard)
                            if entry != "" {
                                set entries = put(entries, id, entry)
                                set targets = append(targets, id)
                            }
                        }
                        if entries[id] != "" {
                            set caller = true
                        }
                    }
                }
                set j = j + 1
            }
            if caller {
                set targets = append(targets, i)
            }
        }
        set i = i + 1
    }
    if len(targets) == 0 {
        return bodies
    }
    set i = 0
    while i < len(bodies) and not native_has(bodies[i], "bl _gi_update_record8\n") and not native_has(bodies[i], "bl _gi_update_member8\n") {
        set i = i + 1
    }
    if i == len(bodies) {
        return bodies
    }
    chosen = Program(program.file, program.definitions, program.slots, program.raw_literals, program.tables, entries)
    var trial = bodies
    var change = 0
    set i = 0
    while i < len(targets) {
        id = targets[i]
        var code = entries[id]
        if code == "" {
            set code = native_emit_function(chosen, program.definitions[id], guard, false)
        }
        set change = change + native_word_cost(code) - native_word_cost(bodies[id])
        set trial = put(trial, id, code)
        set i = i + 1
    }
    if change > 0 {
        return bodies
    }
    return trial
}

fn native_entries(program: Program, selected: List<Int>, guard: Bool) -> Program {
    var entries: List<Text> = []
    var i = 0
    while i < len(program.definitions) {
        var entry = ""
        if len(selected) == 0 or selected[i] != 0 {
            set entry = ir_lent_result(program, program.definitions[i], guard)
        }
        set entries = append(entries, entry)
        set i = i + 1
    }
    return Program(program.file, program.definitions, program.slots, program.raw_literals, program.tables, entries)
}
