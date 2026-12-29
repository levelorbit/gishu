fn gs_trace_can_start(raw: Text) -> Bool {
    return gs_trace_bound(j_get(raw, "timeout_ns")) != 0 and gs_trace_bound(j_get(raw, "memory_bytes")) != 0 and gs_trace_bound(j_get(raw, "max_paths")) != 0
}

fn gs_tuple_rank(choices: List<ParamSpec>, inputs: List<Int>) -> Text {
    return gs_rank_part(choices, inputs, 0, len(choices))
}

fn gs_rank_part(choices: List<ParamSpec>, inputs: List<Int>, first: Int, after: Int) -> Text {
    var rank = "0"
    var i = first
    while i < after {
        low = choices[i].ranges[0].low
        var distance = ""
        if low < 0 and inputs[i] >= 0 {
            set distance = vr_sum(vr_magnitude(low), text(inputs[i]))
        } else {
            set distance = text(inputs[i] - low)
        }
        set rank = vr_sum(vr_mul(rank, vr_width(choices[i])), distance)
        set i = i + 1
    }
    return rank
}

fn gs_sample_rank(total: Text, rank: Text, sample: Int) -> Text {
    n = vr_min(total, text(sample))
    if n == "0" {
        return ""
    }
    if n == total or rank == "0" {
        return rank
    }
    if n == "1" {
        return ""
    }
    last = vr_diff(total, "1")
    intervals = vr_diff(n, "1")
    inverse = vr_div(vr_mul(rank, intervals), last)
    var index = inverse.quotient
    if inverse.remainder != "0" {
        set index = vr_sum(index, "1")
    }
    if vr_div(vr_mul(last, index), intervals).quotient != rank {
        return ""
    }
    return index
}

fn gs_attempt_floor(d: Decl, run: GsRun, sample_index: Text) -> Text {
    required = vr_requirements(d)
    var fixed = 0
    var attempts = "0"
    var i = 0
    while i < len(run.paths[0].frames) {
        if d.body[i].tag == "do" {
            set attempts = vr_sum(attempts, "1")
            if sample_index != "" {
                if fixed == 0 {
                    set attempts = vr_sum(attempts, sample_index)
                }
            } else if required[i] > fixed {
                preceding = gs_rank_part(d.params, run.inputs, fixed, required[i])
                set attempts = vr_sum(attempts, preceding)
            }
        }
        if required[i] > fixed {
            set fixed = required[i]
        }
        set i = i + 1
    }
    return attempts
}

fn gs_initial_attempts(d: Decl, sampled: Bool, selected: Text) -> Text {
    if d.body[0].tag != "do" {
        return "0"
    }
    if sampled {
        return selected
    }
    required = vr_requirements(d)[0]
    var count = "1"
    var i = 0
    while i < required {
        set count = vr_mul(count, vr_width(d.params[i]))
        set i = i + 1
    }
    return count
}

fn gs_verification_limits(unit: Unit, raw: Text, run: GsRun) -> Text {
    sample = gs_trace_bound(j_get(raw, "sample"))
    paths = gs_trace_bound(j_get(raw, "max_paths"))
    steps = gs_trace_bound(j_get(raw, "max_steps"))
    if sample < 0 and paths < 0 and steps < 0 {
        return ""
    }
    d = unit.decls[gs_lookup(unit, run.name)]
    var index = "0"
    if paths >= 0 or sample >= 0 {
        set index = gs_tuple_rank(d.params, run.inputs)
    }
    var sample_index = ""
    if sample >= 0 {
        set index = gs_sample_rank(vr_size(d.params), index, sample)
        if index == "" {
            return "The inputs " + vr_tuple(run.inputs) + " for " + d.name + " fall outside the recorded sample of " + text(sample) + "."
        }
        set sample_index = index
    }
    var minimum = "0"
    if steps >= 0 {
        set minimum = gs_attempt_floor(d, run, sample_index)
    }
    selected = j_get(raw, "scenarios")
    if (paths >= 0 or steps >= 0) and selected != "" {
        names = gs_trace_names(selected)
        var i = 0
        while i < len(names) and names[i] != run.name {
            test = unit.decls[gs_lookup(unit, names[i])]
            var count = "0"
            if paths >= 0 or sample >= 0 {
                set count = vr_size(test.params)
                if sample >= 0 {
                    set count = vr_min(count, text(sample))
                }
            }
            set index = vr_sum(index, count)
            if steps >= 0 {
                set minimum = vr_sum(minimum, gs_initial_attempts(test, sample >= 0, count))
            }
            set i = i + 1
        }
    }
    if paths >= 0 and vr_compare(index, text(paths)) >= 0 {
        return "The recorded inputs for " + d.name + " fall beyond the recorded path budget of " + text(paths) + "."
    }
    if steps >= 0 and vr_compare(minimum, text(steps)) > 0 {
        return "Reaching the recorded inputs for " + d.name + " requires at least " + minimum + " step attempts with a step budget of " + text(steps) + "."
    }
    return ""
}

fn gs_event_limits(steps: Int, inputs: List<ExInput>, original: List<ExInput>, reduction: Text) -> Text {
    if steps >= 0 and len(inputs) > steps {
        return "The recorded history attempted " + text(len(inputs)) + " steps with a step budget of " + text(steps) + "."
    }
    if reduction != "null" {
        if steps >= 0 and len(original) > steps {
            return "The history before reduction exceeds its step budget of " + text(steps) + "."
        }
        if len(inputs) > len(original) {
            return "A reduction cannot lengthen the recorded history."
        }
        if gs_trace_uint(j_get(reduction, "attempts")) == 0 and inputs != original {
            return "The recorded history changed without a reduction trial."
        }
    }
    return ""
}

fn gs_sample_contains(values: List<Val>, target: Val) -> Bool {
    var i = 0
    while i < len(values) {
        if values[i] == target {
            return true
        }
        set i = i + 1
    }
    return false
}

fn gs_goal_sample(unit: Unit, settings: ExSettings, world: World, call: Call) -> Text {
    index = ex_event_index(settings.events, call.name)
    if index < 0 {
        return "Unknown event " + call.name + "."
    }
    spec = settings.events[index]
    if spec.model >= 0 or not spec.sampled {
        return ""
    }
    d = unit.decls[spec.decl]
    var i = 0
    while i < len(call.args) {
        param = d.params[i]
        if len(param.ranges) == 0 and param.kind != "Bool" {
            axis = gen_axis(unit, world, settings.options, spec, i)
            value = call.args[i]
            if not gs_sample_contains(axis.values, value) and (not axis.more or not gs_sample_contains(gen_candidates(unit, world, settings.options, d, i), value)) {
                return "The argument " + call.name + "." + param.name + " at tick " + text(world.tick) + " is outside the recorded generator sample."
            }
        }
        set i = i + 1
    }
    return ""
}
