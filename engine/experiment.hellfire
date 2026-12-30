record Experiment {
    subject: Text,
    program_id: Text,
    name: Text,
    inputs: Text,
    total: Text,
    checked: Int,
    complete: Bool,
    failure: Issue,
    candidates: List<TuCandidate>,
    stopped_by: Text,
    source_ids: List<Text>,
    parameters: List<ParamSpec>,
    case_limit: Int,
    counterexamples: List<Text>,
    artifacts: List<Text>,
    timed_peaks: List<Int>,
    rounds: AppRounds
}

record ExpScore {
    values: List<Int>,
    regressions: List<Text>,
    excluded: Text
}

record ExpResult {
    status: Text,
    exit_code: Int,
    scores: List<ExpScore>,
    frontier: List<Int>,
    fastest: Int,
    selected: Int,
    target_met: Bool,
    regressions: Int,
    tradeoffs: Bool,
    changes: List<ExpChanges>
}

fn gs_plan_for(unit: Unit, args: GsArgs) -> Int {
    name = gs_opt(args, "plan")
    if name != "" {
        return gs_plan_slot(unit, name)
    }
    plans = gs_names(unit, "plan")
    if len(plans) == 1 {
        return gs_plan_slot(unit, plans[0])
    }
    return -1
}

fn exp_label(row: TuCandidate, subject: Text) -> Text {
    if subject == "native" or row.backend == "specialized" {
        return row.backend
    }
    if row.arena {
        return row.backend + " + arena"
    }
    return row.backend + " + heap"
}

fn exp_values(row: TuCandidate) -> List<Val> {
    return [
        ev_int(row.executable_bytes), ev_int(row.peak_bytes), ev_int(row.p99_ns),
        ev_int(row.paths_per_second), ev_int(row.p50_ns), ev_int(row.p95_ns),
        ev_int(row.p99_ns), ev_int(row.mean_ns), ev_int(row.max_ns), ev_int(row.steps_per_second),
        ev_int(row.allocations), ev_int(row.requested_bytes), ev_int(row.heap_allocations), ev_int(row.heap_requested_bytes)
    ]
}

fn exp_duplicate(artifacts: List<Text>, index: Int) -> Int {
    if index < len(artifacts) and artifacts[index] != "" {
        var i = 0
        while i < index {
            if artifacts[i] == artifacts[index] {
                return i
            }
            set i = i + 1
        }
    }
    return -1
}

fn exp_scaled(a: TuCandidate, b: TuCandidate) -> Text {
    return vr_mul(text(a.total_ns), text(b.batch_size))
}

fn exp_faster(a: TuCandidate, b: TuCandidate) -> Bool {
    return vr_compare(exp_scaled(a, b), exp_scaled(b, a)) < 0
}

fn exp_quantity(node: Term, row: TuCandidate, base: TuCandidate) -> List<Text> {
    var term = node
    while term.tag == "group" {
        set term = term.args[0]
    }
    if term.tag == "int" {
        return [text(term.number), "1"]
    }
    if term.tag != "name" {
        return []
    }
    var name = term.op
    var sample = row
    if gs_starts(name, "baseline_") {
        set sample = base
        set name = slice(name, 9, byte_count(name))
    }
    batch = sample.batch_size
    calls = len(sample.samples) * batch
    if name == "mean" {
        return [text(sample.total_ns), text(calls)]
    }
    if name == "throughput" or name == "steps_per_second" {
        var units = text(calls) + "000000000"
        if name == "steps_per_second" {
            set units = vr_mul(units, text(sample.steps_per_call))
        }
        return [units, text(sample.total_ns)]
    }
    if name == "latency" or name == "p99" {
        return [text(sample.batch_stats.p99), text(batch)]
    }
    if name == "p50" {
        return [text(sample.batch_stats.p50), text(batch)]
    }
    if name == "p95" {
        return [text(sample.batch_stats.p95), text(batch)]
    }
    if name == "maximum" {
        return [text(sample.batch_stats.maximum), text(batch)]
    }
    values = exp_values(sample)
    slot = (-1 - term.number) % len(values)
    return [text(values[slot].num), "1"]
}

fn exp_order(a: List<Text>, b: List<Text>) -> Int {
    return vr_compare(vr_mul(a[0], b[1]), vr_mul(b[0], a[1]))
}

fn exp_requirement(term: Term, row: TuCandidate, base: TuCandidate) -> Term {
    rank = precedence(term.op)
    if term.tag == "binary" and (rank == 3 or rank == 4) {
        a = exp_quantity(term.args[0], row, base)
        b = exp_quantity(term.args[1], row, base)
        if len(a) > 0 and len(b) > 0 {
            result = ev_binary(term.op, ev_int(exp_order(a, b)), ev_int(0))
            return Term("bool", "", result.num, [], -1, term.after)
        }
    }
    var args = term.args
    var i = 0
    var changed = false
    while i < len(args) {
        arg = exp_requirement(args[i], row, base)
        if arg.start < 0 {
            set args = put(args, i, arg)
            set changed = true
        }
        set i = i + 1
    }
    if changed {
        return Term(term.tag, term.op, term.number, args, -1, term.after)
    }
    return term
}

fn exp_locals(row: TuCandidate, base: TuCandidate) -> List<Val> {
    var locals = exp_values(row)
    baseline = exp_values(base)
    var i = 0
    while i < len(baseline) {
        set locals = append(locals, baseline[i])
        set i = i + 1
    }
    return locals
}

fn exp_score(unit: Unit, d: Decl, row: TuCandidate, base: TuCandidate) -> ExpScore {
    if row.reason != "" {
        return ExpScore([], [], row.reason)
    }
    if not tu_eligible(row) or not tu_eligible(base) {
        return ExpScore([], [], "Incomplete evidence")
    }
    locals = exp_locals(row, base)
    var reference: List<Val> = []
    var losses: List<Text> = []
    var i = 0
    clauses = d.plan.opt.clauses
    var scores: List<Int> = []
    var pass = 0
    while pass < 2 {
        set i = 0
        while i < len(clauses) {
            clause = clauses[i]
            constraint = clause.direction == "require"
            if constraint == (pass == 0) {
                term = clause.value
                var metric_expr = term
                if constraint {
                    set metric_expr = exp_requirement(term, row, base)
                }
                result = ev_exec(unit, ev_no_world(), metric_expr, locals, d.name, false).result
                if result.error.code != "" {
                    return ExpScore([], [], result.error.code + " in " + ex_source(unit, term))
                }
                if constraint {
                    if result.value.num == 0 {
                        return ExpScore([], [], "Unmet requirement  " + ex_source(unit, term))
                    }
                } else {
                    metric = exp_metric(clause, len(scores))
                    if metric != "" {
                        if len(reference) == 0 {
                            set reference = exp_locals(base, base)
                        }
                        prior = ev_exec(unit, ev_no_world(), term, reference, d.name, false).result
                        if prior.error.code == "" and exp_preference(clause, result.value.num, prior.value.num, row, base, base) < 0 {
                            set losses = append(losses, metric)
                        }
                    }
                    set scores = append(scores, result.value.num)
                }
            }
            set i = i + 1
        }
        set pass = pass + 1
    }
    return ExpScore(scores, losses, "")
}

fn exp_regression(trial: Experiment, id: Int) -> Bool {
    row = trial.candidates[id]
    return id > 0 and not row.equivalent and row.checked > 0 and (trial.stopped_by == "" or row.reason != trial.stopped_by)
}

fn exp_rank(unit: Unit, d: Decl, trial: Experiment, allow: Bool) -> ExpResult {
    rows = trial.candidates
    var scores: List<ExpScore> = []
    var floors: List<ExpFloor> = []
    var regressions = 0
    var incomplete = not trial.complete or trial.stopped_by != "" or len(rows) == 0
    var i = 0
    while i < len(rows) {
        row = rows[i]
        var score = exp_score(unit, d, row, rows[0])
        if trial.failure.code != "" and score.excluded == "" {
            set score = ExpScore([], [], "Workload failed")
        }
        set scores = append(scores, score)
        if i == 0 and not tu_eligible(row) {
            set incomplete = true
        } else if exp_regression(trial, i) {
            set regressions = regressions + 1
        } else if not tu_eligible(row) and exp_duplicate(trial.artifacts, i) < 0 {
            set incomplete = true
        }
        set i = i + 1
    }
    set i = 0
    while i < len(rows) {
        if scores[i].excluded == "" and incomplete {
            set scores = put(scores, i, ExpScore(scores[i].values, scores[i].regressions, "Incomplete evidence"))
        }
        set floors = append(floors, exp_floor([trial], i))
        set i = i + 1
    }
    return exp_pick([trial], [scores], d, scores, floors, allow, regressions, trial.failure.code != "", incomplete)
}

fn exp_scenario(unit: Unit, args: GsArgs, d: Decl) -> Text {
    if args.action != "optimize" {
        fail("MeasurementRequired  Use hellfire optimize FILE --plan " + d.name + " with a concrete workload.")
    }
    var i = 0
    while i < len(args.flags) {
        key = args.flags[i]
        if (key == "save-builds" or key == "samples") and args.values[i] == "" {
            fail("Arguments  Expected a path after --" + key + ".")
        }
        if not gs_has(["plan", "scenario", "inputs", "cases", "samples", "timeout", "max-memory", "with", "json", "specialize", "save-builds", "allow-tradeoffs"], key) {
            fail("Arguments  --" + key + " does not apply to a measured scenario.")
        }
        set i = i + 1
    }
    if len(gs_many(args, "scenario")) > 1 {
        fail("ScenarioRequired  Measure one concrete scenario at a time.")
    }
    var workload = d.name
    if gs_flag(args, "scenario") or not gs_has(gs_names(unit, "scenario"), d.name) {
        set workload = gs_scenario(unit, args)
    }
    return workload
}

fn exp_run(unit: Unit, args: GsArgs, d: Decl) -> GsOutput {
    workload = exp_scenario(unit, args, d)
    limit = gs_number(args, "cases", 10000)
    actual = tu_measure_limited(unit, workload, gs_inputs(args), limit, gs_limits(args))
    params = unit.decls[gs_lookup(unit, actual.name)].params
    trial = Experiment("simulation", gs_id(unit.file.source), actual.name, gs_ints(actual.inputs), actual.total, actual.checked, actual.complete, actual.failure, actual.candidates, actual.stopped_by, [], params, limit, [], [], [], AppRounds(1, [], [], []))
    return exp_output(unit, args, d, trial, "")
}
