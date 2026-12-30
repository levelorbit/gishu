fn syn_type(file: File, start: Int) -> TypeRead {
    var i = start
    var nested = 0
    var kind = ""
    while word(file, i) == "List" {
        set i = syn_need(file, i + 1, "<")
        set nested = nested + 1
        if nested >= 128 {
            fail(syn_too_deep(file, i, i + 1))
        }
        set kind = kind + "List<"
    }
    base = word(file, i)
    if base != "Int" and base != "Bool" and base != "Text" {
        fail(syn_expected(file, i, "a type (Int, Bool, Text or List<T>)"))
    }
    set kind = kind + base
    set i = i + 1
    while nested > 0 {
        set i = syn_need(file, i, ">")
        set kind = kind + ">"
        set nested = nested - 1
    }
    return TypeRead(kind, i)
}

fn syn_parameters(file: File, open: Int, domains: Bool) -> SynParams {
    var i = syn_need(file, open, "(")
    var params: List<ParamSpec> = []
    var more = word(file, i) != ")"
    while more {
        position = i
        name = syn_name(file, i)
        set i = syn_need(file, i + 1, ":")
        s = word(file, i)
        if domains and syn_is_name(s) and not syn_reserved(s) {
            set params = append(params, ParamSpec(name, "Int", s, [], position))
            set i = i + 1
        } else {
            parsed = syn_type(file, i)
            set params = append(params, ParamSpec(name, parsed.kind, "", [], position))
            set i = parsed.after
        }
        set more = word(file, i) == ","
        if more {
            set i = i + 1
        }
    }
    return SynParams(params, syn_need(file, i, ")"))
}

fn syn_range(file: File, start: Int) -> RangeSpec {
    var i = start
    var low_sign = 1
    if word(file, i) == "-" {
        set low_sign = -1
        set i = i + 1
    }
    low = low_sign * syn_integer(file, i)
    set i = syn_need(file, i + 1, "..")
    var high_sign = 1
    if word(file, i) == "-" {
        set high_sign = -1
        set i = i + 1
    }
    high = high_sign * syn_integer(file, i)
    return RangeSpec(low, high, start, i + 1)
}

fn syn_capture(file: File, i: Int, level: Int) -> Statement {
    name = syn_name(file, i)
    value = syn_expr(file, syn_need(file, i + 1, "="), level)
    return Statement("capture", name, i, [value], [], [], i, value.after)
}

fn syn_action(file: File, i: Int, level: Int) -> Statement {
    s = word(file, i)
    if s == "next" {
        target = syn_name(file, i + 1)
        value = syn_expr(file, syn_need(file, i + 2, "="), level)
        return Statement(s, target, i + 1, [value], [], [], i, value.after)
    }
    if s == "emit" {
        value = syn_expr(file, i + 1, level)
        return Statement(s, "", i, [value], [], [], i, value.after)
    }
    if s == "if" {
        test = syn_expr(file, i + 1, level)
        yes = syn_block(file, test.after, level + 1)
        if word(file, yes.after) == "else" {
            no = syn_block(file, yes.after + 1, level + 1)
            return Statement(s, "", i, [test], yes.lines, no.lines, i, no.after)
        }
        return Statement(s, "", i, [test], yes.lines, [], i, yes.after)
    }
    if s == "do" {
        fail(syn_error(file, i, i + 1, "InvalidAction", "steps cannot call other steps. Use `do` in a scenario"))
    }
    if s == "" {
        fail(syn_expected(file, i, "`}` to close the step block"))
    }
    return syn_capture(file, i, level)
}

fn syn_block(file: File, open: Int, level: Int) -> SynBody {
    if level > 128 {
        fail(syn_too_deep(file, open, open + 1))
    }
    var i = syn_need(file, open, "{")
    var lines: List<Statement> = []
    while word(file, i) != "}" {
        line = syn_action(file, i, level)
        set lines = append(lines, line)
        set i = line.after
    }
    return SynBody(lines, i + 1)
}

fn syn_callable(file: File, start: Int, tag: Text, name: Text) -> Decl {
    signature = syn_parameters(file, start + 2, tag == "step")
    if tag == "step" {
        actions = syn_block(file, signature.after, 1)
        return Decl(tag, name, start + 1, "", signature.params, actions.lines, gs_none(), [], gs_empty_plan(), start, actions.after)
    }
    result = syn_type(file, syn_need(file, signature.after, "->"))
    var i = syn_need(file, result.after, "{")
    var lines: List<Statement> = []
    while word(file, i) != "return" {
        if word(file, i) == "}" or word(file, i) == "" {
            fail(syn_expected(file, i, "a final `return` expression"))
        }
        line = syn_capture(file, i, 1)
        set lines = append(lines, line)
        set i = line.after
    }
    value = syn_expr(file, i + 1, 1)
    after = syn_need(file, value.after, "}")
    return Decl(tag, name, start + 1, result.kind, signature.params, lines, value, [], gs_empty_plan(), start, after)
}

fn syn_check_line(file: File, i: Int) -> Statement {
    s = word(file, i)
    if s == "do" {
        target = syn_name(file, i + 1)
        open = syn_need(file, i + 2, "(") - 1
        args = syn_items(file, open, 1, ")")
        return Statement(s, target, i + 1, args.items, [], [], i, args.after)
    }
    if s == "expect" {
        value = syn_expr(file, i + 1, 1)
        return Statement(s, "", i, [value], [], [], i, value.after)
    }
    if s == "choose" {
        fail(syn_error(file, i, i + 1, "LateChoice", "all choices must precede the first scenario check"))
    }
    if s == "" {
        fail(syn_expected(file, i, "`}` to close the scenario"))
    }
    return syn_capture(file, i, 1)
}

fn syn_scenario(file: File, start: Int, name: Text) -> Decl {
    var i = syn_need(file, start + 2, "{")
    var choices: List<ParamSpec> = []
    while word(file, i) == "choose" {
        label = syn_name(file, i + 1)
        bounds = syn_range(file, syn_need(file, i + 2, "in"))
        set choices = append(choices, ParamSpec(label, "Int", "", [bounds], i + 1))
        set i = bounds.after
    }
    var lines: List<Statement> = []
    if word(file, i) == "}" {
        fail(syn_expected(file, i, "at least one scenario check (`do`, `expect` or a capture)"))
    }
    while word(file, i) != "}" {
        line = syn_check_line(file, i)
        set lines = append(lines, line)
        set i = line.after
    }
    return Decl("scenario", name, start + 1, "", choices, lines, gs_none(), [], gs_empty_plan(), start, i + 1)
}

fn syn_event(file: File, start: Int) -> PlanEvent {
    name = syn_name(file, start + 1)
    var i = start + 2
    var ranges: List<RangeSpec> = []
    if word(file, i) == "(" {
        var more = true
        while more {
            bounds = syn_range(file, i + 1)
            set ranges = append(ranges, bounds)
            set i = bounds.after
            set more = word(file, i) == ","
        }
        set i = syn_need(file, i, ")")
    }
    var condition = gs_none()
    if word(file, i) == "when" {
        set condition = syn_expr(file, i + 1, 1)
        set i = condition.after
    }
    return PlanEvent(name, ranges, condition, start + 1, i)
}

fn syn_plan(file: File, start: Int, name: Text) -> Decl {
    var i = syn_need(file, start + 2, "{")
    var horizon = 0
    var budget = 0
    if word(file, i) == "depth" {
        set horizon = syn_integer(file, syn_need(file, i + 1, "="))
        set i = i + 3
    }
    if word(file, i) == "futures" {
        set budget = syn_integer(file, syn_need(file, i + 1, "="))
        set i = i + 3
    }
    var events: List<PlanEvent> = []
    while word(file, i) == "event" {
        item = syn_event(file, i)
        set events = append(events, item)
        set i = item.after
    }
    if word(file, start) == "optimize" {
        return syn_optimize(file, start, name, horizon, budget, events, i)
    }
    var mode = ""
    var goal = gs_none()
    var score = gs_none()
    var hint = gs_none()
    if word(file, i) == "goal" {
        set mode = "find"
        set goal = syn_expr(file, syn_need(file, i + 1, "="), 1)
        set i = goal.after
        if word(file, i) == "minimize" or word(file, i) == "maximize" {
            set mode = word(file, i)
            set score = syn_expr(file, syn_need(file, i + 1, "="), 1)
            set i = score.after
            if mode == "minimize" and score.tag == "name" and score.op == "steps" {
                set mode = "shortest"
                set score = gs_none()
            }
        }
        if word(file, i) == "heuristic" {
            set hint = syn_expr(file, syn_need(file, i + 1, "="), 1)
            set i = hint.after
        }
        s = word(file, i)
        if s == "event" or s == "goal" or s == "minimize" or s == "maximize" or s == "heuristic" {
            fail(syn_error(file, i, i + 1, "InvalidPlanSetting", "after events, write one `goal`, at most one objective, then an optional `heuristic`"))
        }
    } else if word(file, i) == "minimize" or word(file, i) == "maximize" or word(file, i) == "heuristic" {
        fail(syn_error(file, i, i + 1, "MissingGoal", "write a boolean `goal` before an objective or heuristic"))
    }
    if word(file, i) == "depth" or word(file, i) == "futures" {
        fail(syn_error(file, i, i + 1, "InvalidPlanSetting", "write `depth` before `futures`, each at most once and before events"))
    }
    after = syn_need(file, i, "}")
    plan = PlanSpec(horizon, budget, events, mode, goal, score, hint, gs_no_optimization())
    return Decl("plan", name, start + 1, "", [], [], gs_none(), [], plan, start, after)
}

fn syn_declaration(file: File, i: Int) -> Decl {
    s = word(file, i)
    if s == "type" and syn_is_name(word(file, i + 1)) {
        name = syn_name(file, i + 1)
        bounds = syn_range(file, syn_need(file, i + 2, "="))
        return Decl(s, name, i + 1, "", [], [], gs_none(), [bounds], gs_empty_plan(), i, bounds.after)
    }
    if s == "state" or s == "invariant" {
        name = syn_name(file, i + 1)
        value = syn_expr(file, syn_need(file, i + 2, "="), 1)
        return Decl(s, name, i + 1, "", [], [], value, [], gs_empty_plan(), i, value.after)
    }
    if s == "fn" or s == "step" {
        return syn_callable(file, i, s, syn_name(file, i + 1))
    }
    if s == "scenario" {
        return syn_scenario(file, i, syn_name(file, i + 1))
    }
    if s == "simulate" or s == "optimize" and syn_is_name(word(file, i + 1)) {
        return syn_plan(file, i, syn_name(file, i + 1))
    }
    name = syn_name(file, i)
    var tag = "capture"
    if word(file, i + 1) == ":=" {
        set tag = "link"
    } else if word(file, i + 1) != "=" {
        fail(syn_expected(file, i + 1, "`=` or `:=` after the binding name"))
    }
    value = syn_expr(file, i + 2, 1)
    return Decl(tag, name, i, "", [], [], value, [], gs_empty_plan(), i, value.after)
}

fn syn_parse(source: Text) -> Unit {
    file = syn_scan(source, false)
    var decls: List<Decl> = []
    var i = 0
    while word(file, i) != "" {
        item = syn_declaration(file, i)
        set decls = append(decls, item)
        set i = item.after
    }
    if len(decls) == 0 {
        fail(syn_expected(file, i, "at least one declaration"))
    }
    return Unit(file, decls, [], [], [], ev_unprepared())
}
