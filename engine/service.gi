fn gs_start(unit: Unit, args: GsArgs) -> GsOutput {
    initialized = ev_init(unit, false)
    id = gs_id(unit.file.source)
    if initialized.error.code == "" {
        if args.json {
            return GsOutput(0, "{\"status\":\"PASS\",\"program_id\":" + j_quote(id) + ",\"committed\":" + gs_world(unit, initialized.world) + ",\"outputs\":[]}")
        }
        return GsOutput(0, "PASS  Initialization at tick 0. No steps or scenarios declared.\n" + id)
    }
    error = gs_issue(unit.file, initialized.error)
    response = gs_problem(args.file, unit.file.source, error, args.json)
    var out = response.body
    save = gs_opt(args, "save-failure")
    if response.status == 1 and save != "" {
        request = "{\"kind\":\"run\",\"workload\":{\"kind\":\"driver\",\"calls\":[]}}"
        saved = gs_save(save, gs_startup(unit, request, initialized.error))
        if not args.json {
            set out = out + "\nInitialization trace saved to " + save
        }
    }
    if args.json {
        set out = gs_extend(out, "\"program_id\":" + j_quote(id) + ",\"initialization_error\":" + error + ",\"trace\":" + gs_optional(save))
    }
    return GsOutput(response.status, out)
}

fn gs_report(unit: Unit, args: GsArgs) -> GsOutput {
    formatted = fmt_source(unit.file.source) == unit.file.source
    var mode = "initialization"
    var result = GsOutput(0, "")
    if not gs_event_scope(unit, args) {
        set mode = "verification"
        set result = gs_verify(unit, args)
    } else if gs_event_options(args) or len(gs_names(unit, "step")) > 0 {
        plans = gs_names(unit, "plan")
        var name = gs_opt(args, "plan")
        if name == "" and len(plans) == 1 {
            set name = plans[0]
        }
        id = gs_plan_slot(unit, name)
        if not gs_flag(args, "save-failure") and id >= 0 and unit.decls[id].plan.mode != "" and unit.decls[id].plan.mode != "measure" {
            set mode = "solution"
            set result = gs_solution(unit, args, true)
        } else {
            set mode = "exploration"
            set result = gs_explore(unit, args)
        }
    } else {
        set result = gs_start(unit, args)
    }
    var status = result.status
    if not formatted and status == 0 {
        set status = 1
    }
    lints = gs_lints(unit, args.file, args.json)
    if args.json {
        labels = ["PASS", "FAIL", "INVALID", "INCOMPLETE"]
        fields = j_keys(result.body)
        var data = "{\"mode\":" + j_quote(mode) + ",\"status\":" + j_quote(labels[status]) + ",\"static_checks\":\"PASS\",\"formatted\":" + text(formatted)
        set data = data + ",\"lints\":" + lints + "," + j_quote(mode + "_status") + ":" + j_get(result.body, "status")
        var i = 0
        while i < len(fields) {
            key = fields[i]
            if key != "status" {
                set data = data + "," + j_quote(key) + ":" + j_get(result.body, key)
            }
            set i = i + 1
        }
        return GsOutput(status, data + "}")
    }
    var format_status = "PASS"
    if not formatted {
        set format_status = "FAIL"
    }
    summary = "Formatting " + format_status + "   static checks PASS   " + gs_quantity(len(unit.warnings), "warning")
    return GsOutput(status, summary + lints + "\n" + result.body)
}

fn gs_commands(unit: Unit, args: GsArgs) -> GsOutput {
    action = args.action
    if action == "call" or action == "run" or action == "simulate" {
        return gs_concrete(unit, args)
    }
    if action == "verify" {
        return gs_verify(unit, args)
    }
    if action == "explore" {
        return gs_explore(unit, args)
    }
    if action == "solve" or action == "optimize" {
        return gs_solution(unit, args, gs_flag(args, "prove"))
    }
    if action == "bench" {
        return gs_bench(unit, args)
    }
    if action == "report" {
        return gs_report(unit, args)
    }
    if action == "trace" {
        var run = GsRun("", [], [])
        if gs_supplied(args) and not gs_flag(args, "outline") {
            set run = gs_execute(unit, args)
            if gs_active(run).start.tick < 0 {
                fail(gs_fault(unit.file, gs_active(run).error))
            }
        }
        return gs_trace_query(unit, args, run)
    }
    if action == "probe" {
        return pr_run(unit, args.extra[0], gs_many(args, "arg"), gs_limits(args), gs_opt(args, "save-failure"), args.json)
    }
    if action == "compare" {
        if gs_flag(args, "without") {
            return om_run(unit, gs_opt(args, "without"), gs_many(args, "scenario"), gs_options(args), args.json, gs_event_scope(unit, args))
        }
        source = app_source(GsArgs("compare", args.extra[0], [], args.flags, args.values, args.json, args.bytecode))
        before = gs_filename(args.extra[0], source)
        candidate = ev_engine(syn_compile(source), args.bytecode)
        restored = gs_filename(args.file, unit.file.source)
        return cp_run(unit, candidate, gs_options(args), gs_opt(args, "save-witnesses"), args.json)
    }
    fail("Arguments  Unknown command '" + action + "'. Run hellfire --help.")
}

fn gs_dispatch(args: GsArgs, profile: Text) -> GsOutput {
    if profile != "" and not gs_has(["check", "call", "run"], args.action) {
        fail("UnsupportedProfile  Use the simulate profile for " + args.action + ".")
    }
    if profile != "" and gs_flag(args, "backend") {
        fail("UnsupportedProfile  Choose the simulate profile to select a model backend.")
    }
    if args.action == "replay" or args.action == "shrink" or args.action == "trace" and gs_ends(args.file, ".gtrace") {
        return gs_load_trace(args)
    }
    return gs_source_command(args, profile, app_source(args))
}

fn gs_source_command(args: GsArgs, profile: Text, source: Text) -> GsOutput {
    ctx = gs_filename(args.file, source)
    if profile != "" {
        var entry = ""
        if args.action == "call" {
            set entry = args.extra[0]
        } else if args.action == "run" {
            set entry = "main"
            if gs_flag(args, "call") {
                set entry = gs_parse_call(gs_opt(args, "call")).name
            }
        }
        file = syn_scan(source, true)
        parts = app_parts(file)
        if profile == "bare" and parts.model {
            validated = bare_assembly(bare_program(source), entry)
        } else {
            program = app_check(file, parts).program
            if profile == "bare" {
                validated = bare_assembly(program, entry)
            } else {
                validated = compile_native(program, entry)
            }
        }
        if args.action == "check" {
            return gs_check_native(source, args)
        }
    }
    if args.action == "fmt" {
        return gs_format(source, args)
    }
    if args.action == "trace" and gs_native(source) {
        return gs_native_trace(source, args)
    }
    if args.action == "check" and gs_native(source) {
        return gs_check_native(source, args)
    }
    if args.action == "report" and gs_native(source) {
        return app_report(source, args)
    }
    checked = syn_compile(source)
    if args.action == "check" {
        return gs_check(checked, args)
    }
    return gs_commands(ev_engine(checked, args.bytecode), args)
}

fn gs_tool() -> Int {
    raw = os_args()
    if len(raw) == 4 and raw[0] == "@rewrite" {
        return app_emit_rewrite(raw[1], raw[2], raw[3])
    }
    if len(raw) == 8 and raw[0] == "@ordinary" {
        return app_try_compile(raw)
    }
    if len(raw) >= 4 and raw[0] == "@unit" {
        args = app_arguments(raw, 2)
        return gs_deliver(gs_source_command(args, "", os_read(raw[1])), args.json)
    }
    if len(raw) > 2 and raw[0] == "@evidence" {
        return app_evidence(raw, false)
    }
    if len(raw) > 2 and raw[0] == "@observe" {
        return app_evidence(raw, true)
    }
    if len(raw) > 2 and raw[0] == "@prepare" {
        return app_prepare(raw)
    }
    if len(raw) > 2 and raw[0] == "@collect" {
        return app_collect(raw)
    }
    if len(raw) >= 8 and raw[0] == "@function" {
        return gs_prepare_function(raw)
    }
    if len(raw) == 4 and raw[0] == "@result" {
        return gs_function_output(raw[2], raw[3] == "0")
    }
    if len(raw) == 2 and raw[0] == "@native" {
        if gs_native(os_read(raw[1])) {
            return 0
        }
        return 1
    }
    if len(raw) > 0 and raw[0] == "@pack" {
        return gs_pack(raw)
    }
    var profile = ""
    var flags = raw
    if len(raw) >= 3 and raw[0] == "@profile" {
        set profile = raw[1]
        set flags = []
        var i = 2
        while i < len(raw) {
            set flags = append(flags, raw[i])
            set i = i + 1
        }
    }
    args = gs_arguments(flags)
    if args.action == "lsp" {
        return index_server()
    }
    return gs_deliver(gs_dispatch(args, profile), args.json)
}
