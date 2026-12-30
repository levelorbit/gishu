fn ev_frame(world: World, error: Issue) -> Frame {
    return Frame(-1, -1, ev_no_call(), world, [], [], [], ev_no_world(), error)
}

fn ev_arg_end(file: File, pos: Int) -> Int {
    var i = pos + 1
    while i < len(file.tokens) and word(file, i) != ")" and word(file, i) != "," {
        set i = i + 1
    }
    return i
}

fn ev_check_args(unit: Unit, d: Decl, supplied: List<Val>) -> Issue {
    if len(d.params) != len(supplied) {
        message = d.name + " expects " + text(len(d.params)) + " arguments, received " + text(len(supplied))
        return Issue("Driver", "Arity", message, d.position, d.position + 1, [])
    }
    var i = 0
    while i < len(d.params) {
        param = d.params[i]
        value = supplied[i]
        var kind = param.kind
        if param.domain != "" {
            set kind = param.domain
        }
        if not ev_match(param.kind, value) {
            message = "argument `" + param.name + "` of " + d.name + " requires " + kind + ", received " + ev_kind(value)
            return Issue("Driver", "TypeMismatch", message, param.position, ev_arg_end(unit.file, param.position), [])
        }
        if len(param.ranges) != 0 {
            bounds = param.ranges[0]
            if value.num < bounds.low or value.num > bounds.high {
                message = "argument `" + param.name + "` of " + d.name + " requires " + kind + " in " + text(bounds.low) + ".." + text(bounds.high) + ", received " + text(value.num)
                return Issue("Driver", "ArgumentOutOfRange", message, param.position, ev_arg_end(unit.file, param.position), [])
            }
        }
        set i = i + 1
    }
    return gs_no_issue()
}

fn ev_needed(unit: Unit, target: Int) -> List<Bool> {
    var needed: List<Bool> = []
    if target < 0 or len(unit.order) == 0 {
        return needed
    }
    while len(needed) < len(unit.decls) {
        set needed = append(needed, false)
    }
    var pending = [target]
    var i = 0
    while i < len(pending) {
        deps = syn_dependencies(unit, pending[i])
        var j = 0
        while j < len(deps) {
            slot = deps[j]
            if not needed[slot] {
                set pending = append(pending, slot)
                set needed = put(needed, slot, true)
            }
            set j = j + 1
        }
        set i = i + 1
    }
    return needed
}

fn ev_initial_values(unit: Unit, target: Int) -> Frame {
    needed = ev_needed(unit, target)
    var cells = unit.layout.initial
    var cache = unit.layout.empty
    var i = 0
    while i < len(unit.order) {
        slot = unit.order[i]
        if len(needed) == 0 or needed[slot] {
            d = unit.decls[slot]
            evaluated = ev_cached(unit, World(0, cells, false, unit.file.source), d.value, [], d.name, false, cache)
            if evaluated.result.error.code != "" {
                error = ev_note(evaluated.result.error, "initializing " + d.name + " before tick 0", d.position, d.position + 1)
                return ev_frame(ev_no_world(), error)
            }
            set cache = evaluated
            set cells = put(cells, unit.layout.slots[slot], evaluated.result.value)
        }
        set i = i + 1
    }
    return ev_frame(World(0, cells, false, unit.file.source), gs_no_issue())
}

fn ev_call(unit: Unit, call: Call) -> EvResult {
    slot = gs_lookup(unit, call.name)
    if slot < 0 {
        return EvResult(ev_none(), [], ev_driver_error("UnknownFunction", "unknown function `" + call.name + "`"))
    }
    d = unit.decls[slot]
    if d.tag != "fn" {
        message = check_label(d.tag) + " `" + d.name + "` is not a function"
        return EvResult(ev_none(), [], Issue("Driver", "NotAFunction", message, d.position, d.position + 1, []))
    }
    issue = ev_check_args(unit, d, call.args)
    if issue.code != "" {
        return EvResult(ev_none(), [], issue)
    }
    prepared = ev_initial_values(unit, slot)
    if prepared.error.code != "" {
        return EvResult(ev_none(), [], prepared.error)
    }
    var args: List<Term> = []
    var i = 0
    while i < len(d.params) {
        param = d.params[i]
        set args = append(args, Term("name", param.name, -1 - i, [], param.position, param.position + 1))
        set i = i + 1
    }
    term = Term("call", d.name, slot, args, d.position, d.position + 1)
    return ev_named(unit, prepared.world, term, call.args, "<host>", false)
}

fn ev_startup_notes(unit: Unit, world: World, d: Decl, issue: Issue) -> Issue {
    evidence = ev_named(unit, world, d.value, [], d.name, true)
    var result = issue
    var i = len(evidence.reads)
    while i > 0 and len(evidence.reads) - i < 6 {
        set i = i - 1
        read = evidence.reads[i]
        if read.value.tag == 1 or read.value.tag == 2 {
            set result = ev_note(result, read.name + " = " + ev_show(read.value), read.start, read.after)
        }
    }
    return result
}

fn ev_invariants(unit: Unit, world: World, trace: Bool) -> EvResult {
    var reads: List<EvRead> = []
    var i = 0
    while i < len(unit.layout.invariants) {
        d = unit.decls[unit.layout.invariants[i]]
        term = d.value
        outcome = ev_exec(unit, world, term, [], d.name, trace).result
        var j = 0
        while j < len(outcome.reads) {
            set reads = append(reads, outcome.reads[j])
            set j = j + 1
        }
        if outcome.error.code != "" {
            error = ev_note(outcome.error, "checking invariant " + d.name, d.position, d.position + 1)
            return EvResult(ev_none(), reads, error)
        }
        if outcome.value.num != 1 {
            message = d.name + ": " + gs_span(unit.file, term.start, term.after) + " evaluated to false"
            var error = Issue("Contract", "InvariantFailed", message, term.start, term.after, [])
            if world.tick == 0 {
                set error = ev_startup_notes(unit, world, d, error)
            }
            return EvResult(ev_none(), reads, error)
        }
        set i = i + 1
    }
    return EvResult(ev_bool(true), reads, gs_no_issue())
}

fn ev_init(unit: Unit, trace: Bool) -> Frame {
    ready = ev_initial_values(unit, -1)
    if ready.error.code != "" {
        return ready
    }
    tested = ev_invariants(unit, ready.world, trace)
    if tested.error.code != "" {
        issue = ev_note(tested.error, "initialization failed before tick 0", -1, -1)
        return Frame(-1, -1, ev_no_call(), ev_no_world(), tested.reads, [], [], ev_no_world(), issue)
    }
    initial = World(0, ready.world.values, true, unit.file.source)
    return Frame(-1, -1, ev_no_call(), initial, tested.reads, [], [], ev_no_world(), gs_no_issue())
}
