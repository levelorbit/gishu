record SpRequest {
    rule: Decl,
    scene: Decl,
    inputs: List<Int>,
    total: Int,
    limit: Int
}

fn sp_request(unit: Unit, args: GsArgs) -> SpRequest {
    slot = gs_plan_for(unit, args)
    if slot < 0 or unit.decls[slot].plan.mode != "measure" {
        fail("MeasurementRequired  Choose an optimize plan with a speedup target or preserve behavior for --specialize.")
    }
    rule = unit.decls[slot]
    name = exp_scenario(unit, args, rule)
    inputs = gs_inputs(args)
    error = ev_validate_scenario(unit, name, inputs)
    if error.code != "" {
        fail(gs_fault(unit.file, error))
    }
    scene = unit.decls[gs_lookup(unit, name)]
    limit = gs_number(args, "cases", 10000)
    if limit <= 0 {
        fail("InvalidLimit  Expected a positive number of equivalence cases.")
    }
    total = vr_size(scene.params)
    if vr_compare(total, "9223372036854775807") > 0 {
        fail("UnsupportedSpecialization  Choose a smaller scenario domain. This one exceeds the native input counter.")
    }
    if vr_compare(total, text(limit)) > 0 {
        fail("FullDomainRequired  Specialization checks every input. For this scenario use --cases " + total + " or omit --specialize for a sampled comparison.")
    }
    valid = gs_limits(args)
    return SpRequest(rule, scene, inputs, vr_to_int(total), limit)
}

fn sp_literals(unit: Unit, scene: Decl) -> List<Text> {
    reachable = sp_model(unit, scene, []).info
    var values: List<Text> = []
    var i = 0
    while i < len(unit.decls) {
        d = unit.decls[i]
        if d.position == scene.position or reachable[i].height > 0 {
            var j = d.start
            while j < d.after {
                raw = unit.file.tokens[j].spelling
                if gs_starts(raw, "\"") {
                    literal = syn_decode(raw)
                    if not gs_has(values, literal) {
                        set values = append(values, literal)
                    }
                }
                set j = j + 1
            }
        }
        set i = i + 1
    }
    return values
}

fn sp_prepare(folder: Text, unit: Unit, args: GsArgs) -> Int {
    request = sp_request(unit, args)
    literals = sp_literals(unit, request.scene)
    kernel = sp_kernel(unit, request.scene, literals)
    driver = sp_driver(unit, request.scene, literals)
    generated = kernel + "\n" + driver + "\n"
    if byte_count(generated) > 1048576 {
        fail("UnsupportedSpecialization  This scenario expands beyond the 1 MiB native source limit.")
    }
    source = fmt_native_source(generated)
    program = analyze(scan(source))
    runner = app_entry(program, "sp_run")
    base = compile_native(program, "!")
    original = app_save(folder + "/original.gi", unit.file.source)
    entry = app_save(folder + "/entry", runner.name)
    stored = app_save(folder + "/generated.gi", source)
    variant = app_variant(folder, runner, base + entry_code(program, "main"), "specialized", 0, gs_id(source))
    checker = app_save(folder + "/0.batch.s", base + entry_code(program, "batch"))
    ready = app_save(folder + "/count", "1")
    return 0
}
