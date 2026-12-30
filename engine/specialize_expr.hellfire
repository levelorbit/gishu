record SpInfo {
    cells: List<Int>,
    height: Int,
    work: Int
}

record SpModel {
    unit: Unit,
    literals: List<Text>,
    info: List<SpInfo>
}

fn sp_limit(n: Int, maximum: Int, label: Text) -> Bool {
    if n > maximum {
        fail("UnsupportedSpecialization  " + label + " exceeds " + text(maximum))
    }
    return true
}

fn sp_tag(kind: Text) -> Int {
    if kind == "Int" {
        return 1
    }
    if kind == "Bool" {
        return 2
    }
    if kind == "Text" {
        return 3
    }
    fail("UnsupportedSpecialization  The transcript requires scalar values, found " + kind)
}

fn sp_native_type(kind: Text) -> Text {
    if list_type(kind) {
        return "List<" + sp_native_type(element(kind)) + ">"
    }
    if kind == "Text" {
        return "Int"
    }
    return kind
}

fn sp_cell(unit: Unit, slot: Int) -> Text {
    d = unit.decls[slot]
    if d.tag == "capture" {
        return "snapshot_" + d.name
    }
    return "state_" + d.name
}

fn sp_function(unit: Unit, slot: Int) -> Text {
    d = unit.decls[slot]
    if d.tag == "link" {
        return "read_" + d.name
    }
    return "compute_" + d.name
}

fn sp_details(unit: Unit, slot: Int, prior: List<SpInfo>) -> SpInfo {
    d = unit.decls[slot]
    refs = syn_dependencies(unit, slot)
    var cells: List<Int> = []
    var seen: List<Int> = []
    var depth_bound = 1
    var work = d.after - d.start
    work_label = "Expanded work in " + d.name
    var i = 0
    while i < len(refs) {
        target = refs[i]
        kind = unit.decls[target].tag
        var used: List<Int> = []
        if kind == "state" or kind == "capture" {
            set used = [target]
        } else if kind == "link" or kind == "fn" or kind == "step" {
            child = prior[target]
            if child.height == 0 {
                fail("UnsupportedSpecialization  Missing dependency order for " + d.name)
            }
            set used = child.cells
            set work = work + child.work
            work_ok = sp_limit(work, 262144, work_label)
            if depth_bound <= child.height {
                set depth_bound = child.height + 1
            }
        }
        if len(used) > 0 and (d.tag == "link" or d.tag == "fn") {
            if len(seen) == 0 {
                set seen = check_fill(len(unit.layout.owners), 0)
            }
            var j = 0
            while j < len(used) {
                cell = unit.layout.slots[used[j]]
                if seen[cell] == 0 {
                    set seen = put(seen, cell, 1)
                    set cells = append(cells, used[j])
                }
                set j = j + 1
            }
        }
        set i = i + 1
    }
    depth_ok = sp_limit(depth_bound, 64, "Call depth in " + d.name)
    return SpInfo(cells, depth_bound, work)
}

fn sp_model(unit: Unit, scene: Decl, literals: List<Text>) -> SpModel {
    root = gs_lookup(unit, scene.name)
    if root < 0 or scene.tag != "scenario" or unit.decls[root].tag != "scenario" or len(unit.layout.slots) != len(unit.decls) {
        fail("UnsupportedSpecialization  Expected a checked scenario")
    }
    size_ok = sp_limit(len(unit.file.tokens), 131072, "Program size in tokens")
    live_ok = sp_limit(len(unit.layout.owners) + len(scene.params) + 1, 255, "Live scenario bindings")
    var pending = append(unit.layout.owners, root)
    var i = 0
    while i < len(unit.layout.invariants) {
        set pending = append(pending, unit.layout.invariants[i])
        set i = i + 1
    }
    var selected = check_fill(len(unit.decls), 0)
    set i = 0
    while i < len(pending) {
        slot = pending[i]
        if selected[slot] == 0 {
            set selected = put(selected, slot, 1)
            refs = syn_dependencies(unit, slot)
            var k = 0
            while k < len(refs) {
                set pending = append(pending, refs[k])
                set k = k + 1
            }
        }
        set i = i + 1
    }
    schedule = check_schedule(CheckProgram(unit, unit.layout.names))
    var info: List<SpInfo> = []
    empty = SpInfo([], 0, 0)
    while len(info) < len(unit.decls) {
        set info = append(info, empty)
    }
    var init_work = 0
    var test_work = 0
    set i = 0
    while i < len(schedule) {
        slot = schedule[i]
        if selected[slot] == 1 and slot != root {
            d = unit.decls[slot]
            item = sp_details(unit, slot, info)
            set info = put(info, slot, item)
            if d.tag == "state" or d.tag == "capture" {
                supported = sp_tag(d.result)
                set init_work = init_work + item.work
            } else if d.tag == "invariant" {
                set test_work = test_work + item.work
            }
        }
        set i = i + 1
    }
    var ticks = 1
    set i = 0
    while i < len(scene.body) {
        if scene.body[i].tag == "do" {
            set ticks = ticks + 1
        }
        set i = i + 1
    }
    operations = sp_details(unit, root, info).work + init_work + ticks * (test_work + len(unit.layout.owners))
    work_ok = sp_limit(operations, 262144, "Expanded scenario work")
    return SpModel(unit, literals, info)
}

fn sp_checked(source: Text) -> Text {
    bounded = sp_limit(byte_count(source), 262144, "Generated source bytes")
    return source
}

fn sp_globals(model: SpModel, index: Int, typed: Bool) -> List<Text> {
    cells = model.info[index].cells
    var parts: List<Text> = []
    var i = 0
    while i < len(cells) {
        slot = cells[i]
        var part = sp_cell(model.unit, slot)
        if typed {
            set part = part + ": " + sp_native_type(model.unit.decls[slot].result)
        }
        set parts = append(parts, part)
        set i = i + 1
    }
    return parts
}

fn sp_expr(model: SpModel, locals: List<Binding>, node: Term, level: Int) -> Text {
    depth_ok = sp_limit(level, 56, "Expression depth")
    tag = node.tag
    if tag == "int" {
        return text(node.number)
    }
    if tag == "bool" {
        return text(node.number == 1)
    }
    if tag == "text" {
        var i = 0
        while i < len(model.literals) {
            if model.literals[i] == node.op {
                return text(i)
            }
            set i = i + 1
        }
        fail("UnsupportedSpecialization  Missing text literal in the transcript dictionary")
    }
    if tag == "name" {
        if node.number < 0 {
            return locals[-1 - node.number].name
        }
        if model.unit.decls[node.number].tag != "link" {
            return sp_cell(model.unit, node.number)
        }
    }
    if tag == "group" {
        return sp_expr(model, locals, node.args[0], level + 1)
    }
    if tag == "unary" {
        return "(" + node.op + " " + sp_expr(model, locals, node.args[0], level + 1) + ")"
    }
    if tag == "binary" or tag == "index" {
        left = sp_expr(model, locals, node.args[0], level + 1)
        right = sp_expr(model, locals, node.args[1], level + 1)
        if tag == "index" {
            return sp_checked("(" + left + ")[" + right + "]")
        }
        return sp_checked("(" + left + " " + node.op + " " + right + ")")
    }
    var name = node.op
    var args: List<Text> = []
    if tag == "name" or tag == "call" and node.number >= 0 {
        set name = sp_function(model.unit, node.number)
        set args = sp_globals(model, node.number, false)
    } else if tag != "list" and name != "len" and name != "put" {
        fail("UnsupportedSpecialization  Unsupported expression " + tag)
    }
    var i = 0
    var size = 0
    while i < len(node.args) {
        arg = sp_expr(model, locals, node.args[i], level + 1)
        set size = size + byte_count(arg)
        size_ok = sp_limit(size, 262144, "Expression bytes")
        set args = append(args, arg)
        set i = i + 1
    }
    if tag == "list" {
        return sp_checked("[" + text_join(args, ", ") + "]")
    }
    return sp_checked(name + "(" + text_join(args, ", ") + ")")
}
