fn ev_values(unit: Unit, world: World, links: Bool) -> List<EvResult> {
    var results: List<EvResult> = []
    var cache = unit.layout.empty
    none = ev_none()
    valid = gs_no_issue()
    compatible = ev_compatible(unit, world)
    var i = 0
    while i < len(unit.decls) {
        d = unit.decls[i]
        if not compatible {
            set results = append(results, EvResult(none, [], ev_mismatch()))
        } else if d.tag == "link" and links {
            term = Term("name", d.name, i, [], d.position, d.position + 1)
            evaluated = ev_cached(unit, world, term, [], "<inspect>", false, cache)
            set cache = evaluated
            if evaluated.result.error.code == "" {
                set results = append(results, evaluated.result)
            } else {
                error = ev_note(evaluated.result.error, "inspecting " + d.name + " at tick " + text(world.tick), d.position, d.position + 1)
                set results = append(results, EvResult(none, [], error))
            }
        } else if unit.layout.slots[i] < 0 {
            set results = append(results, EvResult(none, [], valid))
        } else {
            set results = append(results, EvResult(world.values[unit.layout.slots[i]], [], valid))
        }
        set i = i + 1
    }
    return results
}

fn ev_no_evidence() -> EvEvidence {
    return EvEvidence("", "", ev_none(), "", "", ev_none())
}

fn ev_relation(unit: Unit, world: World, name: Text, term: Term, locals: List<Val>) -> EvEvidence {
    var check = term
    while check.tag == "group" {
        set check = check.args[0]
    }
    if check.tag != "binary" or check.op == "and" or check.op == "or" {
        return ev_no_evidence()
    }
    a = check.args[0]
    b = check.args[1]
    left = ev_named(unit, world, a, locals, name, false)
    right = ev_named(unit, world, b, locals, name, false)
    if left.error.code != "" or right.error.code != "" {
        return ev_no_evidence()
    }
    return EvEvidence(name, gs_span(unit.file, a.start, a.after), left.value, check.op, gs_span(unit.file, b.start, b.after), right.value)
}

fn ev_evidence(unit: Unit, path: Path) -> EvEvidence {
    if len(path.frames) == 0 or path.error.code == "" {
        return ev_no_evidence()
    }
    last = path.frames[len(path.frames) - 1]
    var i = 0
    while i < len(unit.decls) {
        d = unit.decls[i]
        if d.start <= path.error.start and d.after >= path.error.after {
            if path.error.code == "InvariantFailed" and d.tag == "invariant" and last.candidate.tick >= 0 {
                return ev_relation(unit, last.candidate, d.name, d.value, [])
            }
            if path.error.code == "ExpectationFailed" and d.tag == "scenario" {
                var j = 0
                while j < len(d.body) {
                    item = d.body[j]
                    if item.tag == "expect" and item.args[0].start == path.error.start {
                        return ev_relation(unit, path.world, d.name, item.args[0], path.locals)
                    }
                    set j = j + 1
                }
            }
        }
        set i = i + 1
    }
    return ev_no_evidence()
}
