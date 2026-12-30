record CpField {
    name: Text,
    raw: Text,
    index: Int
}

record CpContract {
    raw: Text,
    steps: Text,
    domains: Text,
    cells: List<CpField>,
    schema: Text,
    checks: Text,
    definitions: List<CpField>,
    query: Text
}

fn cp_sorted(items: List<CpField>) -> List<CpField> {
    var ordered = items
    var width = 1
    while width < len(ordered) {
        var merged: List<CpField> = []
        var i = 0
        while i < len(ordered) {
            var a = i
            var b = i + width
            var end = b + width
            if end > len(ordered) {
                set end = len(ordered)
            }
            while len(merged) < end {
                if b >= end or a < i + width and model_text_less(ordered[a].name, ordered[b].name) {
                    set merged = append(merged, ordered[a])
                    set a = a + 1
                } else {
                    set merged = append(merged, ordered[b])
                    set b = b + 1
                }
            }
            set i = end
        }
        set ordered = merged
        set width = width * 2
    }
    return ordered
}

fn cp_map(items: List<CpField>) -> Text {
    var out = "{"
    var i = 0
    while i < len(items) {
        if i > 0 {
            set out = out + ","
        }
        set out = out + j_quote(items[i].name) + ":" + items[i].raw
        set i = i + 1
    }
    return out + "}"
}

fn cp_expression(term: Term) -> Text {
    return cp_term(term, false)
}

fn cp_term(term: Term, contract: Bool) -> Text {
    if term.tag == "group" {
        return cp_term(term.args[0], contract)
    }
    if term.tag == "steps" {
        if contract {
            return "$steps"
        }
        return term.op
    }
    if term.tag == "int" {
        return text(term.number)
    }
    if term.tag == "bool" {
        return text(term.number == 1)
    }
    if term.tag == "text" {
        return ev_quote(term.op)
    }
    if term.tag == "name" {
        return term.op
    }
    if term.tag == "unary" {
        return "(" + term.op + " " + cp_term(term.args[0], contract) + ")"
    }
    if term.tag == "binary" {
        return "(" + cp_term(term.args[0], contract) + " " + term.op + " " + cp_term(term.args[1], contract) + ")"
    }
    if term.tag == "index" {
        return cp_term(term.args[0], contract) + "[" + cp_term(term.args[1], contract) + "]"
    }
    var parts: List<Text> = []
    var i = 0
    while i < len(term.args) {
        set parts = append(parts, cp_term(term.args[i], contract))
        set i = i + 1
    }
    if term.tag == "list" {
        return "[" + text_join(parts, ", ") + "]"
    }
    if term.tag == "call" {
        return term.op + "(" + text_join(parts, ", ") + ")"
    }
    return ""
}

fn cp_definition(decl: Decl) -> Text {
    if decl.tag == "capture" or decl.tag == "link" {
        return decl.tag + " " + cp_expression(decl.value)
    }
    var out = "fn(" + text_join(ex_parameters(decl), ", ") + ") -> " + decl.result
    var i = 0
    while i < len(decl.body) {
        local = decl.body[i]
        set out = out + " " + local.name + " = " + cp_expression(local.args[0])
        set i = i + 1
    }
    return out + " return " + cp_expression(decl.value)
}

fn cp_definitions(unit: Unit, plan: Text) -> List<CpField> {
    var pending: List<Int> = []
    var visited: List<Bool> = []
    var i = 0
    while i < len(unit.decls) {
        d = unit.decls[i]
        if d.tag == "invariant" or d.tag == "plan" and d.name == plan {
            set pending = append(pending, i)
        }
        set visited = append(visited, false)
        set i = i + 1
    }
    var definitions: List<CpField> = []
    set i = 0
    while i < len(pending) {
        refs = syn_dependencies(unit, pending[i])
        var j = 0
        while j < len(refs) {
            id = refs[j]
            if id >= 0 and not visited[id] {
                set visited = put(visited, id, true)
                helper = unit.decls[id]
                if helper.tag == "fn" or helper.tag == "capture" or helper.tag == "link" {
                    set definitions = append(definitions, CpField(helper.name, j_quote(cp_definition(helper)), id))
                    set pending = append(pending, id)
                }
            }
            set j = j + 1
        }
        set i = i + 1
    }
    return cp_sorted(definitions)
}

fn cp_type(kind: Text) -> Text {
    if list_type(kind) {
        return "{\"List\":" + cp_type(element(kind)) + "}"
    }
    return j_quote(kind)
}

fn cp_query(query: PlanSpec) -> Text {
    if query.mode == "" {
        return ""
    }
    var clauses: List<Text> = []
    var i = 0
    while i < len(query.opt.clauses) {
        clause = query.opt.clauses[i]
        set clauses = append(clauses, sol_clause_json(clause.direction, cp_term(clause.value, true)))
        set i = i + 1
    }
    return sol_query_json(query, cp_term(query.goal, true), cp_term(query.score, true), cp_term(query.hint, true), clauses)
}

fn cp_event_json(rule: PlanEvent) -> Text {
    var ranges: List<Text> = []
    var i = 0
    while i < len(rule.ranges) {
        bounds = rule.ranges[i]
        set ranges = append(ranges, "[" + text(bounds.low) + "," + text(bounds.high) + "]")
        set i = i + 1
    }
    return "{\"step\":" + j_quote(rule.name) + ",\"ranges\":" + j_join(ranges) + ",\"filter\":" + gs_optional(cp_expression(rule.condition)) + "}"
}

fn cp_contract(unit: Unit, settings: ExSettings) -> CpContract {
    var steps: List<CpField> = []
    var domains: List<CpField> = []
    var cells: List<CpField> = []
    var invariants: List<Text> = []
    var i = 0
    while i < len(unit.decls) {
        d = unit.decls[i]
        if d.tag == "state" {
            set cells = append(cells, CpField(d.name, cp_type(d.result), i))
        } else if d.tag == "step" {
            var signature: List<Text> = []
            var j = 0
            while j < len(d.params) {
                param = d.params[j]
                set signature = append(signature, "[" + j_quote(param.name) + "," + cp_type(param.kind) + "]")
                if len(param.ranges) > 0 {
                    bounds = param.ranges[0]
                    domain = "{\"name\":" + j_quote(param.domain) + ",\"low\":" + text(bounds.low) + ",\"high\":" + text(bounds.high) + "}"
                    set domains = append(domains, CpField(d.name + "." + param.name, domain, i))
                }
                set j = j + 1
            }
            set steps = append(steps, CpField(d.name, j_join(signature), i))
        } else if d.tag == "invariant" {
            set invariants = append(invariants, gs_strings([d.name, cp_expression(d.value)]))
        }
        set i = i + 1
    }
    var events: List<Text> = []
    set i = 0
    while i < len(settings.events) {
        set events = append(events, cp_event_json(settings.events[i].rule))
        set i = i + 1
    }
    definitions = cp_definitions(unit, settings.plan)
    sorted = cp_sorted(cells)
    schema = cp_map(sorted)
    inputs = cp_map(cp_sorted(steps))
    limits = cp_map(cp_sorted(domains))
    checks = j_join(invariants)
    query = cp_query(settings.query)
    opts = settings.options
    var raw = "{\"language_version\":\"0.2\",\"steps\":" + inputs
    if len(domains) > 0 {
        set raw = raw + ",\"parameter_domains\":" + limits
    }
    set raw = raw + ",\"state\":" + schema + ",\"outputs\":\"all committed emissions in order\",\"invariants\":" + checks
    set raw = raw + ",\"definitions\":" + cp_map(definitions) + ",\"plan\":" + gs_optional(settings.plan)
    set raw = raw + ",\"depth\":" + text(settings.horizon) + ",\"futures\":" + text(settings.budget) + ",\"events\":" + j_join(events)
    if query != "" {
        set raw = raw + ",\"query\":" + query
    }
    set raw = raw + ",\"generator\":\"boundary-sampling/1\",\"generation\":{\"seed\":" + ex_seed(opts.seed) + ",\"max_text\":" + text(opts.max_text) + ",\"max_list\":" + text(opts.max_list) + "}"
    set raw = raw + ",\"models\":" + ex_json_models(settings.models) + ",\"required_models\":" + gs_strings(opts.required) + "}"
    return CpContract(raw, inputs, limits, sorted, schema, checks, definitions, query)
}

fn cp_different_definition(a: List<CpField>, b: List<CpField>) -> Text {
    var i = 0
    var j = 0
    var extra = ""
    while i < len(a) {
        while j < len(b) and model_text_less(b[j].name, a[i].name) {
            if extra == "" {
                set extra = b[j].name
            }
            set j = j + 1
        }
        if j == len(b) or a[i].name != b[j].name or a[i].raw != b[j].raw {
            return a[i].name
        }
        set i = i + 1
        set j = j + 1
    }
    if extra == "" and j < len(b) {
        return b[j].name
    }
    return extra
}

fn cp_require_match(a: CpContract, b: CpContract, left: ExSettings, right: ExSettings) -> Issue {
    if a.raw == b.raw {
        return gs_no_issue()
    }
    var reason = "effective plans, event order, filters, input domains or limits differ"
    if a.checks != b.checks {
        set reason = "invariant definitions or order differ (original [" + text_join(left.checks, ", ") + "], candidate [" + text_join(right.checks, ", ") + "]). Removing a check cannot resolve a failure"
    } else if a.steps != b.steps {
        set reason = "step names or parameter signatures differ"
    } else if a.domains != b.domains {
        set reason = "step parameter domains differ"
    } else if a.query != b.query {
        set reason = "simulation goals, objectives or heuristics differ"
    } else if a.schema != b.schema {
        set reason = "observed state names or types differ"
    } else {
        changed = cp_different_definition(a.definitions, b.definitions)
        if changed != "" {
            set reason = "the definition of `" + changed + "` used by an invariant, event filter or simulation query differs"
        } else if left.models != right.models or left.options.required != right.options.required {
            set reason = "environment models or initial settings differ"
        }
    }
    return ex_problem("IncompatibleContract", "Cannot compare because " + reason + ".")
}
