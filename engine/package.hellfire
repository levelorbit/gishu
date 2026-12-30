fn gs_quoted_source(s: Text) -> Text {
    var out = "\""
    var start = 0
    var i = 0
    while i < byte_count(s) {
        c = byte_at(s, i)
        if c == 34 or c == 92 or c == 10 or c == 13 or c == 9 {
            set out = out + slice(s, start, i)
            set start = i + 1
            if c == 10 {
                set out = out + "\\n"
            } else if c == 13 {
                set out = out + "\\r"
            } else if c == 9 {
                set out = out + "\\t"
            } else {
                set out = out + "\\" + slice(s, i, start)
            }
        } else if line_break(s, i) {
            set out = out + slice(s, start, i) + "\" + os_scalar("
            if c == 194 {
                set out = out + "133"
                set start = i + 2
            } else if byte_at(s, i + 2) == 168 {
                set out = out + "8232"
                set start = i + 3
            } else {
                set out = out + "8233"
                set start = i + 3
            }
            set out = out + ") + \""
        }
        set i = i + 1
    }
    return out + slice(s, start, i) + "\""
}

fn gs_pack(raw: List<Text>) -> Int {
    if len(raw) < 3 {
        fail("Arguments  Expected the model and its name.")
    }
    source = os_read(raw[1])
    ctx = gs_filename(raw[2], source)
    unit = syn_compile(source)
    var command = "report"
    if gs_has(gs_names(unit, "fn"), "main") {
        set command = "run"
    }
    var defaults: List<Text> = []
    var i = 3
    while i < len(raw) {
        if raw[i] == "--plan" {
            if i + 1 >= len(raw) {
                fail("Arguments  Expected a plan name.")
            }
            plan = gs_plan_slot(unit, raw[i + 1])
            if plan < 0 or unit.decls[plan].tag != "plan" {
                fail("UnknownPlan  No simulation plan named '" + raw[i + 1] + "'.")
            }
            if unit.decls[plan].plan.mode == "measure" {
                set command = "optimize"
            } else if unit.decls[plan].plan.mode != "" {
                set command = "solve"
            } else {
                set command = "explore"
            }
        }
        set defaults = append(defaults, raw[i])
        set i = i + 1
    }
    var configuration = [command, raw[2]]
    var names: List<Text> = []
    set i = 0
    while i < len(defaults) {
        set names = append(names, gs_quoted_source(defaults[i]))
        set configuration = append(configuration, defaults[i])
        set i = i + 1
    }
    parsed = gs_arguments(configuration)
    if command == "solve" or command == "explore" {
        settings = ex_settings(unit, gs_options(parsed))
        if settings.error.code != "" {
            fail(settings.error.code + "  " + settings.error.message)
        }
    } else if command == "optimize" and len(defaults) > 2 {
        fail("Arguments  Search limits and proof options do not apply to a measurement plan.")
    }
    var code = "\nfn gs_embedded() -> Int {\n    source = " + gs_quoted_source(source)
    set code = code + "\n    return gs_launch(source, " + gs_quoted_source(raw[2]) + ", " + j_quote(command) + ", [" + text_join(names, ", ") + "])\n}\n"
    return os_print(1, code)
}

fn gs_embedded_trace(source: Text, file: Text, raw: List<Text>) -> Int {
    args = gs_arguments(raw)
    if gs_flag(args, "source") or gs_flag(args, "with") {
        fail("Arguments  This executable supplies the source for replay.")
    }
    if args.action == "trace" and gs_supplied(args) {
        fail("ConflictingInputs  A saved trace already supplies its own inputs.")
    }
    trace = j_parse(os_read(args.file))
    ctx = gs_filename(file, source)
    verified = gs_check_identity(source, trace)
    unit = ev_engine(syn_compile(source), args.bytecode)
    return gs_deliver(gs_model_trace(unit, args, trace), args.json)
}

fn gs_embedded_overridden(raw: List<Text>, flag: Text) -> Bool {
    var i = 0
    while i < len(raw) {
        if raw[i] == flag or gs_starts(raw[i], flag + "=") {
            return true
        }
        set i = i + 1
    }
    return false
}

fn gs_launch(source: Text, file: Text, command: Text, defaults: List<Text>) -> Int {
    raw = os_args()
    if len(raw) > 0 and (raw[0] == "replay" or raw[0] == "shrink" or raw[0] == "trace" and len(raw) > 1 and gs_ends(raw[1], ".gtrace")) {
        return gs_embedded_trace(source, file, raw)
    }
    var start = 0
    var options = defaults
    var action = command
    if len(raw) > 0 and gs_has(["check", "call", "run", "simulate", "verify", "explore", "solve", "optimize", "bench", "trace", "probe", "report", "compare"], raw[0]) {
        set action = raw[0]
        set options = []
        set start = 1
    }
    var args = [action, file]
    var i = 0
    while i < len(options) {
        if not gs_embedded_overridden(raw, options[i]) {
            set args = append(args, options[i])
            if options[i] != "--prove" and options[i] != "--json" and i + 1 < len(options) {
                set args = append(args, options[i + 1])
            }
        }
        if options[i] != "--prove" and options[i] != "--json" {
            set i = i + 1
        }
        set i = i + 1
    }
    set i = start
    while i < len(raw) {
        set args = append(args, raw[i])
        set i = i + 1
    }
    parsed = gs_arguments(args)
    if gs_flag(parsed, "with") {
        fail("Arguments  Include additional definitions when building the executable.")
    }
    ctx = gs_filename(file, source)
    checked = syn_compile(source)
    if action == "check" {
        return gs_deliver(gs_check(checked, parsed), parsed.json)
    }
    return gs_deliver(gs_commands(ev_engine(checked, parsed.bytecode), parsed), parsed.json)
}
