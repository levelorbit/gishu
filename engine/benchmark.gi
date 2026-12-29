record GsStats {
    p50: Int,
    p95: Int,
    p99: Int,
    maximum: Int
}

fn gs_stats(samples: List<Int>) -> GsStats {
    if len(samples) != 1000 {
        fail("MissingSamples  Expected 1000 observations, got " + text(len(samples)) + ".")
    }
    var sorted = samples
    var gap = 500
    while gap > 0 {
        var i = gap
        while i < len(sorted) {
            v = sorted[i]
            var j = i
            while j >= gap and sorted[j - gap] > v {
                set sorted = put(sorted, j, sorted[j - gap])
                set j = j - gap
            }
            set sorted = put(sorted, j, v)
            set i = i + 1
        }
        set gap = gap / 2
    }
    return GsStats(sorted[499], sorted[949], sorted[989], sorted[999])
}

fn gs_meets(stats: GsStats, limit: Int) -> Bool {
    return limit < 0 or stats.p99 < limit
}

fn gs_measure(unit: Unit, d: Decl, inputs: List<Int>) -> Int {
    ready = ev_init(unit, false)
    if ready.error.code != "" {
        fail(gs_fault(unit.file, ready.error))
    }
    var cursor = ev_cursor(ready.world, inputs)
    while cursor.pc < len(d.body) {
        set cursor = ev_advance(unit, d, cursor, false)
        if cursor.frame.error.code != "" {
            fail(gs_fault(unit.file, cursor.frame.error))
        }
    }
    return cursor.frame.world.tick
}

fn gs_bench(unit: Unit, args: GsArgs) -> GsOutput {
    name = gs_scenario(unit, args)
    inputs = gs_inputs(args)
    id = gs_lookup(unit, name)
    if id < 0 or unit.decls[id].tag != "scenario" {
        fail(gs_fault(unit.file, ev_unknown_scenario(name)))
    }
    d = unit.decls[id]
    invalid = ev_validate_inputs(d, inputs)
    if invalid.code != "" {
        fail(gs_fault(unit.file, invalid))
    }
    var limit = -1
    if gs_flag(args, "p99-under") {
        set limit = gs_duration(gs_opt(args, "p99-under"))
    }
    baseline = gs_measure(unit, d, inputs)
    var i = -20
    var values: List<Int> = []
    var pooled = 0
    while i < 1000 {
        before = os_now()
        token = os_arena_start()
        tick = gs_measure(unit, d, inputs)
        used = os_arena_stop(token)
        elapsed = os_now() - before
        if tick != baseline {
            fail("ReplayMismatch  Benchmark execution diverged.")
        }
        if i >= 0 {
            set pooled = pooled + used
            set values = append(values, elapsed)
        }
        set i = i + 1
    }
    released = os_arena_release()
    stats = gs_stats(values)
    var status = "PASS"
    if not gs_meets(stats, limit) {
        set status = "FAIL"
    }
    raw = gs_ints(values)
    output = gs_opt(args, "samples")
    if output != "" {
        saved = gs_save(output, raw)
    }
    var backend = "interpreter"
    if args.bytecode {
        set backend = "bytecode"
    }
    peak = os_peak()
    machine = os_info(false)
    platform = "macOS " + os_info(true) + " arm64"
    includes = "fresh initialization, choices, steps, outputs and checks"
    excludes = "compilation, console rendering, external delivery and tracing"
    compiler = "Hellfire " + gs_version()
    flags = "simulate, arm64, dead_strip, arena scopes " + text(pooled) + "/1000"
    mode = "warmed, single worker"
    var out = ""
    if args.json {
        set out = "{\"status\":" + j_quote(status) + ",\"scenario\":" + j_quote(name) + ",\"inputs\":" + gs_ints(inputs) + ",\"program_id\":" + j_quote(gs_id(unit.file.source))
        set out = out + ",\"backend\":" + j_quote(backend) + ",\"mode\":" + j_quote(mode) + ",\"warmups\":20,\"tracing\":false,\"includes\":" + j_quote(includes) + ",\"excludes\":" + j_quote(excludes)
        set out = out + ",\"machine\":" + j_quote(machine) + ",\"os\":" + j_quote(platform) + ",\"compiler\":" + j_quote(compiler) + ",\"flags\":" + j_quote(flags) + ",\"peak_process_bytes\":" + text(peak)
        set out = out + ",\"samples\":1000,\"p50_ns\":" + text(stats.p50) + ",\"p95_ns\":" + text(stats.p95) + ",\"p99_ns\":" + text(stats.p99) + ",\"max_ns\":" + text(stats.maximum)
        set out = out + ",\"raw_ns\":" + raw + ",\"p99_under_ns\":" + ex_limit_json(limit) + "}"
    } else {
        set out = status + "  " + name + "  inputs " + gs_ints(inputs) + "  " + backend + "  " + mode + "\n20 warm-ups   1000 samples   tracing off"
        set out = out + "\np50 " + text(stats.p50) + " ns   p95 " + text(stats.p95) + " ns   p99 " + text(stats.p99) + " ns   max " + text(stats.maximum) + " ns"
        if limit >= 0 {
            set out = out + "\nStrict budget   p99 < " + gs_opt(args, "p99-under")
        }
        set out = out + "\nIncludes " + includes + "\nExcludes " + excludes + "\nPeak process memory " + text(peak) + " bytes\n" + machine + "   " + platform + "\n" + compiler + "   " + flags + "\n" + gs_id(unit.file.source)
        if output != "" {
            set out = out + "\nSamples saved to " + output
        }
    }
    return GsOutput(gs_exit(status), out)
}
