fn index_symbol_kind(tag: Text) -> Int {
    if tag == "type" {
        return 10
    }
    if tag == "record" {
        return 23
    }
    if tag == "state" {
        return 13
    }
    if tag == "capture" {
        return 14
    }
    if tag == "link" {
        return 7
    }
    if tag == "invariant" {
        return 17
    }
    if tag == "fn" {
        return 12
    }
    if tag == "step" {
        return 6
    }
    if tag == "scenario" {
        return 24
    }
    return 3
}

fn index_outline(unit: Unit, folds: Bool) -> Text {
    file = unit.file
    lines = index_lines(file.source)
    var items: List<Text> = []
    var i = 0
    while i < len(unit.decls) {
        d = unit.decls[i]
        if folds {
            start = index_line(lines, token_start(file, d.start))
            end = index_line(lines, index_end(file, d.after))
            if end > start {
                set items = append(items, "{\"kind\":\"region\",\"startLine\":" + text(start) + ",\"endLine\":" + text(end) + "}")
            }
        } else {
            range = index_token_range(lines, file, d.start, d.after)
            selection = index_token_range(lines, file, d.position, d.position + 1)
            set items = append(items, "{\"name\":" + j_quote(d.name) + ",\"detail\":" + j_quote(check_label(d.tag)) + ",\"kind\":" + text(index_symbol_kind(d.tag)) + ",\"range\":" + range + ",\"selectionRange\":" + selection + "}")
        }
        set i = i + 1
    }
    return j_join(items)
}

fn index_edits(source: Text, native: Bool) -> Text {
    var formatted = ""
    if native {
        set formatted = fmt_native_source(source)
    } else {
        set formatted = fmt_source(source)
    }
    if formatted == source {
        return "[]"
    }
    range = index_range(index_lines(source), 0, byte_count(source))
    return "[{\"range\":" + range + ",\"newText\":" + j_quote(formatted) + "}]"
}

fn index_plan_text(unit: Unit, d: Decl, defaults: Bool) -> Text {
    plan = d.plan
    var out = ""
    if plan.horizon == 0 and defaults and plan.mode != "measure" {
        set out = out + "\ndepth = 4 (default)"
    }
    if plan.budget == 0 and defaults and plan.mode != "measure" {
        set out = out + "\nfutures = 10000 (default)"
    }
    if plan.horizon > 0 {
        set out = out + "\ndepth = " + text(plan.horizon)
    }
    if plan.budget > 0 {
        set out = out + "\nfutures = " + text(plan.budget)
    }
    var i = 0
    if len(plan.events) == 0 and plan.mode != "measure" {
        set out = out + "\nAll steps  "
        var separator = ""
        while i < len(unit.decls) {
            if unit.decls[i].tag == "step" {
                set out = out + separator + unit.decls[i].name
                set separator = ", "
            }
            set i = i + 1
        }
    } else {
        while i < len(plan.events) {
            item = plan.events[i]
            set out = out + "\n" + gs_span(unit.file, item.position - 1, item.after)
            set i = i + 1
        }
    }
    if word(unit.file, d.start) == "optimize" {
        options = fmt_plan_options(unit.file, d)
        set i = 0
        while i < len(options) {
            option = options[i]
            set out = out + "\n" + gs_span(unit.file, option.position, option.after)
            set i = i + 1
        }
    } else if plan.mode != "" {
        set out = out + "\ngoal = " + gs_span(unit.file, plan.goal.start, plan.goal.after)
        if plan.mode == "shortest" {
            set out = out + "\nminimize = steps"
        } else if plan.score.tag != "" {
            set out = out + "\n" + plan.mode + " = " + gs_span(unit.file, plan.score.start, plan.score.after)
        }
        if plan.hint.tag != "" {
            set out = out + "\nheuristic = " + gs_span(unit.file, plan.hint.start, plan.hint.after)
        }
    }
    return out
}

fn index_effects(file: File, lines: IndexLines, actions: List<Statement>) -> Text {
    var out = ""
    var i = 0
    while i < len(actions) {
        action = actions[i]
        row = index_line(lines, token_start(file, action.start)) + 1
        if action.tag == "next" {
            set out = out + "\nMay write " + action.name + " on line " + text(row)
        } else if action.tag == "emit" {
            arg = action.args[0]
            set out = out + "\nMay emit " + gs_span(file, arg.start, arg.after) + " on line " + text(row)
        } else if action.tag == "if" {
            set out = out + index_effects(file, lines, action.yes) + index_effects(file, lines, action.no)
        }
        set i = i + 1
    }
    return out
}

fn index_watched(unit: Unit, owner: Int) -> List<Int> {
    var watched = check_fill(len(unit.file.tokens), 0)
    var todo = [owner]
    var cursor = 0
    while cursor < len(todo) {
        slot = todo[cursor]
        d = unit.decls[slot]
        if watched[d.position] == 0 {
            set watched = put(watched, d.position, 1)
            if d.tag == "link" or d.tag == "invariant" or d.tag == "plan" {
                children = syn_dependencies(unit, slot)
                var j = 0
                while j < len(children) {
                    target = unit.decls[children[j]]
                    if target.tag == "state" or target.tag == "link" or target.tag == "capture" {
                        set todo = append(todo, children[j])
                    }
                    set j = j + 1
                }
            }
        }
        set cursor = cursor + 1
    }
    return watched
}

fn index_global_sites(unit: Unit) -> List<Int> {
    var sites = check_fill(len(unit.file.tokens), -1)
    var i = 0
    while i < len(unit.decls) {
        set sites = put(sites, unit.decls[i].position, i)
        set i = i + 1
    }
    return sites
}

fn index_input_type(p: ParamSpec, bounds: Bool) -> Text {
    if p.domain == "" {
        return p.kind
    }
    if bounds and len(p.ranges) > 0 {
        r = p.ranges[0]
        return p.domain + " (" + text(r.low) + ".." + text(r.high) + ")"
    }
    return p.domain
}

fn index_capture_tag(tag: Text) -> Text {
    if tag == "capture" {
        return "local"
    }
    return tag
}

fn index_signature(d: Decl) -> Text {
    var out = d.name
    if d.tag == "fn" or d.tag == "step" or d.tag == "record" {
        set out = out + "("
        var i = 0
        while i < len(d.params) {
            if i > 0 {
                set out = out + ", "
            }
            p = d.params[i]
            set out = out + p.name + ": " + index_input_type(p, false)
            set i = i + 1
        }
        set out = out + ")"
        if d.tag == "fn" {
            set out = out + " -> " + d.result
        }
    } else if d.tag == "type" {
        set out = out + " = " + text(d.ranges[0].low) + ".." + text(d.ranges[0].high)
    } else if d.result != "" {
        set out = out + "  " + d.result
    }
    return out
}

fn index_hover(unit: Unit, symbols: SynIndex, sym: SynSymbol, lines: IndexLines) -> Text {
    d = unit.decls[sym.owner]
    var i = 0
    if sym.position != d.position {
        var kind = sym.kind
        if sym.tag == "parameter" {
            while i < len(d.params) {
                if d.params[i].position == sym.position {
                    set kind = index_input_type(d.params[i], true)
                }
                set i = i + 1
            }
        }
        return index_capture_tag(sym.tag) + " " + d.name + "." + sym.name + "  " + kind
    }
    var out = check_label(d.tag) + " " + index_signature(d)
    if d.tag == "invariant" {
        set out = out + "\nRequires " + gs_span(unit.file, d.value.start, d.value.after) + " at tick 0 and before each commit"
    } else if d.tag == "step" {
        set out = out + index_effects(unit.file, lines, d.body)
    } else if d.tag == "plan" {
        set out = out + index_plan_text(unit, d, true)
    }
    var sites = index_global_sites(unit)
    set i = 0
    while i < len(symbols.uses) {
        usage = symbols.uses[i]
        if usage.owner == sym.owner and usage.kind != "write" and sites[usage.target] >= 0 {
            set out = out + "\nDepends on " + word(unit.file, usage.target)
            set sites = put(sites, usage.target, -1)
        }
        set i = i + 1
    }
    watched = index_watched(unit, sym.owner)
    set i = 0
    while i < len(symbols.uses) {
        usage = symbols.uses[i]
        if usage.kind == "write" and watched[usage.target] == 1 {
            row = index_line(lines, token_start(unit.file, usage.position)) + 1
            set out = out + "\n" + unit.decls[usage.owner].name + " writes " + word(unit.file, usage.target) + " on line " + text(row)
        }
        set i = i + 1
    }
    return out
}

fn index_target(symbols: SynIndex, position: Int) -> Int {
    var lo = 0
    var hi = len(symbols.uses)
    var target = position
    while lo < hi {
        mid = (lo + hi) / 2
        if symbols.uses[mid].position < position {
            set lo = mid + 1
        } else {
            set hi = mid
        }
    }
    if lo < len(symbols.uses) and symbols.uses[lo].position == position {
        set target = symbols.uses[lo].target
    }
    set lo = 0
    set hi = len(symbols.symbols)
    while lo < hi {
        mid = (lo + hi) / 2
        if symbols.symbols[mid].position < target {
            set lo = mid + 1
        } else {
            set hi = mid
        }
    }
    if lo < len(symbols.symbols) and symbols.symbols[lo].position == target {
        return lo
    }
    return -1
}

fn index_optimization_hover(unit: Unit, position: Int) -> Text {
    if position < 0 {
        return ""
    }
    var i = 0
    while i < len(unit.decls) and unit.decls[i].after <= position {
        set i = i + 1
    }
    if i == len(unit.decls) {
        return ""
    }
    d = unit.decls[i]
    if d.tag != "plan" or word(unit.file, d.start) != "optimize" or position <= d.position {
        return ""
    }
    name = word(unit.file, position)
    if d.plan.mode != "measure" {
        if name == "moves" or name == "steps" {
            return name + "  Int\nNumber of steps in the candidate history"
        }
        return ""
    }
    if name == "target" or name == "x" {
        return "Requested speedup  " + text(d.plan.opt.target) + "x"
    }
    if name == "preserve" or name == "behavior" {
        return "Require the same observable behavior"
    }
    var metric = name
    if gs_starts(name, "baseline_") {
        set metric = slice(name, 9, byte_count(name))
    }
    if gs_has(opt_metric_names(), metric) {
        var unit_name = ""
        if metric == "memory" or metric == "binary_size" {
            set unit_name = " (bytes)"
        } else if metric != "throughput" and metric != "steps_per_second" {
            set unit_name = " (nanoseconds)"
        }
        return "measurement " + name + "  Int" + unit_name
    }
    return ""
}

fn index_query(unit: Unit, symbols: SynIndex, uri: Text, method: Text, params: Text) -> Text {
    file = unit.file
    lines = index_lines(file.source)
    point = index_point(j_get(params, "position"))
    position = index_token(file, index_offset(lines, point))
    target = index_target(symbols, position)
    if target < 0 {
        if method == "textDocument/hover" {
            info = index_optimization_hover(unit, position)
            if info != "" {
                return "{\"contents\":{\"kind\":\"plaintext\",\"value\":" + j_quote(info) + "}}"
            }
        }
        if method == "textDocument/references" {
            return "[]"
        }
        return "null"
    }
    sym = symbols.symbols[target]
    if method == "textDocument/definition" {
        return index_location(uri, lines, file, sym.position)
    }
    if method == "textDocument/hover" {
        value = index_hover(unit, symbols, sym, lines)
        return "{\"contents\":{\"kind\":\"plaintext\",\"value\":" + j_quote(value) + "}}"
    }
    var include = j_get(j_get(params, "context"), "includeDeclaration") == "true"
    var refs: List<Text> = []
    var i = 0
    while i < len(symbols.uses) {
        usage = symbols.uses[i]
        if usage.target == sym.position {
            if include and sym.position < usage.position {
                set refs = append(refs, index_location(uri, lines, file, sym.position))
                set include = false
            }
            set refs = append(refs, index_location(uri, lines, file, usage.position))
        }
        set i = i + 1
    }
    if include {
        set refs = append(refs, index_location(uri, lines, file, sym.position))
    }
    return j_join(refs)
}
