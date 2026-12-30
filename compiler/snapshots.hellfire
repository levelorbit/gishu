fn ir_local_field(arg: IrTerm, owner: Int, slot: Int) -> Bool {
    return arg.op == "field" and arg.number == slot and cache_named(arg.args[0], owner)
}

record Snapshot {
    history: Int,
    image: Int,
    source: Int,
    column: Int,
    width: Int,
    visit: Int,
    restore: Int,
    keys: List<Int>,
    visible: List<Int>
}

fn snapshot_lines(lines: List<IrStatement>, initial: List<IrStatement>) -> List<IrStatement> {
    var out = initial
    var i = 0
    while i < len(lines) {
        line = lines[i]
        set out = append(out, line)
        if line.op == "while" or line.op == "if" {
            set out = snapshot_lines(line.yes, out)
            set out = snapshot_lines(line.no, out)
        }
        set i = i + 1
    }
    return out
}

fn snapshot_reverse(file: File, lines: List<IrStatement>, flat: List<IrStatement>, plan: Snapshot) -> Int {
    var i = 1
    while i < len(lines) {
        loop = lines[i]
        before = lines[i - 1]
        set i = i + 1
        if loop.op == "while" and len(loop.yes) >= 3 and (before.op == "var" or before.op == "set") {
            counter = before.target
            var start = before.value
            var read = 1
            var last = len(loop.yes) - 1
            var stride = loop.yes[0]
            var test = loop.value.op == ">" or loop.value.op == "!="
            if start.op == "-" and cache_integer(start.args[1], 1) {
                set start = start.args[0]
                set read = 0
                set stride = loop.yes[last]
                set last = last - 1
                set test = loop.value.op == ">="
            }
            if test and cache_builtin(file, start, "len") and cache_named(start.args[0], plan.history) and loop.yes[last].start == plan.restore {
                if not cache_named(loop.value.args[0], counter) or not cache_integer(loop.value.args[1], 0) {
                    return -1
                }
                load = loop.yes[read]
                if load.target != plan.image or not cache_named(load.value.args[1], counter) {
                    return -1
                }
                if stride.op != "set" or stride.target != counter or stride.value.op != "-" or not cache_named(stride.value.args[0], counter) or not cache_integer(stride.value.args[1], 1) {
                    return -1
                }
                var j = 0
                while j < len(flat) {
                    line = flat[j]
                    if line.op == "set" and line.start >= loop.start {
                        if line.target == plan.history or line.target == plan.source and line.start != plan.restore or line.target == counter and line.start != stride.start and line.start < plan.restore {
                            return -1
                        }
                    }
                    set j = j + 1
                }
                return loop.start
            }
        }
    }
    return -1
}

fn snapshot_key(plan: Snapshot, term: IrTerm) -> Int {
    if term.op == "index" {
        key = term.args[1]
        if key.op == "field" and cache_named(key.args[0], plan.image) or key.op == "int" and key.number >= 0 and key.number < 9223372036854775807 / 2 - plan.width {
            var id = key.number * 2
            if key.op == "int" {
                set id = id + plan.width * 2
            }
            if ir_local_field(term.args[0], plan.image, plan.column) {
                return id
            }
            if plan.visit >= 0 and term.start >= plan.visit and term.start < plan.restore and cache_named(term.args[0], plan.source) {
                return id + 1
            }
        }
    }
    return -1
}

fn snapshot_position(keys: List<Int>, key: Int) -> Int {
    var i = 0
    while i < len(keys) {
        if keys[i] == key {
            return i
        }
        set i = i + 1
    }
    return -1
}

record SnapshotReads {
    keys: List<Int>,
    visible: List<Int>
}

fn snapshot_demands(plan: Snapshot, term: IrTerm, initial: SnapshotReads) -> SnapshotReads {
    key = snapshot_key(plan, term)
    if key >= 0 {
        if snapshot_position(initial.keys, key) >= 0 {
            return initial
        }
        return SnapshotReads(append(initial.keys, key), initial.visible)
    }
    if term.op == "field" and cache_named(term.args[0], plan.image) and snapshot_position(initial.visible, term.number) < 0 {
        return SnapshotReads(initial.keys, append(initial.visible, term.number))
    }
    var reads = initial
    var i = 0
    while i < len(term.args) and len(reads.keys) <= 15 {
        set reads = snapshot_demands(plan, term.args[i], reads)
        set i = i + 1
    }
    return reads
}

fn snapshot_plan(program: Program, lines: List<IrStatement>, flat: List<IrStatement>, history: Int, layout: Definition) -> List<Snapshot> {
    var column = -1
    var i = 0
    while i < len(layout.fields) {
        kind = layout.fields[i].kind
        if list_type(kind) and scalar(element(kind)) and column < 0 {
            set column = i
        } else if not scalar(kind) {
            return []
        }
        set i = i + 1
    }
    if column < 0 {
        return []
    }
    var image = -1
    var source = -1
    var extra = 1
    set i = 0
    while i < len(flat) {
        line = flat[i]
        value = line.value
        if line.op == "set" and line.target == history {
            if not cache_builtin(program.file, value, "append") or not cache_named(value.args[0], history) or value.args[1].op != "record" {
                return []
            }
            stored = value.args[1].args[column]
            if stored.op != "local" or source >= 0 and stored.target != source {
                return []
            }
            set source = stored.target
            set extra = extra + len(layout.fields)
        } else if line.op == "bind" and value.op == "index" and cache_named(value.args[0], history) {
            if image >= 0 {
                return []
            }
            set image = line.target
        }
        set i = i + 1
    }
    if image < 0 or source < 0 {
        return []
    }
    var restore = -1
    var changed = false
    set i = 0
    while i < len(flat) {
        line = flat[i]
        if line.op == "set" and line.target == source {
            if ir_local_field(line.value, image, column) {
                if restore >= 0 {
                    return []
                }
                set restore = line.start
            } else if line.start > history and cache_builtin(program.file, line.value, "put") and cache_named(line.value.args[0], source) {
                set changed = true
            }
        }
        set i = i + 1
    }
    if not changed {
        return []
    }
    width = len(layout.fields)
    var visit = -1
    if restore >= 0 {
        set visit = snapshot_reverse(program.file, lines, flat, Snapshot(history, image, source, column, width, visit, restore, [], []))
        if visit < 0 {
            return []
        }
    }
    plan = Snapshot(history, image, source, column, width, visit, restore, [], [])
    var reads = SnapshotReads([], [])
    set i = 0
    while i < len(flat) {
        set reads = snapshot_demands(plan, flat[i].value, reads)
        if len(reads.keys) * 2 + extra > 30 {
            return []
        }
        set i = i + 1
    }
    if len(reads.keys) == 0 {
        return []
    }
    return [Snapshot(history, image, source, column, width, visit, restore, reads.keys, reads.visible)]
}

fn snapshot_covers(file: File, plan: Snapshot, lines: List<IrStatement>, capture: Int, key: Int, limit: Int) -> Bool {
    var parent = -1
    var i = 0
    while i < len(lines) and lines[i].start < limit {
        line = lines[i]
        if line.start <= capture {
            set parent = i
        }
        if line.start > plan.history and line.op == "set" and line.target == plan.source and cache_builtin(file, line.value, "put") and cache_named(line.value.args[0], plan.source) and cache_named(line.value.args[1], key) {
            return true
        }
        set i = i + 1
    }
    if parent < 0 {
        return false
    }
    branch = lines[parent]
    if len(branch.no) > 0 and capture >= branch.no[0].start {
        return snapshot_covers(file, plan, branch.no, capture, key, limit)
    }
    if len(branch.yes) == 0 {
        return false
    }
    return snapshot_covers(file, plan, branch.yes, capture, key, limit)
}

fn snapshot_verified(file: File, choice: SnapshotChoice, lines: List<IrStatement>) -> Bool {
    plan = choice.plan
    flat = choice.flat
    if plan.source >= choice.line.start {
        return false
    }
    var limit = lines[0].start
    var i = 0
    while i < len(lines) and lines[i].start <= plan.image {
        set limit = lines[i].start
        set i = i + 1
    }
    set i = 0
    while i < len(flat) {
        line = flat[i]
        if line.op == "set" and line.start > plan.history and line.start != plan.restore {
            if line.target == plan.source {
                if not cache_builtin(file, line.value, "put") or not cache_named(line.value.args[0], plan.source) {
                    return false
                }
            } else if line.target == plan.history {
                if line.start >= limit {
                    return false
                }
                var j = 0
                while j < len(plan.keys) {
                    at = plan.keys[j] / 2
                    if at >= plan.width {
                        return false
                    }
                    key = line.value.args[1].args[at]
                    if key.op != "local" or cache_mutates(lines, key.target, 0) or not snapshot_covers(file, plan, lines, line.start, key.target, limit) {
                        return false
                    }
                    set j = j + 1
                }
            }
        }
        set i = i + 1
    }
    return true
}

record Projection {
    file: File,
    plan: Snapshot,
    cell: Text,
    base: Int
}

fn column_packed(plan: Snapshot) -> Bool {
    return plan.visit >= 0 and len(plan.keys) == 2
}

fn column_local(kind: Text, slot: Int) -> IrTerm {
    return IrTerm(kind, "local", slot, slot + 1, slot, 0, [])
}

fn column_value(view: Projection, term: IrTerm) -> IrTerm {
    plan = view.plan
    key = snapshot_key(plan, term)
    if key >= 0 {
        id = view.base + 4 * snapshot_position(plan.keys, key)
        return IrTerm(view.cell, "local", term.start, term.after, id + 3 - key % 2, 0, [])
    }
    rolling = plan.visit >= 0 and term.start >= plan.visit
    if cache_builtin(view.file, term, "len") {
        base = term.args[0]
        if cache_named(base, plan.history) {
            rows = column_local("List<" + view.cell + ">", view.base)
            count = IrTerm("Int", term.op, term.start, term.after, term.target, 0, [rows])
            if column_packed(plan) {
                here = view.base + 8 + 8 * term.start + 7
                two = IrTerm("Int", "int", here, here + 1, -1, 2, [])
                return IrTerm("Int", "/", here, here + 1, -1, 0, [count, two])
            }
            return count
        }
        if ir_local_field(base, plan.image, plan.column) or rolling and cache_named(base, plan.source) {
            source = column_local("List<" + view.cell + ">", plan.source)
            return IrTerm("Int", term.op, term.start, term.after, term.target, 0, [source])
        }
    }
    if cache_named(term, plan.history) or cache_named(term, plan.image) or rolling and cache_named(term, plan.source) {
        return IrTerm("", "", 0, 0, -1, 0, [])
    }
    if len(term.args) == 0 {
        return term
    }
    var args: List<IrTerm> = []
    while len(args) < len(term.args) {
        child = column_value(view, term.args[len(args)])
        if child.kind == "" {
            return child
        }
        set args = append(args, child)
    }
    return IrTerm(term.kind, term.op, term.start, term.after, term.target, term.number, args)
}

fn column_steps(view: Projection, line: IrStatement, initial: List<IrStatement>) -> List<IrStatement> {
    plan = view.plan
    kind = "List<" + view.cell + ">"
    source = column_local(kind, plan.source)
    var out = initial
    var i = 0
    while i < len(plan.keys) {
        key = plan.keys[i]
        offset = view.base + 4 * i
        site = view.base + 8 + 8 * line.start + i * 3
        var slot = offset
        if column_packed(plan) {
            set slot = view.base
        }
        column = column_local(kind, slot)
        last = column_local("Int", offset + 1)
        if line.target == plan.history and line.op == "var" {
            empty = IrTerm(kind, "list", site, site + 1, -1, 0, [])
            if slot == offset {
                set out = append(out, IrStatement("var", site, slot, empty, [], []))
            }
            if key % 2 == 1 {
                absent = IrTerm("Int", "int", site, site + 1, -1, -1, [])
                set out = append(out, IrStatement("var", site, offset + 1, absent, [], []))
            }
        } else if line.target == plan.history {
            actual = line.value.args[1].args[key / 2]
            var index = actual
            if key % 2 == 1 {
                set index = last
            }
            cell = IrTerm(view.cell, "probe", site, site + 1, -1, 0, [source, index])
            write_entry = IrTerm(kind, "builtin", line.value.start, line.value.after, site + 1, 0, [column, cell])
            set out = append(out, IrStatement("set", site, slot, write_entry, [], []))
            if key % 2 == 1 {
                set out = append(out, IrStatement("set", site, offset + 1, actual, [], []))
            }
        } else if line.target == plan.image {
            var at = column_local("Int", plan.image)
            if column_packed(plan) and i > 0 {
                one = IrTerm("Int", "int", site, site + 1, -1, 1, [])
                set at = IrTerm("Int", "+", site + 2, site + 3, -1, 0, [at, one])
            }
            item = IrTerm(view.cell, "index", site, site + 1, -1, 0, [column, at])
            set out = append(out, IrStatement("bind", site, offset + 3, item, [], []))
        } else if key % 2 == 1 {
            if line.start == plan.visit {
                tail = IrTerm(view.cell, "probe", site, site + 1, -1, 0, [source, last])
                set out = append(out, IrStatement("var", site, offset + 2, tail, [], []))
            } else {
                set out = append(out, IrStatement("set", site, offset + 2, column_local(view.cell, offset + 3), [], []))
            }
        }
        set i = i + 1
    }
    return out
}

fn column_block(view: Projection, lines: List<IrStatement>) -> IrBody {
    plan = view.plan
    var out: List<IrStatement> = []
    var i = 0
    while i < len(lines) {
        line = lines[i]
        if line.target == plan.history or line.target == plan.image or line.start == plan.restore {
            if line.target == plan.image {
                position = column_value(view, line.value.args[1])
                if position.kind == "" {
                    return IrBody(-1, [])
                }
                var at = position
                if column_packed(plan) {
                    here = view.base + 8 + 8 * line.start + 6
                    set at = IrTerm("Int", "+", here, here + 1, -1, 0, [position, position])
                }
                set out = append(out, IrStatement("bind", line.start, plan.image, at, [], []))
            }
            if line.target == plan.history and line.op == "set" {
                fields = line.value.args[1].args
                var j = 0
                while j < len(fields) {
                    if j != plan.column and not ir_simple(fields[j]) {
                        return IrBody(-1, [])
                    }
                    set j = j + 1
                }
            }
            set out = column_steps(view, line, out)
        } else {
            item = column_value(view, line.value)
            if item.kind == "" {
                return IrBody(-1, [])
            }
            yes = column_block(view, line.yes)
            no = column_block(view, line.no)
            if yes.after < 0 or no.after < 0 {
                return IrBody(-1, [])
            }
            var changed = IrStatement(line.op, line.start, line.target, item, yes.lines, no.lines)
            if line.start == plan.visit {
                prefix = column_steps(view, line, [])
                if len(prefix) > 0 {
                    start = view.base + 8 + 8 * line.start + 6
                    set changed = IrStatement("if", start, -1, item, append(prefix, changed), [])
                }
            }
            set out = append(out, changed)
        }
        set i = i + 1
    }
    return IrBody(0, out)
}

record SnapshotChoice {
    slot: Int,
    line: IrStatement,
    flat: List<IrStatement>,
    plan: Snapshot
}

fn snapshot_choices(program: Program, lines: List<IrStatement>) -> List<SnapshotChoice> {
    var choices: List<SnapshotChoice> = []
    var flat: List<IrStatement> = []
    var i = 0
    while i < len(lines) {
        line = lines[i]
        if line.op == "var" and line.value.op == "list" and len(line.value.args) == 0 and list_type(line.value.kind) {
            at = native_lookup(program, element(line.value.kind))
            if at >= 0 and program.definitions[at].shape {
                if len(flat) == 0 {
                    set flat = snapshot_lines(lines, [])
                }
                plans = snapshot_plan(program, lines, flat, line.target, program.definitions[at])
                if len(plans) == 1 {
                    set choices = append(choices, SnapshotChoice(at, line, flat, plans[0]))
                }
            }
        }
        set i = i + 1
    }
    return choices
}

fn native_columns(program: Program, body: IrBody) -> IrBody {
    choices = snapshot_choices(program, body.lines)
    var i = 0
    while i < len(choices) {
        choice = choices[i]
        plan = choice.plan
        cells = len(plan.visible) == 0 or len(plan.visible) == 1 and plan.visible[0] == plan.column
        if cells and len(plan.keys) <= 2 and snapshot_verified(program.file, choice, body.lines) {
            cell = element(program.definitions[choice.slot].fields[plan.column].kind)
            view = Projection(program.file, plan, cell, len(program.file.tokens) + 1)
            changed = column_block(view, body.lines)
            if changed.after >= 0 {
                return IrBody(body.after, changed.lines)
            }
        }
        set i = i + 1
    }
    return body
}
