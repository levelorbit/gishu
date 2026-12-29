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
    timed_peaks: List<Int>
}

record ExpScore {
    values: List<Int>,
    excluded: Text
}

record ExpResult {
    status: Text,
    exit_code: Int,
    scores: List<ExpScore>,
    frontier: List<Int>,
    fastest: Int,
    target_met: Bool,
    regressions: Int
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

fn exp_valid(row: TuCandidate) -> Bool {
    return tu_eligible(row)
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

fn exp_score(unit: Unit, d: Decl, row: TuCandidate, base: TuCandidate) -> ExpScore {
    if row.reason != "" {
        return ExpScore([], row.reason)
    }
    if not exp_valid(row) or not exp_valid(base) {
        return ExpScore([], "Incomplete evidence")
    }
    var locals = exp_values(row)
    baseline = exp_values(base)
    var i = 0
    while i < len(baseline) {
        set locals = append(locals, baseline[i])
        set i = i + 1
    }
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
                result = ev_exec(unit, ev_no_world(), term, locals, d.name, false).result
                if result.error.code != "" {
                    return ExpScore([], result.error.code + " in " + ex_source(unit, term))
                }
                if constraint {
                    if result.value.num == 0 {
                        return ExpScore([], "Unmet requirement  " + ex_source(unit, term))
                    }
                } else {
                    set scores = append(scores, result.value.num)
                }
            }
            set i = i + 1
        }
        set pass = pass + 1
    }
    return ExpScore(scores, "")
}

fn exp_rank(unit: Unit, d: Decl, trial: Experiment) -> ExpResult {
    rows = trial.candidates
    var scores: List<ExpScore> = []
    var frontier: List<Int> = []
    var fastest = -1
    var regressions = 0
    var incomplete = trial.stopped_by != "" or len(rows) == 0
    var i = 0
    while i < len(rows) {
        row = rows[i]
        var score = exp_score(unit, d, row, rows[0])
        if trial.failure.code != "" and score.excluded == "" {
            set score = ExpScore([], "Workload failed")
        }
        set scores = append(scores, score)
        if not row.equivalent and row.checked > 0 and (trial.stopped_by == "" or row.reason != trial.stopped_by) {
            set regressions = regressions + 1
        } else if not exp_valid(row) and exp_duplicate(trial.artifacts, i) < 0 {
            set incomplete = true
        }
        if score.excluded == "" and (fastest < 0 or exp_faster(row, rows[fastest])) {
            set fastest = i
        }
        set i = i + 1
    }
    set i = 0
    while i < len(rows) {
        var eligible = scores[i].excluded == ""
        var j = 0
        while j < len(rows) and eligible {
            if i != j and scores[j].excluded == "" {
                if len(scores[i].values) == 0 {
                    set eligible = not exp_faster(rows[j], rows[i])
                } else if opt_dominates(d.plan.opt.clauses, scores[j].values, scores[i].values) {
                    set eligible = false
                }
            }
            set j = j + 1
        }
        if eligible {
            set frontier = append(frontier, i)
        }
        set i = i + 1
    }
    target = d.plan.opt.target
    met = fastest >= 0 and vr_compare(exp_scaled(rows[0], rows[fastest]), vr_mul(exp_scaled(rows[fastest], rows[0]), text(target))) >= 0
    var status = "MEASURED"
    var code = 0
    if trial.failure.code != "" {
        set status = "FAIL"
        set code = 1
    } else if incomplete {
        set status = "INCOMPLETE"
        set code = 3
    } else if fastest < 0 {
        set status = "NO_MATCH"
        set code = 1
    } else if target > 0 and not met {
        set status = "TARGET_UNMET"
        set code = 3
    }
    return ExpResult(status, code, scores, frontier, fastest, met, regressions)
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
        if not gs_has(["plan", "scenario", "inputs", "cases", "samples", "timeout", "max-memory", "with", "json", "specialize", "save-builds"], key) {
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
    trial = Experiment("simulation", gs_id(unit.file.source), actual.name, gs_ints(actual.inputs), actual.total, actual.checked, actual.complete, actual.failure, actual.candidates, actual.stopped_by, [], params, limit, [], [], [])
    return exp_output(unit, args, d, trial, "")
}
