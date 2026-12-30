record Term {
    tag: Text,
    op: Text,
    number: Int,
    args: List<Term>,
    start: Int,
    after: Int
}

record Statement {
    tag: Text,
    name: Text,
    position: Int,
    args: List<Term>,
    yes: List<Statement>,
    no: List<Statement>,
    start: Int,
    after: Int
}

record RangeSpec {
    low: Int,
    high: Int,
    start: Int,
    after: Int
}

record ParamSpec {
    name: Text,
    kind: Text,
    domain: Text,
    ranges: List<RangeSpec>,
    position: Int
}

record PlanEvent {
    name: Text,
    ranges: List<RangeSpec>,
    condition: Term,
    position: Int,
    after: Int
}

record OptClause {
    direction: Text,
    value: Term,
    position: Int,
    after: Int
}

record OptSpec {
    clauses: List<OptClause>,
    preserve: Bool,
    target: Int
}

fn gs_no_optimization() -> OptSpec {
    return OptSpec([], false, 0)
}

record PlanSpec {
    horizon: Int,
    budget: Int,
    events: List<PlanEvent>,
    mode: Text,
    goal: Term,
    score: Term,
    hint: Term,
    opt: OptSpec
}

record Decl {
    tag: Text,
    name: Text,
    position: Int,
    result: Text,
    params: List<ParamSpec>,
    body: List<Statement>,
    value: Term,
    ranges: List<RangeSpec>,
    plan: PlanSpec,
    start: Int,
    after: Int
}

record Issue {
    category: Text,
    code: Text,
    message: Text,
    start: Int,
    after: Int,
    notes: List<Issue>
}

record Unit {
    file: File,
    decls: List<Decl>,
    order: List<Int>,
    warnings: List<Issue>,
    code: List<EvTape>,
    layout: EvLayout
}

fn gs_none() -> Term {
    return Term("", "", 0, [], 0, 0)
}

fn gs_empty_plan() -> PlanSpec {
    return PlanSpec(0, 0, [], "", gs_none(), gs_none(), gs_none(), gs_no_optimization())
}

fn gs_decl_at(unit: Unit, names: CheckNames, name: Text, plan_only: Bool) -> Int {
    indexed = len(names.heads) > 0
    var i = 0
    if indexed {
        set i = names.heads[check_hash(name, len(names.heads))]
    }
    var plan = -1
    while i >= 0 and i < len(unit.decls) {
        d = unit.decls[i]
        if d.name == name {
            if d.tag == "plan" {
                if plan_only {
                    return i
                }
                set plan = i
            } else if not plan_only {
                return i
            }
        }
        if indexed {
            set i = names.links[i]
        } else {
            set i = i + 1
        }
    }
    return plan
}

fn gs_lookup(unit: Unit, name: Text) -> Int {
    return gs_decl_at(unit, unit.layout.names, name, false)
}

fn gs_plan_slot(unit: Unit, name: Text) -> Int {
    return gs_decl_at(unit, unit.layout.names, name, true)
}

fn gs_token_end(file: File, after: Int) -> Int {
    i = after - 1
    return token_start(file, i) + byte_count(file.tokens[i])
}

fn gs_span(file: File, start: Int, after: Int) -> Text {
    if after <= start or start < 0 or start >= len(file.tokens) {
        return ""
    }
    return slice(file.source, token_start(file, start), gs_token_end(file, after))
}

fn gs_no_issue() -> Issue {
    return Issue("", "", "", 0, 0, [])
}

record Limits {
    sample: Int,
    max_paths: Int,
    max_steps: Int,
    timeout: Int,
    memory_bytes: Int,
    started: Int
}

record Options {
    plan: Text,
    horizon: Int,
    budget: Int,
    max_frontier: Int,
    seed: Int,
    max_text: Int,
    max_list: Int,
    models: Text,
    required: List<Text>,
    limits: Limits
}

fn gs_unlimited() -> Limits {
    return Limits(-1, -1, -1, -1, -1, 0)
}

fn gs_defaults() -> Options {
    return Options("", -1, -1, 100000, 0, 16, 8, "[]", [], gs_unlimited())
}
