record AppParts {
    file: File,
    rules: List<Decl>,
    model: Bool
}

record AppUnit {
    program: Program,
    rules: Unit
}

fn app_metric(file: File, term: Term) -> Bool {
    if term.tag == "name" and (term.op == "steps_per_second" or term.op == "baseline_steps_per_second") {
        fail(syn_error(file, term.start, term.after, "InvalidMetric", "steps_per_second measures scenarios. Use throughput for native functions"))
    }
    var i = 0
    while i < len(term.args) {
        valid = app_metric(file, term.args[i])
        set i = i + 1
    }
    return true
}

fn app_parts(file: File) -> AppParts {
    var i = 0
    var level = 0
    var rules: List<Decl> = []
    var model = false
    var found = false
    var kept: List<Text> = []
    var offsets: List<Int> = []
    var first = 0
    while i + 1 < len(file.tokens) {
        key = word(file, i)
        if level == 0 and key == "optimize" and syn_is_name(word(file, i + 1)) and word(file, i + 2) == "{" {
            rule = syn_plan(file, i, syn_name(file, i + 1))
            while first < i {
                set kept = append(kept, file.tokens[first])
                set offsets = append(offsets, token_start(file, first))
                set first = first + 1
            }
            set rules = append(rules, rule)
            set first = rule.after
            set i = first
        } else {
            if key == "{" {
                set level = level + 1
            } else if key == "}" {
                set level = level - 1
            } else if level == 0 and (key == "fn" or key == "record") {
                set found = true
            } else if level == 0 and gs_model_start(file, i) {
                set model = true
            }
            set i = i + 1
        }
    }
    if model or not found or len(rules) == 0 {
        return AppParts(file, [], model or not found)
    }
    while first < len(file.tokens) {
        set kept = append(kept, file.tokens[first])
        set offsets = append(offsets, token_start(file, first))
        set first = first + 1
    }
    return AppParts(File(file.source, kept, offsets), rules, false)
}

fn app_check(file: File, parts: AppParts) -> AppUnit {
    return app_validate(file, parts, analyze(parts.file))
}

fn app_validate(file: File, parts: AppParts, program: Program) -> AppUnit {
    var i = 0
    while i < len(parts.rules) {
        d = parts.rules[i]
        if d.plan.mode != "measure" {
            fail(syn_error(file, d.start, d.after, "MissingModel", "a state search needs steps. For hardware measurements use preserve behavior"))
        }
        var j = 0
        while j < len(d.plan.opt.clauses) {
            valid = app_metric(file, d.plan.opt.clauses[j].value)
            set j = j + 1
        }
        collision = native_lookup(program, d.name)
        if collision >= 0 and program.definitions[collision].shape {
            fail(syn_error(file, d.position, d.position + 1, "DuplicateName", "choose a plan name distinct from record '" + d.name + "'"))
        }
        set i = i + 1
    }
    if len(parts.rules) == 0 {
        defaults = syn_compile("optimize measured { maximize throughput preserve behavior }")
        return AppUnit(program, defaults)
    }
    rules = syn_check(Unit(file, parts.rules, [], [], [], ev_unprepared()))
    return AppUnit(program, rules)
}

fn app_plan(unit: Unit, args: GsArgs) -> Decl {
    slot = gs_plan_for(unit, args)
    if slot < 0 {
        if gs_flag(args, "plan") {
            fail("UnknownPlan  No optimization named '" + gs_opt(args, "plan") + "'.")
        }
        fail("PlanRequired  Choose an optimization with --plan. Available names are " + text_join(gs_names(unit, "plan"), ", ") + ".")
    }
    return unit.decls[slot]
}

fn app_arguments(raw: List<Text>, first: Int) -> GsArgs {
    var flags: List<Text> = []
    var i = first
    while i < len(raw) {
        set flags = append(flags, raw[i])
        set i = i + 1
    }
    return gs_arguments(flags)
}

fn app_source(args: GsArgs) -> Text {
    reading = gs_filename(args.file, "")
    var source = os_read(args.file)
    libraries = gs_many(args, "with")
    if len(libraries) == 0 {
        plain = gs_filename(args.file, source)
        return source
    }
    var units = [gs_source_part(args.file, 0, byte_count(source))]
    var i = 0
    while i < len(libraries) {
        library = gs_filename(libraries[i], "")
        start = byte_count(source) + 1
        set source = source + "\n" + os_read(libraries[i])
        set units = append(units, gs_source_part(libraries[i], start, byte_count(source)))
        set i = i + 1
    }
    combined = gs_source_context(j_join(units), source)
    return source
}

fn app_format(file: File, parts: AppParts) -> Text {
    var sections: List<Text> = []
    var first = 0
    var i = 0
    while i < len(parts.rules) {
        d = parts.rules[i]
        if first < d.start {
            set sections = append(sections, gs_trim(fmt_native_source(gs_span(file, first, d.start))))
        }
        set sections = append(sections, gs_trim(fmt_source(gs_span(file, d.start, d.after))))
        set first = d.after
        set i = i + 1
    }
    if first < len(file.tokens) - 1 {
        set sections = append(sections, gs_trim(fmt_native_source(gs_span(file, first, len(file.tokens) - 1))))
    }
    return text_join(sections, "\n\n") + "\n"
}

fn app_report(source: Text, args: GsArgs) -> GsOutput {
    var i = 0
    while i < len(args.flags) {
        key = args.flags[i]
        if key != "json" and key != "with" {
            fail("Arguments  --" + key + " does not apply to a native source report.")
        }
        set i = i + 1
    }
    file = syn_scan(source, true)
    parts = app_parts(file)
    return app_summary(file, parts, args, true)
}

fn app_try_compile(raw: List<Text>) -> Int {
    source = os_read(raw[1])
    ctx = gs_filename(raw[7], source)
    file = syn_scan(source, true)
    parts = app_parts(file)
    if parts.model or len(parts.rules) == 0 and raw[5] == "" {
        return 4
    }
    checked = app_validate(file, parts, analyze_file(parts.file, raw[3] == "library"))
    if raw[6] == "yes" and native_lookup(checked.program, raw[2]) < 0 {
        return gs_deliver(app_report(source, GsArgs("report", raw[7], [], [], [], false, false)), false)
    }
    var assembly = ""
    if raw[3] == "library" {
        set assembly = native_library(checked.program, raw[2])
    } else if raw[3] == "bare" {
        set assembly = bare_assembly(checked.program, raw[2])
    } else {
        set assembly = reg_assembly(checked.program, raw[2], raw[5])
    }
    if raw[5] == "reuse" {
        set assembly = app_record_reuse(checked.program, raw[2], assembly)
        if assembly == "" {
            fail("NoTransformation  Reuse needs a loop, private record constructors and a nonrecursive entry with at most eight parameters.")
        }
    }
    if not os_save(raw[4], assembly + "\n", false) {
        fail("FileError  Cannot save the compiled application.")
    }
    return 0
}
