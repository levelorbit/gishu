record GsAttempt {
    run: GsRun,
    error: Issue
}

fn gs_same_failure(unit: Unit, a: Issue, b: Issue) -> Bool {
    return a.category == b.category and a.code == b.code and a.start == b.start and a.after == b.after and cp_checking(unit, a) == cp_checking(unit, b)
}

fn red_invalid(issue: Issue) -> GsAttempt {
    return GsAttempt(GsRun("", [], [ev_path_failure(issue)]), issue)
}

fn red_execute(unit: Unit, settings: ExSettings, inputs: List<ExInput>, trace: Bool) -> GsAttempt {
    if settings.error.code != "" {
        return red_invalid(settings.error)
    }
    start = ev_init(unit, false)
    if start.error.code != "" {
        return red_invalid(start.error)
    }
    var world = start.world
    var positions = model_initial(settings)
    var frames: List<Frame> = []
    var problem = gs_no_issue()
    var i = 0
    while i < len(inputs) {
        if problem.code != "" {
            return red_invalid(ex_problem("AfterFailure", "History continues after the first failure at attempt " + text(i) + "."))
        }
        input = inputs[i]
        accepted = ex_advance(unit, settings, world, positions, input)
        if accepted.error.code != "" {
            return red_invalid(accepted.error)
        }
        if not accepted.allowed {
            message = ev_show_call(input.call) + " is ineligible at tick " + text(world.tick) + " in the selected model."
            return red_invalid(ex_problem("IneligibleEvent", message))
        }
        set positions = accepted.positions
        frame = ev_step(unit, world, input.call, trace)
        set world = frame.world
        set problem = frame.error
        if trace {
            set frames = append(frames, frame)
        }
        set i = i + 1
    }
    run = GsRun("", [], [Path(start.world, frames, [], world, problem)])
    return GsAttempt(run, gs_no_issue())
}

fn gs_attempt_inputs(unit: Unit, settings: ExSettings, inputs: List<ExInput>) -> GsAttempt {
    return red_execute(unit, settings, inputs, true)
}

fn gs_execute_inputs(unit: Unit, settings: ExSettings, inputs: List<ExInput>) -> GsRun {
    attempt = gs_attempt_inputs(unit, settings, inputs)
    if attempt.error.code != "" {
        fail(gs_fault(unit.file, attempt.error))
    }
    return attempt.run
}
