record CpObservation {
    outcome: Text,
    tick: Int,
    cells: List<Val>,
    proposed: List<Val>,
    has_proposal: Bool,
    outputs: List<Val>,
    failure: Issue,
    site: Text,
    check: EvEvidence
}

record CpPoint {
    attempt: Int,
    input: ExInput,
    changed: List<Text>,
    original: CpObservation,
    candidate: CpObservation
}

record CpPair {
    category: Int,
    first: CpPoint,
    last: CpPoint
}

record CpSide {
    unit: Unit,
    settings: ExSettings,
    contract: CpContract
}

fn cp_find_term(item: Term, issue: Issue) -> Text {
    if item.start > issue.start or item.after < issue.after {
        return ""
    }
    if item.start == issue.start and item.after == issue.after {
        return cp_expression(item)
    }
    var i = 0
    while i < len(item.args) {
        found = cp_find_term(item.args[i], issue)
        if found != "" {
            return found
        }
        set i = i + 1
    }
    return ""
}

fn cp_find_body(body: List<Statement>, issue: Issue) -> Text {
    var i = 0
    while i < len(body) {
        line = body[i]
        if line.start <= issue.start and issue.after <= line.after {
            var j = 0
            while j < len(line.args) {
                found = cp_find_term(line.args[j], issue)
                if found != "" {
                    return found
                }
                set j = j + 1
            }
            inside = cp_find_body(line.yes, issue)
            if inside != "" {
                return inside
            }
            return cp_find_body(line.no, issue)
        }
        set i = i + 1
    }
    return ""
}

fn cp_operation(unit: Unit, d: Decl, issue: Issue) -> Text {
    value = cp_find_term(d.value, issue)
    if value != "" {
        return value
    }
    action = cp_find_body(d.body, issue)
    if action != "" {
        return action
    }
    var i = 0
    while i < len(d.plan.events) {
        filter = cp_find_term(d.plan.events[i].condition, issue)
        if filter != "" {
            return filter
        }
        set i = i + 1
    }
    return gs_span(unit.file, issue.start, issue.after)
}

fn cp_checking(unit: Unit, issue: Issue) -> Text {
    var i = 0
    while i < len(issue.notes) {
        note = issue.notes[i]
        if note.start >= 0 and note.after == note.start + 1 {
            var j = 0
            while j < len(unit.decls) {
                d = unit.decls[j]
                if d.tag == "invariant" and d.position == note.start {
                    return d.name
                }
                set j = j + 1
            }
        }
        set i = i + 1
    }
    return ""
}

fn cp_site(unit: Unit, issue: Issue) -> Text {
    if issue.code == "" or issue.after <= issue.start {
        return ""
    }
    var i = 0
    while i < len(unit.decls) {
        d = unit.decls[i]
        if d.start <= issue.start and issue.start < d.after {
            if issue.code == "InvariantFailed" {
                return d.name
            }
            site = d.name + " / " + cp_operation(unit, d, issue)
            check = cp_checking(unit, issue)
            if check != "" {
                return check + " / " + site
            }
            return site
        }
        set i = i + 1
    }
    return ""
}

fn cp_values(unit: Unit, fields: List<CpField>, world: World) -> List<Val> {
    var values: List<Val> = []
    var i = 0
    while world.tick >= 0 and i < len(fields) {
        set values = append(values, world.values[unit.layout.slots[fields[i].index]])
        set i = i + 1
    }
    return values
}

fn cp_observe(side: CpSide, frame: Frame, outcome: Text, other: Issue, other_site: Text) -> CpObservation {
    cells = side.contract.cells
    world = frame.world
    cause = cp_site(side.unit, frame.error)
    proposed = frame.candidate.tick >= 0
    var evidence = ev_no_evidence()
    var name = ""
    if outcome == "failed" and frame.error.code == "InvariantFailed" and proposed {
        set name = cause
    } else if outcome == "committed" and other.code == "InvariantFailed" {
        set name = other_site
    }
    if name != "" {
        id = gs_lookup(side.unit, name)
        if id >= 0 and side.unit.decls[id].tag == "invariant" {
            var inspected = world
            if proposed {
                set inspected = frame.candidate
            }
            set evidence = ev_relation(side.unit, inspected, name, side.unit.decls[id].value, [])
        }
    }
    return CpObservation(outcome, world.tick, cp_values(side.unit, cells, world), cp_values(side.unit, cells, frame.candidate), proposed, frame.outputs, frame.error, cause, evidence)
}

fn cp_initialized(side: CpSide, start: Frame) -> CpObservation {
    if start.error.code == "" {
        return cp_observe(side, start, "initialized", gs_no_issue(), "")
    }
    return cp_observe(side, ev_frame(ev_no_world(), start.error), "failed", gs_no_issue(), "")
}

fn cp_same_failure(left: CpObservation, right: CpObservation) -> Bool {
    if left.failure.code == "" and right.failure.code == "" {
        return true
    }
    return left.failure.category == right.failure.category and left.failure.code == right.failure.code and left.site == right.site and left.has_proposal == right.has_proposal
}

fn cp_point(attempt: Int, input: ExInput, fields: List<CpField>, a: CpObservation, b: CpObservation) -> CpPoint {
    var changed: List<Text> = []
    if a.outcome != b.outcome {
        set changed = append(changed, "outcome")
    }
    if not cp_same_failure(a, b) {
        set changed = append(changed, "failure")
    }
    if a.tick != b.tick {
        set changed = append(changed, "tick")
    }
    if a.outputs != b.outputs {
        set changed = append(changed, "outputs")
    }
    if a.has_proposal != b.has_proposal or a.proposed != b.proposed {
        set changed = append(changed, "proposed")
    }
    var i = 0
    while i < len(a.cells) or i < len(b.cells) {
        if i >= len(a.cells) or i >= len(b.cells) or a.cells[i] != b.cells[i] {
            set changed = append(changed, "state." + fields[i].name)
        }
        set i = i + 1
    }
    return CpPoint(attempt, input, changed, a, b)
}

fn cp_no_point() -> CpPoint {
    empty = CpObservation("", -1, [], [], false, [], gs_no_issue(), "", ev_no_evidence())
    return CpPoint(-1, ex_no_input(), [], empty, empty)
}

fn cp_classify(point: CpPoint, earlier: Bool) -> Int {
    left = point.original
    right = point.candidate
    if right.outcome == "ineligible" {
        return 6
    }
    if left.outcome == "unexecuted" or right.outcome == "unexecuted" {
        return 7
    }
    if left.outcome == "failed" and right.outcome == "failed" {
        if cp_same_failure(left, right) {
            return 3
        }
        return 2
    }
    if right.outcome == "failed" {
        return 0
    }
    if left.outcome == "failed" {
        return 1
    }
    if earlier or len(point.changed) > 0 {
        return 4
    }
    return 5
}

fn cp_outcome(frame: Frame) -> Text {
    if frame.error.category == "Driver" {
        return "unexecuted"
    }
    if frame.error.code != "" {
        return "failed"
    }
    return "committed"
}

record CpPrefix {
    original: World,
    candidate: World,
    positions: List<Text>,
    first: CpPoint,
    last: CpPoint
}

fn cp_ended(prefix: CpPrefix) -> Bool {
    last = prefix.last
    return last.attempt > 0 and (last.original.outcome != "committed" or last.candidate.outcome != "committed")
}

fn cp_follow(left: CpSide, right: CpSide, prefix: CpPrefix, input: ExInput) -> CpPrefix {
    before = ev_step(left.unit, prefix.original, input.call, false)
    accepted = ex_advance(right.unit, right.settings, prefix.candidate, prefix.positions, input)
    var after = ev_frame(prefix.candidate, accepted.error)
    var outcome = "ineligible"
    if accepted.allowed {
        set after = ev_step(right.unit, prefix.candidate, input.call, false)
        set outcome = cp_outcome(after)
    } else if accepted.error.code != "" {
        set outcome = "unexecuted"
    }
    observed = cp_observe(left, before, cp_outcome(before), after.error, cp_site(right.unit, after.error))
    compared = cp_observe(right, after, outcome, before.error, observed.site)
    point = cp_point(prefix.last.attempt + 1, input, left.contract.cells, observed, compared)
    var first = prefix.first
    if first.attempt < 0 and len(point.changed) > 0 {
        set first = point
    }
    return CpPrefix(before.world, after.world, accepted.positions, first, point)
}

fn cp_pair(left: CpSide, right: CpSide, prefix: CpPrefix, last: ExInput) -> CpPair {
    var end = prefix
    if last.call.name != "" and not cp_ended(prefix) {
        set end = cp_follow(left, right, prefix, last)
    }
    if end.last.attempt == 0 {
        return CpPair(7, end.first, end.last)
    }
    return CpPair(cp_classify(end.last, end.first.attempt >= 0), end.first, end.last)
}
