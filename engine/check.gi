record CheckParameters {
    params: List<ParamSpec>,
    locals: List<Binding>
}

record CheckBody {
    lines: List<Statement>,
    locals: List<Binding>
}

fn check_label(tag: Text) -> Text {
    if tag == "fn" {
        return "function"
    }
    return tag
}

fn check_invalid(file: File, i: Int, code: Text, message: Text, d: Decl) -> Text {
    note = syn_note(d.position, d.position + 1, check_label(d.tag) + " `" + d.name + "` declared here")
    return syn_related(file, i, i + 1, code, message, note)
}

fn check_binding(program: CheckProgram, locals: List<Binding>, name: Text, kind: Text, pos: Int) -> Binding {
    global = check_find(program, name)
    if global >= 0 {
        d = program.unit.decls[global]
        fail(syn_related(program.unit.file, pos, pos + 1, "Shadowing", "`" + name + "` shadows a top-level " + check_label(d.tag), syn_note(d.position, d.position + 1, "first declared here")))
    }
    local = slot_of(locals, name)
    if local >= 0 {
        first = locals[local].position
        fail(syn_related(program.unit.file, pos, pos + 1, "DuplicateName", "`" + name + "` is already in scope", syn_note(first, first + 1, "first declared here")))
    }
    return native_binding(name, kind, false, pos)
}

fn check_range(file: File, bounds: RangeSpec, start: Int) -> RangeSpec {
    if bounds.low > bounds.high {
        fail(syn_error(file, start, bounds.after, "InvalidRange", "range " + text(bounds.low) + ".." + text(bounds.high) + " must be ascending"))
    }
    return bounds
}

fn check_parameters(scope: CheckScope, d: Decl) -> CheckParameters {
    var params: List<ParamSpec> = []
    var locals: List<Binding> = []
    var i = 0
    while i < len(d.params) {
        p = d.params[i]
        var ranges = p.ranges
        if p.domain != "" {
            pos = p.position + 2
            slot = check_origin(CheckScope(scope.program, scope.types, scope.owner, locals), p.domain, pos, "type")
            target = scope.program.unit.decls[slot]
            if target.tag != "type" {
                fail(check_invalid(scope.program.unit.file, pos, "InvalidType", "expected a named integer range", target))
            }
            set ranges = target.ranges
        } else if d.tag == "scenario" {
            checked = check_range(scope.program.unit.file, p.ranges[0], p.position - 1)
        }
        set params = append(params, ParamSpec(p.name, p.kind, p.domain, ranges, p.position))
        set locals = append(locals, check_binding(scope.program, locals, p.name, p.kind, p.position))
        set i = i + 1
    }
    return CheckParameters(params, locals)
}

fn check_param_after(p: ParamSpec) -> Int {
    return p.position + 3 + byte_count(p.kind) / 6 * 3
}

fn check_step_target(scope: CheckScope, name: Text, pos: Int, context: Text) -> Decl {
    slot = check_origin(scope, name, pos, "call")
    target = scope.program.unit.decls[slot]
    if target.tag != "step" {
        fail(check_invalid(scope.program.unit.file, pos, "InvalidCall", "only a step can follow `" + context + "`", target))
    }
    return target
}

fn check_line(scope: CheckScope, line: Statement) -> Statement {
    tag = line.tag
    var args: List<Term> = []
    var yes: List<Statement> = []
    var no: List<Statement> = []
    if tag == "do" {
        d = check_step_target(scope, line.name, line.position, "do")
        set args = check_args(scope, d, line.position, line.args)
    } else if tag == "next" {
        target = check_origin(scope, line.name, line.position, "write")
        d = scope.program.unit.decls[target]
        if d.tag != "state" {
            fail(check_invalid(scope.program.unit.file, line.position, "InvalidTarget", "only a state can be written by `next`", d))
        }
        set args = [check_expect_at(scope, line.args[0], scope.types[target], "write to `" + line.name + "`", d.position, d.position + 1)]
    } else if tag == "if" {
        set args = [check_expect(scope, line.args[0], "Bool", "`if` condition")]
        set yes = check_body(scope, line.yes).lines
        set no = check_body(scope, line.no).lines
    } else if tag == "expect" {
        set args = [check_expect(scope, line.args[0], "Bool", "`expect`")]
    } else {
        set args = [check_infer(scope, line.args[0]).node]
    }
    return Statement(tag, line.name, line.position, args, yes, no, line.start, line.after)
}

fn check_body(scope: CheckScope, lines: List<Statement>) -> CheckBody {
    var locals = scope.locals
    var body: List<Statement> = []
    var i = 0
    while i < len(lines) {
        line = lines[i]
        if line.tag == "capture" {
            value = check_infer(CheckScope(scope.program, scope.types, scope.owner, locals), line.args[0])
            set locals = append(locals, check_binding(scope.program, locals, line.name, value.kind, line.position))
            set body = append(body, Statement(line.tag, line.name, line.position, [value.node], [], [], line.start, line.after))
        } else {
            set body = append(body, check_line(CheckScope(scope.program, scope.types, scope.owner, locals), line))
        }
        set i = i + 1
    }
    return CheckBody(body, locals)
}

fn check_event_ranges(program: CheckProgram, d: Decl, item: PlanEvent) -> Bool {
    file = program.unit.file
    if len(item.ranges) == 0 {
        return true
    }
    if len(item.ranges) != len(d.params) {
        fail(check_arity(file, item.position, len(item.ranges), len(d.params), d.position))
    }
    var i = 0
    while i < len(item.ranges) {
        p = d.params[i]
        r = item.ranges[i]
        if p.kind != "Int" {
            fail(syn_related(file, r.start, r.after, "TypeMismatch", "event ranges require Int parameters, but `" + p.name + "` has type " + p.kind, syn_note(p.position, check_param_after(p), "parameter declared here")))
        }
        valid = check_range(file, r, r.start)
        ranges = check_param_range(program, p)
        if len(ranges) > 0 {
            bounds = ranges[0]
            if r.low < bounds.low or r.high > bounds.high {
                fail(syn_related(file, r.start, r.after, "InvalidRange", "range " + text(r.low) + ".." + text(r.high) + " exceeds " + p.domain + " (" + text(bounds.low) + ".." + text(bounds.high) + ")", syn_note(bounds.start, bounds.after, "parameter range declared here")))
            }
        }
        set i = i + 1
    }
    return true
}

fn check_has_step(unit: Unit) -> Bool {
    var i = 0
    while i < len(unit.decls) {
        if unit.decls[i].tag == "step" {
            return true
        }
        set i = i + 1
    }
    return false
}

fn check_plan(scope: CheckScope, d: Decl) -> PlanSpec {
    unit = scope.program.unit
    file = unit.file
    plan = d.plan
    var pos = d.position + 2
    while word(file, pos) == "depth" or word(file, pos) == "futures" {
        key = word(file, pos)
        if key == "depth" and plan.horizon == 0 or key == "futures" and plan.budget == 0 {
            fail(syn_error(file, pos + 2, pos + 3, "InvalidLimit", "plan `" + d.name + "` requires a positive " + key + " limit"))
        }
        set pos = pos + 3
    }
    if plan.mode != "measure" and len(plan.events) == 0 and not check_has_step(unit) {
        fail(syn_error(file, d.position, d.position + 1, "NoSteps", "a simulation plan requires at least one step"))
    }
    var selected = check_fill(len(unit.decls), -1)
    var events: List<PlanEvent> = []
    var i = 0
    while i < len(plan.events) {
        item = plan.events[i]
        slot = check_origin(scope, item.name, item.position, "call")
        target = unit.decls[slot]
        if target.tag != "step" {
            fail(check_invalid(file, item.position, "InvalidCall", "only a step can follow `event`", target))
        }
        first = selected[slot]
        if first >= 0 {
            fail(syn_related(file, item.position, item.position + 1, "DuplicateEvent", "step `" + item.name + "` is already selected in this plan", syn_note(first, first + 1, "first selected here")))
        }
        set selected = put(selected, slot, item.position)
        valid = check_event_ranges(scope.program, target, item)
        var condition = gs_none()
        if item.condition.tag != "" {
            set condition = check_expect(scope, item.condition, "Bool", "`when` filter")
        }
        set events = append(events, PlanEvent(item.name, item.ranges, condition, item.position, item.after))
        set i = i + 1
    }
    var goal = gs_none()
    var score = gs_none()
    var hint = gs_none()
    if plan.goal.tag != "" {
        set goal = check_expect(scope, plan.goal, "Bool", "simulation goal")
    }
    if plan.score.tag != "" {
        set score = check_expect(scope, plan.score, "Int", "simulation objective")
    }
    if plan.hint.tag != "" {
        set hint = check_expect(scope, plan.hint, "Int", "simulation heuristic")
    }
    if plan.mode == "pareto" or plan.mode == "measure" {
        return opt_check_plan(scope, plan, events, goal, hint)
    }
    return PlanSpec(plan.horizon, plan.budget, events, plan.mode, goal, score, hint, plan.opt)
}

fn check_declaration(program: CheckProgram, kinds: List<Text>, owner: Int) -> Decl {
    d = program.unit.decls[owner]
    scope = CheckScope(program, kinds, owner, [])
    var result = d.result
    var params = d.params
    var body = d.body
    var value = d.value
    var plan = d.plan
    if d.tag == "type" {
        valid = check_range(program.unit.file, d.ranges[0], d.ranges[0].start)
    } else if d.tag == "state" or d.tag == "capture" or d.tag == "link" {
        checked = check_infer(scope, d.value)
        set result = checked.kind
        set value = checked.node
    } else if d.tag == "invariant" {
        set result = "Bool"
        set value = check_expect(scope, d.value, "Bool", "invariant")
    } else if d.tag == "plan" {
        set plan = check_plan(scope, d)
    } else {
        inputs = check_parameters(scope, d)
        set params = inputs.params
        actions = check_body(CheckScope(program, kinds, owner, inputs.locals), body)
        set body = actions.lines
        if d.tag == "fn" {
            set value = check_expect_at(CheckScope(program, kinds, owner, actions.locals), d.value, d.result, "function result", d.position, d.position + 1)
        }
    }
    return Decl(d.tag, d.name, d.position, result, params, body, value, d.ranges, plan, d.start, d.after)
}

fn syn_check(unit: Unit) -> Unit {
    program = CheckProgram(unit, check_names(unit))
    schedule = check_schedule(program)
    var kinds: List<Text> = []
    while len(kinds) < len(unit.decls) {
        set kinds = append(kinds, "")
    }
    var order: List<Int> = []
    var links: List<Int> = []
    var checked = unit.decls
    var i = 0
    while i < len(schedule) {
        slot = schedule[i]
        item = check_declaration(program, kinds, slot)
        set kinds = put(kinds, slot, item.result)
        set checked = put(checked, slot, item)
        if item.tag == "state" or item.tag == "capture" {
            set order = append(order, slot)
        } else if item.tag == "link" {
            set links = append(links, slot)
        }
        set i = i + 1
    }
    layout = ev_layout(checked, program.names, links)
    resolved = Unit(unit.file, checked, order, [], [], layout)
    warnings = check_lints(CheckProgram(resolved, program.names))
    return Unit(unit.file, checked, order, warnings, [], layout)
}

fn syn_compile(source: Text) -> Unit {
    return syn_check(syn_parse(source))
}
