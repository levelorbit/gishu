fn gs_quantity(n: Int, label: Text) -> Text {
    if n == 1 {
        return "1 " + label
    }
    return vr_group(text(n)) + " " + label + "s"
}

fn gs_type_json(kind: Text) -> Text {
    if list_type(kind) {
        return "{\"List\":" + gs_type_json(element(kind)) + "}"
    }
    return j_quote(kind)
}

fn gs_lints(unit: Unit, file: Text, json: Bool) -> Text {
    var items: List<Text> = []
    var i = 0
    while i < len(unit.warnings) {
        warning = gs_issue(unit.file, unit.warnings[i])
        if json {
            set items = append(items, warning)
        } else {
            set items = append(items, "\nWarning  " + gs_explain(file, unit.file.source, warning))
        }
        set i = i + 1
    }
    if json {
        return j_join(items)
    }
    return text_join(items, "")
}

fn gs_check(unit: Unit, args: GsArgs) -> GsOutput {
    if gs_flag(args, "entry") or gs_flag(args, "against") or gs_flag(args, "no-alloc") or gs_flag(args, "library") {
        fail("Arguments  --entry, --library, --against and --no-alloc apply to native functions. Use --strict to enforce model warnings.")
    }
    scenarios = gs_names(unit, "scenario")
    plans = gs_names(unit, "plan")
    lints = gs_lints(unit, args.file, args.json)
    var status = "PASS"
    if gs_flag(args, "strict") and len(unit.warnings) > 0 {
        set status = "FAIL"
    }
    if args.json {
        var types: List<Text> = []
        var i = 0
        while i < len(unit.decls) {
            d = unit.decls[i]
            if d.result != "" and d.tag != "type" {
                set types = append(types, j_quote(d.name) + ":" + gs_type_json(d.result))
            }
            set i = i + 1
        }
        var data = "{\"status\":" + j_quote(status) + ",\"program_id\":" + j_quote(gs_id(unit.file.source)) + ",\"declarations\":" + text(len(unit.decls))
        set data = data + ",\"scenarios\":" + gs_strings(scenarios) + ",\"plans\":" + gs_strings(plans) + ",\"lints\":" + lints
        return GsOutput(gs_exit(status), data + ",\"types\":{" + text_join(types, ",") + "}}")
    }
    return GsOutput(gs_exit(status), status + "  " + args.file + "  " + gs_quantity(len(unit.decls), "declaration") + "   " + gs_quantity(len(scenarios), "scenario") + "   " + gs_quantity(len(plans), "plan") + lints)
}

fn gs_check_native(source: Text, args: GsArgs) -> GsOutput {
    file = syn_scan(source, true)
    parts = app_parts(file)
    return app_summary(file, parts, args, false)
}

fn app_summary(file: File, parts: AppParts, args: GsArgs, report: Bool) -> GsOutput {
    library = gs_flag(args, "library")
    validated = app_validate(file, parts, analyze_file(parts.file, library))
    program = validated.program
    audit = inf_analyze(program, gs_opt(args, "entry"), inf_cutoff(file, args), gs_flag(args, "no-alloc"), library, gs_flag(args, "against"))
    findings = inf_report(audit, args)
    var status = "PASS"
    var result = 0
    var extra = findings.details
    if findings.blocking > 0 {
        set status = "FAIL"
        set result = 1
    }
    if report {
        formatted = app_format(file, parts) == file.source
        if not formatted {
            set status = "FAIL"
            set result = 1
        }
        set extra = extra + ",\"mode\":\"native\",\"static_checks\":\"PASS\",\"formatted\":" + text(formatted)
    }
    if args.json {
        var types: List<Text> = []
        var i = 0
        while i < len(program.definitions) {
            d = program.definitions[i]
            set types = append(types, j_quote(d.name) + ":" + gs_type_json(d.result))
            set i = i + 1
        }
        var plans: List<Text> = []
        if len(parts.rules) > 0 {
            set plans = gs_names(validated.rules, "plan")
        }
        var data = "{\"status\":" + j_quote(status) + extra + ",\"program_id\":" + j_quote(gs_id(file.source)) + ",\"declarations\":" + text(len(program.definitions) + len(plans))
        return GsOutput(result, data + ",\"scenarios\":[],\"plans\":" + gs_strings(plans) + ",\"lints\":" + findings.lints + ",\"types\":{" + text_join(types, ",") + "}}")
    }
    if report {
        return GsOutput(result, "Formatting " + status + "   static checks PASS   " + gs_quantity(len(parts.rules), "optimization") + "\n" + args.file + findings.details + findings.lints)
    }
    var summary = status + "  " + args.file
    if not gs_native(file.source) {
        set summary = summary + "  " + gs_quantity(len(program.definitions), "declaration") + "   0 scenarios   0 plans"
    }
    return GsOutput(result, summary + findings.details + findings.lints)
}

fn gs_format(source: Text, args: GsArgs) -> GsOutput {
    var formatted = ""
    if gs_native(source) {
        file = syn_scan(source, true)
        parts = app_parts(file)
        if len(parts.rules) > 0 {
            set formatted = app_format(file, parts)
        } else {
            set formatted = fmt_native_source(source)
        }
    } else {
        set formatted = fmt_source(source)
    }
    differs = formatted != source
    check_only = gs_flag(args, "check")
    stdout = gs_flag(args, "stdout")
    var status = "PASS"
    var out = "PASS  " + args.file + " is formatted"
    var shown = "null"
    if stdout {
        set out = formatted
        set shown = j_quote(formatted)
    } else if check_only and differs {
        set status = "FAIL"
        set out = "FAIL  " + args.file + " needs formatting"
    } else if differs {
        if args.file == "-" {
            fail("FileError  Use --stdout for standard input.")
        }
        if os_read(args.file) != source {
            fail("FileError  Source changed while formatting. Retry on the current file.")
        }
        if not os_save(args.file, formatted, true) {
            fail("FileError  Cannot replace " + args.file + ".")
        }
        set out = "Formatted " + args.file
    }
    if args.json {
        set out = "{\"status\":" + j_quote(status) + ",\"changed\":" + text(differs and not check_only and not stdout) + ",\"needs_formatting\":" + text(differs and (check_only or stdout)) + ",\"source\":" + shown + "}"
    }
    return GsOutput(gs_exit(status), out)
}

fn gs_verify(unit: Unit, args: GsArgs) -> GsOutput {
    limits = gs_limits(args)
    report = vr_verify(unit, gs_many(args, "scenario"), limits)
    if report.error.code != "" {
        fail(gs_fault(unit.file, report.error))
    }
    var out = ""
    if args.json {
        set out = vr_json(unit, report)
    } else {
        set out = vr_render_file(unit, report, args.file)
    }
    if report.status == "FAIL" {
        save = gs_opt(args, "save-failure")
        if save != "" {
            saved = gs_save(save, gs_verification_trace(unit, report, limits))
            if not args.json {
                set out = out + "\nTrace saved to " + save
            }
        }
        witness = gs_witness(unit, report)
        if args.json {
            set out = gs_extend(out, "\"trace\":" + gs_optional(save))
            if len(witness.paths) > 0 {
                set out = gs_extend(out, "\"witness\":" + gs_view_json(unit, witness, [], -1, true))
            }
        } else if len(witness.paths) > 0 {
            set out = out + "\n\n" + gs_view_text(unit, args.file, witness, [], -1, false)
        }
    }
    return GsOutput(gs_exit(report.status), out)
}

fn gs_solution(unit: Unit, args: GsArgs, prove: Bool) -> GsOutput {
    if gs_flag(args, "rounds") or gs_flag(args, "workloads") {
        fail("Arguments  --rounds and --workloads apply only to native function experiments.")
    }
    if gs_flag(args, "specialize") {
        fail("Arguments  Run hellfire optimize on the model source to compile a scenario.")
    }
    if gs_flag(args, "save-builds") {
        fail("Arguments  Use --save-builds with a native function or --specialize. For a model frontier, use --save-witnesses.")
    }
    profile = gs_plan_for(unit, args)
    if profile >= 0 and unit.decls[profile].plan.mode == "measure" {
        return exp_run(unit, args, unit.decls[profile])
    }
    if gs_flag(args, "scenario") or gs_flag(args, "inputs") or gs_flag(args, "cases") or gs_flag(args, "samples") or gs_flag(args, "entry") or gs_flag(args, "arg") or gs_flag(args, "candidate") or gs_flag(args, "allow-tradeoffs") {
        fail("Arguments  These options need a measured implementation plan. Use preserve behavior inside optimize.")
    }
    if profile >= 0 and unit.decls[profile].plan.mode == "pareto" {
        return gs_pareto(unit, args, prove)
    }
    if gs_flag(args, "save-witnesses") {
        fail("Arguments  Use --save-solution for a single objective.")
    }
    result = sol_search(unit, gs_options(args), gs_option(args, "algorithm", "bfs"), prove, args.json)
    if result.error.code != "" {
        fail(gs_fault(unit.file, result.error))
    }
    var save = ""
    if result.witness.tick >= 0 and gs_flag(args, "save-solution") {
        set save = gs_opt(args, "save-solution")
        goal = sol_json_record(unit, result)
        trace = gs_event_trace(unit, result.settings, result.witness.inputs, goal, "null")
        verified = gs_replay_record(unit, trace)
        saved = gs_save(save, trace)
    }
    var out = sol_render(unit, result, args.json)
    if args.json {
        set out = gs_extend(out, "\"trace\":" + gs_optional(save))
    } else if save != "" {
        set out = out + "\nSolution trace saved to " + save
    }
    if result.status == "FOUND" and prove and not result.proven {
        return GsOutput(3, out)
    }
    return GsOutput(gs_exit(result.status), out)
}

fn gs_event_options(args: GsArgs) -> Bool {
    var i = 0
    while i < len(args.flags) {
        if gs_has(["plan", "depth", "futures", "seed", "max-text", "max-list", "max-frontier", "model", "models", "require-model"], args.flags[i]) {
            return true
        }
        set i = i + 1
    }
    return false
}

fn gs_event_scope(unit: Unit, args: GsArgs) -> Bool {
    if gs_event_options(args) {
        if gs_flag(args, "scenario") {
            fail("ConflictingInputs  Choose a scenario or an event plan for this run.")
        }
        return true
    }
    return not gs_flag(args, "scenario") and len(gs_names(unit, "scenario")) == 0
}
