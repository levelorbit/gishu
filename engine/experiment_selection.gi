record ExpChanges {
    deltas: List<Int>,
    faster: Int,
    slower: Int,
    resources: Bool,
    latency: Bool,
    objective: Bool,
    regressions: List<Text>
}

fn exp_metrics(linked: Bool) -> List<Text> {
    var names = ["executable_bytes", "p99_ns", "peak_process_bytes", "allocations", "requested_bytes", "heap_allocations", "heap_requested_bytes"]
    if linked {
        set names = append(names, "code_and_constant_bytes")
    }
    return append(names, "mean_time_per_call")
}

fn exp_costs(row: TuCandidate) -> List<Int> {
    costs = [row.executable_bytes, row.p99_ns, row.peak_bytes, row.allocations, row.requested_bytes, row.heap_allocations, row.heap_requested_bytes]
    if row.image.code > 0 {
        return append(costs, row.image.code + row.image.constants)
    }
    return costs
}

fn exp_tail_delta(a: TuCandidate, b: TuCandidate) -> Int {
    whole = a.batch_stats.p99 / a.batch_size - b.batch_stats.p99 / b.batch_size
    left = a.batch_stats.p99 % a.batch_size * b.batch_size
    right = b.batch_stats.p99 % b.batch_size * a.batch_size
    if left > right {
        return whole + 1
    }
    return whole
}

fn exp_metric(clause: OptClause, score: Int) -> Text {
    var term = clause.value
    while term.tag == "group" {
        set term = term.args[0]
    }
    if term.tag == "int" {
        return ""
    }
    if term.tag != "name" {
        return "objective_" + text(score + 1)
    }
    name = term.op
    if gs_starts(name, "baseline_") or clause.direction == "maximize" and name == "throughput" {
        return ""
    }
    if clause.direction == "minimize" {
        if name == "p50" or name == "p95" {
            return name + "_ns"
        }
        if name == "maximum" {
            return "max_ns"
        }
        if name != "throughput" and name != "steps_per_second" {
            return ""
        }
    }
    return clause.direction + " " + name
}

fn exp_preference(clause: OptClause, left: Int, right: Int, a: TuCandidate, b: TuCandidate, base: TuCandidate) -> Int {
    var order = 0
    if left < right {
        set order = -1
    } else if left > right {
        set order = 1
    } else {
        exact = exp_quantity(clause.value, a, base)
        if len(exact) > 0 {
            set order = exp_order(exact, exp_quantity(clause.value, b, base))
        }
    }
    if clause.direction == "minimize" {
        return -order
    }
    return order
}

fn exp_changes(trials: List<Experiment>, results: List<List<ExpScore>>, candidate: Int, objective: Bool) -> ExpChanges {
    var regressions: List<Text> = []
    var deltas: List<Int> = []
    var faster = 0
    var slower = 0
    var resources = false
    var latency = false
    var i = 0
    while i < len(trials) {
        rows = trials[i].candidates
        base = rows[0]
        row = rows[candidate]
        if not tu_eligible(base) or not tu_eligible(row) {
            return ExpChanges([], 0, 0, false, false, false, [])
        }
        losses = results[i][candidate].regressions
        var k = 0
        while k < len(losses) {
            if not gs_has(regressions, losses[k]) {
                set regressions = append(regressions, losses[k])
            }
            set k = k + 1
        }
        costs = exp_costs(row)
        before = exp_costs(base)
        var j = 0
        while j < len(costs) {
            var delta = costs[j] - before[j]
            if j == 1 {
                set delta = exp_tail_delta(row, base)
            }
            if i == 0 {
                set deltas = append(deltas, delta)
            } else if delta > deltas[j] {
                set deltas = put(deltas, j, delta)
            }
            set resources = resources or j >= 2 and j <= 6 and delta < 0
            set latency = latency or j == 1 and exp_tail_delta(base, row) > 0
            set j = j + 1
        }
        if exp_faster(row, base) {
            set faster = faster + 1
        } else if exp_faster(base, row) {
            set slower = slower + 1
        }
        set i = i + 1
    }
    names = exp_metrics(len(deltas) > 7)
    set i = 0
    while i < len(deltas) {
        if deltas[i] > 0 {
            set regressions = append(regressions, names[i])
        }
        set i = i + 1
    }
    if slower > 0 {
        set regressions = append(regressions, names[len(deltas)])
    }
    return ExpChanges(deltas, faster, slower, resources, latency, objective, regressions)
}

fn exp_changes_json(change: ExpChanges) -> Text {
    if len(change.deltas) == 0 {
        return "null"
    }
    var fields = "{\"executable_bytes_delta\":" + text(change.deltas[0])
    names = exp_metrics(len(change.deltas) > 7)
    var i = 1
    while i < len(change.deltas) {
        set fields = fields + ",\"max_" + names[i] + "_delta\":" + text(change.deltas[i])
        set i = i + 1
    }
    return fields + ",\"faster_workloads\":" + text(change.faster) + ",\"slower_workloads\":" + text(change.slower) + "}"
}

fn exp_class(change: ExpChanges, index: Int) -> Text {
    if len(change.deltas) == 0 {
        return "unmeasured"
    }
    if index == 0 {
        return "baseline"
    }
    smaller = change.deltas[0] < 0
    denser = len(change.deltas) > 7 and change.deltas[7] < 0
    better = change.faster > 0 or smaller or denser or change.resources or change.latency or change.objective
    if len(change.regressions) > 0 {
        if better {
            return "tradeoff"
        }
        return "regression"
    }
    if change.faster > 0 and smaller {
        if change.resources {
            return "faster_smaller_leaner"
        }
        return "faster_smaller"
    }
    if better {
        return "improvement"
    }
    return "unchanged"
}

fn exp_outcome(result: ExpResult, index: Int) -> Text {
    if result.status == "INCOMPLETE" or result.status == "FAIL" {
        return "unverified"
    }
    kind = exp_class(result.changes[index], index)
    if kind == "regression" and exp_selected(result, index) {
        return "tradeoff"
    }
    return kind
}

fn exp_comparison(result: ExpResult, index: Int) -> Text {
    change = result.changes[index]
    var fields = ",\"outcome\":" + j_quote(exp_outcome(result, index))
    if len(change.deltas) == 0 {
        return fields + ",\"protected_regressions\":null"
    }
    return fields + ",\"protected_regressions\":" + gs_strings(change.regressions)
}

fn exp_selection(result: ExpResult, linked: Bool, d: Decl) -> Text {
    var protected = exp_metrics(linked)
    var i = 0
    var score = 0
    while i < len(d.plan.opt.clauses) {
        clause = d.plan.opt.clauses[i]
        if clause.direction != "require" {
            metric = exp_metric(clause, score)
            if metric != "" and not gs_has(protected, metric) {
                set protected = append(protected, metric)
            }
            set score = score + 1
        }
        set i = i + 1
    }
    var raw = ",\"selection\":\"prefer faster and smaller without protected regressions\",\"allow_tradeoffs\":" + text(result.tradeoffs)
    set raw = raw + ",\"protected_metrics\":" + gs_strings(protected) + ",\"selected\":" + tu_metric(result.selected >= 0, result.selected)
    if result.selected < 0 {
        return raw + ",\"selected_outcome\":null"
    }
    return raw + ",\"selected_outcome\":" + j_quote(exp_outcome(result, result.selected))
}

fn exp_stronger(trials: List<Experiment>, results: List<List<ExpScore>>, d: Decl, a: Int, b: Int, protected: Bool) -> Bool {
    var i = 0
    var strict = false
    while i < len(trials) {
        left = results[i][a].values
        right = results[i][b].values
        rows = trials[i].candidates
        var clause = 0
        var score = 0
        while clause < len(d.plan.opt.clauses) {
            item = d.plan.opt.clauses[clause]
            if item.direction != "require" {
                order = exp_preference(item, left[score], right[score], rows[a], rows[b], rows[0])
                if order < 0 {
                    return false
                }
                set strict = strict or order > 0
                set score = score + 1
            }
            set clause = clause + 1
        }
        if protected or len(left) == 0 {
            if exp_faster(rows[b], rows[a]) {
                return false
            }
            set strict = strict or exp_faster(rows[a], rows[b])
        }
        if protected {
            x = exp_costs(rows[a])
            y = exp_costs(rows[b])
            var j = 0
            while j < len(x) {
                if j == 1 {
                    if exp_tail_delta(rows[a], rows[b]) > 0 {
                        return false
                    }
                    set strict = strict or exp_tail_delta(rows[b], rows[a]) > 0
                } else {
                    if x[j] > y[j] {
                        return false
                    }
                    set strict = strict or x[j] < y[j]
                }
                set j = j + 1
            }
        }
        set i = i + 1
    }
    return strict
}

fn exp_priority(kind: Text, allow: Bool, requested: Bool) -> Int {
    if kind == "faster_smaller_leaner" {
        return 5
    }
    if kind == "faster_smaller" {
        return 4
    }
    if kind == "improvement" {
        return 3
    }
    if kind == "baseline" or kind == "unchanged" {
        if allow and not requested {
            return 1
        }
        return 2
    }
    if (kind == "tradeoff" or kind == "regression") and allow and requested {
        return 2
    }
    return 0
}

fn exp_pick(trials: List<Experiment>, results: List<List<ExpScore>>, d: Decl, scores: List<ExpScore>, floors: List<ExpFloor>, allow: Bool, regressions: Int, failed: Bool, incomplete: Bool) -> ExpResult {
    var frontier: List<Int> = []
    var changes: List<ExpChanges> = []
    var fastest = -1
    var selected = -1
    var tier = 0
    var i = 0
    while i < len(floors) {
        var eligible = scores[i].excluded == "" and not incomplete and not failed and floors[i].workload >= 0
        objective = eligible and i != 0 and (scores[0].excluded != "" or exp_stronger(trials, results, d, i, 0, false))
        change = exp_changes(trials, results, i, objective)
        set changes = append(changes, change)
        if eligible and (fastest < 0 or exp_lower(floors[fastest], floors[i])) {
            set fastest = i
        }
        var requested = allow
        var j = 0
        while j < len(floors) and eligible {
            if i != j and scores[j].excluded == "" {
                set eligible = not exp_stronger(trials, results, d, j, i, true)
                set requested = requested and not exp_stronger(trials, results, d, j, i, false)
            }
            set j = j + 1
        }
        if eligible {
            set frontier = append(frontier, i)
            priority = exp_priority(exp_class(change, i), allow, requested)
            if priority > tier or priority == tier and priority > 0 and exp_prefer(floors, changes, i, selected) {
                set tier = priority
                set selected = i
            }
        }
        set i = i + 1
    }
    target = d.plan.opt.target
    met = selected >= 0 and vr_compare(floors[selected].numerator, vr_mul(floors[selected].denominator, text(target))) >= 0
    var status = "MEASURED"
    var code = 0
    if failed {
        set status = "FAIL"
        set code = 1
    } else if incomplete {
        set status = "INCOMPLETE"
        set code = 3
    } else if selected < 0 {
        set status = "NO_MATCH"
        set code = 1
    } else if target > 0 and not met {
        set status = "TARGET_UNMET"
        set code = 3
    }
    return ExpResult(status, code, scores, frontier, fastest, selected, met, regressions, allow, changes)
}

fn exp_prefer(floors: List<ExpFloor>, changes: List<ExpChanges>, a: Int, b: Int) -> Bool {
    if exp_lower(floors[b], floors[a]) {
        return true
    }
    if exp_lower(floors[a], floors[b]) {
        return false
    }
    return changes[a].deltas[0] < changes[b].deltas[0]
}

fn exp_warning(change: ExpChanges) -> Text {
    if len(change.regressions) == 0 {
        return ""
    }
    return "   Regressions   " + text_join(change.regressions, ", ")
}

fn exp_rejection(result: ExpResult) -> Text {
    if len(result.frontier) == 0 {
        return "\nNone of the tested versions met every requirement."
    }
    return "\nEvery qualifying version worsened a protected metric. Review the frontier before using --allow-tradeoffs."
}

fn exp_decision(first: Experiment, result: ExpResult) -> Text {
    i = result.selected
    var out = "\nSelected " + exp_label(first.candidates[i], first.subject)
    kind = exp_outcome(result, i)
    if kind == "baseline" {
        set out = out + ". No qualifying improvement over baseline."
        if result.fastest > 0 {
            fastest = first.candidates[result.fastest]
            set out = out + "\nFaster alternative   " + exp_label(fastest, first.subject) + exp_warning(result.changes[result.fastest])
        }
    } else if kind == "tradeoff" {
        set out = out + " with --allow-tradeoffs." + exp_warning(result.changes[i])
    } else if kind == "faster_smaller" or kind == "faster_smaller_leaner" {
        set out = out + ". Faster and smaller with no protected regressions."
    } else {
        set out = out + ". No protected regressions."
    }
    return out
}
