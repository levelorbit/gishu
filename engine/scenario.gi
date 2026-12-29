fn ev_unknown_scenario(name: Text) -> Issue {
    return ev_driver_error("UnknownScenario", "No scenario named `" + name + "`.")
}

fn ev_validate_inputs(d: Decl, inputs: List<Int>) -> Issue {
    if len(inputs) != len(d.params) {
        var names = ""
        var i = 0
        while i < len(d.params) {
            if i != 0 {
                set names = names + ", "
            }
            set names = names + d.params[i].name
            set i = i + 1
        }
        message = "Scenario `" + d.name + "` expects " + text(len(d.params)) + " inputs (" + names + "), received " + text(len(inputs)) + "."
        return ev_driver_error("InvalidInputs", message)
    }
    var i = 0
    while i < len(d.params) {
        choice = d.params[i]
        bounds = choice.ranges[0]
        if inputs[i] < bounds.low or inputs[i] > bounds.high {
            message = choice.name + " must be in " + text(bounds.low) + ".." + text(bounds.high) + ", received " + text(inputs[i]) + "."
            return Issue("Driver", "InvalidInputs", message, choice.position - 1, bounds.after, [])
        }
        set i = i + 1
    }
    return gs_no_issue()
}

fn ev_bind(inputs: List<Int>) -> List<Val> {
    var locals: List<Val> = []
    var i = 0
    while i < len(inputs) {
        set locals = append(locals, ev_int(inputs[i]))
        set i = i + 1
    }
    return locals
}

fn ev_cursor(start: World, inputs: List<Int>) -> EvCursor {
    return EvCursor(0, ev_bind(inputs), ev_frame(start, gs_no_issue()))
}

fn ev_scenario_issue(unit: Unit, item: Statement, error: Issue) -> Issue {
    if error.code != "ArgumentOutOfRange" {
        return error
    }
    target = unit.decls[gs_lookup(unit, item.name)]
    var i = 0
    while i < len(target.params) {
        if error.start == target.params[i].position {
            note = Issue("", "", "parameter declared here", error.start, error.after, [])
            argument = item.args[i]
            return Issue("Execution", error.code, error.message, argument.start, argument.after, append(error.notes, note))
        }
        set i = i + 1
    }
    return Issue("Execution", error.code, error.message, error.start, error.after, error.notes)
}

fn ev_advance(unit: Unit, d: Decl, cursor: EvCursor, trace: Bool) -> EvCursor {
    if cursor.pc >= len(d.body) or cursor.frame.error.code != "" {
        return cursor
    }
    item = d.body[cursor.pc]
    world = cursor.frame.world
    pc = cursor.pc + 1
    var locals = cursor.locals
    var reads: List<EvRead> = []
    var arguments_in: List<Val> = []
    var issue = gs_no_issue()
    var i = 0
    while i < len(item.args) and issue.code == "" {
        expr = item.args[i]
        result = ev_exec(unit, world, expr, locals, d.name, trace).result
        var k = 0
        while k < len(result.reads) {
            set reads = append(reads, result.reads[k])
            set k = k + 1
        }
        if result.error.code != "" {
            set issue = result.error
        } else if item.tag == "capture" {
            set locals = append(locals, result.value)
        } else if item.tag == "expect" {
            if result.value.num != 1 {
                message = "`" + gs_span(unit.file, expr.start, expr.after) + "` evaluated to false in `" + d.name + "`."
                set issue = Issue("Contract", "ExpectationFailed", message, expr.start, expr.after, [])
            }
        } else {
            set arguments_in = append(arguments_in, result.value)
        }
        set i = i + 1
    }
    if issue.code == "" and item.tag == "do" {
        attempted = ev_step(unit, world, Call(item.name, arguments_in), trace)
        var j = 0
        while j < len(attempted.reads) {
            set reads = append(reads, attempted.reads[j])
            set j = j + 1
        }
        set issue = ev_scenario_issue(unit, item, attempted.error)
        frame = Frame(item.start, item.after, attempted.call, attempted.world, reads, attempted.writes, attempted.outputs, attempted.candidate, issue)
        return EvCursor(pc, locals, frame)
    }
    observed = Frame(item.start, item.after, ev_no_call(), world, reads, [], [], ev_no_world(), issue)
    return EvCursor(pc, locals, observed)
}

fn ev_path_failure(error: Issue) -> Path {
    return Path(ev_no_world(), [], [], ev_no_world(), error)
}

fn ev_validate_scenario(unit: Unit, name: Text, inputs: List<Int>) -> Issue {
    slot = gs_lookup(unit, name)
    if slot < 0 or unit.decls[slot].tag != "scenario" {
        return ev_unknown_scenario(name)
    }
    return ev_validate_inputs(unit.decls[slot], inputs)
}

fn ev_run(unit: Unit, name: Text, inputs: List<Int>, trace: Bool) -> Path {
    invalid = ev_validate_scenario(unit, name, inputs)
    if invalid.code != "" {
        return ev_path_failure(invalid)
    }
    ready = ev_init(unit, false)
    if ready.error.code != "" {
        return ev_path_failure(ready.error)
    }
    return ev_checks(unit, unit.decls[gs_lookup(unit, name)], ready.world, inputs, trace)
}

fn ev_checks(unit: Unit, d: Decl, start: World, inputs: List<Int>, trace: Bool) -> Path {
    var cursor = ev_cursor(start, inputs)
    var frames: List<Frame> = []
    while cursor.pc < len(d.body) and cursor.frame.error.code == "" {
        set cursor = ev_advance(unit, d, cursor, trace)
        set frames = append(frames, cursor.frame)
    }
    return Path(start, frames, cursor.locals, cursor.frame.world, cursor.frame.error)
}

fn ev_driver(unit: Unit, start: World, calls: List<Call>, trace: Bool) -> Path {
    var frames: List<Frame> = []
    var world = start
    var i = 0
    while i < len(calls) {
        frame = ev_step(unit, world, calls[i], trace)
        set frames = append(frames, frame)
        if frame.error.code != "" {
            return Path(start, frames, [], world, frame.error)
        }
        set world = frame.world
        set i = i + 1
    }
    return Path(start, frames, [], world, gs_no_issue())
}

fn ev_at(path: Path, tick: Int) -> World {
    if tick == path.start.tick {
        return path.start
    }
    if tick > path.world.tick or tick < path.start.tick {
        return ev_no_world()
    }
    var i = 0
    while i < len(path.frames) {
        frame = path.frames[i]
        if frame.call.name != "" and frame.world.tick == tick and frame.error.code == "" {
            return frame.world
        }
        set i = i + 1
    }
    return ev_no_world()
}

fn ev_branch_at(paths: List<Path>, tick: Int) -> World {
    var i = len(paths)
    while i > 0 {
        set i = i - 1
        if paths[i].start.tick <= tick {
            return ev_at(paths[i], tick)
        }
    }
    return ev_no_world()
}

fn ev_ancestry(paths: List<Path>) -> List<Frame> {
    var cut = -1
    var order: List<Int> = []
    var i = len(paths)
    while i > 0 {
        set i = i - 1
        if cut < 0 or paths[i].start.tick < cut {
            set order = append(order, i)
            set cut = paths[i].start.tick
        }
    }
    var frames: List<Frame> = []
    set i = len(order)
    while i > 0 {
        set i = i - 1
        set cut = -1
        if i > 0 {
            set cut = paths[order[i - 1]].start.tick
        }
        path = paths[order[i]]
        var j = 0
        while j < len(path.frames) {
            frame = path.frames[j]
            if cut < 0 or frame.world.tick <= cut and frame.error.code == "" {
                set frames = append(frames, frame)
            } else {
                set j = len(path.frames)
            }
            set j = j + 1
        }
    }
    return frames
}
