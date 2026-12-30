fn opt_factor(suffix: Text) -> Int {
    if suffix == "ns" or suffix == "b" or suffix == "B" {
        return 1
    }
    if suffix == "us" or suffix == "kb" or suffix == "KB" {
        return 1000
    }
    if suffix == "ms" or suffix == "mb" or suffix == "MB" {
        return 1000000
    }
    if suffix == "s" or suffix == "gb" or suffix == "GB" {
        return 1000000000
    }
    if suffix == "KiB" {
        return 1024
    }
    if suffix == "MiB" {
        return 1048576
    }
    if suffix == "GiB" {
        return 1073741824
    }
    return 0
}

fn opt_quantity(file: File, value: Term, suffix: Text) -> Term {
    if value.tag != "binary" or value.args[0].tag != "name" or value.args[1].tag != "int" {
        fail(syn_error(file, value.start, value.after + 1, "InvalidQuantity", "compare one metric with a quantity, such as latency < 10ms"))
    }
    var metric = value.args[0].op
    if gs_starts(metric, "baseline_") {
        set metric = slice(metric, 9, byte_count(metric))
    }
    duration = gs_has(["s", "ms", "us", "ns"], suffix)
    if duration and not gs_has(["latency", "p50", "p95", "p99", "mean", "maximum"], metric) or not duration and not gs_has(["memory", "binary_size", "requested_bytes", "heap_requested_bytes"], metric) {
        fail(syn_error(file, value.start, value.after + 1, "InvalidUnit", "unit " + suffix + " does not apply to " + metric))
    }
    amount = value.args[1]
    scale = opt_factor(suffix)
    if amount.number > 9223372036854775807 / scale {
        fail(syn_error(file, amount.start, amount.after + 1, "IntegerOutOfRange", "the scaled quantity exceeds the range of Int"))
    }
    converted = Term("int", "", amount.number * scale, [], amount.start, amount.after + 1)
    return Term("binary", value.op, 0, [value.args[0], converted], value.start, value.after + 1)
}

fn syn_optimize(file: File, start: Int, name: Text, horizon: Int, budget: Int, events: List<PlanEvent>, first: Int) -> Decl {
    var i = first
    var goal = gs_none()
    var hint = gs_none()
    var clauses: List<OptClause> = []
    var preserve = false
    var target = 0
    var objectives = 0
    var units = false
    while word(file, i) != "}" {
        key = word(file, i)
        position = i
        set i = i + 1
        if key == "target" {
            if target != 0 {
                fail(syn_error(file, position, i, "DuplicateSetting", "write one speedup target"))
            }
            number = syn_need(file, i, "=")
            set target = syn_integer(file, number)
            if target == 0 {
                fail(syn_error(file, number, number + 1, "InvalidTarget", "the speedup target must be positive"))
            }
            set i = syn_need(file, number + 1, "x")
        } else if key == "preserve" {
            if preserve {
                fail(syn_error(file, position, i, "DuplicateSetting", "write preserve behavior once"))
            }
            if word(file, i) == "=" {
                set i = i + 1
            }
            set i = syn_need(file, i, "behavior")
            set preserve = true
        } else if key == "goal" or key == "heuristic" {
            if key == "goal" and goal.tag != "" or key == "heuristic" and hint.tag != "" {
                fail(syn_error(file, position, i, "DuplicateSetting", "write one " + key + " per optimization"))
            }
            expr = syn_expr(file, syn_need(file, i, "="), 1)
            if key == "goal" {
                set goal = expr
            } else {
                set hint = expr
            }
            set i = expr.after
        } else if key == "minimize" or key == "maximize" or key == "require" {
            if word(file, i) == "=" {
                set i = i + 1
            }
            var value = syn_expr(file, i, 1)
            suffix = word(file, value.after)
            if opt_factor(suffix) > 0 {
                set value = opt_quantity(file, value, suffix)
                set units = true
            }
            if key != "require" {
                set objectives = objectives + 1
            }
            set i = value.after
            set clauses = append(clauses, OptClause(key, value, position, i))
        } else if key == "depth" or key == "futures" or key == "event" {
            fail(syn_error(file, position, i, "InvalidPlanSetting", "write depth, futures and events before optimization criteria"))
        } else {
            fail(syn_expected(file, position, "goal, minimize, maximize, require, heuristic, target, preserve or a closing brace"))
        }
    }
    var mode = "pareto"
    if preserve or target > 0 or units {
        if horizon != 0 or budget != 0 or len(events) > 0 or goal.tag != "" or hint.tag != "" {
            fail(syn_error(file, start, i + 1, "MixedOptimization", "use a separate plan to measure implementations and to search model states"))
        }
        set mode = "measure"
    }
    if objectives == 0 and goal.tag == "" and target == 0 {
        fail(syn_error(file, start, i + 1, "MissingObjective", "specify a goal, a speedup target, or an expression to minimize or maximize"))
    }
    opt = OptSpec(clauses, preserve, target)
    plan = PlanSpec(horizon, budget, events, mode, goal, gs_none(), hint, opt)
    return Decl("plan", name, start + 1, "", [], [], gs_none(), [], plan, start, i + 1)
}
