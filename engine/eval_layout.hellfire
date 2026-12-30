record EvLayout {
    names: CheckNames,
    slots: List<Int>,
    owners: List<Int>,
    initial: List<Val>,
    states: List<Int>,
    empty: EvRun,
    blank: Term,
    invariants: List<Int>
}

fn ev_unprepared() -> EvLayout {
    return EvLayout(CheckNames([], []), [], [], [], [], ev_empty_cache(ev_none(), false), gs_none(), [])
}

fn ev_layout(decls: List<Decl>, names: CheckNames, links: List<Int>) -> EvLayout {
    var slots: List<Int> = []
    var owners: List<Int> = []
    var initial: List<Val> = []
    var states: List<Int> = []
    var invariants: List<Int> = []
    nil = ev_none()
    var i = 0
    while i < len(decls) {
        kind = decls[i].tag
        var slot = -1
        if kind == "state" or kind == "capture" {
            set slot = len(initial)
            set initial = append(initial, nil)
            set owners = append(owners, i)
            if kind == "state" {
                set states = append(states, slot)
            }
        } else if kind == "invariant" {
            set invariants = append(invariants, i)
        }
        set slots = append(slots, slot)
        set i = i + 1
    }
    set i = 0
    while i < len(links) {
        set slots = put(slots, links[i], -2 - i)
        set i = i + 1
    }
    return EvLayout(names, slots, owners, initial, states, ev_empty_cache(nil, len(links) > 0), gs_none(), invariants)
}

fn ev_compatible(unit: Unit, world: World) -> Bool {
    return unit.file.source == world.origin and len(unit.layout.slots) == len(unit.decls) and len(unit.layout.owners) == len(world.values)
}
