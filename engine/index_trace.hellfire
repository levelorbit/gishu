record TrView {
    name: Text,
    kind: Text,
    symbol: SynSymbol,
    local: Bool,
    slot: Int,
    watched: List<Int>,
    dependencies: List<SynUse>,
    dependents: List<SynUse>,
    writers: List<SynUse>,
    targets: List<SynUse>
}

record TrPoint {
    phase: Text,
    tick: Int,
    committed_tick: Int,
    call: Call,
    start: Int,
    after: Int,
    value: Val,
    inspection: Issue,
    reads: List<EvRead>,
    writes: List<EvWrite>,
    error: Issue
}

fn tr_symbol(unit: Unit, symbols: SynIndex, name: Text) -> SynSymbol {
    var candidates: List<SynSymbol> = []
    var hints: List<Issue> = []
    var i = 0
    while i < len(symbols.symbols) {
        sym = symbols.symbols[i]
        owner = unit.decls[sym.owner]
        if owner.position == sym.position {
            if sym.tag == "plan" and "plan." + sym.name == name {
                return sym
            }
            if sym.name == name and (sym.tag != "plan" or gs_lookup(unit, name) == sym.owner) {
                return sym
            }
        } else if owner.name + "." + sym.name == name {
            set candidates = append(candidates, sym)
        } else if sym.name == name and len(hints) < 4 {
            set hints = append(hints, syn_note(sym.position, sym.position + 1, "Try `" + owner.name + "." + name + "`."))
        }
        set i = i + 1
    }
    if len(candidates) == 1 {
        return candidates[0]
    }
    if len(candidates) == 0 {
        fail(gs_fault(unit.file, Issue("Driver", "UnknownName", "Unknown name `" + name + "`.", -1, -1, hints)))
    }
    var notes: List<Issue> = []
    set i = 0
    while i < len(candidates) {
        site = candidates[i].position
        set notes = append(notes, syn_note(site, site + 1, "declared here"))
        set i = i + 1
    }
    fail(gs_fault(unit.file, Issue("Driver", "AmbiguousName", "`" + name + "` occurs in separate blocks.", -1, -1, notes)))
}

fn tr_local_slot(owner: Decl, sym: SynSymbol) -> Int {
    var slot = 0
    while slot < len(owner.params) {
        if owner.params[slot].position == sym.position {
            return slot
        }
        set slot = slot + 1
    }
    if owner.tag == "scenario" {
        var i = 0
        while i < len(owner.body) {
            line = owner.body[i]
            if line.tag == "capture" {
                if line.position == sym.position {
                    return slot
                }
                set slot = slot + 1
            }
            set i = i + 1
        }
    }
    return -1
}

fn tr_static(unit: Unit, name: Text) -> TrView {
    symbols = syn_index(unit)
    sym = tr_symbol(unit, symbols, name)
    owner = unit.decls[sym.owner]
    local = owner.position != sym.position
    sites = index_global_sites(unit)
    var watched: List<Int> = []
    var kind = check_label(sym.tag)
    var slot = -1
    if local {
        set kind = index_capture_tag(sym.tag)
        set watched = check_fill(len(unit.file.tokens), 0)
        set slot = tr_local_slot(owner, sym)
    } else {
        set watched = index_watched(unit, sym.owner)
    }
    var dependencies: List<SynUse> = []
    var dependents: List<SynUse> = []
    var writers: List<SynUse> = []
    var targets: List<SynUse> = []
    var i = 0
    while i < len(symbols.uses) {
        usage = symbols.uses[i]
        if usage.kind == "write" {
            if not local and watched[usage.target] == 1 {
                set writers = append(writers, usage)
            }
            if not local and usage.owner == sym.owner {
                set targets = append(targets, usage)
            }
        } else {
            if usage.target == sym.position {
                set dependents = append(dependents, usage)
                if local {
                    set watched = put(watched, usage.position, 1)
                }
            }
            if usage.owner == sym.owner {
                if not local and sites[usage.target] >= 0 {
                    set dependencies = append(dependencies, usage)
                } else if local and sym.tag == "capture" and sym.start <= usage.position and usage.position < sym.after {
                    if sites[usage.target] < 0 {
                        set dependencies = append(dependencies, SynUse(usage.owner, usage.position, usage.target, "local"))
                    } else {
                        set dependencies = append(dependencies, usage)
                    }
                }
            }
        }
        set i = i + 1
    }
    return TrView(name, kind, sym, local, slot, watched, dependencies, dependents, writers, targets)
}

fn tr_domain(d: Decl, view: TrView) -> Text {
    if view.kind == "type" {
        return d.name
    }
    if view.kind == "parameter" and view.slot >= 0 {
        return d.params[view.slot].domain
    }
    return ""
}

fn tr_dep_name(unit: Unit, usage: SynUse) -> Text {
    if usage.kind == "field" {
        return nt_field_name(unit, usage.target)
    }
    name = word(unit.file, usage.position)
    if usage.kind == "local" {
        return unit.decls[usage.owner].name + "." + name
    }
    return name
}

fn tr_frame_phase(frame: Frame) -> Text {
    if frame.candidate.tick >= 0 {
        return "rejected"
    }
    if frame.error.code != "" {
        return "failed"
    }
    if frame.call.name != "" {
        return "committed"
    }
    return "check"
}

fn tr_read_matches(program: CheckProgram, view: TrView, read: EvRead, writes: List<EvWrite>) -> Bool {
    if view.local {
        return read.owner == program.unit.decls[view.symbol.owner].name and read.start >= 0 and read.start < len(view.watched) and view.watched[read.start] == 1
    }
    if read.name == view.name {
        return true
    }
    owner = check_find(program, read.owner)
    if owner >= 0 and view.watched[program.unit.decls[owner].position] == 1 {
        return true
    }
    var i = 0
    while i < len(writes) {
        w = writes[i]
        if w.expr_start <= read.start and read.after <= w.expr_after {
            return true
        }
        set i = i + 1
    }
    return false
}

fn tr_local_value(d: Decl, view: TrView, locals: List<Val>, frame: Frame, reads: List<EvRead>) -> Val {
    if frame.start <= view.symbol.position and view.symbol.position < frame.after and view.slot >= 0 and view.slot < len(locals) {
        return locals[view.slot]
    }
    if view.kind == "parameter" and frame.call.name == d.name and view.slot >= 0 and view.slot < len(frame.call.args) {
        return frame.call.args[view.slot]
    }
    if len(reads) == 1 {
        return reads[0].value
    }
    return ev_none()
}

fn tr_compatible(unit: Unit, world: World) -> Bool {
    if not ev_compatible(unit, world) {
        fail(gs_fault(unit.file, ev_mismatch()))
    }
    return true
}

fn tr_timeline(unit: Unit, view: TrView, run: GsRun) -> List<TrPoint> {
    var points: List<TrPoint> = []
    if len(run.paths) == 0 or run.paths[0].start.tick < 0 {
        return points
    }
    original = run.paths[0]
    start = original.start
    valid = tr_compatible(unit, start)
    inspect = not view.local and (view.kind == "state" or view.kind == "link" or view.kind == "capture")
    d = unit.decls[view.symbol.owner]
    if inspect {
        initial = ev_inspect(unit, start, view.name, false)
        set points = append(points, TrPoint("initial", start.tick, start.tick, ev_no_call(), -1, -1, initial.value, initial.error, [], [], gs_no_issue()))
    } else if view.kind == "choice" and run.name == d.name and view.slot >= 0 and view.slot < len(original.locals) {
        set points = append(points, TrPoint("initial", start.tick, start.tick, ev_no_call(), -1, -1, original.locals[view.slot], gs_no_issue(), [], [], gs_no_issue()))
    }
    program = CheckProgram(unit, check_names(unit))
    frames = ev_ancestry(run.paths)
    var i = 0
    while i < len(frames) {
        frame = frames[i]
        phase = tr_frame_phase(frame)
        var world = frame.world
        if phase == "rejected" {
            set world = frame.candidate
        }
        compatible = tr_compatible(unit, world)
        var site = frame.start
        var after = frame.after
        if after <= site and frame.call.name != "" {
            target = check_find(program, frame.call.name)
            if target >= 0 {
                set site = unit.decls[target].position
                set after = site + 1
            }
        }
        whole = frame.call.name == view.name or run.name == view.name and frame.after > frame.start
        var writes: List<EvWrite> = []
        var j = 0
        while j < len(frame.writes) {
            w = frame.writes[j]
            target = check_find(program, w.name)
            if whole or not view.local and target >= 0 and view.watched[unit.decls[target].position] == 1 {
                set writes = append(writes, w)
            }
            set j = j + 1
        }
        var reads: List<EvRead> = []
        set j = 0
        while j < len(frame.reads) {
            r = frame.reads[j]
            if whole or tr_read_matches(program, view, r, writes) {
                set reads = append(reads, r)
            }
            set j = j + 1
        }
        var value = ev_none()
        var inspection = gs_no_issue()
        if view.local {
            set value = tr_local_value(d, view, original.locals, frame, reads)
        }
        show = whole or value.tag != 0 or len(reads) > 0 or len(writes) > 0
        if show or inspect and (phase == "committed" or frame.error.code != "") {
            if inspect {
                inspected = ev_inspect(unit, world, view.name, false)
                set value = inspected.value
                set inspection = inspected.error
            }
            set points = append(points, TrPoint(phase, world.tick, frame.world.tick, frame.call, site, after, value, inspection, reads, writes, frame.error))
        }
        set i = i + 1
    }
    return points
}
