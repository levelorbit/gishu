fn opt_axes(clauses: List<OptClause>) -> List<Bool> {
    var axes: List<Bool> = []
    var i = 0
    while i < len(clauses) {
        if clauses[i].direction != "require" {
            set axes = append(axes, clauses[i].direction == "minimize")
        }
        set i = i + 1
    }
    return axes
}

fn opt_axis_first(a: Int, b: Int, minimize: Bool) -> Bool {
    if minimize {
        return a <= b
    }
    return a >= b
}

fn opt_sorted_axis(points: List<OptPoint>, minimize: Bool) -> List<Int> {
    var order: List<Int> = []
    while len(order) < len(points) {
        set order = append(order, len(order))
    }
    var width = 1
    while width < len(points) {
        var merged: List<Int> = []
        while len(merged) < len(points) {
            var a = len(merged)
            middle = a + width
            var b = middle
            var end = middle + width
            if end > len(points) {
                set end = len(points)
            }
            while len(merged) < end {
                if b >= end or a < middle and opt_axis_first(points[order[a]].scores[0], points[order[b]].scores[0], minimize) {
                    set merged = append(merged, order[a])
                    set a = a + 1
                } else {
                    set merged = append(merged, order[b])
                    set b = b + 1
                }
            }
        }
        set order = merged
        set width = width * 2
    }
    return order
}

fn opt_sweep(points: List<OptPoint>, axes: List<Bool>) -> List<OptPoint> {
    order = opt_sorted_axis(points, axes[0])
    var slots: List<Int> = []
    while len(slots) < len(points) {
        set slots = append(slots, -1)
    }
    var previous = 0
    var i = 0
    while i < len(order) {
        initial = i == 0
        var first = order[i]
        var best = first
        set i = i + 1
        while i < len(order) and points[order[i]].scores[0] == points[first].scores[0] {
            index = order[i]
            value = points[index].scores[1]
            if value == points[best].scores[1] {
                if points[index].node.prefix.world.tick < points[best].node.prefix.world.tick {
                    set best = index
                }
            } else if (value < points[best].scores[1]) == axes[1] {
                set first = index
                set best = index
            }
            set i = i + 1
        }
        second = points[best].scores[1]
        if initial or second != previous and (second < previous) == axes[1] {
            set slots = put(slots, first, best)
            set previous = second
        }
    }
    var keep: List<OptPoint> = []
    set i = 0
    while i < len(slots) {
        if slots[i] >= 0 {
            set keep = append(keep, points[slots[i]])
        }
        set i = i + 1
    }
    return keep
}
