fn tr_json_signature(d: Decl) -> Text {
    if d.tag == "type" {
        return ",\"range\":{\"low\":" + text(d.ranges[0].low) + ",\"high\":" + text(d.ranges[0].high) + "}"
    }
    if d.tag != "fn" and d.tag != "step" and d.tag != "record" {
        if d.result != "" {
            return ",\"type\":" + gs_type_json(d.result)
        }
        return ""
    }
    var items: List<Text> = []
    var i = 0
    while i < len(d.params) {
        p = d.params[i]
        item = "{\"name\":" + j_quote(p.name) + ",\"type\":" + gs_type_json(index_input_type(p, false)) + "}"
        set items = append(items, item)
        set i = i + 1
    }
    if d.tag == "record" {
        return ",\"fields\":" + j_join(items)
    }
    var out = ",\"parameters\":" + j_join(items)
    if d.tag == "fn" {
        set out = out + ",\"result\":" + gs_type_json(d.result)
    }
    return out
}

fn tr_json_document(unit: Unit) -> Text {
    return "{\"status\":\"PASS\",\"compiler_version\":" + j_quote(gs_version()) + ",\"program_id\":" + j_quote(gs_id(unit.file.source)) + ",\"outline\":" + tr_json_outline(unit) + "}"
}

fn tr_json_outline(unit: Unit) -> Text {
    var items: List<Text> = []
    var i = 0
    while i < len(unit.decls) {
        d = unit.decls[i]
        name = gs_span_json(unit.file, d.position, d.position + 1)
        extent = gs_span_json(unit.file, d.start, d.after)
        set items = append(items, "{\"title\":" + j_quote(d.name) + ",\"kind\":" + j_quote(check_label(d.tag)) + ",\"level\":1,\"span\":" + name + ",\"extent\":" + extent + tr_json_signature(d) + "}")
        set i = i + 1
    }
    return j_join(items)
}

fn tr_json_refs(unit: Unit, refs: List<SynUse>) -> Text {
    var parts: List<Text> = []
    var i = 0
    while i < len(refs) {
        ref = refs[i]
        var kind = "Read"
        if ref.kind == "call" {
            set kind = "Call"
        } else if ref.kind == "type" {
            set kind = "Type"
        } else if ref.kind == "write" {
            set kind = "Write"
        }
        owner = unit.decls[ref.owner].name
        name = tr_dep_name(unit, ref)
        span = gs_span_json(unit.file, ref.position, ref.position + 1)
        set parts = append(parts, "{\"owner\":" + j_quote(owner) + ",\"name\":" + j_quote(name) + ",\"kind\":" + j_quote(kind) + ",\"span\":" + span + "}")
        set i = i + 1
    }
    return j_join(parts)
}

fn tr_json_term(unit: Unit, term: Term) -> Text {
    if term.tag == "" {
        return "null"
    }
    return j_quote(gs_span(unit.file, term.start, term.after))
}

fn tr_json_optimization(unit: Unit, opt: OptSpec) -> Text {
    var clauses: List<Text> = []
    var i = 0
    while i < len(opt.clauses) {
        clause = opt.clauses[i]
        expression_text = tr_json_term(unit, clause.value)
        span = gs_span_json(unit.file, clause.position, clause.after)
        set clauses = append(clauses, "{\"direction\":" + j_quote(clause.direction) + ",\"expression\":" + expression_text + ",\"span\":" + span + "}")
        set i = i + 1
    }
    var target = "null"
    if opt.target > 0 {
        set target = text(opt.target)
    }
    return "{\"clauses\":" + j_join(clauses) + ",\"preserve\":" + text(opt.preserve) + ",\"target\":" + target + "}"
}

fn tr_json_plan(unit: Unit, d: Decl) -> Text {
    plan = d.plan
    var horizon = "null"
    var budget = "null"
    if plan.horizon > 0 {
        set horizon = text(plan.horizon)
    }
    if plan.budget > 0 {
        set budget = text(plan.budget)
    }
    var events: List<Text> = []
    var i = 0
    inferred = len(plan.events) == 0 and plan.mode != "measure"
    if inferred {
        while i < len(unit.decls) {
            if unit.decls[i].tag == "step" {
                set events = append(events, unit.decls[i].name)
            }
            set i = i + 1
        }
    } else {
        while i < len(plan.events) {
            item = plan.events[i]
            set events = append(events, gs_span(unit.file, item.position - 1, item.after))
            set i = i + 1
        }
    }
    var result = "{\"depth\":" + horizon + ",\"futures\":" + budget + ",\"inferred\":" + text(inferred) + ",\"events\":" + gs_strings(events)
    if word(unit.file, d.start) == "optimize" {
        set result = result + ",\"optimization\":" + tr_json_optimization(unit, plan.opt)
    }
    if plan.mode != "" {
        var objective = plan.mode
        if objective == "shortest" {
            set objective = "minimize_steps"
        }
        set result = result + ",\"query\":{\"goal\":" + tr_json_term(unit, plan.goal) + ",\"objective\":" + j_quote(objective)
        set result = result + ",\"expression\":" + tr_json_term(unit, plan.score) + ",\"heuristic\":" + tr_json_term(unit, plan.hint) + "}"
    }
    return result + "}"
}

fn tr_json_timeline(unit: Unit, points: List<TrPoint>) -> Text {
    var items: List<Text> = []
    var i = 0
    while i < len(points) {
        p = points[i]
        var out = "{\"phase\":" + j_quote(p.phase) + ",\"tick\":" + text(p.tick) + ",\"committed_tick\":" + text(p.committed_tick)
        set out = out + ",\"call\":" + gs_call_json(p.call) + ",\"site\":" + gs_span_json(unit.file, p.start, p.after)
        set out = out + ",\"value\":" + gs_val(p.value) + ",\"inspection_error\":" + gs_issue(unit.file, p.inspection)
        set out = out + ",\"reads\":" + gs_reads(unit, p.reads) + ",\"writes\":" + gs_writes(unit, p.writes)
        set items = append(items, out + ",\"failure\":" + gs_issue(unit.file, p.error) + "}")
        set i = i + 1
    }
    return j_join(items)
}

fn tr_json(unit: Unit, view: TrView, points: List<TrPoint>, fork: Int) -> Text {
    sym = view.symbol
    d = unit.decls[sym.owner]
    var kind = "null"
    if sym.kind != "" {
        set kind = gs_type_json(sym.kind)
    }
    var out = "{\"status\":\"PASS\",\"name\":" + j_quote(view.name) + ",\"kind\":" + j_quote(view.kind) + ",\"ty\":" + kind
    set out = out + ",\"definition\":" + gs_span_json(unit.file, sym.position, sym.position + 1)
    domain = tr_domain(d, view)
    if domain != "" {
        bounds = unit.decls[gs_lookup(unit, domain)].ranges[0]
        set out = out + ",\"domain\":{\"name\":" + j_quote(domain) + ",\"low\":" + text(bounds.low) + ",\"high\":" + text(bounds.high) + "}"
    }
    if view.kind == "plan" {
        set out = out + ",\"plan\":" + tr_json_plan(unit, d)
    }
    set out = out + ",\"dependencies\":" + tr_json_refs(unit, view.dependencies)
    set out = out + ",\"dependents\":" + tr_json_refs(unit, view.dependents)
    set out = out + ",\"writers\":" + tr_json_refs(unit, view.writers)
    set out = out + ",\"targets\":" + tr_json_refs(unit, view.targets)
    set out = out + ",\"outline\":" + tr_json_outline(unit)
    var fork_tick = "null"
    if fork >= 0 {
        set fork_tick = text(fork)
    }
    return out + ",\"fork_tick\":" + fork_tick + ",\"timeline\":" + tr_json_timeline(unit, points) + "}"
}
