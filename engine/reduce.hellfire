record RedTrials {
    unit: Unit,
    settings: ExSettings,
    failure: Issue,
    budget: Int
}

record RedAttempt {
    inputs: List<ExInput>,
    count: Int,
    changed: Bool
}

record RedResult {
    original: GsRun,
    reduced: GsRun,
    before: List<ExInput>,
    after: List<ExInput>,
    changed: Bool,
    attempts: Int,
    budget: Int,
    cancelled: Bool
}

fn red_accepts(trials: RedTrials, inputs: List<ExInput>) -> Bool {
    trial = red_execute(trials.unit, trials.settings, inputs, false)
    return trial.error.code == "" and gs_same_failure(trials.unit, trials.failure, gs_active(trial.run).error)
}

fn red_finished(trials: RedTrials, count: Int) -> Bool {
    return count >= trials.budget or os_cancelled()
}

fn red_sublist(items: List<Val>, start: Int, after: Int) -> Val {
    var result: List<Val> = []
    var i = start
    while i < after {
        set result = append(result, items[i])
        set i = i + 1
    }
    return ev_list(result)
}

fn red_simpler(value: Val) -> List<Val> {
    if value.tag == 2 and value.num == 1 {
        return [ev_bool(false)]
    }
    if value.tag == 3 and value.str != "" {
        var i = 0
        var count = 0
        while i < byte_count(value.str) {
            set i = i + syn_width(byte_at(value.str, i))
            set count = count + 1
        }
        if count == 1 {
            return [ev_text("")]
        }
        set i = 0
        var taken = 0
        while taken < count / 2 {
            set i = i + syn_width(byte_at(value.str, i))
            set taken = taken + 1
        }
        return [ev_text(""), ev_text(slice(value.str, 0, i))]
    }
    if value.tag == 4 and len(value.items) != 0 {
        size = len(value.items)
        if size == 1 {
            return [ev_list([])]
        }
        return [ev_list([]), red_sublist(value.items, 0, size / 2), red_sublist(value.items, size / 2, size)]
    }
    return []
}

fn red_replace(inputs: List<ExInput>, i: Int, j: Int, value: Val) -> List<ExInput> {
    input = inputs[i]
    call = Call(input.call.name, put(input.call.args, j, value))
    return put(inputs, i, ExInput(call, input.outcome))
}

fn red_integer(trials: RedTrials, best: RedAttempt, i: Int, j: Int) -> RedAttempt {
    input = best.inputs[i]
    number = input.call.args[j].num
    index = ex_event_index(trials.settings.events, input.call.name)
    ranges = trials.settings.events[index].rule.ranges
    var target = 0
    if j < len(ranges) {
        if ranges[j].low > 0 {
            set target = ranges[j].low
        } else if ranges[j].high < 0 {
            set target = ranges[j].high
        }
    }
    if number == target {
        return best
    }
    var count = best.count
    var accepted = number
    var rejected = target
    var test = target
    var probing = true
    while probing and not red_finished(trials, count) {
        candidate = red_replace(best.inputs, i, j, ev_int(test))
        set count = count + 1
        if red_accepts(trials, candidate) {
            set accepted = test
        } else {
            set rejected = test
        }
        delta = accepted - rejected
        if delta >= -1 and delta <= 1 {
            set probing = false
        } else {
            set test = rejected + delta / 2
        }
    }
    if accepted == number {
        return RedAttempt(best.inputs, count, false)
    }
    return RedAttempt(red_replace(best.inputs, i, j, ev_int(accepted)), count, true)
}

fn red_delete(inputs: List<ExInput>, start: Int, size: Int) -> List<ExInput> {
    var result: List<ExInput> = []
    var i = 0
    while i < len(inputs) {
        if i < start or i >= start + size {
            set result = append(result, inputs[i])
        }
        set i = i + 1
    }
    return result
}

fn red_pass(trials: RedTrials, inputs: List<ExInput>, prior: Int) -> RedAttempt {
    var count = prior
    n = len(inputs)
    var size = (n + 1) / 2
    while size > 0 and size < n {
        var start = 0
        while start <= n - size {
            if red_finished(trials, count) {
                return RedAttempt(inputs, count, false)
            }
            candidate = red_delete(inputs, start, size)
            set count = count + 1
            if red_accepts(trials, candidate) {
                return RedAttempt(candidate, count, true)
            }
            set start = start + 1
        }
        if size == 1 {
            set size = 0
        } else {
            set size = (size + 1) / 2
        }
    }
    var i = 0
    while i < len(inputs) and not red_finished(trials, count) {
        input = inputs[i]
        var j = 0
        while input.outcome.name == "" and j < len(input.call.args) and not red_finished(trials, count) {
            arg = input.call.args[j]
            if arg.tag == 1 {
                replacement = red_integer(trials, RedAttempt(inputs, count, false), i, j)
                if replacement.changed {
                    return replacement
                }
                set count = replacement.count
            } else {
                simpler = red_simpler(arg)
                var k = 0
                while k < len(simpler) and not red_finished(trials, count) {
                    candidate = red_replace(inputs, i, j, simpler[k])
                    set count = count + 1
                    if red_accepts(trials, candidate) {
                        return RedAttempt(candidate, count, true)
                    }
                    set k = k + 1
                }
            }
            set j = j + 1
        }
        set i = i + 1
    }
    return RedAttempt(inputs, count, false)
}

fn red_reduce(unit: Unit, settings: ExSettings, inputs: List<ExInput>, budget: Int) -> RedResult {
    original = gs_execute_inputs(unit, settings, inputs)
    failure = gs_active(original).error
    if failure.code == "" {
        fail("NoFailure  Only histories ending in a failure can be reduced.")
    }
    trials = RedTrials(unit, settings, failure, budget)
    var best = RedAttempt(inputs, 0, true)
    while best.changed and not red_finished(trials, best.count) {
        set best = red_pass(trials, best.inputs, best.count)
    }
    changed = best.inputs != inputs
    var reduced = original
    if changed {
        set reduced = gs_execute_inputs(unit, settings, best.inputs)
        if not gs_same_failure(unit, failure, gs_active(reduced).error) {
            fail("ReplayMismatch  The reduced history did not reproduce the original failure.")
        }
    }
    return RedResult(original, reduced, inputs, best.inputs, changed, best.count, budget, os_cancelled())
}
