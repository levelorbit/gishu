record GsView {
    run: GsRun,
    names: List<Text>,
    workload: Text,
    outputs: List<Val>,
    frames: List<Frame>
}

fn gs_snapshot(unit: Unit, run: GsRun, inspect: List<Text>, json: Bool) -> GsView {
    frames = ev_ancestry(run.paths)
    var workload = ""
    if json {
        set workload = gs_workload(run)
    }
    return GsView(run, gs_inspect_names(unit, frames, inspect), workload, gs_outputs(frames), frames)
}

fn gs_stream(unit: Unit, args: GsArgs) -> GsView {
    if args.action == "run" and not gs_flag(args, "save-trace") and not gs_flag(args, "save-failure") and not gs_flag(args, "fork-at") and not gs_flag(args, "at") {
        return gs_collect(unit, args, false)
    }
    return gs_snapshot(unit, gs_execute(unit, args), gs_many(args, "inspect"), args.json)
}

fn gs_collect(unit: Unit, args: GsArgs, retain: Bool) -> GsView {
    driver = gs_flag(args, "driver") or gs_flag(args, "call")
    var name = ""
    var inputs: List<Int> = []
    if driver and not gs_flag(args, "fork-at") {
        if gs_flag(args, "scenario") or gs_flag(args, "inputs") {
            fail("ConflictingInputs  Use simulate --fork-at T to continue a scenario with driver calls.")
        }
    } else {
        set name = gs_scenario(unit, args)
        set inputs = gs_inputs(args)
        issue = ev_validate_scenario(unit, name, inputs)
        if issue.code != "" {
            fail(gs_fault(unit.file, issue))
        }
    }
    ready = ev_init(unit, false)
    if ready.error.code != "" {
        if name != "" and gs_status(ready.error) != "FAIL" {
            fail(gs_fault(unit.file, ready.error))
        }
        run = GsRun(name, inputs, [ev_path_failure(ready.error)])
        return GsView(run, [], "", [], [])
    }
    return gs_flow(unit, args, ready.world, name, inputs, retain)
}

fn gs_flow(unit: Unit, args: GsArgs, start: World, name: Text, inputs: List<Int>, retain: Bool) -> GsView {
    slot = gs_lookup(unit, name)
    raw = gs_many(args, "call")
    driver = gs_opt(args, "driver")
    lines = name == "" and driver != ""
    var handle = 0
    if lines {
        set handle = os_open_input(driver)
    }
    var cursor = ev_cursor(start, inputs)
    var frames: List<Frame> = []
    var names = gs_many(args, "inspect")
    var outputs: List<Val> = []
    var calls: List<Text> = []
    var done = false
    while not done and cursor.frame.error.code == "" {
        if slot >= 0 {
            d = unit.decls[slot]
            if cursor.pc < len(d.body) {
                set cursor = ev_advance(unit, d, cursor, true)
            } else {
                set done = true
            }
        } else {
            var call = ev_no_call()
            if lines {
                var line = os_next_line(handle)
                while line != "" and gs_trim(line) == "" {
                    set line = os_next_line(handle)
                }
                if line == "" {
                    set done = true
                } else {
                    set call = gs_read_call(j_parse(line))
                }
            } else if cursor.pc < len(raw) {
                set call = gs_parse_call(raw[cursor.pc])
            } else {
                set done = true
            }
            if not done {
                set cursor = EvCursor(cursor.pc + 1, [], ev_step(unit, cursor.frame.world, call, true))
            }
        }
        if not done {
            frame = cursor.frame
            if retain or frame.error.code != "" {
                set frames = append(frames, frame)
            }
            if not retain {
                set names = gs_inspect_names(unit, [frame], names)
                if slot < 0 and args.json and frame.call.name != "" {
                    set calls = append(calls, gs_call_json(frame.call))
                }
                var i = 0
                while i < len(frame.outputs) {
                    set outputs = append(outputs, frame.outputs[i])
                    set i = i + 1
                }
            }
        }
    }
    if lines {
        closed = os_close_input(handle)
    }
    path = Path(start, frames, cursor.locals, cursor.frame.world, cursor.frame.error)
    run = GsRun(name, inputs, [path])
    var workload = ""
    if not retain and args.json {
        if slot < 0 {
            set workload = "{\"kind\":\"driver\",\"calls\":" + j_join(calls) + "}"
        } else {
            set workload = gs_workload(run)
        }
    }
    return GsView(run, names, workload, outputs, frames)
}
