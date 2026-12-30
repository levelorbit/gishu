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
    } else if caller != "_main" {
        set code = "\n.globl _g_" + name + code
    }
    return slice(assembly, 0, start + position) + code + slice(entry, position + byte_count(target), byte_count(entry))
}

fn app_variant(folder: Text, entry: Definition, assembly: Text, name: Text, index: Int, origin: Text) -> Bool {
    path = folder + "/" + text(index)
    var caller = "_main"
    if name == "specialized" {
        set caller = "_g_main"
    }
    if assembly != "" {
        ordinary = app_save(path + ".s", assembly)
        timer = app_save(path + ".clock.s", app_instrument(assembly, entry, false, caller))
        counted = app_save(path + ".count.s", app_instrument(assembly, entry, true, caller))
    }
    label = app_save(path + ".name", name)
    target = app_save(path + ".entry", entry.name)
    source = app_save(path + ".identity", origin)
    return true
}

fn app_candidate(folder: Text, entry: Definition, target: Text, source: Text, path: Text, label: Text, index: Int) -> Bool {
    checking = gs_filename(path, source)
    parsed = syn_scan(source, true)
    alternate = app_parts(parsed)
    if alternate.model {
        fail("IncompatibleCandidate  Expected a native function implementation in " + path + ".")
    }
    other = app_check(parsed, alternate).program
    replacement = app_entry(other, target)
    if not app_compatible(entry, replacement) {
        fail("IncompatibleCandidate  Expected the same parameter and result types for " + entry.name + " in " + path + ".")
    }
    code = compile_native(other, replacement.name)
    saved = app_save(folder + "/" + text(index) + ".gi", source)
    return app_variant(folder, replacement, code, label, index, gs_id(source))
}

fn app_native_options(args: GsArgs) -> Bool {
    var allowed = ["candidate", "samples", "plan", "save-builds", "rounds", "allow-tradeoffs"]
    if args.action == "compare" {
        set allowed = ["without", "candidate-entry", "save-witnesses", "challenge", "expect-difference", "max-slowdown-percent"]
    } else if args.action == "explain" {
        set allowed = ["why", "save-witnesses", "challenge"]
    }
    var i = 0
    while i < len(args.flags) {
        key = args.flags[i]
        if not gs_has(["with", "entry", "inputs", "arg", "cases", "workloads", "timeout", "max-memory", "json"], key) and not gs_has(allowed, key) {
            fail("Arguments  --" + key + " does not apply to a native function experiment.")
        }
        if gs_has(["save-builds", "samples", "workloads", "save-witnesses"], key) and args.values[i] == "" {
            fail("Arguments  Expected a path after --" + key + ".")
        }
        set i = i + 1
    }
    return true
}

fn app_prepare(raw: List<Text>) -> Int {
    folder = raw[1]
    profile = raw[2]
    args = app_arguments(raw, 3)
    source = app_source(args)
    file = syn_scan(source, true)
    parts = app_parts(file)
    if parts.model {
        if args.action == "explain" {
            fail("Arguments  --why requires native functions. Use trace to inspect model dependencies.")
        }
        if profile == "native" {
            fail("UnsupportedProfile  Use the simulate profile for a model.")
        }
        if args.action == "compare" {
            valid = app_model_compare_options(args)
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
    options = app_native_options(args)
    if gs_flag(args, "max-slowdown-percent") {
        timing = app_save(folder + "/compare-clock", text(gs_number(args, "max-slowdown-percent", 0)))
    }
    app = app_check(file, parts)
    entry = app_target(app, args)
    baseline = compile_native(app.program, entry.name)
    if gs_flag(args, "challenge") {
        if gs_flag(args, "arg") or gs_flag(args, "inputs") or gs_flag(args, "workloads") {
            fail("Arguments  Choose --challenge or supply concrete inputs and ranges.")
        }
        if gs_number(args, "cases", 100) <= 0 {
            fail("InvalidLimit  Use --cases with a positive number.")
        }
    } else {
        schedule = app_schedule(folder, entry, args, true)
    }
    limits = gs_limits(args)
    saved = app_save(folder + "/original.gi", source)
    if gs_flag(args, "with") {
        parts_saved = app_save(folder + "/original.parts", j_join(gs_context_parts(os_current())))
    }
    origin = gs_id(source)
    stock = app_variant(folder, entry, baseline, "native", 0, origin)
    if args.action == "compare" or args.action == "explain" {
        return app_prepare_compare(folder, app.program, entry, args)
    }
    var generated = [baseline]
    var sources: List<Text> = []
    var seeds = ""
    var variants = ["register", "inline", "reuse"]
    passes = app_passes()
    var k = 0
    while k < len(passes) {
        set variants = append(variants, passes[k])
        set k = k + 1
    }
    var i = 0
    while i < len(variants) {
        name = variants[i]
        var implementation = ""
        var rewritten = ""
        if app_source_variant(name) {
            set rewritten = app_rewrite(app.program, name)
            if rewritten != "" {
                set implementation = compile_native(analyze(scan(rewritten)), entry.name)
            }
        } else if name == "reuse" {
            set implementation = app_record_reuse(app.program, entry.name, baseline)
        } else {
            set implementation = reg_assembly(app.program, entry.name, name)
        }
        if implementation != "" {
            var slot = 0
            while slot < len(generated) and generated[slot] != implementation {
                set slot = slot + 1
            }
            var identity = origin
            if rewritten != "" {
                set identity = gs_id(rewritten)
                if slot == len(generated) or limits.timeout != 0 and not gs_has(sources, identity) {
                    var path = text(slot)
                    if slot < len(generated) {
                        set path = name
                    }
                    saved_source = app_save(folder + "/" + path + ".gi", rewritten)
                    set sources = append(sources, identity)
                    set seeds = seeds + "\n" + text(slot) + " " + name + " " + path
                }
            }
            if slot == len(generated) {
                emitted = app_variant(folder, entry, implementation, name, slot, identity)
                set generated = append(generated, implementation)
            }
        }
        set i = i + 1
    }
    var count = len(generated)
    if limits.timeout != 0 and text_find(baseline, " _gi_put\n") >= 0 {
        smaller = app_variant(folder, entry, "", "chunks64", count, origin)
        larger = app_variant(folder, entry, "", "chunks512", count + 1, origin)
        set count = count + 2
    }
    if seeds != "" and limits.timeout != 0 {
        refine = app_save(folder + "/refine", text(len(generated)) + "\n" + text(count) + seeds)
    }
    candidates = gs_many(args, "candidate")
    set i = 0
    while i < len(candidates) {
        path = candidates[i]
        candidate = app_source(GsArgs("optimize", path, [], args.flags, args.values, args.json, false))
        emitted = app_candidate(folder, entry, entry.name, candidate, path, "alternative " + text(i + 1), count + i)
        set i = i + 1
    }
    number = app_save(folder + "/count", text(count + len(candidates)))
    return 0
}

fn app_target(app: AppUnit, args: GsArgs) -> Definition {
    if args.action == "compare" or args.action == "explain" {
        if gs_flag(args, "entry") {
            return app_entry(app.program, gs_opt(args, "entry"))
        }
        if native_lookup(app.program, "main") >= 0 {
            return app_entry(app.program, "main")
        }
    }
    return app_subject(app, app_plan(app.rules, args), args)
}

fn app_rewrite(program: Program, variant: Text) -> Text {
    return app_rewrite_for(program, variant, "!")
}

fn app_declaration(file: File, d: Definition) -> Text {
    if not d.shape and d.body == d.end {
        return gs_span(file, d.start - 1, d.end)
    }
    return gs_span(file, d.start, d.end)
}

fn app_rewritten(source: Text, export: Text) -> Program {
    program = analyze_file(scan(source), export != "!")
    if export == "!" {
        return program
    }
    return native_exposed_layouts(program, export)
}

fn app_rewrite_for(program: Program, variant: Text, export: Text) -> Text {
    if gs_find(variant, "+") >= 0 {
        if not app_source_variant(variant) {
            fail("UnknownVariant  Choose two compatible source transformations.")
        }
        parts = gs_split(variant, 43)
        first = app_rewrite_for(program, parts[0], export)
        if first == "" {
            return ""
        }
        return app_rewrite_for(app_rewritten(first, export), parts[1], export)
    }
    var steps = [variant]
    if variant == "series" {
        set steps = ["stream", "series"]
    } else if variant == "indexed" or variant == "postings" {
        set steps = ["lookup", variant, "unpack"]
    } else if variant == "fused" {
        set steps = ["lookup", "adaptive", "unpack", "memo", "stream", "series"]
    }
    var current = program
    var result = ""
    var i = 0
    while i < len(steps) {
        rewritten = app_transform(current, steps[i], export)
        if rewritten != "" {
            set result = rewritten
            if i + 1 < len(steps) {
                set current = app_rewritten(result, export)
            }
        } else if steps[i] == variant {
            return ""
        }
        set i = i + 1
    }
    return result
}

fn app_transform(program: Program, variant: Text, export: Text) -> Text {
    if variant == "snapshots" {
        return app_snapshots(program)
    }
    if variant == "specialize" {
        return app_specialize(program, export)
    }
    if variant == "unpack" {
        return app_unpack(program, export)
    }
    if variant == "lookup" {
        return app_lookup(program)
    }
    if variant == "indexed" or variant == "postings" {
        return cache_history(program, cache_prefix(program.file), variant)
    }
    var sections: List<Text> = []
    var i = 0
    var changed = false
    var prefix = ""
    if variant == "memo" or variant == "adaptive" {
        set prefix = cache_prefix(program.file)
        if variant == "adaptive" {
            history = cache_history(program, prefix, variant)
            if history != "" {
                return history
            }
        }
    }
    while i < len(program.definitions) {
        d = program.definitions[i]
        var replacement = ""
        if variant == "compact" {
            if not d.shape and d.body != d.end and cache_budget(program.file, d) {
                set replacement = app_compress(program, d)
            }
        } else if variant == "capacity" {
            if not d.shape and d.body != d.end and ir_body_fits(program.file, d) and cache_budget(program.file, d) {
                edits = app_capacity(program.file, backend_body(program, d).lines, [])
                set replacement = cache_emit(program.file, d, edits)
            }
        } else if variant == "stream" {
            set replacement = fusion_rewrite(program, d)
            if replacement == "" {
                set replacement = cache_patterns(program, d)
            }
        } else if variant == "series" {
            set replacement = series_rewrite(program, d)
            if replacement == "" {
                set replacement = app_tally(program, d)
            }
        } else if prefix != "" {
            if not d.shape and d.body != d.end and cache_budget(program.file, d) {
                edits = cache_loop(program, backend_body(program, d).lines, prefix, variant == "adaptive")
                set replacement = cache_emit(program.file, d, edits)
            }
        } else {
            fail("UnknownVariant  Choose a source transformation.")
        }
        if replacement == "" {
            set sections = append(sections, app_declaration(program.file, d))
        } else {
            set changed = true
            set sections = append(sections, replacement)
        }
        set i = i + 1
    }
    if not changed {
        return ""
    }
    return text_join(sections, "\n\n") + "\n"
}

fn app_requested_rewrite(program: Program, variant: Text, export: Text) -> Text {
    candidate = app_rewrite_for(program, variant, export)
    if candidate == "" {
        fail("NoTransformation  No eligible code was found for --variant " + variant + ".")
    }
    return candidate
}

fn app_emit_rewrite(path: Text, variant: Text, shown: Text, export: Text) -> Int {
    source = os_read(path)
    ctx = gs_filename(shown, source)
    file = syn_scan(source, true)
    parts = app_parts(file)
    if parts.model {
        fail("UnsupportedTarget  Source variants require native functions.")
    }
    parsed = analyze_file(parts.file, export != "!")
    app = app_validate(file, parts, native_exposed_layouts(parsed, export))
    validated = native_validate(app.program)
    if export != "!" and export != "" {
        entry = app_entry(app.program, export)
        if entry.body == entry.end {
            fail("MissingEntry  Choose an export with a Hellfire body.")
        }
    }
    candidate = app_requested_rewrite(app.program, variant, export)
    checked = native_validate(app_rewritten(candidate, export))
    return os_print(1, candidate)
}
