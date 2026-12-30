record SnapshotScope {
    file: File,
    layout: Definition,
    plan: Snapshot,
    prefix: Text,
    cell: Text,
    verified: Bool
}

fn snapshot_shape(scope: SnapshotScope) -> Text {
    return scope.prefix + "Row" + text(scope.plan.history)
}

fn snapshot_keep(scope: SnapshotScope, i: Int) -> Bool {
    plan = scope.plan
    if not scope.verified {
        return true
    }
    if i == plan.column {
        return false
    }
    return snapshot_position(plan.visible, i) >= 0 or snapshot_position(plan.keys, 2 * i) < 0 and snapshot_position(plan.keys, 2 * i + 1) < 0
}

fn snapshot_type(scope: SnapshotScope) -> Text {
    var fields: List<Text> = []
    var i = 0
    while i < scope.plan.width {
        field = scope.layout.fields[i]
        if i == scope.plan.column {
            if not scope.verified {
                set fields = append(fields, scope.prefix + "length: Int")
            }
        } else if snapshot_keep(scope, i) {
            set fields = append(fields, field.name + ": " + field.kind)
        }
        set i = i + 1
    }
    set i = 0
    while i < len(scope.plan.keys) {
        set fields = append(fields, scope.prefix + "cell" + text(i) + ": " + scope.cell)
        set i = i + 1
    }
    return "record " + snapshot_shape(scope) + " { " + text_join(fields, ", ") + " }\n\n"
}

fn snapshot_term(scope: SnapshotScope, term: IrTerm, initial: List<AppEdit>) -> List<AppEdit> {
    plan = scope.plan
    file = scope.file
    p = scope.prefix
    row = word(file, plan.image)
    key = snapshot_key(plan, term)
    if key >= 0 {
        owner = term.args[0]
        cell = text(snapshot_position(plan.keys, key))
        var first = owner.start
        var size = p + "length"
        var value = p + "value" + cell
        if key % 2 == 0 {
            set first = owner.args[0].start
            if first + 2 != owner.start {
                return []
            }
            set size = row + "." + size
            set value = row + "." + p + "cell" + cell
        }
        if owner.start + 1 != term.start {
            return []
        }
        index = gs_span(file, term.start + 1, term.args[1].after)
        var code = value
        if not scope.verified {
            set code = p + "read(" + index + ", " + size + ", " + value + ")"
        }
        return cache_insert(initial, AppEdit(first, term.args[1].after + 1, code))
    }
    rolling = plan.visit >= 0 and term.start >= plan.visit
    if cache_builtin(file, term, "len") {
        base = term.args[0]
        if cache_named(base, plan.history) {
            return initial
        }
        if ir_local_field(base, plan.image, plan.column) or rolling and cache_named(base, plan.source) {
            var code = p + "length"
            if base.op == "field" {
                set code = row + "." + code
            }
            if scope.verified {
                set code = "len(" + word(file, plan.source) + ")"
            }
            return cache_insert(initial, AppEdit(term.start, cache_close(file, term.start + 1) + 1, code))
        }
    }
    if term.op == "field" and cache_named(term.args[0], plan.image) and term.number != plan.column {
        return initial
    }
    if cache_named(term, plan.history) or cache_named(term, plan.image) or rolling and cache_named(term, plan.source) {
        return []
    }
    var out = initial
    var i = 0
    while i < len(term.args) and len(out) > 0 {
        set out = snapshot_term(scope, term.args[i], out)
        set i = i + 1
    }
    return out
}

fn snapshot_argument(prefix: Text, site: Int, field: Int) -> Text {
    return prefix + "arg" + text(site) + "_" + text(field)
}

fn snapshot_probe(scope: SnapshotScope, slot: Int, previous: Int, inputs: List<Text>) -> Text {
    plan = scope.plan
    key = plan.keys[slot]
    if key % 2 == 1 and previous == 0 {
        return cache_seed(scope.cell)
    }
    index = key / 2
    var arg = text(index - plan.width)
    if index < plan.width {
        if key % 2 == 0 {
            set arg = inputs[index]
        } else if previous < 0 {
            set arg = scope.prefix + "last" + text(slot)
        } else {
            set arg = snapshot_argument(scope.prefix, previous, index)
        }
    }
    return scope.prefix + "probe(" + word(scope.file, plan.source) + ", " + arg + ")"
}

fn snapshot_capture(scope: SnapshotScope, line: IrStatement, edits: List<AppEdit>, previous: Int) -> Text {
    plan = scope.plan
    p = scope.prefix
    list = word(scope.file, plan.history)
    data = word(scope.file, plan.source)
    row = line.value.args[1]
    var before = ""
    var after = ""
    var fields: List<Text> = []
    var inputs: List<Text> = []
    var first = row.start + 2
    var i = 0
    while i < plan.width {
        part = row.args[i]
        if len(snapshot_term(scope, part, edits)) != len(edits) {
            return ""
        }
        var actual = gs_span(scope.file, first, part.after)
        saved = previous >= 0 and snapshot_position(plan.keys, 2 * i + 1) >= 0
        if i == plan.column {
            set actual = "len(" + data + ")"
        } else if not saved and (part.op == "local" or part.op == "int" or part.op == "bool") {
            set actual = word(scope.file, part.start)
        } else {
            name = snapshot_argument(p, line.start, i)
            set before = before + name + " = " + actual + "\n"
            set actual = name
        }
        if snapshot_keep(scope, i) {
            set fields = append(fields, actual)
        }
        set inputs = append(inputs, actual)
        set first = part.after + 1
        set i = i + 1
    }
    set i = 0
    while i < len(plan.keys) {
        key = plan.keys[i]
        if previous < 0 and key % 2 == 1 and key / 2 < plan.width {
            set after = after + "\nset " + p + "last" + text(i) + " = " + inputs[key / 2]
        }
        set fields = append(fields, snapshot_probe(scope, i, previous, inputs))
        set i = i + 1
    }
    return before + "set " + list + " = append(" + list + ", " + snapshot_shape(scope) + "(" + text_join(fields, ", ") + "))" + after
}

fn snapshot_bindings(scope: SnapshotScope, line: IrStatement, previous: Int) -> Text {
    plan = scope.plan
    p = scope.prefix
    data = word(scope.file, plan.source)
    row = word(scope.file, plan.image)
    var out = ""
    if line.start == plan.visit {
        set out = "var " + p + "length = len(" + data + ")\n"
    } else if line.start == plan.restore {
        set out = "set " + p + "length = " + row + "." + p + "length\n"
    } else {
        set out = cache_variable(word(scope.file, plan.history), "List<" + snapshot_shape(scope) + ">")
    }
    if scope.verified and (line.start == plan.visit or line.start == plan.restore) {
        set out = ""
    }
    var i = 0
    while i < len(plan.keys) {
        key = plan.keys[i]
        if key % 2 == 1 {
            name = p + "value" + text(i)
            if line.start == plan.visit {
                set out = out + "var " + name + " = " + snapshot_probe(scope, i, previous, []) + "\n"
            } else if line.start == plan.restore {
                set out = out + "set " + name + " = " + row + "." + p + "cell" + text(i) + "\n"
            } else if key / 2 < plan.width and previous < 0 {
                set out = out + "var " + p + "last" + text(i) + " = -1\n"
            }
        }
        set i = i + 1
    }
    return out
}

fn snapshot_emit(scope: SnapshotScope, d: Definition, choice: SnapshotChoice, lines: List<IrStatement>) -> Text {
    initial = choice.line
    plan = scope.plan
    var previous = 0
    var i = 0
    while plan.visit >= 0 and i < len(lines) and previous == 0 {
        if cache_mutates(lines[i].yes, plan.history, 0) or cache_mutates(lines[i].no, plan.history, 0) {
            set previous = -1
        }
        set i = i + 1
    }
    var edits = [AppEdit(initial.start, initial.value.after, snapshot_bindings(scope, initial, previous))]
    set i = 0
    while i < len(choice.flat) and len(edits) > 0 {
        line = choice.flat[i]
        if line.op == "set" and line.target == plan.history {
            code = snapshot_capture(scope, line, edits, previous)
            if previous >= 0 {
                set previous = line.start
            }
            if code == "" {
                return ""
            }
            set edits = cache_insert(edits, AppEdit(line.start, line.value.after, code))
        } else if line.start == plan.restore {
            set edits = cache_insert(edits, AppEdit(line.start, line.value.after, snapshot_bindings(scope, line, previous)))
        } else if line.op == "bind" and line.target == plan.image {
            if word(scope.file, line.target + 1) == ":" {
                set edits = cache_insert(edits, AppEdit(line.target + 2, line.target + 3, snapshot_shape(scope)))
            }
            set edits = snapshot_term(scope, line.value.args[1], edits)
        } else {
            if line.start == plan.visit {
                set edits = cache_insert(edits, AppEdit(line.start, line.start, snapshot_bindings(scope, line, previous)))
            }
            set edits = snapshot_term(scope, line.value, edits)
        }
        set i = i + 1
    }
    code = cache_emit(scope.file, d, edits)
    if code == "" {
        return ""
    }
    return snapshot_type(scope) + code
}

record SnapshotChange {
    slot: Int,
    code: Text
}

fn snapshot_function(program: Program, d: Definition, prefix: Text) -> SnapshotChange {
    if d.shape or d.body == d.end or not ir_body_fits(program.file, d) or not cache_budget(program.file, d) {
        return SnapshotChange(-1, "")
    }
    lines = backend_body(program, d).lines
    choices = snapshot_choices(program, lines)
    var i = 0
    while i < len(choices) {
        choice = choices[i]
        layout = program.definitions[choice.slot]
        cell = element(layout.fields[choice.plan.column].kind)
        scope = SnapshotScope(program.file, layout, choice.plan, prefix + cell + "_", cell, snapshot_verified(program.file, choice, lines))
        code = snapshot_emit(scope, d, choice, lines)
        if code != "" {
            return SnapshotChange(choice.slot, code)
        }
        set i = i + 1
    }
    return SnapshotChange(-1, "")
}

fn snapshot_helpers(root: Text, kind: Text, code: Text) -> Text {
    prefix = root + kind + "_"
    if text_find(code, prefix + "probe(") < 0 {
        return ""
    }
    data = prefix + "data"
    idx = prefix + "index"
    size = prefix + "size"
    cell = prefix + "cell"
    list = "List<" + kind + ">"
    valid = idx + " >= 0 and " + idx + " < "
    probe = "fn " + prefix + "probe(" + data + ": " + list + ", " + idx + ": Int) -> " + kind + " { if " + valid + "len(" + data + ") { return " + data + "[" + idx + "] } return " + cache_seed(kind) + " }\n\n"
    if text_find(code, prefix + "read(") < 0 {
        return probe
    }
    return probe + "fn " + prefix + "read(" + idx + ": Int, " + size + ": Int, " + cell + ": " + kind + ") -> " + kind + " { if " + valid + size + " { return " + cell + " } " + data + ": " + list + " = [] return " + data + "[" + idx + "] }\n\n"
}

fn app_snapshots(program: Program) -> Text {
    file = program.file
    if text_find(file.source, "put") < 0 or text_find(file.source, "append") < 0 {
        return ""
    }
    prefix = cache_prefix(file)
    if byte_count(prefix) > 48 {
        return ""
    }
    var parts: List<Text> = []
    var changed = false
    var uses = check_fill(len(program.definitions), 2)
    var i = 0
    while i < len(program.definitions) {
        d = program.definitions[i]
        item = snapshot_function(program, d, prefix)
        if item.slot < 0 {
            set parts = append(parts, app_declaration(file, d))
        } else {
            set changed = true
            set uses = put(uses, item.slot, 0)
            set parts = append(parts, item.code)
        }
        set i = i + 1
    }
    if not changed {
        return ""
    }
    revised = scan(text_join(parts, "\n\n"))
    set i = 0
    while i < len(revised.tokens) {
        slot = native_lookup(program, word(revised, i))
        if slot >= 0 and uses[slot] < 2 {
            set uses = put(uses, slot, uses[slot] + 1)
        }
        set i = i + 1
    }
    set i = 0
    while i < len(uses) {
        if uses[i] == 1 {
            set parts = put(parts, i, "")
        }
        set i = i + 1
    }
    code = text_join(parts, "\n\n")
    return fmt_native_source(snapshot_helpers(prefix, "Int", code) + snapshot_helpers(prefix, "Bool", code) + code)
}
