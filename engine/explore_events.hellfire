record ExDomain {
    spec: ExEvent,
    first: Int
}

record ExExpansion {
    domains: List<ExDomain>,
    open: Bool,
    error: Issue
}

record ExCursor {
    index: Int,
    offset: Int,
    tuples: GenTuples
}

record ExTake {
    input: ExInput,
    positions: List<Text>,
    cursor: ExCursor
}

record ExTrail {
    prior: List<ExTrail>,
    input: ExInput
}

fn ex_blocked(unit: Unit, settings: ExSettings, world: World, positions: List<Text>) -> Bool {
    var i = 0
    while i < len(settings.events) {
        spec = settings.events[i]
        active = ex_enabled(unit, settings, world, spec.rule)
        if active.error.code != "" {
            return false
        }
        if active.value.num != 0 {
            if spec.model < 0 or spec.sampled or model_next(spec, positions, 0) >= 0 {
                return false
            }
        }
        set i = i + 1
    }
    return true
}

fn ex_expand(unit: Unit, settings: ExSettings, world: World, positions: List<Text>) -> ExExpansion {
    var domains: List<ExDomain> = []
    var open = false
    var i = 0
    while i < len(settings.events) {
        spec = settings.events[i]
        active = ex_enabled(unit, settings, world, spec.rule)
        if active.error.code != "" {
            return ExExpansion([], false, active.error)
        }
        if active.value.num != 0 {
            set open = open or spec.sampled
            var first = 0
            if spec.model >= 0 {
                set first = model_next(spec, positions, 0)
            }
            if first >= 0 {
                set domains = append(domains, ExDomain(spec, first))
            }
        }
        set i = i + 1
    }
    return ExExpansion(domains, open, gs_no_issue())
}

fn ex_cursor(work: ExExpansion, index: Int) -> ExCursor {
    var offset = 0
    if index < len(work.domains) {
        set offset = work.domains[index].first
    }
    return ExCursor(index, offset, GenTuples([], [], -1, true))
}

fn ex_take(unit: Unit, settings: ExSettings, world: World, positions: List<Text>, work: ExExpansion, cursor: ExCursor) -> ExTake {
    spec = work.domains[cursor.index].spec
    if spec.model < 0 {
        var tuples = cursor.tuples
        if tuples.done {
            set tuples = gen_tuples(unit, world, settings.options, spec)
        } else if tuples.expand >= 0 {
            set tuples = gen_expand(unit, world, settings.options, spec, tuples)
        }
        args = gen_row(tuples)
        tail = gen_advance(tuples)
        var remaining = ExCursor(cursor.index, 0, tail)
        if tail.done {
            set remaining = ex_cursor(work, cursor.index + 1)
        }
        return ExTake(ExInput(Call(spec.rule.name, args), ex_no_outcome()), positions, remaining)
    }
    outcome = spec.ordered[cursor.offset]
    advanced = model_move(settings, positions, spec.model, outcome)
    offset = model_next(spec, positions, cursor.offset + 1)
    var following = ExCursor(cursor.index, offset, cursor.tuples)
    if offset < 0 {
        set following = ex_cursor(work, cursor.index + 1)
    }
    return ExTake(ExInput(Call(spec.rule.name, outcome.args), outcome), advanced, following)
}

fn ex_history(trail: List<ExTrail>, last: ExInput) -> List<ExInput> {
    var reverse: List<ExInput> = []
    var link = trail
    while len(link) != 0 {
        set reverse = append(reverse, link[0].input)
        set link = link[0].prior
    }
    var result: List<ExInput> = []
    var i = len(reverse)
    while i > 0 {
        set i = i - 1
        set result = append(result, reverse[i])
    }
    if last.call.name != "" {
        set result = append(result, last)
    }
    return result
}

fn ex_failure(groups: List<ExViolation>, error: Issue, trail: List<ExTrail>, last: ExInput, committed: World, candidate: World) -> List<ExViolation> {
    var i = 0
    while i < len(groups) {
        old = groups[i]
        if old.diagnostic.start == error.start and old.diagnostic.after == error.after and old.diagnostic.code == error.code {
            return put(groups, i, ExViolation(old.diagnostic, old.histories + 1, old.inputs, old.committed, old.candidate))
        }
        set i = i + 1
    }
    inputs = ex_history(trail, last)
    return append(groups, ExViolation(error, 1, inputs, committed, candidate))
}

fn ex_limit(settings: ExSettings, visits: Int, attempts: Int) -> Text {
    limits = settings.options.limits
    resource = gs_limit(limits, -1, -1)
    if resource != "" {
        return resource
    }
    if visits >= settings.budget {
        return "futures limit"
    }
    if attempts >= 0 and limits.max_steps >= 0 and attempts >= limits.max_steps {
        return "step limit"
    }
    return ""
}
