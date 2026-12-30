fn gs_names(unit: Unit, tag: Text) -> List<Text> {
    var names: List<Text> = []
    var i = 0
    while i < len(unit.decls) {
        if unit.decls[i].tag == tag {
            set names = append(names, unit.decls[i].name)
        }
        set i = i + 1
    }
    return names
}

fn gs_scenario(unit: Unit, args: GsArgs) -> Text {
    if gs_flag(args, "scenario") {
        return gs_opt(args, "scenario")
    }
    scenarios = gs_names(unit, "scenario")
    if len(scenarios) == 0 {
        fail("NoScenarios  No scenario is declared. Supply a driver call using --call or --driver.")
    }
    if len(scenarios) != 1 {
        fail("ScenarioRequired  Choose a scenario with --scenario. Available names are " + text_join(scenarios, ", ") + ".")
    }
    return scenarios[0]
}

fn gs_call_args(raw: Text) -> List<Val> {
    var values: List<Val> = []
    if raw == "" {
        return values
    }
    if j_char(raw, 0) != 91 {
        fail("InvalidCall  Expected an array of arguments.")
    }
    args = j_array(raw)
    var i = 0
    while i < len(args) {
        v = gs_read_val(args[i])
        if v.tag == 0 {
            fail("InvalidCall  Expected an Int, Bool, Text or List.")
        }
        set values = append(values, v)
        set i = i + 1
    }
    return values
}

fn gs_read_call(raw: Text) -> Call {
    name = j_get(raw, "step")
    if j_char(name, 0) != 34 or not model_only(raw, ["step", "args"]) {
        fail("InvalidCall  Expected a JSON object with step and args.")
    }
    return Call(j_str(name), gs_call_args(j_get(raw, "args")))
}

fn gs_read_calls(raw: Text) -> List<Call> {
    values = j_array(raw)
    var calls: List<Call> = []
    var i = 0
    while i < len(values) {
        set calls = append(calls, gs_read_call(values[i]))
        set i = i + 1
    }
    return calls
}

fn gs_parse_call(raw: Text) -> Call {
    s = gs_trim(raw)
    open = gs_find(s, "(")
    if open < 1 or not gs_ends(s, ")") {
        fail("InvalidCall  Expected a name with JSON arguments, e.g. draw(40).")
    }
    name = gs_trim(slice(s, 0, open))
    values = j_parse("[" + slice(s, open + 1, byte_count(s) - 1) + "]")
    return Call(name, gs_call_args(values))
}

fn gs_direct_call(unit: Unit, args: GsArgs) -> Call {
    name = args.extra[0]
    id = gs_lookup(unit, name)
    var values: List<Val> = []
    var i = 1
    while i < len(args.extra) {
        s = args.extra[i]
        if id >= 0 and i <= len(unit.decls[id].params) and unit.decls[id].params[i - 1].kind == "Text" and j_char(s, j_ws(s, 0)) != 34 {
            set values = append(values, ev_text(s))
        } else {
            v = gs_read_val(j_parse(s))
            if v.tag == 0 {
                fail("InvalidArgument  Expected a JSON value for argument " + text(i) + " of '" + name + "'.")
            }
            set values = append(values, v)
        }
        set i = i + 1
    }
    return Call(name, values)
}

fn gs_supplied(args: GsArgs) -> Bool {
    return gs_flag(args, "scenario") or gs_flag(args, "inputs") or gs_flag(args, "call") or gs_flag(args, "driver")
}

fn gs_entry(unit: Unit, args: GsArgs) -> Call {
    if args.action == "call" {
        return gs_direct_call(unit, args)
    }
    if args.action != "run" {
        return ev_no_call()
    }
    functions = gs_names(unit, "fn")
    library = len(functions) > 0 and len(gs_names(unit, "step")) == 0 and len(gs_names(unit, "scenario")) == 0
    var call = ev_no_call()
    if not gs_supplied(args) {
        if gs_has(functions, "main") {
            set call = Call("main", [])
        } else if library {
            fail("MissingMain  Define fn main() to run this file directly, or use hellfire call FILE FUNCTION [VALUE]... to call a function.")
        }
    } else if gs_flag(args, "call") {
        raw = gs_opt(args, "call")
        open = gs_find(raw, "(")
        if open > 0 and (library or gs_has(functions, gs_trim(slice(raw, 0, open)))) {
            set call = gs_parse_call(raw)
        }
    }
    if call.name != "" {
        if len(gs_many(args, "call")) > 1 or gs_flag(args, "scenario") or gs_flag(args, "inputs") {
            fail("ConflictingInputs  A function call runs on its own. Supply one function and its arguments.")
        }
        if gs_flag(args, "inspect") or gs_flag(args, "save-trace") or gs_flag(args, "save-failure") {
            fail("NoFunctionHistory  A pure function has no timeline to inspect or save.")
        }
    }
    return call
}

fn gs_evaluate(unit: Unit, call: Call, json: Bool) -> GsOutput {
    result = ev_call(unit, call)
    if result.error.code != "" {
        fail(gs_fault(unit.file, result.error))
    }
    if json {
        return GsOutput(0, "{\"status\":\"PASS\",\"program_id\":" + j_quote(gs_id(unit.file.source)) + ",\"function\":" + j_quote(call.name) + ",\"arguments\":" + gs_vals(call.args) + ",\"result\":" + gs_val(result.value) + "}")
    }
    return GsOutput(0, ev_show(result.value))
}

fn gs_drive(unit: Unit, args: GsArgs, start: World) -> Path {
    return gs_active(gs_flow(unit, args, start, "", [], true).run)
}

fn gs_at(run: GsRun, tick: Int) -> World {
    world = ev_branch_at(run.paths, tick)
    if world.tick < 0 {
        fail("HistoryUnavailable  Cannot access tick " + text(tick) + ". This branch covers committed ticks 0.." + text(gs_active(run).world.tick) + ".")
    }
    return world
}

fn gs_fork(unit: Unit, args: GsArgs, run: GsRun) -> GsRun {
    fork = gs_number(args, "fork-at", -1)
    if fork < 0 {
        return run
    }
    branch = gs_drive(unit, args, gs_at(run, fork))
    return GsRun(run.name, run.inputs, append(run.paths, branch))
}

fn gs_execute(unit: Unit, args: GsArgs) -> GsRun {
    run = gs_collect(unit, args, true).run
    if gs_active(run).start.tick < 0 {
        return run
    }
    return gs_fork(unit, args, run)
}
