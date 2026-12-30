fn sol_method(strategy: Text) -> Text {
    if strategy == "idastar" {
        return "IDA*"
    }
    if strategy == "astar" {
        return "A*"
    }
    return "BFS"
}

fn sol_show_witness(unit: Unit, result: Solution) -> Text {
    witness = result.witness
    if witness.tick < 0 {
        if result.status == "UNREACHABLE" {
            return "\nNo committed prefix reaches the goal within these bounds and model."
        }
        if result.status == "INCOMPLETE" {
            return "\nNo witness observed. Reachability remains unknown."
        }
        return ""
    }
    var out = "\n\nWitness   tick " + ex_number(witness.tick)
    if witness.score.tag != 0 {
        set out = out + "   score " + ev_show(witness.score)
    }
    set out = out + "\n  " + ex_show_history(witness.inputs)
    var i = 0
    while i < len(unit.layout.states) {
        slot = unit.layout.states[i]
        d = unit.decls[unit.layout.owners[slot]]
        set out = out + "\n  " + d.name + " = " + ev_show(witness.world.values[slot])
        set i = i + 1
    }
    if len(witness.outputs) > 0 {
        set out = out + "\n  outputs   " + ev_show(ev_list(witness.outputs))
    }
    if sol_feasibility(result.settings.query) {
        return out + "\nThis history reaches the goal."
    }
    if result.optimal {
        return out + "\nOptimal within the stated bounds and model."
    }
    return out + "\nBest observed. Optimality is unproven."
}

fn sol_header(unit: Unit, result: Solution) -> Text {
    if result.error.code != "" {
        return gs_message(unit.file, result.error)
    }
    settings = result.settings
    query = settings.query
    var out = result.status + "   " + settings.plan + "   " + sol_method(result.strategy)
    set out = out + "   depth " + ex_number(settings.horizon) + "   futures " + ex_number(settings.budget)
    set out = out + "\nSearch" + ex_restrictions(settings)
    if query.goal.tag != "" {
        set out = out + "\nGoal   " + ex_source(unit, query.goal)
    }
    if query.mode == "pareto" {
        var i = 0
        while i < len(query.opt.clauses) {
            clause = query.opt.clauses[i]
            var label = "Require at endpoint"
            if clause.direction == "minimize" {
                set label = "Minimize"
            } else if clause.direction == "maximize" {
                set label = "Maximize"
            }
            set out = out + "\n" + label + "   " + ex_source(unit, clause.value)
            set i = i + 1
        }
    } else if query.mode == "shortest" {
        set out = out + "\nMinimize   steps"
    } else if query.mode == "minimize" {
        set out = out + "\nMinimize   " + ex_source(unit, query.score)
    } else if query.mode == "maximize" {
        set out = out + "\nMaximize   " + ex_source(unit, query.score)
    }
    if query.hint.tag != "" {
        set out = out + "\nHeuristic   " + ex_source(unit, query.hint)
        if result.strategy == "bfs" {
            set out = out + "   unused by BFS"
        } else {
            set out = out + "   ordering only"
        }
    }
    return out + ex_describe_events(unit, settings, true)
}

fn sol_statistics(result: Solution) -> Text {
    settings = result.settings
    var out = "\n\n" + ex_count(result.attempts, "attempt") + "   " + ex_number(result.rejected) + " rejected   " + ex_number(result.blocked) + " blocked   " + ex_count(result.terminal_visits, "terminal visit")
    set out = out + "\n" + ex_count(result.expanded, "expansion") + "   " + ex_count(result.duplicates, "duplicate") + "   " + ex_count(result.iterations, "iteration") + "   peak frontier " + ex_number(result.peak_frontier)
    if result.stopped_by != "" and result.stopped_by != "goal reached" and result.stopped_by != "first solution" {
        set out = out + "\nStopped by " + result.stopped_by + "."
    }
    if result.sampled {
        set out = out + "\nSampled inputs   " + ex_generation(settings.options)
    }
    if result.first_heuristic_error.code != "" {
        hint = result.first_heuristic_error
        set out = out + "\nUsed zero for " + ex_count(result.ignored_heuristics, "invalid estimate") + ". " + hint.code + "  " + hint.message
    }
    if result.initialization_error.code != "" {
        set out = out + "\n" + result.initialization_error.code + "  " + result.initialization_error.message
    }
    if result.configuration_error.code != "" {
        set out = out + "\n" + result.configuration_error.code + "  " + result.configuration_error.message + "\nAt   " + ex_show_history(result.invalid_prefix)
    }
    if len(result.failures) > 0 {
        issue = result.failures[0].diagnostic
        set out = out + "\nFirst rejected attempt   " + issue.code + "  " + issue.message
    }
    return out
}

fn sol_describe(unit: Unit, result: Solution) -> Text {
    if result.error.code != "" {
        return gs_message(unit.file, result.error)
    }
    return sol_header(unit, result) + sol_show_witness(unit, result) + sol_statistics(result)
}

fn sol_render(unit: Unit, result: Solution, json: Bool) -> Text {
    if json {
        return sol_json(unit, result)
    }
    return sol_describe(unit, result)
}
