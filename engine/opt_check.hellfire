fn opt_metric_names() -> List<Text> {
    return ["binary_size", "memory", "latency", "throughput", "p50", "p95", "p99", "mean", "maximum", "steps_per_second", "allocations", "requested_bytes", "heap_allocations", "heap_requested_bytes"]
}

fn opt_metric_scope(scope: CheckScope, position: Int) -> CheckScope {
    names = opt_metric_names()
    var labels: List<Binding> = []
    var i = 0
    while i < len(names) * 2 {
        var metric = names[i % len(names)]
        if i >= len(names) {
            set metric = "baseline_" + metric
        }
        set labels = append(labels, native_binding(metric, "Int", false, position))
        set i = i + 1
    }
    return CheckScope(scope.program, scope.types, scope.owner, labels)
}

fn opt_metric_valid(scope: CheckScope, expr: Term) -> Bool {
    if expr.tag == "name" and slot_of(scope.locals, expr.op) < 0 {
        fail(syn_error(scope.program.unit.file, expr.start, expr.after, "UnknownMetric", "unknown measurement " + expr.op + ". Choose " + text_join(opt_metric_names(), ", ") + " or a baseline_ value"))
    }
    if expr.tag == "call" {
        fail(syn_error(scope.program.unit.file, expr.start, expr.after, "InvalidMetric", "use an expression over the measured values"))
    }
    var i = 0
    while i < len(expr.args) {
        checked = opt_metric_valid(scope, expr.args[i])
        set i = i + 1
    }
    return true
}

fn opt_check_plan(scope: CheckScope, plan: PlanSpec, events: List<PlanEvent>, goal: Term, hint: Term) -> PlanSpec {
    var context = scope
    if plan.mode == "measure" {
        set context = opt_metric_scope(scope, scope.program.unit.decls[scope.owner].position)
    }
    var clauses: List<OptClause> = []
    var i = 0
    while i < len(plan.opt.clauses) {
        clause = plan.opt.clauses[i]
        var kind = "Int"
        if clause.direction == "require" {
            set kind = "Bool"
        }
        if plan.mode == "measure" {
            valid = opt_metric_valid(context, clause.value)
        }
        expr = check_expect(context, clause.value, kind, clause.direction)
        set clauses = append(clauses, OptClause(clause.direction, expr, clause.position, clause.after))
        set i = i + 1
    }
    opt = OptSpec(clauses, plan.opt.preserve, plan.opt.target)
    var mode = plan.mode
    var score = gs_none()
    if mode == "pareto" and goal.tag != "" {
        if len(clauses) == 0 {
            set mode = "find"
        } else if len(clauses) == 1 and clauses[0].direction != "require" {
            set mode = clauses[0].direction
            set score = clauses[0].value
            if mode == "minimize" and score.tag == "steps" {
                set mode = "shortest"
                set score = gs_none()
            }
        }
    }
    return PlanSpec(plan.horizon, plan.budget, events, mode, goal, score, hint, opt)
}

fn syn_plan_terms(file: File, d: Decl) -> List<Term> {
    if d.tag != "plan" {
        return [d.value]
    }
    if d.plan.mode == "measure" {
        return []
    }
    var terms: List<Term> = []
    options = fmt_plan_options(file, d)
    var i = 0
    while i < len(options) {
        if options[i].value.tag != "" {
            set terms = append(terms, options[i].value)
        }
        set i = i + 1
    }
    return terms
}
