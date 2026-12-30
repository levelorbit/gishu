fn gs_extend(raw: Text, additions: Text) -> Text {
    if additions == "" {
        return raw
    }
    if raw == "{}" {
        return "{" + additions + "}"
    }
    return slice(raw, 0, byte_count(raw) - 1) + "," + additions + "}"
}

fn gs_optional(value: Text) -> Text {
    if value == "" {
        return "null"
    }
    return j_quote(value)
}

fn gs_nonempty(value: Text) -> Text {
    if value == "" {
        return "null"
    }
    return value
}

fn gs_inspect_names(unit: Unit, frames: List<Frame>, inspect: List<Text>) -> List<Text> {
    var names = inspect
    var i = 0
    while i < len(frames) {
        reads = frames[i].reads
        var k = 0
        while k < len(reads) {
            name = reads[k].name
            if not gs_has(names, name) {
                slot = gs_lookup(unit, name)
                if slot >= 0 and unit.decls[slot].tag == "link" {
                    set names = append(names, name)
                }
            }
            set k = k + 1
        }
        set i = i + 1
    }
    return names
}

fn gs_inspected_field(unit: Unit, world: World, field: CpField) -> EvResult {
    if field.index >= 0 {
        return EvResult(world.values[field.index], [], gs_no_issue())
    }
    return ev_inspect(unit, world, field.name, false)
}

fn gs_inspection(unit: Unit, world: World, names: List<Text>, label: Text, json: Bool) -> Text {
    if world.tick < 0 {
        if json {
            return "null"
        }
        return ""
    }
    var selected: List<CpField> = []
    var i = 0
    while i < len(world.values) {
        d = unit.decls[unit.layout.owners[i]]
        if world.values[i].tag != 0 {
            set selected = append(selected, CpField(d.name, "", i))
        }
        set i = i + 1
    }
    set i = 0
    while i < len(names) {
        set selected = append(selected, CpField(names[i], "", -1))
        set i = i + 1
    }
    ordered = cp_sorted(selected)
    var out = "\n  " + label + " tick " + text(world.tick)
    var values: List<Text> = []
    var errors: List<Text> = []
    set i = 0
    while i < len(ordered) {
        name = ordered[i].name
        if i == 0 or name != ordered[i - 1].name {
            result = gs_inspected_field(unit, world, ordered[i])
            value = result.value
            issue = result.error
            if issue.code == "" {
                if json {
                    set values = append(values, j_quote(name) + ":" + gs_val(value))
                } else {
                    set out = out + "   " + name + " = " + ev_show(value)
                }
            } else if json {
                set errors = append(errors, j_quote(name) + ":" + gs_issue(unit.file, issue))
            } else {
                set errors = append(errors, "\n  Inspection failed for " + name + "  " + issue.code + "  " + issue.message)
            }
        }
        set i = i + 1
    }
    if json {
        set out = "{\"tick\":" + text(world.tick) + ",\"values\":{" + text_join(values, ",") + "}"
        if len(errors) != 0 {
            set out = out + ",\"inspection_errors\":{" + text_join(errors, ",") + "}"
        }
        return out + "}"
    }
    return out + text_join(errors, "")
}

fn gs_candidate(path: Path) -> World {
    if len(path.frames) == 0 {
        return ev_no_world()
    }
    return path.frames[len(path.frames) - 1].candidate
}

fn gs_outputs(frames: List<Frame>) -> List<Val> {
    var values: List<Val> = []
    var i = 0
    while i < len(frames) {
        var k = 0
        while k < len(frames[i].outputs) {
            set values = append(values, frames[i].outputs[k])
            set k = k + 1
        }
        set i = i + 1
    }
    return values
}

fn gs_inspected(run: GsRun, tick: Int) -> World {
    if tick < 0 {
        return ev_no_world()
    }
    return gs_at(run, tick)
}

fn gs_view_json(unit: Unit, run: GsRun, inspect: List<Text>, at: Int, timeline: Bool) -> Text {
    return gs_render_json(unit, gs_snapshot(unit, run, inspect, true), at, timeline)
}

fn gs_render_json(unit: Unit, view: GsView, at: Int, timeline: Bool) -> Text {
    run = view.run
    active = gs_active(run)
    names = view.names
    var out = "{\"status\":" + j_quote(gs_status(active.error)) + ",\"workload\":" + view.workload
    set out = out + ",\"committed\":" + gs_inspection(unit, active.world, names, "", true)
    set out = out + ",\"candidate\":" + gs_inspection(unit, gs_candidate(active), names, "", true)
    set out = out + ",\"inspected\":" + gs_inspection(unit, gs_inspected(run, at), names, "", true)
    set out = out + ",\"locals\":" + gs_locals(unit, active, run.name) + ",\"outputs\":" + gs_vals(view.outputs)
    set out = out + ",\"failure\":" + gs_issue(unit.file, active.error) + ",\"check\":" + gs_evidence(ev_evidence(unit, active))
    if timeline {
        set out = out + ",\"timeline\":" + gs_timeline(unit, view.frames)
    }
    if len(run.paths) > 1 {
        var branches: List<Text> = []
        var i = 1
        while i < len(run.paths) {
            path = run.paths[i]
            var branch = "{\"tick\":" + text(path.start.tick) + ",\"calls\":" + gs_calls(path) + ",\"last_tick\":" + text(path.world.tick)
            set branch = branch + ",\"failure\":" + gs_issue(unit.file, path.error) + ",\"timeline\":" + gs_timeline(unit, path.frames) + "}"
            set branches = append(branches, branch)
            set i = i + 1
        }
        original = run.paths[0]
        set out = out + ",\"branches\":" + j_join(branches) + ",\"fork\":{\"tick\":" + text(active.start.tick) + ",\"calls\":" + gs_calls(active)
        set out = out + ",\"original_failure\":" + gs_issue(unit.file, original.error) + ",\"original_tick\":" + text(original.world.tick)
        set out = out + ",\"original_timeline\":" + gs_timeline(unit, original.frames) + "}"
    }
    return out + "}"
}

fn gs_origin(unit: Unit, file: Text, i: Int) -> Text {
    if i < 0 or i >= len(unit.file.tokens) {
        return file
    }
    return gs_location(file, unit.file.source, token_start(unit.file, i))
}

fn gs_why(unit: Unit, file: Text, frame: Frame) -> Text {
    var out = ""
    var i = 0
    while i < len(frame.writes) {
        w = frame.writes[i]
        set out = out + "\n  " + ev_show_call(frame.call) + " proposed " + w.name + " = " + gs_span(unit.file, w.expr_start, w.expr_after) + "  " + gs_origin(unit, file, w.start)
        set i = i + 1
    }
    set i = 0
    while i < len(frame.reads) {
        r = frame.reads[i]
        set out = out + "\n  " + r.owner + " read " + r.name + " = " + ev_show(r.value) + " at tick " + text(r.tick) + "  " + gs_origin(unit, file, r.start)
        set i = i + 1
    }
    return out + "\nTick " + text(frame.world.tick) + " retained. No output delivered for the failed attempt."
}

fn gs_view_text(unit: Unit, file: Text, run: GsRun, inspect: List<Text>, at: Int, timeline: Bool) -> Text {
    return gs_render_text(unit, file, gs_snapshot(unit, run, inspect, false), at, timeline)
}

fn gs_render_text(unit: Unit, file: Text, view: GsView, at: Int, timeline: Bool) -> Text {
    run = view.run
    active = gs_active(run)
    frames = view.frames
    names = view.names
    var out = gs_status(active.error) + "  "
    if run.name == "" {
        set out = out + "driver"
    } else {
        d = unit.decls[gs_lookup(unit, run.name)]
        set out = out + run.name
        var p = 0
        while p < len(run.inputs) {
            set out = out + "  " + d.params[p].name + "=" + text(run.inputs[p])
            set p = p + 1
        }
    }
    if len(run.paths) > 1 {
        original = run.paths[0]
        var status = original.error.code
        if status == "" {
            set status = "passed"
        }
        set out = out + "\n  Fork at tick " + text(active.start.tick) + "   original path " + status + " at committed tick " + text(original.world.tick)
    }
    var i = 0
    while timeline and i < len(frames) {
        f = frames[i]
        if f.call.name != "" {
            if f.error.code == "" {
                set out = out + "\n  tick " + text(f.world.tick) + "  " + ev_show_call(f.call)
            } else {
                set out = out + "\n  rejected  " + ev_show_call(f.call)
            }
            var j = 0
            while j < len(f.writes) {
                w = f.writes[j]
                set out = out + "   " + w.name + "  " + ev_show(w.previous) + " → " + ev_show(w.value)
                set j = j + 1
            }
        }
        var k = 0
        while k < len(f.outputs) {
            set out = out + "   emit " + ev_show(f.outputs[k])
            set k = k + 1
        }
        set i = i + 1
    }
    while not timeline and i < len(view.outputs) {
        set out = out + "\n  emit " + ev_show(view.outputs[i])
        set i = i + 1
    }
    if active.error.code != "" {
        set out = out + "\n" + gs_explain(file, unit.file.source, gs_issue(unit.file, active.error))
    }
    evidence = ev_evidence(unit, active)
    if evidence.name != "" {
        set out = out + "\n  " + evidence.left_expression + " = " + ev_show(evidence.left) + "   check " + ev_show(evidence.left) + " " + evidence.operator + " " + ev_show(evidence.right) + " failed"
    }
    set out = out + gs_inspection(unit, active.world, names, "committed", false)
    set out = out + gs_inspection(unit, gs_candidate(active), names, "proposed ", false)
    set out = out + gs_inspection(unit, gs_inspected(run, at), names, "inspected", false)
    if active.error.code != "" and len(active.frames) != 0 {
        set out = out + gs_why(unit, file, active.frames[len(active.frames) - 1])
    }
    return out
}

fn gs_concrete(unit: Unit, args: GsArgs) -> GsOutput {
    call = gs_entry(unit, args)
    if call.name != "" {
        return gs_evaluate(unit, call, args.json)
    }
    view = gs_stream(unit, args)
    run = view.run
    active = gs_active(run)
    status = gs_status(active.error)
    var path = gs_opt(args, "save-trace")
    if status == "FAIL" and path == "" {
        set path = gs_opt(args, "save-failure")
    }
    at = gs_number(args, "at", -1)
    timeline = args.action == "simulate"
    var out = ""
    if active.start.tick < 0 {
        error = gs_issue(unit.file, active.error)
        if args.json {
            set out = "{\"status\":" + j_quote(status) + ",\"initialization_error\":" + error + ",\"diagnostic\":" + error + ",\"committed\":null,\"outputs\":[]}"
        } else {
            set out = "FAIL  Initialization failed before tick 0. No world was published.\n" + gs_explain(args.file, unit.file.source, error)
        }
    } else if args.json {
        set out = gs_render_json(unit, view, at, timeline)
    } else {
        set out = gs_render_text(unit, args.file, view, at, timeline)
    }
    if path != "" {
        saved = gs_save(path, gs_trace(unit, run, "null", "null"))
        if not args.json {
            if active.start.tick < 0 {
                set out = out + "\nInitialization trace saved to " + path
            } else {
                set out = out + "\nTrace saved to " + path
            }
        }
    }
    if args.json {
        set out = gs_extend(out, "\"program_id\":" + j_quote(gs_id(unit.file.source)) + ",\"trace\":" + gs_optional(path))
    }
    return GsOutput(gs_exit(status), out)
}
