fn ex_failed_settings(opts: Options, error: Issue) -> ExSettings {
    return ExSettings(opts, "", gs_empty_plan(), 0, 0, [], [], [], [], "breadth-first/1", error)
}

fn ex_effective(override: Int, declared: Int, fallback: Int) -> Int {
    if override >= 0 {
        return override
    }
    if declared > 0 {
        return declared
    }
    return fallback
}

fn ex_rules(unit: Unit, query: PlanSpec) -> List<PlanEvent> {
    if len(query.events) > 0 {
        return query.events
    }
    var rules: List<PlanEvent> = []
    var i = 0
    while i < len(unit.decls) {
        decl = unit.decls[i]
        if decl.tag == "step" {
            set rules = append(rules, PlanEvent(decl.name, [], gs_none(), decl.position, decl.position + 1))
        }
        set i = i + 1
    }
    return rules
}

fn ex_event_index(events: List<ExEvent>, name: Text) -> Int {
    var i = 0
    while i < len(events) {
        if events[i].rule.name == name {
            return i
        }
        set i = i + 1
    }
    return -1
}

fn ex_settings(unit: Unit, opts: Options) -> ExSettings {
    var chosen = -1
    var names = ""
    var count = 0
    var i = 0
    while i < len(unit.decls) {
        candidate = unit.decls[i]
        if candidate.tag == "plan" {
            if names != "" {
                set names = names + ", "
            }
            set names = names + candidate.name
            set count = count + 1
            if opts.plan == "" or candidate.name == opts.plan {
                set chosen = i
            }
        }
        set i = i + 1
    }
    if opts.plan != "" and chosen < 0 {
        return ex_failed_settings(opts, ex_problem("UnknownPlan", "No simulation plan named `" + opts.plan + "`."))
    }
    if opts.plan == "" and count > 1 {
        return ex_failed_settings(opts, ex_problem("PlanRequired", "Select a plan with --plan. Available names are " + names + "."))
    }
    var name = ""
    var query = gs_empty_plan()
    if chosen >= 0 {
        set name = unit.decls[chosen].name
        set query = unit.decls[chosen].plan
    }
    if opts.max_text > 65536 or opts.max_list > 65536 or opts.max_text < 0 or opts.max_list < 0 {
        return ex_failed_settings(opts, ex_problem("InvalidGeneration", "Generated text and list size limits must be at most 65,536."))
    }
    horizon = ex_effective(opts.horizon, query.horizon, 4)
    budget = ex_effective(opts.budget, query.budget, 10000)
    if horizon <= 0 or budget <= 0 or opts.max_frontier <= 0 {
        return ex_failed_settings(opts, ex_problem("InvalidLimit", "Depth, futures and frontier limits must be positive."))
    }
    if opts.limits.sample >= 0 or opts.limits.max_paths >= 0 {
        return ex_failed_settings(opts, ex_problem("InvalidLimit", "Use futures to limit event histories."))
    }
    rules = ex_rules(unit, query)
    if len(rules) == 0 {
        return ex_failed_settings(opts, ex_problem("NoSteps", "Exploration requires at least one step."))
    }
    models = model_bindings(unit, opts)
    if models.error.code != "" {
        return ex_failed_settings(opts, models.error)
    }
    var events: List<ExEvent> = []
    set i = 0
    while i < len(rules) {
        rule = rules[i]
        id = gs_lookup(unit, rule.name)
        if id < 0 or unit.decls[id].tag != "step" {
            return ex_failed_settings(opts, ex_problem("UnknownStep", "No step named " + rule.name + "."))
        }
        index = model_index(models.bindings, rule.name)
        var sampled = gen_open(unit.decls[id], rule)
        var ordered: List<ExOutcome> = []
        if index >= 0 {
            set sampled = models.bindings[index].sampled
            set ordered = model_ordered(rule, models.bindings[index])
        }
        set events = append(events, ExEvent(rule, id, index, sampled, ordered))
        set i = i + 1
    }
    var omitted: List<Text> = []
    var checks: List<Text> = []
    set i = 0
    while i < len(unit.decls) {
        item = unit.decls[i]
        if item.tag == "invariant" {
            set checks = append(checks, item.name)
        }
        if item.tag == "step" and ex_event_index(events, item.name) < 0 {
            set omitted = append(omitted, item.name)
        }
        set i = i + 1
    }
    return ExSettings(opts, name, query, horizon, budget, events, omitted, checks, models.bindings, "breadth-first/1", gs_no_issue())
}

fn ex_record_selections(settings: ExSettings) -> Bool {
    var i = 0
    while i < len(settings.events) {
        if settings.events[i].sampled {
            return true
        }
        set i = i + 1
    }
    return len(settings.models) > 0
}

fn ex_enabled(unit: Unit, settings: ExSettings, world: World, rule: PlanEvent) -> EvResult {
    term = rule.condition
    if term.tag == "" {
        return EvResult(ev_bool(true), [], gs_no_issue())
    }
    evaluated = ev_named(unit, world, term, [], settings.plan, false)
    problem = evaluated.error
    if problem.code == "" {
        return evaluated
    }
    message = "Eligibility for `" + rule.name + "` failed in `" + settings.plan + "` at tick " + text(world.tick) + ". " + problem.code + "  " + problem.message
    note = Issue("", "", problem.code, problem.start, problem.after, [])
    return EvResult(ev_none(), [], Issue("Driver", "FilterFailed", message, term.start, term.after, [note]))
}

fn ex_consume(unit: Unit, settings: ExSettings, world: World, tick: Int, positions: List<Text>, input: ExInput) -> ExEligibility {
    i = ex_event_index(settings.events, input.call.name)
    if i < 0 or tick >= settings.horizon {
        return ExEligibility(false, positions, gs_no_issue())
    }
    spec = settings.events[i]
    if not gen_accepts(unit.decls[spec.decl], spec.rule, input.call.args) {
        return ExEligibility(false, positions, gs_no_issue())
    }
    if world.tick >= 0 {
        if unit.file.source != world.origin {
            return ExEligibility(false, positions, ev_mismatch())
        }
        if not world.committed {
            return ExEligibility(false, positions, gs_no_issue())
        }
        var enabled = true
        var k = 0
        while k < len(settings.events) {
            rule = settings.events[k].rule
            if rule.condition.tag != "" {
                active = ex_enabled(unit, settings, world, rule)
                if active.error.code != "" {
                    return ExEligibility(false, positions, active.error)
                }
                if k == i {
                    set enabled = active.value.num != 0
                }
            }
            set k = k + 1
        }
        if not enabled {
            return ExEligibility(false, positions, gs_no_issue())
        }
    }
    if spec.model < 0 {
        return ExEligibility(input.outcome == ex_no_outcome(), positions, gs_no_issue())
    }
    item = input.outcome
    if len(positions) != len(settings.models) or input.call.args != item.args or not model_permitted(spec, positions, item) or not model_contains(settings.models[spec.model], item) {
        return ExEligibility(false, positions, gs_no_issue())
    }
    return ExEligibility(true, model_move(settings, positions, spec.model, item), gs_no_issue())
}

fn ex_advance(unit: Unit, settings: ExSettings, world: World, positions: List<Text>, input: ExInput) -> ExEligibility {
    if world.tick < 0 {
        return ExEligibility(false, positions, gs_no_issue())
    }
    return ex_consume(unit, settings, world, world.tick, positions, input)
}

fn ex_eligible(unit: Unit, settings: ExSettings, world: World, prior: List<ExInput>, input: ExInput) -> ExEligibility {
    var positions = model_initial(settings)
    var i = 0
    while i < len(prior) {
        result = ex_consume(unit, settings, ev_no_world(), i, positions, prior[i])
        if not result.allowed {
            return result
        }
        set positions = result.positions
        set i = i + 1
    }
    if world.tick < 0 {
        return ExEligibility(false, positions, gs_no_issue())
    }
    return ex_consume(unit, settings, world, len(prior), positions, input)
}
