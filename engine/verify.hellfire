record VrCheckpoint {
    before: EvCursor,
    first: Int,
    bound: Int
}

record VrTarget {
    covered: Text,
    position: Int,
    expr: Int
}

record VrTrial {
    result: VrScenario,
    stopped: Text,
    compared: Text,
    affected: Text,
    witness: List<Int>,
    intervals: List<VrInterval>,
    truncated: Bool
}

fn vr_status(c: VrCounts) -> Text {
    if c.failed != "0" {
        return "FAIL"
    }
    if c.covered != c.total {
        return "INCOMPLETE"
    }
    return "PASS"
}

fn vr_empty(total: Text) -> VrCounts {
    return VrCounts(total, "0", "0", "0", 0, 0)
}

fn vr_add_counts(a: VrCounts, b: VrCounts) -> VrCounts {
    return VrCounts(vr_sum(a.total, b.total), vr_sum(a.covered, b.covered), vr_sum(a.passed, b.passed), vr_sum(a.failed, b.failed), a.step_attempts + b.step_attempts, a.failing_prefixes + b.failing_prefixes)
}

fn vr_required(term: Term, count: Int) -> Int {
    if term.tag == "name" and term.number < 0 and term.number >= -count {
        return -term.number
    }
    var needed = 0
    var i = 0
    while i < len(term.args) {
        level = vr_required(term.args[i], count)
        if level > needed {
            set needed = level
        }
        set i = i + 1
    }
    return needed
}

fn vr_requirements(d: Decl) -> List<Int> {
    var values: List<Int> = []
    var i = 0
    while i < len(d.body) {
        line = d.body[i]
        var needed = 0
        var k = 0
        while k < len(line.args) {
            level = vr_required(line.args[k], len(d.params))
            if level > needed {
                set needed = level
            }
            set k = k + 1
        }
        set values = append(values, needed)
        set i = i + 1
    }
    return values
}

fn vr_triggered(error: Issue, position: Int, expr: Int) -> Bool {
    if error.code == "" or position < 0 {
        return false
    }
    if error.code == "InvariantFailed" and error.start == expr {
        return true
    }
    var i = 0
    while i < len(error.notes) {
        if error.notes[i].start == position {
            return true
        }
        set i = i + 1
    }
    return false
}

fn vr_owned_issue(error: Issue) -> Issue {
    var notes: List<Issue> = []
    var i = 0
    while i < len(error.notes) {
        set notes = append(notes, vr_owned_issue(error.notes[i]))
        set i = i + 1
    }
    padded = " " + error.message
    owned = slice(padded, 1, byte_count(padded))
    return Issue(error.category, error.code, owned, error.start, error.after, notes)
}

fn vr_group_failure(groups: List<VrFailure>, error: Issue, count: Text, tuple: List<Int>, tick: Int, borrowed: Bool) -> List<VrFailure> {
    var i = 0
    while i < len(groups) {
        prior = groups[i]
        site = prior.diagnostic
        if site.code == error.code and site.start == error.start and site.after == error.after {
            return put(groups, i, VrFailure(site, vr_sum(prior.assignments, count), prior.witness, prior.last_committed_tick))
        }
        set i = i + 1
    }
    var persistent = error
    if borrowed {
        set persistent = vr_owned_issue(error)
    }
    return append(groups, VrFailure(persistent, count, tuple, tick))
}

fn vr_trial(unit: Unit, d: Decl, start: World, limits: Limits, prior: VrCounts, target: VrTarget, ranges: Bool) -> VrTrial {
    choices = d.params
    total = vr_size(choices)
    sampled = limits.sample >= 0
    var n = 0
    if sampled {
        set n = vr_to_int(vr_min(total, text(limits.sample)))
    }
    var covered = "0"
    var passed = "0"
    var failed = "0"
    var steps = 0
    var bad_prefixes = 0
    var failures: List<VrFailure> = []
    var samples: List<List<Int>> = []
    var stopped = ""
    var affected = "0"
    var witness: List<Int> = []
    var intervals: List<VrInterval> = []
    var truncated = false
    var used_paths = -1
    if limits.max_paths >= 0 {
        set used_paths = vr_to_int(prior.covered)
    }
    var tuple = vr_first(choices)
    var cursor = ev_cursor(start, tuple)
    required = vr_requirements(d)
    var last_choice = 0
    var line = 0
    while line < len(required) {
        if required[line] > last_choice {
            set last_choice = required[line]
        }
        set line = line + 1
    }
    scope_leaves = not ranges and limits.memory_bytes < 0 and (last_choice > 0 or sampled)
    var bound = 0
    var checkpoints: List<VrCheckpoint> = []
    var top = 0
    var products: List<Text> = []
    while len(products) <= len(choices) {
        set products = append(products, "")
    }
    set products = put(products, 0, total)
    set products = put(products, len(choices), "1")
    var more = not sampled or n > 0
    while more and stopped == "" {
        if sampled {
            set stopped = gs_limit(limits, -1, used_paths)
            if stopped == "" {
                set tuple = vr_pick(choices, total, len(samples), n)
                set samples = append(samples, tuple)
                set cursor = ev_cursor(start, tuple)
                set bound = len(choices)
            }
        }
        var leaf_scope = 0
        while cursor.pc < len(d.body) and cursor.frame.error.code == "" and stopped == "" {
            needed = required[cursor.pc]
            if needed > bound {
                checkpoint = VrCheckpoint(cursor, bound, needed)
                if top == len(checkpoints) {
                    set checkpoints = append(checkpoints, checkpoint)
                } else {
                    set checkpoints = put(checkpoints, top, checkpoint)
                }
                set top = top + 1
                set bound = needed
            }
            is_step = d.body[cursor.pc].tag == "do"
            var attempts = -1
            if is_step {
                set attempts = prior.step_attempts + steps
            }
            set stopped = gs_limit(limits, attempts, used_paths)
            if stopped == "" {
                if is_step {
                    set steps = steps + 1
                }
                if scope_leaves and leaf_scope == 0 and bound >= last_choice {
                    set leaf_scope = os_arena_start()
                }
                set cursor = ev_advance(unit, d, cursor, false)
            }
        }
        paused = os_arena_stop(leaf_scope)
        if cursor.frame.error.category == "Driver" {
            set stopped = cursor.frame.error.code + "  " + cursor.frame.error.message
        }
        if stopped == "" {
            if products[bound] == "" {
                var size = "1"
                var j = bound
                while j < len(choices) {
                    set size = vr_mul(size, vr_width(choices[j]))
                    set j = j + 1
                }
                set products = put(products, bound, size)
            }
            var count = products[bound]
            if limits.max_paths >= 0 {
                set count = vr_min(count, text(limits.max_paths - used_paths))
                set used_paths = used_paths + vr_to_int(count)
                if count != products[bound] {
                    set stopped = "path limit"
                }
            }
            error = cursor.frame.error
            if error.code == "" {
                set passed = vr_sum(passed, count)
            } else {
                set failed = vr_sum(failed, count)
                set bad_prefixes = bad_prefixes + 1
                set failures = vr_group_failure(failures, error, count, tuple, cursor.frame.world.tick, leaf_scope != 0)
                if ranges and len(tuple) == 1 {
                    point = tuple[0]
                    var extending = false
                    if len(intervals) > 0 {
                        last = intervals[len(intervals) - 1]
                        other = last.diagnostic
                        if last.high < 9223372036854775807 and last.high + 1 == point and other.code == error.code and other.start == error.start and other.after == error.after {
                            set intervals = put(intervals, len(intervals) - 1, VrInterval(last.low, point, other))
                            set extending = true
                        }
                    }
                    if not extending {
                        if len(intervals) == 128 {
                            set truncated = true
                        } else {
                            set intervals = append(intervals, VrInterval(point, point, error))
                        }
                    }
                }
                if target.position >= 0 and vr_compare(covered, target.covered) < 0 and vr_triggered(error, target.position, target.expr) {
                    if affected == "0" {
                        set witness = tuple
                    }
                    set affected = vr_sum(affected, vr_min(count, vr_diff(target.covered, covered)))
                }
            }
            set covered = vr_sum(covered, count)
            set more = sampled and len(samples) < n
            if not sampled {
                while top > 0 and not more {
                    checkpoint = checkpoints[top - 1]
                    var i = checkpoint.bound
                    while i > checkpoint.first and not more {
                        set i = i - 1
                        span = choices[i].ranges[0]
                        if tuple[i] < span.high {
                            set tuple = put(tuple, i, tuple[i] + 1)
                            var locals = checkpoint.before.locals
                            var j = checkpoint.first
                            while j < checkpoint.bound {
                                set locals = put(locals, j, ev_int(tuple[j]))
                                set j = j + 1
                            }
                            set cursor = EvCursor(checkpoint.before.pc, locals, checkpoint.before.frame)
                            set bound = checkpoint.bound
                            set more = true
                        } else {
                            set tuple = put(tuple, i, span.low)
                        }
                    }
                    if not more {
                        set top = top - 1
                    }
                }
            }
        }
    }
    counts = VrCounts(total, covered, passed, failed, steps, bad_prefixes)
    result = VrScenario(d.name, choices, vr_status(counts), counts, failures, sampled, samples)
    return VrTrial(result, stopped, vr_min(covered, target.covered), affected, witness, intervals, truncated)
}

fn vr_selected(names: List<Text>, name: Text) -> Bool {
    var i = 0
    while i < len(names) {
        if names[i] == name {
            return true
        }
        set i = i + 1
    }
    return len(names) == 0
}

fn vr_invalid(error: Issue) -> VrCompared {
    report = VrReport("INVALID", false, vr_empty("0"), [], "", gs_no_issue(), error)
    return VrCompared(report, "0", "0", "", [], [], false)
}

fn vr_scan(unit: Unit, names: List<Text>, limits: Limits, modified: VrReport, invariant_name: Text, ranges: Bool) -> VrCompared {
    var i = 0
    while i < len(names) {
        slot = gs_lookup(unit, names[i])
        if slot < 0 or unit.decls[slot].tag != "scenario" {
            return vr_invalid(ev_unknown_scenario(names[i]))
        }
        set i = i + 1
    }
    var selected: List<Decl> = []
    set i = 0
    while i < len(unit.decls) {
        d = unit.decls[i]
        if d.tag == "scenario" and vr_selected(names, d.name) {
            set selected = append(selected, d)
        }
        set i = i + 1
    }
    if len(selected) == 0 {
        return vr_invalid(ev_driver_error("NoScenarios", "Verification requires at least one scenario."))
    }
    var limits_now = limits
    if limits.started <= 0 and limits.timeout >= 0 {
        set limits_now = Limits(limits.sample, limits.max_paths, limits.max_steps, limits.timeout, limits.memory_bytes, os_now())
    }
    var stopped = gs_limit(limits_now, -1, 0)
    var ready = ev_frame(ev_no_world(), gs_no_issue())
    if stopped == "" {
        set ready = ev_init(unit, false)
        if ready.error.category == "Driver" {
            set stopped = ready.error.code + "  " + ready.error.message
        }
    }
    var reports: List<VrScenario> = []
    var totals = vr_empty("0")
    var compared = "0"
    var affected = "0"
    var changed = ""
    var witness: List<Int> = []
    var intervals: List<VrInterval> = []
    var truncated = false
    objective = gs_lookup(unit, invariant_name)
    set i = 0
    while i < len(selected) {
        d = selected[i]
        if stopped == "" and ready.error.code == "" {
            var target = VrTarget("0", -1, -1)
            if objective >= 0 and i < len(modified.scenarios) and modified.scenarios[i].name == d.name {
                omitted = unit.decls[objective]
                set target = VrTarget(modified.scenarios[i].counts.covered, omitted.position, omitted.value.start)
            }
            trial = vr_trial(unit, d, ready.world, limits_now, totals, target, ranges)
            released = os_arena_release()
            set intervals = trial.intervals
            set truncated = trial.truncated
            set stopped = trial.stopped
            set reports = append(reports, trial.result)
            set compared = vr_sum(compared, trial.compared)
            set affected = vr_sum(affected, trial.affected)
            if changed == "" and trial.affected != "0" {
                set changed = d.name
                set witness = trial.witness
            }
        } else {
            empty = vr_empty(vr_size(d.params))
            set reports = append(reports, VrScenario(d.name, d.params, "INCOMPLETE", empty, [], limits.sample >= 0, []))
        }
        set totals = vr_add_counts(totals, reports[i].counts)
        set i = i + 1
    }
    complete = totals.covered == totals.total
    var status = vr_status(totals)
    if ready.error.code != "" and ready.error.category != "Driver" {
        set status = "FAIL"
    }
    if not complete and stopped == "" and limits.sample >= 0 and ready.error.code == "" {
        set stopped = "sample"
    }
    summary = VrReport(status, complete, totals, reports, stopped, ready.error, gs_no_issue())
    return VrCompared(summary, compared, affected, changed, witness, intervals, truncated)
}

fn vr_blank() -> VrReport {
    return VrReport("", false, vr_empty("0"), [], "", gs_no_issue(), gs_no_issue())
}

fn vr_observe(unit: Unit, names: List<Text>, limits: Limits, modified: VrReport, invariant_name: Text) -> VrCompared {
    return vr_scan(unit, names, limits, modified, invariant_name, false)
}

fn vr_verify(unit: Unit, names: List<Text>, limits: Limits) -> VrReport {
    return vr_observe(unit, names, limits, vr_blank(), "").report
}
