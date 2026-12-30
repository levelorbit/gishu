record SolCheck {
    matched: Bool,
    score: Val,
    error: Issue
}

record SolPriority {
    rank: Int,
    problem: Issue
}

fn sol_settings(unit: Unit, opts: Options, strategy: Text) -> ExSettings {
    base = ex_settings(unit, opts)
    if base.error.code != "" {
        return base
    }
    if base.query.mode == "measure" {
        return ex_failed_settings(opts, ex_problem("InvalidObjective", "Hardware measurements require the optimize command."))
    }
    if base.query.mode == "" {
        return ex_failed_settings(opts, ex_problem("MissingGoal", "Select a simulation plan with a boolean goal."))
    }
    if strategy != "bfs" and strategy != "astar" and strategy != "idastar" {
        return ex_failed_settings(opts, ex_problem("InvalidStrategy", "Select bfs, astar or idastar."))
    }
    var version = "goal-" + strategy + "/1"
    if base.query.mode == "pareto" {
        set version = "pareto-" + strategy + "/1"
    }
    return ExSettings(opts, base.plan, base.query, base.horizon, base.budget, base.events, base.omitted_steps, base.checks, base.models, version, gs_no_issue())
}

fn sol_eval(unit: Unit, settings: ExSettings, world: World, term: Term, label: Text) -> EvResult {
    result = ev_named(unit, world, term, [], settings.plan, false)
    problem = result.error
    if problem.code == "" {
        return result
    }
    message = "The " + label + " in " + settings.plan + " failed at tick " + text(world.tick) + ". " + problem.code + "  " + problem.message
    note = Issue("", "", problem.code, problem.start, problem.after, [])
    return EvResult(ev_none(), [], Issue("Driver", "QueryEvaluationFailed", message, term.start, term.after, [note]))
}

fn sol_check(unit: Unit, settings: ExSettings, world: World) -> SolCheck {
    query = settings.query
    if query.mode == "" {
        return SolCheck(false, ev_none(), ex_problem("MissingGoal", "Select a simulation plan with a boolean goal."))
    }
    if not world.committed {
        return SolCheck(false, ev_none(), ex_problem("UncommittedWorld", "Only committed worlds can satisfy a goal."))
    }
    if query.goal.tag != "" {
        tested = sol_eval(unit, settings, world, query.goal, "goal")
        if tested.error.code != "" or tested.value.num == 0 {
            return SolCheck(false, ev_none(), tested.error)
        }
    }
    if query.mode == "pareto" {
        return opt_check(unit, settings, world)
    }
    if query.mode == "find" {
        return SolCheck(true, ev_none(), gs_no_issue())
    }
    if query.mode == "shortest" {
        return SolCheck(true, ev_int(world.tick), gs_no_issue())
    }
    value = sol_eval(unit, settings, world, query.score, "objective")
    return SolCheck(value.error.code == "", value.value, value.error)
}

fn sol_priority(unit: Unit, settings: ExSettings, world: World, strategy: Text) -> SolPriority {
    hint = settings.query.hint
    base = sol_rank(world.tick, 0)
    if strategy == "bfs" or hint.tag == "" {
        return SolPriority(base, gs_no_issue())
    }
    result = sol_eval(unit, settings, world, hint, "heuristic")
    if result.error.code != "" {
        return SolPriority(base, result.error)
    }
    if result.value.num < 0 {
        message = "Negative estimate at tick " + text(world.tick) + ". Using zero."
        return SolPriority(base, Issue("Driver", "NegativeHeuristic", message, hint.start, hint.after, []))
    }
    return SolPriority(sol_rank(world.tick, result.value.num), gs_no_issue())
}

fn sol_improves(mode: Text, tick: Int, score: Val, best: SolNode, previous: Val) -> Bool {
    old_tick = best.prefix.world.tick
    if old_tick < 0 {
        return true
    }
    if previous.num == score.num {
        return tick < old_tick
    }
    if mode == "maximize" {
        return score.num > previous.num
    }
    return score.num < previous.num
}

fn sol_feasibility(query: PlanSpec) -> Bool {
    if query.mode != "pareto" {
        return query.mode == "find"
    }
    var i = 0
    while i < len(query.opt.clauses) {
        if query.opt.clauses[i].direction != "require" {
            return false
        }
        set i = i + 1
    }
    return true
}

fn sol_goal_stop(query: PlanSpec, tick: Int, strategy: Text, prove: Bool) -> Text {
    if sol_feasibility(query) {
        return "goal reached"
    }
    if query.mode == "shortest" {
        if tick <= 1 or strategy == "bfs" or query.hint.tag == "" {
            return "shortest"
        }
        if strategy == "idastar" and not prove {
            return "first solution"
        }
    }
    return ""
}

fn sol_useful(shortest: Bool, tick: Int, best: SolNode) -> Bool {
    return not shortest or best.prefix.world.tick < 0 or tick < best.prefix.world.tick - 1
}
