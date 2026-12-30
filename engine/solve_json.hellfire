fn sol_clause_json(direction: Text, expr_text: Text) -> Text {
    return "{\"direction\":" + j_quote(direction) + ",\"expression\":" + j_quote(expr_text) + "}"
}

fn sol_query_json(query: PlanSpec, goal: Text, score: Text, hint: Text, clauses: List<Text>) -> Text {
    var objective = query.mode
    if sol_feasibility(query) {
        set objective = "find"
    } else if objective == "shortest" {
        set objective = "minimize_steps"
    }
    var out = "{\"goal\":" + gs_optional(goal) + ",\"objective\":" + j_quote(objective)
    set out = out + ",\"expression\":" + gs_optional(score) + ",\"heuristic\":" + gs_optional(hint)
    if query.mode == "pareto" or query.mode == "measure" {
        set out = out + ",\"clauses\":" + j_join(clauses)
    }
    if query.mode == "measure" {
        set out = out + ",\"preserve\":" + text(query.opt.preserve) + ",\"target\":" + text(query.opt.target)
    }
    return out + "}"
}

fn sol_json_query(unit: Unit, settings: ExSettings) -> Text {
    query = settings.query
    if query.mode == "" {
        return "null"
    }
    var clauses: List<Text> = []
    var i = 0
    while i < len(query.opt.clauses) {
        clause = query.opt.clauses[i]
        set clauses = append(clauses, sol_clause_json(clause.direction, ex_source(unit, clause.value)))
        set i = i + 1
    }
    return sol_query_json(query, ex_source(unit, query.goal), ex_source(unit, query.score), ex_source(unit, query.hint), clauses)
}

fn sol_json_goal(unit: Unit, result: Solution, witness: SolWitness) -> Text {
    if witness.tick < 0 {
        return "null"
    }
    var out = "{\"strategy\":" + j_quote(result.strategy) + ",\"proof_requested\":" + text(result.proof_requested)
    set out = out + ",\"query\":" + sol_json_query(unit, result.settings) + ",\"tick\":" + text(witness.tick)
    return out + ",\"score\":" + gs_val(witness.score) + "}"
}

fn sol_json_record(unit: Unit, result: Solution) -> Text {
    return sol_json_goal(unit, result, result.witness)
}

fn sol_json_witness(unit: Unit, witness: SolWitness) -> Text {
    if witness.tick < 0 {
        return "null"
    }
    var out = "{\"inputs\":" + ex_json_inputs(witness.inputs) + ",\"tick\":" + text(witness.tick) + ",\"score\":" + gs_val(witness.score)
    return out + ",\"state\":" + gs_world(unit, witness.world) + ",\"outputs\":" + gs_vals(witness.outputs) + "}"
}

fn sol_json(unit: Unit, result: Solution) -> Text {
    if result.error.code != "" {
        return "{\"status\":\"INVALID\",\"location\":null,\"diagnostic\":" + gs_issue(unit.file, result.error) + "}"
    }
    var out = ex_json_common(unit, result.settings, result.status, result.complete, result.attempts, result.deepest_attempt, result.sampled, result.stopped_by)
    set out = out + ",\"strategy\":" + j_quote(result.strategy) + ",\"query\":" + sol_json_query(unit, result.settings)
    set out = out + ",\"proof_requested\":" + text(result.proof_requested) + ",\"proven\":" + text(result.proven)
    if result.witness.tick >= 0 and not sol_feasibility(result.settings.query) {
        set out = out + ",\"optimal\":" + text(result.optimal)
    } else {
        set out = out + ",\"optimal\":null"
    }
    set out = out + ",\"witness\":" + sol_json_witness(unit, result.witness)
    set out = out + ",\"expanded\":" + text(result.expanded) + ",\"iterations\":" + text(result.iterations) + ",\"peak_frontier\":" + text(result.peak_frontier)
    set out = out + ",\"duplicates\":" + text(result.duplicates) + ",\"terminal_visits\":" + text(result.terminal_visits)
    set out = out + ",\"blocked\":" + text(result.blocked) + ",\"rejected\":" + text(result.rejected)
    set out = out + ",\"ignored_heuristics\":" + text(result.ignored_heuristics) + ",\"first_heuristic_error\":" + gs_issue(unit.file, result.first_heuristic_error)
    set out = out + ex_json_problems(unit, result.initialization_error, result.configuration_error, result.invalid_prefix, result.failures)
    return out + ex_json_selections(result.selections) + "}"
}
