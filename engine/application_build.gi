fn app_save(path: Text, data: Text) -> Bool {
    if not os_save(path, data, false) {
        fail("FileError  Cannot prepare a private experiment file.")
    }
    return true
}

fn app_entry(program: Program, name: Text) -> Definition {
    slot = native_lookup(program, name)
    if slot < 0 or program.definitions[slot].shape {
        fail("MissingEntry  No function named '" + name + "'. Choose one with --entry.")
    }
    entry = program.definitions[slot]
    return entry
}

fn app_subject(app: AppUnit, plan: Decl, args: GsArgs) -> Definition {
    if gs_flag(args, "entry") {
        return app_entry(app.program, gs_opt(args, "entry"))
    }
    definitions = app.program.definitions
    if app.program.file.source == app.rules.file.source and native_lookup(app.program, plan.name) >= 0 {
        return app_entry(app.program, plan.name)
    }
    if native_lookup(app.program, "main") >= 0 {
        return app_entry(app.program, "main")
    }
    var i = 0
    var selected = -1
    while i < len(definitions) {
        if not definitions[i].shape {
            if selected >= 0 {
                fail("MissingEntry  Choose a function to measure with --entry.")
            }
            set selected = i
        }
        set i = i + 1
    }
    if selected >= 0 {
        return definitions[selected]
    }
    fail("MissingEntry  Expected a function to measure.")
}

fn app_compatible(base: Definition, replacement: Definition) -> Bool {
    if base.result != replacement.result or len(base.fields) != len(replacement.fields) {
        return false
    }
    var i = 0
    while i < len(base.fields) {
        if base.fields[i].kind != replacement.fields[i].kind {
            return false
        }
        set i = i + 1
    }
    return true
}

fn app_clock(entry: Definition) -> Text {
    arity = len(entry.fields)
    result = "_" + pointer_flag(entry.result) + "\n"
    if arity > 8 {
        return "\nmov x8, #" + text((arity - 8) * 8) + "\nbl _gi_clock_stack" + result
    }
    return "\nbl _gi_clock_" + text((arity + 1) / 2) + result
}

fn app_instrument(assembly: Text, subject: Definition, count: Bool, caller: Text) -> Text {
    name = subject.name
    start = gs_find(assembly, "\n" + caller + ":\n")
    if start < 0 {
        fail("MissingEntry  Missing command entry point for " + name + ".")
    }
    entry = slice(assembly, start, byte_count(assembly))
    target = "\nbl _g_" + name + "\n"
    position = gs_find(entry, target)
    if position < 0 {
        fail("MissingEntry  Cannot time the function " + name + ".")
    }
    var code = app_clock(subject)
    if count {
        set code = "\nbl _gi_count_start" + target + "bl _gi_count_stop\n"
    }
    return slice(assembly, 0, start + position) + code + slice(entry, position + byte_count(target), byte_count(entry))
}

fn app_variant(folder: Text, entry: Definition, assembly: Text, name: Text, index: Int, origin: Text) -> Bool {
    path = folder + "/" + text(index)
    var caller = "_main"
    if name == "specialized" {
        set caller = "_g_main"
    }
    ordinary = app_save(path + ".s", assembly)
    timer = app_save(path + ".clock.s", app_instrument(assembly, entry, false, caller))
    counted = app_save(path + ".count.s", app_instrument(assembly, entry, true, caller))
    label = app_save(path + ".name", name)
    source = app_save(path + ".identity", origin)
    return true
}

fn app_prepare(raw: List<Text>) -> Int {
    folder = raw[1]
    profile = raw[2]
    args = app_arguments(raw, 3)
    source = app_source(args)
    context = gs_filename(args.file, source)
    file = syn_scan(source, true)
    parts = app_parts(file)
    if parts.model {
        if profile == "native" {
            fail("UnsupportedProfile  Use the simulate profile to optimize a model.")
        }
        checked = ev_engine(syn_compile(source), args.bytecode)
        if gs_flag(args, "specialize") {
            return sp_prepare(folder, checked, args)
        }
        return gs_deliver(gs_commands(checked, args), args.json)
    }
    if profile == "simulate" {
        fail("UnsupportedProfile  Use the native profile to measure a function.")
    }
    var i = 0
    while i < len(args.flags) {
        key = args.flags[i]
        if not gs_has(["with", "entry", "inputs", "arg", "candidate", "cases", "samples", "timeout", "max-memory", "json", "plan", "save-builds"], key) {
            fail("Arguments  --" + key + " does not apply to a native function experiment.")
        }
        if (key == "save-builds" or key == "samples") and args.values[i] == "" {
            fail("Arguments  Expected a path after --" + key + ".")
        }
        set i = i + 1
    }
    app = app_check(file, parts)
    plan = app_plan(app.rules, args)
    entry = app_subject(app, plan, args)
    baseline = compile_native(app.program, entry.name)
    domain = app_inputs(entry, args)
    limits = gs_limits(args)
    saved = app_save(folder + "/original.gi", source)
    target = app_save(folder + "/entry", entry.name)
    origin = gs_id(source)
    stock = app_variant(folder, entry, baseline, "native", 0, origin)
    var generated = [baseline]
    variants = ["register", "inline", "series", "stream"]
    set i = 0
    while i < len(variants) {
        implementation = reg_assembly(app.program, entry.name, variants[i])
        if not gs_has(generated, implementation) {
            emitted = app_variant(folder, entry, implementation, variants[i], len(generated), origin)
            set generated = append(generated, implementation)
        }
        set i = i + 1
    }
    candidates = gs_many(args, "candidate")
    set i = 0
    while i < len(candidates) {
        path = candidates[i]
        candidate = app_source(GsArgs("optimize", path, [], args.flags, args.values, args.json, false))
        checking = gs_filename(path, candidate)
        parsed = syn_scan(candidate, true)
        alternate = app_parts(parsed)
        if alternate.model {
            fail("IncompatibleCandidate  Expected a native function implementation in " + path + ".")
        }
        other = app_check(parsed, alternate).program
        replacement = app_entry(other, entry.name)
        if not app_compatible(entry, replacement) {
            fail("IncompatibleCandidate  Expected the same parameter and result types for " + entry.name + " in " + path + ".")
        }
        code = compile_native(other, entry.name)
        emitted = app_variant(folder, entry, code, "alternative " + text(i + 1), len(generated) + i, gs_id(candidate))
        set i = i + 1
    }
    number = app_save(folder + "/count", text(len(generated) + len(candidates)))
    return 0
}

fn app_rewrite(program: Program, variant: Text) -> Text {
    if variant == "series" {
        fused = app_transform(program, "stream")
        if fused != "" {
            return app_transform(analyze(scan(fused)), "series")
        }
    }
    return app_transform(program, variant)
}

fn app_transform(program: Program, variant: Text) -> Text {
    var sections: List<Text> = []
    var i = 0
    var changed = false
    while i < len(program.definitions) {
        d = program.definitions[i]
        var replacement = ""
        if variant == "stream" {
            set replacement = fusion_rewrite(program.file, d)
        } else if variant == "series" {
            set replacement = series_rewrite(program.file, d)
        } else {
            fail("UnknownVariant  Choose series or stream.")
        }
        if replacement == "" {
            set sections = append(sections, gs_span(program.file, d.start, d.end))
        } else {
            set changed = true
            set sections = append(sections, replacement)
        }
        set i = i + 1
    }
    if not changed {
        return ""
    }
    return gs_join(sections, "\n\n") + "\n"
}

fn app_emit_rewrite(path: Text, variant: Text, shown: Text) -> Int {
    source = os_read(path)
    ctx = gs_filename(shown, source)
    file = syn_scan(source, true)
    app = app_check(file, app_parts(file))
    validated = compile_native(app.program, "")
    candidate = app_rewrite(app.program, variant)
    if candidate == "" {
        fail("NoTransformation  No eligible loop was found for --variant " + variant + ".")
    }
    checked = compile_native(analyze(scan(candidate)), "")
    return os_print(1, candidate)
}
