record ExpFloor {
    workload: Int,
    numerator: Text,
    denominator: Text
}

fn exp_delta(value: Int) -> Text {
    if value > 0 {
        return "+" + vr_group(text(value))
    }
    if value < 0 {
        return "-" + vr_group(text(-value))
    }
    return "0"
}

fn exp_floor(trials: List<Experiment>, candidate: Int) -> ExpFloor {
    var lowest = ExpFloor(-1, "0", "1")
    var i = 0
    while i < len(trials) {
        rows = trials[i].candidates
        if not tu_eligible(rows[0]) or not tu_eligible(rows[candidate]) {
            return ExpFloor(-1, "0", "1")
        }
        ratio = ExpFloor(i, exp_scaled(rows[0], rows[candidate]), exp_scaled(rows[candidate], rows[0]))
        if lowest.workload < 0 or exp_lower(ratio, lowest) {
            set lowest = ratio
        }
        set i = i + 1
    }
    return lowest
}

fn exp_lower(a: ExpFloor, b: ExpFloor) -> Bool {
    return vr_compare(vr_mul(a.numerator, b.denominator), vr_mul(b.numerator, a.denominator)) < 0
}

fn exp_worst(ratio: ExpFloor) -> Text {
    if ratio.workload < 0 {
        return "null"
    }
    return exp_fraction(ratio.numerator, ratio.denominator)
}

fn exp_suite_rank(trials: List<Experiment>, results: List<ExpResult>, d: Decl, floors: List<ExpFloor>) -> ExpResult {
    var incomplete = not trials[0].complete
    var failed = false
    var i = 0
    while i < len(results) {
        set incomplete = incomplete or results[i].status == "INCOMPLETE"
        set failed = failed or results[i].status == "FAIL"
        set i = i + 1
    }
    var scores: List<ExpScore> = []
    var regressions = 0
    set i = 0
    while i < len(floors) {
        var excluded = ""
        var j = 0
        var changed = false
        while j < len(results) {
            set changed = changed or exp_regression(trials[j], i)
            reason = results[j].scores[i].excluded
            if reason != "" and excluded == "" {
                set excluded = "Workload " + text(j + 1) + "   " + reason
                if trials[0].counterexamples[i] != "null" {
                    set excluded = reason
                }
            }
            set j = j + 1
        }
        if changed {
            set regressions = regressions + 1
        }
        if excluded == "" and (incomplete or failed or floors[i].workload < 0) {
            set excluded = "Incomplete evidence across workloads"
        }
        set scores = append(scores, ExpScore([], [], excluded))
        set i = i + 1
    }
    var per_workload: List<List<ExpScore>> = []
    set i = 0
    while i < len(results) {
        set per_workload = append(per_workload, results[i].scores)
        set i = i + 1
    }
    return exp_pick(trials, per_workload, d, scores, floors, results[0].tradeoffs, regressions, failed, incomplete)
}

fn exp_suite_json(unit: Unit, d: Decl, trials: List<Experiment>, schedule: AppSchedule, results: List<ExpResult>, floors: List<ExpFloor>, summary: ExpResult) -> Text {
    first = trials[0]
    var workloads: List<Text> = []
    var i = 0
    while i < len(trials) {
        set workloads = append(workloads, exp_json(unit, d, trials[i], results[i]))
        set i = i + 1
    }
    var candidates: List<Text> = []
    set i = 0
    while i < len(floors) {
        var row = "{\"id\":" + text(i) + ",\"name\":" + j_quote(first.candidates[i].backend)
        set row = row + ",\"feasible\":" + text(summary.scores[i].excluded == "") + ",\"excluded\":" + gs_optional(summary.scores[i].excluded)
        set row = row + ",\"on_frontier\":" + text(exp_selected(summary, i)) + ",\"worst_speedup\":" + exp_worst(floors[i])
        set row = row + ",\"vs_native\":" + exp_changes_json(summary.changes[i]) + exp_comparison(summary, i)
        set row = row + ",\"worst_workload_index\":" + tu_metric(floors[i].workload >= 0, floors[i].workload) + ",\"counterexample\":" + first.counterexamples[i] + "}"
        set candidates = append(candidates, row)
        set i = i + 1
    }
    var holdouts = "null"
    if schedule.holdouts {
        inputs = app_input_json(schedule.domain, schedule.domain.values)
        set holdouts = "{\"parameters\":" + exp_domain(inputs, schedule.domain.ranges) + ",\"case_limit\":" + text(first.case_limit) + ",\"total\":" + vr_count(schedule.domain.total) + "}"
    }
    var target = "null"
    if d.plan.opt.target > 0 and summary.status != "INCOMPLETE" and summary.status != "FAIL" {
        set target = text(summary.target_met)
    }
    var raw = "{\"status\":" + j_quote(summary.status) + ",\"mode\":\"workloads\",\"plan\":" + j_quote(d.name) + ",\"subject\":\"native\",\"program_id\":" + j_quote(first.program_id)
    set raw = raw + ",\"function\":" + j_quote(first.name) + ",\"paths_tested\":" + text(first.checked) + ",\"total_paths\":" + vr_count(first.total)
    set raw = raw + ",\"complete\":" + text(first.complete and summary.status != "INCOMPLETE") + ",\"behavior_complete\":" + text(first.complete)
    set raw = raw + ",\"proven\":false,\"regressions_observed\":" + text(summary.regressions) + ",\"holdouts\":" + holdouts
    set raw = raw + ",\"stopped_by\":" + gs_optional(exp_stop(trials[len(trials) - 1]))
    set raw = raw + exp_selection(summary, true, d)
    set raw = raw + ",\"baseline\":0,\"fastest\":" + tu_metric(summary.fastest >= 0, summary.fastest)
    var rate = "null"
    if summary.selected >= 0 {
        set rate = exp_worst(floors[summary.selected])
    }
    set raw = raw + ",\"selected_worst_speedup\":" + rate
    set raw = raw + ",\"frontier\":" + gs_ints(summary.frontier) + ",\"target_met\":" + target + ",\"candidates\":" + j_join(candidates)
    return raw + ",\"workloads\":" + j_join(workloads) + "}"
}

fn exp_suite_text(d: Decl, trials: List<Experiment>, results: List<ExpResult>, floors: List<ExpFloor>, summary: ExpResult) -> Text {
    first = trials[0]
    var out = summary.status + "   " + d.name + "   " + first.name + "   " + gs_quantity(len(trials), "workload")
    set out = out + "\nBehavior   " + vr_group(text(first.checked)) + " of " + vr_group(first.total) + " cases tested   " + gs_quantity(summary.regressions, "regression") + " observed"
    set out = out + exp_round_notice(first.rounds)
    var i = 0
    while i < len(trials) {
        trial = trials[i]
        set out = out + "\n\nWorkload " + text(i + 1) + "   " + exp_input_preview(trial.inputs, trial.parameters) + "   " + results[i].status
        if trial.failure.code != "" {
            set out = out + "   " + trial.failure.code
        } else if trial.stopped_by != "" {
            set out = out + "   " + trial.stopped_by
        }
        var j = 0
        while j < len(trial.candidates) {
            row = trial.candidates[j]
            if tu_eligible(row) {
                set out = out + "\n  " + exp_pad(row.backend, 23) + exp_pad(vr_group(text(row.mean_ns)) + " ns", 19) + exp_speedup(trial.candidates[0], row)
            }
            set j = j + 1
        }
        set i = i + 1
    }
    set out = out + "\n\nJoint frontier   Worst speedup over all workloads"
    set i = 0
    while i < len(floors) {
        if exp_selected(summary, i) {
            change = summary.changes[i]
            set out = out + "\n  " + exp_pad(first.candidates[i].backend, 23) + exp_factor(exp_worst(floors[i])) + " on workload " + text(floors[i].workload + 1)
            set out = out + "   Faster " + text(change.faster) + "   Slower " + text(change.slower)
            set out = out + "\n    vs native   Executable bytes " + exp_delta(change.deltas[0]) + "   Worst change in allocations " + exp_delta(change.deltas[3]) + "   Worst change in requested bytes " + exp_delta(change.deltas[4])
            set out = out + exp_warning(change)
        } else if summary.scores[i].excluded != "" {
            set out = out + "\n  " + exp_pad(first.candidates[i].backend, 23) + summary.scores[i].excluded
        }
        set i = i + 1
    }
    if summary.selected >= 0 {
        set out = out + exp_decision(first, summary)
    } else if summary.status == "NO_MATCH" {
        set out = out + exp_rejection(summary)
    } else if not first.complete and first.stopped_by == "" {
        set out = out + "\nNo selection. Increase --cases to cover the additional checks."
    }
    return out + "\nThe comparison covers only these inputs. Universal equivalence and optimality remain unproven."
}

fn exp_suite(unit: Unit, args: GsArgs, d: Decl, trials: List<Experiment>, schedule: AppSchedule, workspace: Text) -> GsOutput {
    var results: List<ExpResult> = []
    var floors: List<ExpFloor> = []
    var i = 0
    while i < len(trials) {
        set results = append(results, exp_rank(unit, d, trials[i], gs_flag(args, "allow-tradeoffs")))
        set i = i + 1
    }
    set i = 0
    while i < len(trials[0].candidates) {
        set floors = append(floors, exp_floor(trials, i))
        set i = i + 1
    }
    summary = exp_suite_rank(trials, results, d, floors)
    var raw = ""
    var shown = ""
    if args.json or gs_flag(args, "samples") or gs_flag(args, "save-builds") {
        set raw = exp_suite_json(unit, d, trials, schedule, results, floors, summary)
    }
    if not args.json {
        set shown = exp_suite_text(d, trials, results, floors, summary)
    }
    return exp_publish(args, trials[0], summary, workspace, raw, shown)
}
