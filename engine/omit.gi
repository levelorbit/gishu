fn om_variant(unit: Unit, d: Decl) -> Unit {
    file = unit.file
    start = file.tokens[d.start].offset
    last = file.tokens[d.after - 1]
    end = last.offset + byte_count(last.spelling)
    source = file.source
    var masked = slice(source, 0, start)
    var i = start
    while i < end {
        spaces = space_width(source, i)
        if spaces > 0 {
            set masked = masked + slice(source, i, i + spaces)
            set i = i + spaces
        } else {
            set masked = masked + " "
            set i = i + 1
        }
    }
    set masked = masked + slice(source, end, byte_count(source))
    return ev_engine(syn_compile(masked), len(unit.code) > 0)
}

fn om_limits(limits: Limits) -> Limits {
    return Limits(limits.sample, limits.max_paths, limits.max_steps, limits.timeout, limits.memory_bytes, os_now())
}

fn om_options(opts: Options) -> Options {
    return Options(opts.plan, opts.horizon, opts.budget, opts.max_frontier, opts.seed, opts.max_text, opts.max_list, opts.models, opts.required, om_limits(opts.limits))
}

fn om_problem(unit: Unit, issue: Issue, json: Bool) -> GsOutput {
    return gs_problem(gs_context_file(os_current()), unit.file.source, gs_issue(unit.file, issue), json)
}

fn om_run(unit: Unit, name: Text, scenarios: List<Text>, opts: Options, json: Bool, events: Bool) -> GsOutput {
    slot = gs_lookup(unit, name)
    if slot < 0 {
        return om_problem(unit, ev_driver_error("UnknownInvariant", "No invariant named `" + name + "`."), json)
    }
    removed = unit.decls[slot]
    if removed.tag != "invariant" {
        message = "Cannot remove " + ev_label(removed.tag) + " `" + name + "`. Choose an invariant."
        return om_problem(unit, Issue("Driver", "NotAnInvariant", message, removed.position, removed.position + 1, []), json)
    }
    if events {
        return om_events(unit, removed, opts, json)
    }
    var i = 0
    while i < len(unit.decls) and unit.decls[i].tag != "scenario" {
        set i = i + 1
    }
    if i == len(unit.decls) {
        return om_problem(unit, ev_driver_error("NoScenarios", "Comparison requires at least one scenario."), json)
    }
    return om_scenarios(unit, removed, scenarios, opts.limits, json)
}

fn om_reads(path: Path) -> List<EvRead> {
    var values: List<EvRead> = []
    if len(path.frames) == 0 {
        return values
    }
    last = path.frames[len(path.frames) - 1]
    var i = 0
    while i < len(last.reads) {
        if last.reads[i].tick == last.candidate.tick {
            set values = append(values, last.reads[i])
        }
        set i = i + 1
    }
    return values
}

fn om_state(unit: Unit, world: World) -> Text {
    var fields: List<CpField> = []
    var i = 0
    while i < len(world.values) {
        if world.values[i].tag != 0 {
            set fields = append(fields, CpField(unit.decls[unit.layout.owners[i]].name, ev_show(world.values[i]), i))
        }
        set i = i + 1
    }
    ordered = cp_sorted(fields)
    var result = "tick " + text(world.tick)
    set i = 0
    while i < len(ordered) {
        set result = result + "   " + ordered[i].name + " = " + ordered[i].raw
        set i = i + 1
    }
    return result
}

fn om_outcome(unit: Unit, label: Text, path: Path, changed: Int) -> Text {
    var out = "\n  " + label + "   "
    if path.error.code == "" {
        set out = out + "PASS"
    } else {
        set out = out + path.error.code + "   " + path.error.message
    }
    if changed >= 0 and changed < len(path.frames) and path.frames[changed].world.tick < path.world.tick {
        set out = out + "\n    first changed commit   " + om_state(unit, path.frames[changed].world)
    }
    set out = out + "\n    committed   " + om_state(unit, path.world)
    if len(path.frames) > 0 and path.frames[len(path.frames) - 1].candidate.tick >= 0 {
        set out = out + "\n    rejected    " + om_state(unit, path.frames[len(path.frames) - 1].candidate)
    }
    var outputs: List<Text> = []
    var i = 0
    while i < len(path.frames) {
        frame = path.frames[i]
        var j = 0
        while j < len(frame.outputs) {
            set outputs = append(outputs, ev_show(frame.outputs[j]))
            set j = j + 1
        }
        set i = i + 1
    }
    return out + "\n    outputs   [" + gs_join(outputs, ", ") + "]"
}

fn om_difference(unit: Unit, variant: Unit, removed: Text, scenario_name: Text, before: Path, after: Path, json: Bool) -> Text {
    reads = om_reads(before)
    if json {
        left = gs_record(unit, before, scenario_name)
        right = gs_record(variant, after, scenario_name)
        return ",\"before\":" + left + ",\"after\":" + right + ",\"invariant_reads\":" + gs_reads(unit, reads) + "}"
    }
    changed = len(before.frames) - 1
    var out = om_outcome(unit, "Original", before, changed)
    var i = 0
    while i < len(reads) {
        read = reads[i]
        if read.owner == removed {
            set out = out + "\n    " + removed + " read " + read.name + " = " + ev_show(read.value)
        }
        set i = i + 1
    }
    return out + om_outcome(variant, "Modified", after, changed)
}

fn om_start(unit: Unit, error: Issue, observed: Bool, json: Bool) -> Text {
    if error.code != "" {
        if json {
            return "{\"status\":\"failed\",\"error\":" + gs_issue(unit.file, error) + "}"
        }
        return "failed before tick 0   " + error.code + "  " + error.message
    }
    if not observed {
        if json {
            return "{\"status\":\"unobserved\"}"
        }
        return "unobserved"
    }
    initial = ev_init(unit, false)
    if json {
        return "{\"status\":\"ready\",\"state\":" + gs_world(unit, initial.world) + "}"
    }
    return om_state(unit, initial.world)
}

fn om_initial(unit: Unit, variant: Unit, original: Issue, modified: Issue, first: Bool, second: Bool, json: Bool) -> Text {
    if original.code == "" and modified.code == "" {
        if json {
            return "null"
        }
        return ""
    }
    before = om_start(unit, original, first, json)
    after = om_start(variant, modified, second, json)
    if json {
        return "{\"before\":" + before + ",\"after\":" + after + "}"
    }
    return "\nInitialization\n  Original   " + before + "\n  Modified   " + after
}

fn om_summary(unit: Unit, removed: Decl, status: Text, complete: Bool, original: Text, modified: Text, initialization: Text, difference: Text, affected: Text) -> Text {
    expr = gs_span(unit.file, removed.value.start, removed.value.after)
    site = gs_span_json(unit.file, removed.start, removed.after)
    var out = "{\"status\":" + j_quote(status) + ",\"experiment\":\"omitted_invariant\",\"removed\":" + j_quote(removed.name)
    set out = out + ",\"expression\":" + j_quote(expr) + ",\"site\":" + site + ",\"complete\":" + text(complete) + ",\"affected\":" + vr_count(affected)
    set out = out + ",\"original\":" + original + ",\"modified\":" + modified
    return out + ",\"first_difference\":" + difference + ",\"initialization\":" + initialization
}

fn om_seen(report: VrReport) -> Bool {
    return report.counts.covered != "0" or report.counts.step_attempts != 0 or report.stopped_by == "sample" or report.stopped_by == "step limit"
}

fn om_scenario_row(label: Text, report: VrReport) -> Text {
    var out = "\n  " + label + "   " + report.status + "   " + vr_counts_text(report.counts)
    if report.stopped_by != "" {
        set out = out + "   stopped by " + report.stopped_by
    }
    return out
}

fn om_first(unit: Unit, variant: Unit, removed: Decl, counts: VrCompared, complete: Bool, json: Bool) -> Text {
    name = counts.scenario_name
    if name == "" {
        if json {
            return "null"
        }
        return ""
    }
    before = ev_run(unit, name, counts.inputs, true)
    after = ev_run(variant, name, counts.inputs, true)
    change = om_difference(unit, variant, removed.name, name, before, after, json)
    if json {
        return "{\"scenario\":" + j_quote(name) + ",\"inputs\":" + gs_ints(counts.inputs) + change
    }
    var order = "First observed difference"
    if complete {
        set order = "Earliest difference"
    }
    var out = "\n" + order + "   " + name
    choices = unit.decls[gs_lookup(unit, name)].params
    var i = 0
    while i < len(choices) {
        set out = out + "   " + choices[i].name + "=" + text(counts.inputs[i])
        set i = i + 1
    }
    if len(before.frames) > 0 {
        last = before.frames[len(before.frames) - 1].call
        if last.name != "" {
            set out = out + "   " + ev_show_call(last)
        }
    }
    return out + change
}

fn om_scenarios(unit: Unit, removed: Decl, names: List<Text>, limits: Limits, json: Bool) -> GsOutput {
    variant = om_variant(unit, removed)
    modified = vr_verify(variant, names, om_limits(limits))
    if modified.error.code != "" {
        return om_problem(variant, modified.error, json)
    }
    counts = vr_observe(unit, names, om_limits(limits), modified, removed.name)
    original = counts.report
    if original.error.code != "" {
        return om_problem(unit, original.error, json)
    }
    complete = original.complete and modified.complete
    var status = "INCOMPLETE"
    if complete {
        set status = "PASS"
    }
    var newly = ""
    if counts.compared != "0" and counts.compared == original.counts.covered and counts.compared == modified.counts.covered {
        set newly = vr_diff(modified.counts.passed, original.counts.passed)
    }
    initial = om_initial(unit, variant, original.initialization_error, modified.initialization_error, om_seen(original), om_seen(modified), json)
    difference = om_first(unit, variant, removed, counts, complete, json)
    if json {
        var passed = "null"
        if newly != "" {
            set passed = vr_count(newly)
        }
        body = om_summary(unit, removed, status, complete, vr_json(unit, original), vr_json(variant, modified), initial, difference, counts.affected)
        return GsOutput(gs_exit(status), body + ",\"compared\":" + vr_count(counts.compared) + ",\"newly_passing\":" + passed + "}")
    }
    var out = "Experiment only. Removing a check changes the contract.\nWithout invariant " + om_name(removed.name) + "   " + gs_span(unit.file, removed.value.start, removed.value.after)
    set out = out + om_scenario_row("Original", original) + om_scenario_row("Modified", modified)
    var selected: List<Text> = []
    var i = 0
    while i < len(original.scenarios) {
        set selected = append(selected, original.scenarios[i].name)
        set i = i + 1
    }
    set out = out + "\nScenarios   " + gs_join(selected, ", ")
    if initial != "" {
        set out = out + initial + "\nNo scenario path could be compared."
    } else {
        if not complete {
            set out = out + "\nPartial coverage."
        }
        if counts.compared == "0" {
            set out = out + " No assignment completed in both runs."
        } else {
            set out = out + "\n" + vr_group(counts.affected) + " of " + vr_group(counts.compared) + " shared assignments changed outcome"
            if newly != "" {
                set out = out + "   " + vr_group(newly) + " newly passing"
            }
            set out = out + difference
        }
    }
    return GsOutput(gs_exit(status), out)
}

fn om_name(name: Text) -> Text {
    return "`" + name + "`"
}
