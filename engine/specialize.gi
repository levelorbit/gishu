record SpBody {
    source: Text,
    locals: List<Binding>,
    after: Int
}

record SpShape {
    words: Int,
    live: Int
}

fn sp_params(d: Decl, prefix: Text) -> List<Binding> {
    var locals: List<Binding> = []
    var i = 0
    while i < len(d.params) {
        p = d.params[i]
        set locals = append(locals, native_binding(prefix + p.name, p.kind, false, p.position))
        set i = i + 1
    }
    return locals
}

fn sp_header(name: Text, globals: List<Text>, params: List<Binding>, result: Text) -> Text {
    var fields = globals
    var i = 0
    while i < len(params) {
        p = params[i]
        set fields = append(fields, p.name + ": " + sp_native_type(p.kind))
        set i = i + 1
    }
    return "fn " + name + "(" + gs_join(fields, ", ") + ") -> " + result + " {\n"
}

fn sp_bounds(name: Text, param: ParamSpec, code: Text) -> Text {
    if len(param.ranges) == 0 {
        return ""
    }
    bounds = param.ranges[0]
    low = text(bounds.low)
    high = text(bounds.high)
    message = code + "  " + param.name + " must be in " + low + ".." + high
    return "if " + name + " < " + low + " or " + name + " > " + high + " { fail(" + ev_quote(message) + ") }\n"
}

fn sp_offset(at: Int, size: Int) -> Int {
    if at < 0 {
        return -1
    }
    return at + size
}

fn sp_append(at: Int, value: Text) -> Text {
    if at >= 0 {
        return "set word_" + text(at) + " = " + value + "\n"
    }
    return "set history = append(history, " + value + ")\n"
}

fn sp_record(at: Int, kind: Text, value: Text, tagged: Bool) -> Text {
    tag = sp_tag(kind)
    var source = ""
    var slot = at
    if tagged {
        set source = sp_append(at, text(tag))
        set slot = sp_offset(at, 1)
    }
    if tag == 2 {
        return source + sp_append(slot, "encode_boolean(" + value + ")")
    }
    return source + sp_append(slot, value)
}

fn sp_world(model: SpModel, at: Int) -> Text {
    unit = model.unit
    var source = ""
    var i = 0
    while i < len(unit.layout.invariants) {
        d = unit.decls[unit.layout.invariants[i]]
        test = sp_expr(model, [], d.value, 0)
        set source = source + "if not (" + test + ") { fail(" + ev_quote("InvariantFailed  " + d.name) + ") }\n"
        size_ok = sp_limit(byte_count(source), 262144, "Invariant bytes")
        set i = i + 1
    }
    set i = 0
    while i < len(unit.layout.owners) {
        slot = unit.layout.owners[i]
        set source = source + sp_record(sp_offset(at, i), unit.decls[slot].result, sp_cell(unit, slot), false)
        set i = i + 1
    }
    return source
}

fn sp_writes(unit: Unit, body: List<Statement>, prior: List<Int>) -> List<Int> {
    var counts = prior
    var i = 0
    while i < len(body) {
        line = body[i]
        if line.tag == "next" {
            slot = unit.layout.slots[gs_lookup(unit, line.name)]
            set counts = put(counts, slot, counts[slot] + 1)
        } else if line.tag == "if" {
            set counts = sp_writes(unit, line.yes, counts)
            set counts = sp_writes(unit, line.no, counts)
        }
        set i = i + 1
    }
    return counts
}

fn sp_shape(lines: List<Statement>) -> SpShape {
    var words = 0
    var locals = 0
    var peak = 0
    var i = 0
    while i < len(lines) {
        line = lines[i]
        if line.tag == "emit" {
            set words = words + 2
        } else if line.tag == "capture" {
            set locals = locals + 1
            set peak = syn_height(peak, locals)
        } else if line.tag == "if" {
            yes = sp_shape(line.yes)
            no = sp_shape(line.no)
            if yes.words < 0 or yes.words != no.words {
                return SpShape(-1, 0)
            }
            set words = words + yes.words
            set peak = syn_height(peak, locals + syn_height(yes.live, no.live))
        }
        set i = i + 1
    }
    return SpShape(words, peak)
}

fn sp_width(unit: Unit, scene: Decl) -> Int {
    cells = len(unit.layout.owners)
    var words = cells
    var live = cells + len(scene.params)
    var peak = live
    var i = 0
    while i < len(scene.body) and words <= 32 {
        item = scene.body[i]
        if item.tag == "capture" {
            set words = words + 2
            set live = live + 1
            set peak = syn_height(peak, live)
        } else if item.tag == "do" {
            d = unit.decls[gs_lookup(unit, item.name)]
            shape = sp_shape(d.body)
            if shape.words < 0 {
                return 0
            }
            set words = words + len(d.params) + shape.words + 1 + cells
            var needed = live + len(d.params) + shape.live
            counts = sp_writes(unit, d.body, check_fill(cells, 0))
            var k = 0
            while k < len(counts) {
                if counts[k] > 0 {
                    set needed = needed + 1
                }
                if counts[k] > 1 {
                    set needed = needed + 1
                }
                set k = k + 1
            }
            set peak = syn_height(peak, needed)
        }
        set i = i + 1
    }
    if words > 32 or words + peak > 255 {
        return 0
    }
    return words
}

fn sp_body(model: SpModel, lines: List<Statement>, initial: List<Binding>, counts: List<Int>, outer: Int, level: Int, at: Int) -> SpBody {
    var cursor = at
    depth_ok = sp_limit(level, 60, "Step block depth")
    live_ok = sp_limit(outer + len(initial), 255, "Live bindings")
    var locals = initial
    var source = ""
    var i = 0
    while i < len(lines) {
        line = lines[i]
        node = line.args[0]
        expr = sp_expr(model, locals, node, 0)
        if line.tag == "next" {
            slot = gs_lookup(model.unit, line.name)
            suffix = line.name
            if counts[model.unit.layout.slots[slot]] > 1 {
                set source = source + "if wrote_" + suffix + " { fail(" + ev_quote("DuplicateWrite  " + line.name) + ") }\nset wrote_" + suffix + " = true\n"
            }
            set source = source + "set proposed_" + suffix + " = " + expr + "\n"
        } else if line.tag == "if" {
            yes = sp_body(model, line.yes, locals, counts, outer, level + 1, cursor)
            set source = source + "if " + expr + " {\n" + yes.source + "}"
            if len(line.no) > 0 {
                no = sp_body(model, line.no, locals, counts, outer, level + 1, cursor)
                set source = source + " else {\n" + no.source + "}"
            }
            set source = source + "\n"
            set cursor = yes.after
        } else if line.tag == "emit" {
            set source = source + sp_record(cursor, syn_term_kind(model.unit, locals, node), expr, true)
            set cursor = sp_offset(cursor, 2)
        } else if line.tag == "capture" {
            allowed = sp_limit(outer + len(locals) + 1, 255, "Live bindings")
            name = "local_" + line.name
            kind = syn_term_kind(model.unit, locals, node)
            set locals = append(locals, native_binding(name, kind, false, line.position))
            if list_type(kind) {
                set source = source + "var "
            }
            set source = source + name + " = " + expr + "\n"
        } else {
            fail("UnsupportedSpecialization  Unsupported action " + line.tag)
        }
        size_ok = sp_limit(byte_count(source), 262144, "Body bytes")
        set i = i + 1
    }
    return SpBody(source, locals, cursor)
}

fn sp_helper(model: SpModel, slot: Int) -> Text {
    d = model.unit.decls[slot]
    globals = sp_globals(model, slot, true)
    params = sp_params(d, "argument_")
    header = sp_header(sp_function(model.unit, slot), globals, params, sp_native_type(d.result))
    body = sp_body(model, d.body, params, [], len(globals), 0, -1)
    return header + body.source + "return " + sp_expr(model, body.locals, d.value, 0) + "\n}\n"
}

fn sp_do(model: SpModel, item: Statement, locals: List<Binding>, at: Int) -> SpBody {
    unit = model.unit
    d = unit.decls[gs_lookup(unit, item.name)]
    params = sp_params(d, "argument_")
    var source = "if true {\n"
    var i = 0
    while i < len(params) {
        arg = sp_expr(model, locals, item.args[i], 0)
        set source = source + params[i].name + " = " + arg + "\n"
        size_ok = sp_limit(byte_count(source), 262144, "Argument bytes")
        set i = i + 1
    }
    set i = 0
    while i < len(params) {
        p = params[i]
        set source = source + sp_bounds(p.name, d.params[i], "ArgumentOutOfRange") + sp_record(sp_offset(at, i), p.kind, p.name, false)
        set i = i + 1
    }
    counts = sp_writes(unit, d.body, check_fill(len(unit.layout.owners), 0))
    var commit = ""
    var live = 1 + len(unit.layout.owners) + len(locals)
    set i = 0
    while i < len(counts) {
        if counts[i] > 0 {
            slot = unit.layout.owners[i]
            name = sp_cell(unit, slot)
            pending = "proposed_" + unit.decls[slot].name
            set source = source + "var " + pending + " = " + name + "\n"
            set commit = commit + "set " + name + " = " + pending + "\n"
            set live = live + 1
            if counts[i] > 1 {
                set source = source + "var wrote_" + unit.decls[slot].name + " = false\n"
                set live = live + 1
            }
        }
        set i = i + 1
    }
    body = sp_body(model, d.body, params, counts, live, 1, sp_offset(at, len(params)))
    code = sp_checked(source + body.source + commit + "}\n" + sp_append(body.after, "0"))
    return SpBody(code, [], sp_offset(body.after, 1))
}

fn sp_kernel(unit: Unit, scene: Decl, literals: List<Text>) -> Text {
    model = sp_model(unit, scene, literals)
    var source = "fn encode_boolean(value: Bool) -> Int { if value { return 1 } return 0 }\n"
    var i = 0
    while i < len(unit.decls) {
        d = unit.decls[i]
        if model.info[i].height > 0 and (d.tag == "link" or d.tag == "fn") {
            set source = source + sp_helper(model, i)
            size_ok = sp_limit(byte_count(source), 262144, "Generated source bytes")
        }
        set i = i + 1
    }
    var locals = sp_params(scene, "input_")
    set source = source + sp_header("sp_run", [], locals, "List<Int>")
    set i = 0
    while i < len(locals) {
        set source = source + sp_bounds(locals[i].name, scene.params[i], "InvalidInputs")
        set i = i + 1
    }
    set i = 0
    while i < len(unit.order) {
        slot = unit.order[i]
        d = unit.decls[slot]
        if d.tag == "state" {
            set source = source + "var "
        }
        set source = source + sp_cell(unit, slot) + " = " + sp_expr(model, [], d.value, 0) + "\n"
        size_ok = sp_limit(byte_count(source), 262144, "Generated source bytes")
        set i = i + 1
    }
    width = sp_width(unit, scene)
    var cursor = -1
    var result = "history"
    if width == 0 {
        set source = source + "var history: List<Int> = []\n"
    } else {
        var names: List<Text> = []
        while len(names) < width {
            name = "word_" + text(len(names))
            set source = source + "var " + name + " = 0\n"
            set names = append(names, name)
        }
        set cursor = 0
        set result = "[" + gs_join(names, ", ") + "]"
    }
    set source = source + sp_world(model, cursor)
    set cursor = sp_offset(cursor, len(unit.layout.owners))
    set i = 0
    while i < len(scene.body) {
        item = scene.body[i]
        if item.tag == "do" {
            action = sp_do(model, item, locals, cursor)
            set source = source + action.source + sp_world(model, action.after)
            set cursor = sp_offset(action.after, len(unit.layout.owners))
        } else if item.tag == "expect" {
            test = sp_expr(model, locals, item.args[0], 0)
            set source = source + "if not (" + test + ") { fail(" + ev_quote("ExpectationFailed  " + scene.name) + ") }\n"
        } else if item.tag == "capture" {
            allowed = sp_limit(len(locals) + len(unit.layout.owners) + 2, 255, "Live scenario bindings")
            name = "saved_" + item.name
            kind = syn_term_kind(unit, locals, item.args[0])
            set source = source + name + " = " + sp_expr(model, locals, item.args[0], 0) + "\n" + sp_record(cursor, kind, name, true)
            set cursor = sp_offset(cursor, 2)
            set locals = append(locals, native_binding(name, kind, false, item.position))
        } else {
            fail("UnsupportedSpecialization  Unsupported scenario statement " + item.tag)
        }
        size_ok = sp_limit(byte_count(source), 262144, "Generated source bytes")
        set i = i + 1
    }
    if width > 0 and cursor != width {
        fail("UnsupportedSpecialization  Inconsistent transcript length")
    }
    return sp_checked(source + "return " + result + "\n}\n")
}
