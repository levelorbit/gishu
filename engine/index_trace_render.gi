fn tr_lines(source: Text) -> IndexLines {
    return index_read_lines(source, false)
}

fn tr_location(file: File, path: Text, lines: IndexLines, pos: Int) -> Text {
    if pos < 0 or pos >= len(file.tokens) {
        return "in-memory scenario"
    }
    offset = file.tokens[pos].offset
    line = index_line(lines, offset)
    column = index_column(lines, line, offset)
    return path + ":" + text(line + 1) + ":" + text(column + 1)
}

fn tr_outline(unit: Unit, path: Text, lines: IndexLines) -> Text {
    var out = path + "  " + text(len(unit.decls)) + " declarations"
    var i = 0
    while i < len(unit.decls) {
        d = unit.decls[i]
        var row = text(index_line(lines, unit.file.tokens[d.position].offset) + 1)
        while byte_count(row) < 4 {
            set row = " " + row
        }
        var kind = check_label(d.tag)
        while byte_count(kind) < 10 {
            set kind = kind + " "
        }
        set out = out + "\n  " + row + "  " + kind + " " + d.name
        set i = i + 1
    }
    return out
}

fn tr_text_refs(unit: Unit, path: Text, lines: IndexLines, view: TrView) -> Text {
    var out = ""
    var i = 0
    while i < len(view.dependencies) {
        ref = view.dependencies[i]
        set out = out + "  depends on  " + tr_dep_name(unit, ref) + "  " + tr_location(unit.file, path, lines, ref.position) + "\n"
        set i = i + 1
    }
    set i = 0
    while i < len(view.dependents) {
        ref = view.dependents[i]
        set out = out + "  used by     " + unit.decls[ref.owner].name + "  " + tr_location(unit.file, path, lines, ref.position) + "\n"
        set i = i + 1
    }
    set i = 0
    while i < len(view.writers) {
        ref = view.writers[i]
        set out = out + "  writer      " + unit.decls[ref.owner].name + " writes " + tr_dep_name(unit, ref) + "  " + tr_location(unit.file, path, lines, ref.position) + "\n"
        set i = i + 1
    }
    set i = 0
    while i < len(view.targets) {
        ref = view.targets[i]
        set out = out + "  writes      " + tr_dep_name(unit, ref) + "  " + tr_location(unit.file, path, lines, ref.position) + "\n"
        set i = i + 1
    }
    if out == "" {
        return ""
    }
    return "Static references\n" + out
}

fn tr_text_point(file: File, path: Text, lines: IndexLines, name: Text, point: TrPoint) -> Text {
    var phase = point.phase
    if phase == "rejected" {
        set phase = "rejected candidate"
    } else if phase == "failed" or phase == "check" {
        set phase = phase + " at"
    }
    var out = "  " + phase + " tick " + text(point.tick)
    if point.call.name != "" {
        set out = out + "  " + ev_show_call(point.call)
    }
    if point.value.tag != 0 {
        set out = out + "  " + name + " = " + ev_show(point.value)
    }
    if point.after > point.start {
        set out = out + "  " + tr_location(file, path, lines, point.start)
    }
    set out = out + "\n"
    if point.inspection.code != "" {
        set out = out + "    inspection failed  " + point.inspection.code + "  " + point.inspection.message + "\n"
    }
    var verb = "proposed"
    if point.phase == "committed" {
        set verb = "wrote"
    }
    var i = 0
    while i < len(point.writes) {
        w = point.writes[i]
        set out = out + "    " + verb + " " + w.name + "  " + ev_show(w.previous) + " -> " + ev_show(w.value) + "  " + tr_location(file, path, lines, w.start) + "\n"
        set i = i + 1
    }
    set i = 0
    while i < len(point.reads) {
        r = point.reads[i]
        set out = out + "    " + r.owner + " read " + r.name + " = " + ev_show(r.value) + " at tick " + text(r.tick) + "  " + tr_location(file, path, lines, r.start) + "\n"
        set i = i + 1
    }
    if point.error.code != "" {
        set out = out + "    " + point.error.code + "  " + point.error.message + "  Tick " + text(point.committed_tick) + " retained.\n"
    }
    return out
}

fn tr_text(unit: Unit, path: Text, view: TrView, points: List<TrPoint>, fork: Int) -> Text {
    lines = tr_lines(unit.file.source)
    sym = view.symbol
    d = unit.decls[sym.owner]
    var out = view.kind + "  " + view.name
    if view.kind == "type" {
        set out = out + " = " + text(d.ranges[0].low) + ".." + text(d.ranges[0].high)
    } else if view.kind == "parameter" and view.slot >= 0 {
        set out = out + "  " + index_input_type(d.params[view.slot], true)
    } else if sym.kind != "" {
        set out = out + "  " + sym.kind
    }
    set out = out + "  " + tr_location(unit.file, path, lines, sym.position)
    if view.kind == "plan" {
        set out = out + index_plan_text(unit, d, false)
    }
    set out = out + "\n" + tr_text_refs(unit, path, lines, view)
    if len(points) > 0 {
        set out = out + "\nTimeline"
        if fork >= 0 {
            set out = out + "  forked at tick " + text(fork)
        }
        set out = out + "\n"
        var i = 0
        while i < len(points) {
            set out = out + tr_text_point(unit.file, path, lines, view.name, points[i])
            set i = i + 1
        }
    }
    return out
}

fn tr_run(unit: Unit, name: Text, outline: Bool, run: GsRun, json: Bool) -> Text {
    file = gs_context_file(os_current())
    if outline {
        if len(run.paths) > 0 and run.paths[0].start.tick >= 0 {
            fail(gs_fault(unit.file, ev_driver_error("ConflictingInputs", "An outline does not take runtime inputs.")))
        }
        if json {
            return "{\"status\":\"PASS\",\"outline\":" + tr_json_outline(unit) + "}"
        }
        return tr_outline(unit, file, tr_lines(unit.file.source))
    }
    view = tr_static(unit, name)
    points = tr_timeline(unit, view, run)
    var fork = -1
    if len(run.paths) > 1 {
        set fork = run.paths[len(run.paths) - 1].start.tick
    }
    if json {
        return tr_json(unit, view, points, fork)
    }
    return tr_text(unit, file, view, points, fork)
}

fn tr_render(unit: Unit, name: Text, outline: Bool, path: Path, json: Bool) -> Text {
    var scenario_name = ""
    if len(path.frames) > 0 and path.frames[0].after > path.frames[0].start {
        var i = 0
        while i < len(unit.decls) {
            d = unit.decls[i]
            if d.tag == "scenario" and d.start <= path.frames[0].start and d.after >= path.frames[0].after {
                set scenario_name = d.name
            }
            set i = i + 1
        }
    }
    return tr_run(unit, name, outline, GsRun(scenario_name, [], [path]), json)
}
