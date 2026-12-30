fn ev_history(unit: Unit) -> EvHistory {
    root = ev_init(unit, false)
    return EvHistory([EvNode(ev_none(), -1, [], root, [])], 0, root.error)
}

fn ev_position(history: EvHistory) -> EvPosition {
    return EvPosition(history.nodes[history.current].anchor, history.current)
}

fn ev_here(history: EvHistory) -> World {
    return history.nodes[history.current].incoming.world
}

fn ev_move(history: EvHistory, target: Int, problem: Issue) -> EvHistory {
    return EvHistory(history.nodes, target, problem)
}

fn ev_push(unit: Unit, history: EvHistory, call: Call) -> EvHistory {
    return ev_play(unit, history, [call], -1).history
}

fn ev_play(unit: Unit, history: EvHistory, calls: List<Call>, pause_tick: Int) -> EvPlayback {
    var nodes = history.nodes
    var current = history.current
    var problem = history.error
    var i = 0
    while i < len(calls) {
        node = nodes[current]
        world = node.incoming.world
        if world.tick < 0 or world.tick == pause_tick {
            return EvPlayback(EvHistory(nodes, current, problem), i)
        }
        result = ev_step(unit, world, calls[i], true)
        set problem = result.error
        set i = i + 1
        if problem.code != "" {
            rejected = append(node.rejected, result)
            set nodes = put(nodes, current, EvNode(node.anchor, node.parent, node.children, node.incoming, rejected))
            return EvPlayback(EvHistory(nodes, current, problem), i)
        }
        child = len(nodes)
        updated = EvNode(node.anchor, node.parent, append(node.children, child), node.incoming, node.rejected)
        set nodes = put(nodes, current, updated)
        set nodes = append(nodes, EvNode(ev_none(), current, [], result, []))
        set current = child
    }
    return EvPlayback(EvHistory(nodes, current, problem), i)
}

fn ev_unavailable(history: EvHistory, tick: Int) -> EvHistory {
    message = "Tick " + text(tick) + " is unavailable on this branch. Retained tick " + text(ev_here(history).tick) + "."
    return ev_move(history, history.current, ev_driver_error("HistoryUnavailable", message))
}

fn ev_rewind(history: EvHistory, tick: Int) -> EvHistory {
    var i = history.current
    while i >= 0 and history.nodes[i].incoming.world.tick > tick {
        set i = history.nodes[i].parent
    }
    if i < 0 or history.nodes[i].incoming.world.tick != tick {
        return ev_unavailable(history, tick)
    }
    return ev_move(history, i, gs_no_issue())
}

fn ev_forward(history: EvHistory, selected: EvPosition) -> EvHistory {
    children = history.nodes[history.current].children
    tick = ev_here(history).tick
    if selected.index < 0 {
        if len(children) == 1 {
            return ev_move(history, children[0], gs_no_issue())
        }
        if len(children) > 1 {
            message = "Tick " + text(tick) + " has " + text(len(children)) + " continuations. Select a child."
            return ev_move(history, history.current, ev_driver_error("BranchRequired", message))
        }
    } else if selected.index < len(history.nodes) and os_same(selected.anchor, history.nodes[selected.index].anchor) {
        var i = 0
        while i < len(children) {
            if selected.index == children[i] {
                return ev_move(history, selected.index, gs_no_issue())
            }
            set i = i + 1
        }
    }
    if tick == 9223372036854775807 {
        return ev_unavailable(history, tick)
    }
    return ev_unavailable(history, tick + 1)
}

fn ev_outputs(history: EvHistory) -> List<Val> {
    var pending: List<List<Val>> = []
    var i = history.current
    while i > 0 {
        node = history.nodes[i]
        set pending = append(pending, node.incoming.outputs)
        set i = node.parent
    }
    var outputs: List<Val> = []
    set i = len(pending)
    while i > 0 {
        set i = i - 1
        var j = 0
        while j < len(pending[i]) {
            set outputs = append(outputs, pending[i][j])
            set j = j + 1
        }
    }
    return outputs
}
