record OptPoint {
    scores: List<Int>,
    node: SolNode
}

record OptRun {
    summary: Solution,
    points: List<OptPoint>
}

fn opt_check(unit: Unit, settings: ExSettings, world: World) -> SolCheck {
    clauses = settings.query.opt.clauses
    var i = 0
    while i < len(clauses) {
        clause = clauses[i]
        if clause.direction == "require" {
            tested = sol_eval(unit, settings, world, clause.value, "requirement")
            if tested.error.code != "" or tested.value.num == 0 {
                return SolCheck(false, ev_none(), tested.error)
            }
        }
        set i = i + 1
    }
    var scores: List<Val> = []
    set i = 0
    while i < len(clauses) {
        clause = clauses[i]
        if clause.direction != "require" {
            if clause.value.tag == "steps" {
                set scores = append(scores, ev_int(world.tick))
            } else {
                value = sol_eval(unit, settings, world, clause.value, "objective")
                if value.error.code != "" {
                    return SolCheck(false, ev_none(), value.error)
                }
                set scores = append(scores, value.value)
            }
        }
        set i = i + 1
    }
    if len(scores) == 0 {
        return SolCheck(true, ev_none(), gs_no_issue())
    }
    return SolCheck(true, ev_list(scores), gs_no_issue())
}

fn opt_scores(score: Val) -> List<Int> {
    var values: List<Int> = []
    var i = 0
    while i < len(score.items) {
        set values = append(values, score.items[i].num)
        set i = i + 1
    }
    return values
}

fn opt_score(point: OptPoint) -> Val {
    if len(point.scores) == 0 {
        return ev_none()
    }
    var values: List<Val> = []
    var i = 0
    while i < len(point.scores) {
        set values = append(values, ev_int(point.scores[i]))
        set i = i + 1
    }
    return ev_list(values)
}

fn opt_dominates(clauses: List<OptClause>, a: List<Int>, b: List<Int>) -> Bool {
    var strict = false
    var index = 0
    var i = 0
    while i < len(clauses) {
        direction = clauses[i].direction
        if direction != "require" {
            if a[index] != b[index] {
                if (a[index] < b[index]) != (direction == "minimize") {
                    return false
                }
                set strict = true
            }
            set index = index + 1
        }
        set i = i + 1
    }
    return strict
}

fn opt_insert(clauses: List<OptClause>, points: List<OptPoint>, proposed: OptPoint) -> List<OptPoint> {
    var i = 0
    var keep: List<OptPoint> = []
    var removed = false
    while i < len(points) {
        prior = points[i]
        if prior.scores == proposed.scores {
            if proposed.node.prefix.world.tick < prior.node.prefix.world.tick {
                return put(points, i, proposed)
            }
            return points
        }
        if opt_dominates(clauses, prior.scores, proposed.scores) {
            return points
        }
        if opt_dominates(clauses, proposed.scores, prior.scores) {
            if not removed {
                set removed = true
                var j = 0
                while j < i {
                    set keep = append(keep, points[j])
                    set j = j + 1
                }
            }
        } else if removed {
            set keep = append(keep, prior)
        }
        set i = i + 1
    }
    if removed {
        return append(keep, proposed)
    }
    return append(points, proposed)
}
