fn gs_replay_workload(unit: Unit, raw: Text) -> GsRun {
    kind = j_str(j_get(raw, "kind"))
    if kind == "driver" {
        fields = gs_fields(raw, ["kind", "calls"], 2)
        if j_char(j_get(raw, "calls"), 0) != 91 {
            fail("InvalidTrace  Expected a driver call sequence.")
        }
        calls = gs_read_calls(j_get(raw, "calls"))
        run = gs_driver_run(unit, calls, true)
        if len(run.paths[0].frames) != len(calls) and run.paths[0].start.tick >= 0 {
            fail("ReplayMismatch  Driver continued after the first failed call.")
        }
        return run
    }
    if kind != "scenario" {
        fail("InvalidTrace  Expected a driver or scenario workload.")
    }
    fields = gs_fields(raw, ["kind", "name", "inputs"], 3)
    name = j_str(j_get(raw, "name"))
    if name == "" or j_char(j_get(raw, "inputs"), 0) != 91 {
        fail("InvalidTrace  Expected a scenario name and inputs.")
    }
    values = j_array(j_get(raw, "inputs"))
    var inputs: List<Int> = []
    var i = 0
    while i < len(values) {
        if not j_int(values[i]) {
            fail("InvalidTrace  Expected a scenario input of type Int.")
        }
        set inputs = append(inputs, j_num(values[i]))
        set i = i + 1
    }
    path = ev_run(unit, name, inputs, true)
    if path.start.tick < 0 and gs_status(path.error) != "FAIL" {
        fail(gs_fault(unit.file, path.error))
    }
    return GsRun(name, inputs, [path])
}

fn gs_replay_search(unit: Unit, workload: Text, search: Text, expected: Text) -> GsRun {
    fields = gs_fields(search, ["settings", "inputs", "reduction", "goal"], 2)
    goal = gs_nonempty(j_get(search, "goal"))
    reduction = gs_nonempty(j_get(search, "reduction"))
    settings = gs_frozen_settings(unit, j_get(search, "settings"), goal)
    if goal != "null" and reduction != "null" {
        fail("ReplayMismatch  A goal witness cannot also be a reduction of a failed history.")
    }
    var prior = gs_no_issue()
    var full_inputs: List<ExInput> = []
    inputs = ex_inputs(j_get(search, "inputs"))
    same = gs_difference(j_get(search, "inputs"), ex_json_inputs(inputs), "original", 0, "inputs")
    if reduction != "null" {
        schema = gs_fields(reduction, ["original_inputs", "original", "budget", "attempts"], 4)
        if gs_trace_uint(j_get(reduction, "attempts")) > gs_trace_uint(j_get(reduction, "budget")) {
            fail("ReplayMismatch  Reduction attempts exceed the recorded budget.")
        }
        set full_inputs = ex_inputs(j_get(reduction, "original_inputs"))
        before = gs_difference(j_get(reduction, "original_inputs"), ex_json_inputs(full_inputs), "before reduction", 0, "inputs")
    }
    mismatch = gs_event_limits(settings.options.limits.max_steps, inputs, full_inputs, reduction)
    if mismatch != "" {
        fail("ReplayMismatch  " + mismatch)
    }
    if reduction != "null" {
        full = gs_execute_inputs(unit, settings, full_inputs)
        checked = gs_compare_record(unit, j_get(reduction, "original"), gs_active(full), "", "before reduction")
        set prior = gs_active(full).error
    }
    run = gs_execute_inputs(unit, settings, inputs)
    active = gs_active(run)
    if reduction != "null" and (prior.code == "" or active.error.code == "" or not gs_same_failure(unit, prior, active.error)) {
        fail("ReplayMismatch  The reduced history does not preserve the original failing check and operation.")
    }
    inputs_match = gs_difference(workload, gs_workload(run), "original", 0, "recorded inputs")
    replayed = gs_compare_record(unit, expected, active, "", "original")
    if goal != "null" {
        verified = gs_verify_goal(unit, settings, goal, active)
    }
    return run
}

fn gs_original_run(unit: Unit, trace: Text, workload: Text, search: Text, verification: Text) -> GsRun {
    if search != "null" {
        return gs_replay_search(unit, workload, search, j_get(trace, "original"))
    }
    run = gs_replay_workload(unit, workload)
    if run.paths[0].start.tick < 0 {
        fail("ReplayMismatch  The recorded initial world could not be published.")
    }
    valid = gs_compare_record(unit, j_get(trace, "original"), run.paths[0], run.name, "original")
    if verification != "null" {
        mismatch = gs_verification_limits(unit, verification, run)
        if mismatch != "" {
            fail("ReplayMismatch  " + mismatch)
        }
    }
    return run
}

fn gs_replay_record(unit: Unit, trace: Text) -> GsRun {
    identity = gs_check_identity(unit.file.source, trace)
    schema = gs_fields(trace, ["trace_version", "language_version", "program_id", "source", "workload", "original", "branches", "search", "verification"], 7)
    workload = j_get(trace, "workload")
    verification = gs_nonempty(j_get(trace, "verification"))
    search = gs_nonempty(j_get(trace, "search"))
    if verification != "null" {
        if search != "null" {
            fail("ReplayMismatch  A trace cannot describe both verification and an event search.")
        }
        valid = gs_verification_matches(unit, verification, workload)
    }
    var run = gs_original_run(unit, trace, workload, search, verification)
    if j_char(j_get(trace, "branches"), 0) != 91 {
        fail("InvalidTrace  Expected a branch sequence.")
    }
    branches = j_array(j_get(trace, "branches"))
    var i = 0
    while i < len(branches) {
        pair = j_array(branches[i])
        if len(pair) != 2 {
            fail("InvalidTrace  Each branch must contain a fork and its record.")
        }
        fork = pair[0]
        fields = gs_fields(fork, ["tick", "calls"], 2)
        tick = gs_trace_uint(j_get(fork, "tick"))
        if j_char(j_get(fork, "calls"), 0) != 91 {
            fail("InvalidTrace  Expected calls in the fork record.")
        }
        calls = gs_read_calls(j_get(fork, "calls"))
        branch = ev_driver(unit, gs_at(run, tick), calls, true)
        if len(branch.frames) != len(calls) {
            fail("ReplayMismatch  A fork continued after the first failed call.")
        }
        valid = gs_compare_record(unit, pair[1], branch, "", "fork " + text(i + 1))
        set run = GsRun(run.name, run.inputs, append(run.paths, branch))
        set i = i + 1
    }
    return run
}

fn gs_replay_startup(unit: Unit, args: GsArgs, trace: Text) -> GsOutput {
    schema = gs_fields(trace, ["trace_version", "language_version", "program_id", "source", "request", "initialization_error"], 6)
    request = j_get(trace, "request")
    kind = j_str(j_get(request, "kind"))
    if kind == "run" {
        fields = gs_fields(request, ["kind", "workload"], 2)
        run = gs_replay_workload(unit, j_get(request, "workload"))
    } else if kind == "verify" {
        fields = gs_fields(request, ["kind", "verification"], 2)
        valid = gs_verification_matches(unit, j_get(request, "verification"), "")
    } else if kind == "explore" {
        fields = gs_fields(request, ["kind", "settings"], 2)
        settings = gs_frozen_settings(unit, j_get(request, "settings"), "null")
    } else {
        fail("InvalidTrace  Unknown initialization request.")
    }
    ready = ev_init(unit, false)
    problem = gs_issue(unit.file, ready.error)
    expected = j_get(trace, "initialization_error")
    if ready.error.code == "" or not j_equal(problem, expected) {
        fail("ReplayMismatch  Divergence before tick 0. Expected " + expected + ", observed " + problem + ".")
    }
    if args.action == "trace" {
        return gs_trace_query(unit, args, GsRun("", [], []))
    }
    if args.action == "shrink" {
        fail("UnsupportedHistory  Initialization failed before tick 0. There are no event inputs to reduce.")
    }
    if gs_flag(args, "at") or gs_flag(args, "fork-at") or gs_flag(args, "inspect") {
        fail("HistoryUnavailable  Initialization failed before tick 0. No world is available to inspect or fork.")
    }
    id = gs_id(unit.file.source)
    if args.json {
        return GsOutput(0, "{\"status\":\"PASS\",\"match\":true,\"program_id\":" + j_quote(id) + ",\"request\":" + request + ",\"recorded\":{\"status\":\"FAIL\",\"initialization_error\":" + problem + ",\"committed\":null,\"outputs\":[]}}")
    }
    return GsOutput(0, "MATCH  " + args.file + "  " + id + "\nRecorded outcome FAIL  Initialization failed before tick 0. No world was published.\n" + gs_explain(gs_context_file(os_current()), unit.file.source, problem))
}

fn gs_replay_view(unit: Unit, args: GsArgs, trace: Text, run: GsRun) -> GsOutput {
    search = gs_nonempty(j_get(trace, "search"))
    verification = gs_nonempty(j_get(trace, "verification"))
    at = gs_number(args, "at", -1)
    inspect = gs_many(args, "inspect")
    file = gs_context_file(os_current())
    id = gs_id(unit.file.source)
    var out = ""
    if args.json {
        set out = "{\"match\":true,\"program_id\":" + j_quote(id) + ",\"search\":" + search + ",\"verification\":" + verification + ",\"recorded\":" + gs_view_json(unit, run, inspect, at, true)
    } else {
        set out = "MATCH  " + args.file + "  " + id + "\nRecorded outcome " + gs_view_text(unit, file, run, inspect, at, true)
        goal = j_get(search, "goal")
        if goal != "" and goal != "null" {
            query = j_get(goal, "query")
            var history = "\n"
            if len(run.paths) > 1 {
                set history = "\nOriginal witness   "
            }
            if j_get(query, "clauses") != "" {
                set out = out + history + "Feasible endpoint verified at tick " + j_get(goal, "tick")
            } else {
                set out = out + history + "Goal verified at tick " + j_get(goal, "tick") + "   " + j_str(j_get(query, "goal"))
            }
            if gs_nonempty(j_get(goal, "score")) != "null" {
                set out = out + "   score " + j_get(goal, "score")
            }
        }
    }
    var status = "PASS"
    if gs_flag(args, "fork-at") {
        continuation = gs_fork(unit, args, run)
        set status = gs_status(gs_active(continuation).error)
        save = gs_opt(args, "save-trace")
        if save != "" {
            saved = gs_save(save, gs_trace(unit, continuation, search, verification))
        }
        if args.json {
            set out = out + ",\"continuation\":" + gs_view_json(unit, continuation, inspect, -1, true) + ",\"trace\":" + gs_optional(save)
        } else {
            set out = out + "\n\nDriver continuation from tick " + gs_opt(args, "fork-at") + "\n" + gs_view_text(unit, file, continuation, inspect, -1, true)
            if save != "" {
                set out = out + "\nTrace with branch saved to " + save
            }
        }
    }
    if args.json {
        set out = out + ",\"status\":" + j_quote(status) + "}"
    }
    return GsOutput(gs_exit(status), out)
}

fn gs_trace_query(unit: Unit, args: GsArgs, run: GsRun) -> GsOutput {
    if gs_flag(args, "outline") {
        if gs_supplied(args) {
            fail("ConflictingInputs  An outline does not take runtime inputs.")
        }
        return GsOutput(0, tr_run(unit, "", true, GsRun("", [], []), args.json))
    }
    return GsOutput(0, tr_run(unit, args.extra[0], false, run, args.json))
}

fn gs_load_trace(args: GsArgs) -> GsOutput {
    if args.action == "trace" and gs_supplied(args) {
        fail("ConflictingInputs  A saved trace already supplies its own inputs.")
    }
    trace = j_parse(os_read(args.file))
    return gs_open_trace(args, trace)
}

fn gs_open_trace(args: GsArgs, trace: Text) -> GsOutput {
    if j_char(j_get(trace, "source"), 0) != 34 or j_char(j_get(trace, "program_id"), 0) != 34 {
        fail("InvalidTrace  Missing embedded source or program identity.")
    }
    var source = j_str(j_get(trace, "source"))
    var file = args.file + " [embedded]"
    if gs_flag(args, "source") {
        set file = gs_opt(args, "source")
        set source = app_source(GsArgs("replay", file, [], args.flags, args.values, args.json, args.bytecode))
    } else if gs_flag(args, "with") {
        fail("Arguments  Use --with together with --source.")
    }
    ctx = gs_filename(file, source)
    identity = gs_check_identity(source, trace)
    if j_get(trace, "kind") == "\"native_call\"" {
        validated = app_trace_fields(trace)
        if args.action == "trace" {
            return gs_native_trace(source, args)
        }
        fail("UnsupportedHistory  A native function call has no step history to shrink or fork.")
    }
    return gs_model_trace(ev_engine(syn_compile(source), args.bytecode), args, trace)
}

fn gs_model_trace(unit: Unit, args: GsArgs, trace: Text) -> GsOutput {
    if j_get(trace, "initialization_error") != "" {
        return gs_replay_startup(unit, args, trace)
    }
    run = gs_replay_record(unit, trace)
    if args.action == "trace" {
        return gs_trace_query(unit, args, run)
    }
    if args.action == "shrink" {
        return gs_shrink(unit, args, trace, run)
    }
    return gs_replay_view(unit, args, trace, run)
}
