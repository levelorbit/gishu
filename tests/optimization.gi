fn ot_assert(ok: Bool, label: Text) -> Bool {
    if not ok {
        fail("OptimizationRegression  " + label)
    }
    return true
}

fn ot_unit(source: Text, bytecode: Bool) -> Unit {
    return ev_engine(syn_compile(source), bytecode)
}

fn ot_limits(max_steps: Int, frontier: Int) -> Options {
    return Options("", -1, -1, frontier, 0, 16, 8, "[]", [], Limits(-1, -1, max_steps, -1, -1, 0))
}

fn ot_tradeoffs(bytecode: Bool) -> Bool {
    actions = "state n=0 step add(x:Int){next n=n+x emit x} invariant ceiling=n<7"
    rules = " optimize allocation{depth=3 event add(1..3) minimize moves require n>1 maximize n minimize 120/n heuristic=1-n}"
    unit = ot_unit(actions + rules, bytecode)
    other = ot_unit(actions + rules, not bytecode)
    methods = ["bfs", "astar", "idastar"]
    var i = 0
    while i < len(methods) {
        method = methods[i]
        run = opt_search(unit, gs_defaults(), method, true, true)
        result = run.summary
        closed = ot_assert(result.optimal and result.complete and result.rejected == 10 and len(run.points) == 2, method + " committed endpoints")
        vectors = ot_assert(run.points[0].scores == [1, 3, 40] and run.points[1].scores == [2, 6, 20], method + " packed objectives in declaration order")
        witness = opt_witness(run.points[1])
        outputs = ot_assert(witness.outputs == [ev_int(3), ev_int(3)], method + " rejected emissions never escape")
        raw = opt_trace(unit, result, witness)
        path = gs_active(gs_replay_record(other, raw))
        goal = j_get(j_get(raw, "search"), "goal")
        replay = ot_assert(path.world == witness.world and j_get(goal, "score") == "[2,6,20]" and j_get(j_get(goal, "query"), "goal") == "null", method + " vector replay")
        report = opt_json(unit, run)
        exposed = ot_assert(j_get(report, "frontier_size") == "2" and j_get(j_array(j_get(report, "frontier"))[0], "score") == "[1,3,40]", method + " reported frontier")
        set i = i + 1
    }
    clauses = unit.decls[gs_lookup(unit, "allocation")].plan.opt.clauses
    best = [-9223372036854775807 - 1, 9223372036854775807, 0]
    worst = [9223372036854775807, -9223372036854775807 - 1, 1]
    return ot_assert(opt_dominates(clauses, best, worst) and not opt_dominates(clauses, worst, best) and not opt_dominates(clauses, best, best), "strict dominance at Int limits")
}

fn ot_ties(bytecode: Bool) -> Bool {
    actions = "state n=0 step scenic(){next n=1} step direct(){next n=4} step same(){next n=4} step advance(){next n=n+1} step finish(){next n=5}"
    rules = " optimize route{depth=4 event scenic when n==0 event direct when n==0 event same when n==0 event advance when n==1 or n==2 event finish when n==3 or n==4 goal=n==5 maximize n minimize 0 heuristic=(n/4)*100}"
    unit = ot_unit(actions + rules, bytecode)
    methods = ["bfs", "astar", "idastar"]
    var i = 0
    while i < len(methods) {
        run = opt_search(unit, gs_defaults(), methods[i], true, false)
        witness = run.summary.witness
        exact = ot_assert(run.summary.proven and len(run.points) == 1 and witness.tick == 2 and witness.inputs[0].call.name == "direct", methods[i] + " shortest then first")
        set i = i + 1
    }
    partial = opt_search(unit, ot_limits(6, 100), "astar", true, false)
    return ot_assert(partial.summary.status == "FOUND" and not partial.summary.proven and partial.summary.witness.tick == 4, "misleading estimate and interrupted proof")
}

fn ot_bounds(bytecode: Bool) -> Bool {
    intro = "state n=0 step add(x:Int){next n=n+x} optimize p{"
    criteria = " event add(1..2) minimize steps maximize n}"
    unit = ot_unit(intro + "depth=2" + criteria, bytecode)
    exact = opt_search(unit, gs_defaults(), "bfs", false, false)
    points = exact.points
    endpoints = ot_assert(exact.summary.complete and len(points) == 3 and points[0].scores == [0, 0] and points[2].scores == [2, 4], "initial world through horizon")
    recorded = opt_trace(unit, exact.summary, exact.summary.witness)
    root = ot_assert(gs_active(gs_replay_record(unit, recorded)).world.tick == 0, "tick zero evidence")
    interrupted = opt_search(unit, ot_limits(0, 100), "bfs", true, false)
    preserved = ot_assert(not interrupted.summary.optimal and len(interrupted.points) == 1 and interrupted.summary.stopped_by == "step limit", "root incumbent on budget stop")
    narrow = opt_search(unit, ot_limits(-1, 1), "bfs", true, false)
    cut = ot_assert(not narrow.summary.proven and narrow.summary.stopped_by == "frontier limit" and narrow.points[1].scores == [1, 2], "frontier bound")
    limited = ot_unit(intro + "depth=1 futures=1" + criteria, bytecode)
    stop = opt_search(limited, gs_defaults(), "bfs", true, false)
    futures_hit = ot_assert(stop.summary.stopped_by == "futures limit" and not stop.summary.proven and stop.points[1].scores == [1, 1], "terminal budget")
    sampled = ot_unit(intro + "depth=1 minimize steps maximize n}", bytecode)
    open = opt_search(sampled, gs_defaults(), "astar", true, true)
    unknown = ot_assert(open.summary.sampled and not open.summary.proven and len(open.points) > 0 and open.summary.stopped_by == "sampled input domain", "sampled frontier")
    disabled = ot_unit(intro + "event add when false require n>0 maximize n}", bytecode)
    no = opt_search(disabled, gs_defaults(), "idastar", true, true)
    return ot_assert(no.summary.status == "UNREACHABLE" and no.summary.blocked == 1 and no.summary.complete and not no.summary.sampled, "disabled open event")
}

fn ot_conditions(bytecode: Bool) -> Bool {
    intro = "state n=0 step inc(){next n=n+1} optimize p{depth=3 "
    late = ot_unit(intro + "require moves>=3 require 1/n==0 maximize n+steps}", bytecode)
    reach = opt_search(late, gs_defaults(), "bfs", true, false)
    feasible = ot_assert(reach.summary.optimal and reach.points[0].scores == [6], "failed requirements permit later endpoints")
    broken = ot_unit(intro + "maximize 1/(n-2) minimize steps}", bytecode)
    failed = opt_search(broken, gs_defaults(), "bfs", true, false)
    fault = ot_assert(failed.summary.status == "INVALID" and failed.summary.configuration_error.code == "QueryEvaluationFailed" and len(failed.summary.invalid_prefix) == 2 and not failed.summary.complete, "objective fault")
    guarded = ot_unit(intro + "goal=n>0 minimize 1/n require n>0}", bytecode)
    ready = opt_search(guarded, gs_defaults(), "bfs", true, false)
    safe = ot_assert(ready.summary.optimal and ready.summary.witness.tick == 2, "guarded score and equal tie")
    changed = ot_unit(intro + "goal=n>0 minimize 1/n require n>1}", bytecode)
    contract = cp_run(guarded, changed, gs_defaults(), "", true)
    incompatible = ot_assert(contract.status == 2 and gs_find(contract.body, "IncompatibleContract") >= 0, "requirements participate in strict comparison")
    shadow = "state steps=42 step wait(){} optimize p{depth=2 maximize 2*"
    stored = ot_unit(shadow + "steps}", bytecode)
    elapsed = ot_unit(shadow + "moves}", bytecode)
    different = cp_run(stored, elapsed, gs_defaults(), "", true)
    disambiguated = ot_assert(different.status == 2 and gs_find(different.body, "IncompatibleContract") >= 0, "elapsed steps and a state called steps are different objectives")
    simple = ot_unit(intro + "goal=n>1 minimize moves}", bytecode)
    old = sol_run(simple, gs_defaults(), "bfs", true)
    return ot_assert(old.optimal and old.settings.query.mode == "shortest" and old.witness.score == ev_int(2), "single-objective route")
}

fn ot_feasibility(bytecode: Bool) -> Bool {
    intro = "state n=0 step add(x:Int){next n=n+x} optimize p{depth=3 "
    unit = ot_unit(intro + "event add(1..1) goal=n>0 require n>=2}", bytecode)
    run = opt_search(unit, gs_defaults(), "bfs", true, false)
    result = run.summary
    found = ot_assert(result.proven and not result.optimal and result.attempts == 2 and result.witness.tick == 2 and result.witness.score == ev_none(), "constraint-only feasibility")
    body = opt_json(unit, run)
    shape = ot_assert(j_get(body, "optimal") == "null" and j_get(j_get(body, "query"), "objective") == "\"find\"", "no objective claim")
    raw = opt_trace(unit, result, result.witness)
    playback = gs_replay_record(unit, raw)
    args = GsArgs("replay", "proof.gtrace", [], [], [], false, bytecode)
    view = gs_replay_view(unit, args, raw, playback)
    verified = ot_assert(gs_find(view.body, "Feasible endpoint verified at tick 2") >= 0 and gs_find(view.body, "score") < 0, "feasibility replay")
    sampled = ot_unit(intro + "goal=true require moves>0}", bytecode)
    reachable = opt_search(sampled, gs_defaults(), "astar", true, true)
    observed = ot_assert(reachable.summary.proven and reachable.summary.sampled and not reachable.summary.complete and reachable.summary.attempts == 1, "sampled feasibility has a witness")
    impossible = ot_unit(intro + "event add(1..1) goal=true require n>3}", bytecode)
    absent = opt_search(impossible, gs_defaults(), "idastar", true, false)
    return ot_assert(absent.summary.status == "UNREACHABLE" and absent.summary.proven and len(absent.points) == 0, "finite feasibility proof")
}

fn ot_models(bytecode: Bool) -> Bool {
    start = "{\"step\":\"open\",\"adapter\":\"offline\",\"version\":\"1\",\"outcomes\":[{\"name\":\"deny\",\"from\":\"start\",\"to\":\"done\"},{\"name\":\"allow\",\"from\":\"start\",\"to\":\"ready\"}]}"
    closure = "{\"step\":\"finish\",\"adapter\":\"offline\",\"version\":\"1\",\"outcomes\":[{\"name\":\"commit\",\"from\":\"ready\",\"to\":\"done\"}]}"
    opts = Options("", -1, -1, 100, 0, 16, 8, j_join([start, closure]), ["open", "finish"], gs_unlimited())
    unit = ot_unit("state n=0 step open(){} step finish(){next n=2} optimize p{depth=2 require n>0 maximize n minimize moves}", bytecode)
    run = opt_search(unit, opts, "astar", true, true)
    result = run.summary
    witness = result.witness
    distinct = ot_assert(result.optimal and result.blocked == 1 and result.duplicates == 0 and witness.inputs[0].outcome.name == "allow", "model state distinguishes equal worlds")
    raw = opt_trace(unit, result, witness)
    inputs = j_get(j_get(raw, "search"), "inputs")
    return ot_assert(ex_inputs(inputs) == witness.inputs and run.points[0].scores == [2, 2], "recorded model choices")
}

fn ot_wide(bytecode: Bool) -> Bool {
    intro = "state a=0 state b=0 step select(y:Int,x:Int){next a=x next b=y} optimize p{depth=1 event select(-2..2,0..128) goal=steps>0 "
    unit = ot_unit(intro + "maximize -a minimize b*(b-1)-a}", bytecode)
    run = opt_search(unit, gs_defaults(), "bfs", true, false)
    count = ot_assert(run.summary.complete and len(run.points) == 129, "wide frontier")
    var i = 0
    while i < len(run.points) {
        witness = opt_witness(run.points[i])
        exact = ot_assert(run.points[i].scores == [-i, -i] and witness.inputs[0].call.args == [ev_int(0), ev_int(i)], "stable sweep at " + text(i))
        set i = i + 1
    }
    return true
}

fn gs_optimization_tests() -> Text {
    var i = 0
    while i < 2 {
        vm = i == 1
        complete = ot_tradeoffs(vm) and ot_ties(vm) and ot_bounds(vm) and ot_conditions(vm) and ot_feasibility(vm) and ot_models(vm) and ot_wide(vm)
        set i = i + 1
    }
    return "PASS  Pareto frontiers, requirements, proofs, cutoffs, strict comparison and witness replay"
}
