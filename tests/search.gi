fn st_assert(ok: Bool, label: Text) -> Bool {
    if not ok {
        fail("SearchRegression  " + label)
    }
    return true
}

fn st_unit(source: Text, bytecode: Bool) -> Unit {
    return ev_engine(syn_compile(source), bytecode)
}

fn st_options(max_steps: Int, frontier: Int, models: Text) -> Options {
    return Options("", -1, -1, frontier, -1, 16, 8, models, [], Limits(-1, -1, max_steps, -1, -1, 0))
}

fn st_guidance(bytecode: Bool) -> Bool {
    actions = "state n=0 step scenic(){next n=1} step direct(){next n=4} step advance(){next n=n+1} step finish(){next n=5}"
    rules = " simulate route{depth=4 event scenic when n==0 event direct when n==0 event advance when n==1 or n==2 event finish when n==3 or n==4 goal=n==5 minimize=steps heuristic="
    unit = st_unit(actions + rules + "(n/4)*100}", bytecode)
    methods = ["bfs", "astar", "idastar"]
    attempts = [4, 6, 19]
    var i = 0
    while i < len(methods) {
        method = methods[i]
        proof = sol_run(unit, gs_defaults(), method, true)
        direct = st_assert(proof.proven and proof.optimal and proof.witness.tick == 2 and proof.witness.inputs[0].call.name == "direct" and proof.attempts == attempts[i], method + " proof")
        if i > 0 {
            quick = sol_run(unit, gs_defaults(), method, false)
            slow = st_assert(not quick.proven and quick.witness.tick == 4 and quick.witness.inputs[0].call.name == "scenic", method + " misleading heuristic")
            partial = sol_run(unit, st_options(quick.attempts, 100, "[]"), method, true)
            preserved = st_assert(partial.status == "FOUND" and not partial.optimal and partial.witness == quick.witness and partial.stopped_by == "step limit", method + " interrupted proof")
            huge = sol_run(st_unit(actions + rules + "9223372036854775807}", bytecode), gs_defaults(), method, true)
            wide = st_assert(huge.optimal and huge.witness.tick == 2 and huge.ignored_heuristics == 0, method + " priority overflow")
            broken = sol_run(st_unit(actions + rules + "1/0}", bytecode), gs_defaults(), method, true)
            safe = st_assert(broken.optimal and broken.witness.tick == 2 and broken.ignored_heuristics > 0 and broken.first_heuristic_error.code == "QueryEvaluationFailed", method + " hint fallback")
        }
        set i = i + 1
    }
    return true
}

fn st_goals(bytecode: Bool) -> Bool {
    root = st_unit("step bad(){emit 1/0} simulate p{event bad when false goal=true minimize=steps}", bytecode)
    initial = sol_run(root, st_options(0, 1, "[]"), "astar", true)
    zero = st_assert(initial.proven and initial.witness.tick == 0 and initial.attempts == 0, "initial goal")
    no = sol_run(st_unit("step bad(){emit 1/0} simulate p{event bad when false goal=false}", bytecode), gs_defaults(), "idastar", true)
    blocked = st_assert(no.status == "UNREACHABLE" and no.blocked == 1 and no.attempts == 0, "closed blocked root")
    game = st_unit("state n=0 invariant cap=n<=1 step bad(){next n=2 emit 33} step ok(){next n=1 emit 44} simulate p{depth=2 goal=n==1}", bytecode)
    hit = sol_run(game, gs_defaults(), "bfs", false)
    reject = st_assert(hit.proven and hit.rejected == 1 and hit.witness.outputs == [ev_int(44)] and ex_run(game, gs_defaults(), false).failed == 2, "committed goals and exhaustive exploration")
    climb = st_unit("state n=0 step inc(){next n=n+1} simulate p{depth=7 goal=true maximize=-(n-4)*(n-4)-5}", bytecode)
    exact = sol_run(climb, gs_defaults(), "idastar", true)
    score = st_assert(exact.optimal and exact.witness.tick == 4 and exact.witness.score == ev_int(-5), "improvement beyond matching states")
    sampled = st_unit("state n=0 step start(){next n=1} step open(x:Int){next n=2} simulate p{depth=2 event start when n==0 event open when n==1 goal=n==2 minimize=steps}", bytecode)
    shortest = sol_run(sampled, gs_defaults(), "bfs", true)
    known = st_assert(shortest.sampled and shortest.optimal and shortest.witness.tick == 2, "samples only at witness depth")
    earlier = st_unit("state n=0 step forward(){next n=n+1} step sampled(x:Int){} simulate p{depth=2 event forward event sampled when n==0 goal=n==2 minimize=steps}", bytecode)
    methods = ["bfs", "astar", "idastar"]
    var i = 0
    while i < len(methods) {
        uncertain = sol_run(earlier, gs_defaults(), methods[i], true)
        kept = st_assert(uncertain.status == "FOUND" and not uncertain.proven and not uncertain.optimal and uncertain.stopped_by == "sampled input domain", methods[i] + " open earlier depth")
        set i = i + 1
    }
    return true
}

fn st_resume(unit: Unit, opts: Options, label: Text) -> Bool {
    direct = ex_run(unit, opts, false)
    started = ex_start(unit, opts)
    var paused = started
    while not paused.finished {
        advanced = ex_step(paused)
        previous = ex_report(paused)
        current = ex_report(advanced)
        boundary = st_assert(current.attempts <= previous.attempts + 1 and (advanced.finished or current.attempts > previous.attempts), label + " atomic boundary")
        set paused = advanced
    }
    forked = ex_resume(started, direct.attempts / 2)
    return st_assert(ex_report(started).attempts == 0 and ex_finish(forked) == direct and ex_report(paused) == direct and ex_finish(paused) == direct, label + " resumed order and evidence")
}

fn st_boundaries(bytecode: Bool) -> Bool {
    hints = st_unit("state charge=100 usable:=charge-10 danger:=1/0 step start(){next charge=charge-40} step draw(units:Int){if units<=usable{emit units} if false and units<danger{emit units}} simulate p{depth=2 event start when charge==100 event draw when charge==60}", bytecode)
    report = ex_run(hints, gs_defaults(), false)
    rows = report.selections
    lazy = st_assert(report.failed == 0 and rows[6].input.call.args == [ev_int(49)] and rows[7].input.call.args == [ev_int(50)] and rows[8].input.call.args == [ev_int(51)], "live thresholds and dormant fault")
    mixed = st_unit("state n=1 step bad(){emit 1/0} step zero(){next n=0} simulate p{depth=2 event bad event zero when 1/n>0}", bytecode)
    interrupted = ex_run(mixed, st_options(1, 100, "[]"), false)
    retained = st_assert(interrupted.status == "FAIL" and not interrupted.complete and interrupted.failed == 1 and interrupted.stopped_by == "step limit", "rejection counts toward the limit")
    fault = ex_run(mixed, gs_defaults(), false)
    earlier = st_assert(fault.status == "INVALID" and fault.failed == 1 and fault.configuration_error.code == "FilterFailed" and fault.invalid_prefix[0].call.name == "zero", "filter error preserves prior failures")
    boundary = st_unit("state n=1 step zero(){next n=0} simulate p{depth=1 event zero when 1/n>0}", bytecode)
    return st_assert(ex_run(boundary, gs_defaults(), false).complete, "horizon has no outgoing filters") and st_resume(mixed, gs_defaults(), "failed prefix")
}

fn st_graph(bytecode: Bool) -> Bool {
    quiet = st_unit("step nop(side:Bool){} simulate p{depth=5 goal=false}", bytecode)
    loud = st_unit("step nop(side:Bool){emit side} simulate p{depth=5 goal=false}", bytecode)
    merged = sol_run(quiet, st_options(-1, 1, "[]"), "astar", true)
    full = sol_run(loud, gs_defaults(), "bfs", true)
    exact = st_assert(merged.duplicates == 4 and merged.peak_frontier == 1 and merged.complete and full.duplicates == 0 and full.terminal_visits == 32, "emission key and full cache")
    limited = sol_run(loud, st_options(-1, 1, "[]"), "bfs", true)
    capped = st_assert(limited.status == "INCOMPLETE" and limited.stopped_by == "frontier limit", "frontier cap")
    open = st_unit("step open(n:Int){} simulate p{depth=3 goal=false}", bytecode)
    stream = sol_run(open, st_options(-1, 100, "[]"), "bfs", true)
    seeds = st_assert(not stream.proven and stream.sampled and stream.duplicates == 10 and stream.selections[5].input.call.args[0].num == -328343037741019126 and stream.selections[11].input.call.args[0].num == -7456269627394425387 and stream.selections[17].input.call.args[0].num == -8775608165487371211, "seed 18446744073709551615 by tick")
    samples = st_unit("step log(s:Text, xs:List<Bool>){} simulate p{depth=1 goal=false}", bytecode)
    opts = Options("", -1, -1, 100, -1, 3, 4, "[]", [], gs_defaults().limits)
    resumed = st_resume(samples, opts, "sampled Cartesian product")
    sampled = ex_run(samples, opts, false)
    last = sampled.selections[48].input.call.args
    carry = st_assert(sampled.attempts == 49 and last[0] == ev_text("e") and len(last[1].items) == 4, "seeded lazy text and list domains")
    brief = sol_search(samples, opts, "bfs", true, false)
    omitted = st_assert(brief.attempts == 49 and brief.sampled and not brief.proven and len(brief.selections) == 0, "bounded human summary")
    summary = sol_render(samples, brief, false)
    disclosed = st_assert(gs_find(summary, "frontier limit 100") >= 0 and gs_find(summary, "seed 18446744073709551615") >= 0 and gs_find(summary, "text up to 3   lists up to 4") >= 0, "disclosed search scope")
    huge = st_unit("step pair(x:Int,y:Int){} simulate p{depth=1 futures=3 event pair(-9223372036854775807..9223372036854775807,3..4)}", bytecode)
    rows = ex_run(huge, gs_defaults(), true)
    return st_assert(rows.attempts == 3 and rows.pending_prefixes == 1 and rows.histories[2].inputs[0].call.args == [ev_int(-9223372036854775806), ev_int(3)], "lazy Cartesian carry")
}

fn st_models(bytecode: Bool) -> Bool {
    a = "{\"step\":\"request\",\"adapter\":\"service\",\"version\":\"2\",\"outcomes\":[{\"name\":\"deny\",\"from\":\"start\",\"to\":\"closed\"},{\"name\":\"allow\",\"from\":\"start\",\"to\":\"pending\"}]}"
    b = "{\"step\":\"ack\",\"adapter\":\"service\",\"version\":\"2\",\"outcomes\":[{\"name\":\"commit\",\"from\":\"pending\",\"to\":\"closed\"}]}"
    unit = st_unit("state ready=false step request(){} step ack(){next ready=true} simulate p{depth=2 goal=ready minimize=steps}", bytecode)
    opts = st_options(-1, 100, j_join([a, b]))
    report = ex_run(unit, opts, true)
    resumed = st_resume(unit, opts, "stateful adapter")
    result = sol_run(unit, opts, "astar", true)
    branch = st_assert(result.optimal and result.duplicates == 0 and result.witness.tick == 2 and result.witness.inputs[0].outcome.name == "allow", "shared adapter branch identity")
    order = st_assert(report.complete and report.histories[0].terminal == "blocked" and report.histories[1].terminal == "passed" and report.histories[0].inputs[0].outcome.name == "deny", "stable model order and blocked leaf")
    tampered = [report.histories[0].inputs[0], result.witness.inputs[1]]
    replay = st_assert(gs_attempt_inputs(unit, report.settings, tampered).error.code == "IneligibleEvent", "frozen model transition")
    invalid = st_assert(ex_settings(unit, st_options(-1, 10, j_join([a, a]))).error.code == "InvalidModel", "duplicate bindings")
    finite = "[{\"step\":\"reply\",\"adapter\":\"offline\",\"version\":\"1\",\"outcomes\":[{\"name\":\"done\",\"from\":\"start\",\"to\":\"end\"}]"
    closed = st_unit("step reply(){}", bytecode)
    exact = ex_run(closed, st_options(-1, 100, finite + "}]"), false)
    open = ex_run(closed, st_options(-1, 100, finite + ",\"sampled\":true}]"), false)
    exhausted = st_assert(exact.complete and exact.blocked == 1 and not open.complete and open.blocked == 0 and open.terminal_paths == 0 and open.sampled, "empty sampler is not a blocked path")
    narrowed = st_unit("step accept(n:Int){} simulate p{depth=1 event accept(1..2)}", bytecode)
    edges = "[{\"step\":\"accept\",\"adapter\":\"offline\",\"version\":\"1\",\"outcomes\":[{\"name\":\"x\",\"args\":[2]},{\"name\":\"out\",\"args\":[3]},{\"name\":\"a\",\"args\":[1]},{\"name\":\"b\",\"args\":[2]}]}]"
    selected = ex_run(narrowed, st_options(-1, 100, edges), false)
    choices = selected.selections
    order_check = st_assert(selected.complete and selected.passed == 3 and choices[0].input.outcome.name == "a" and choices[1].input.outcome.name == "x" and choices[2].input.outcome.name == "b", "model range intersection and stable ties")
    fault = st_unit("state n=1 step go(){next n=0} simulate p{event go when 1/n>0 goal=false}", bytecode)
    failure = ex_run(fault, gs_defaults(), false)
    return st_assert(failure.status == "INVALID" and failure.configuration_error.code == "FilterFailed" and failure.attempts == 1 and len(failure.invalid_prefix) == 1, "filter failure at committed prefix")
}

fn st_compare(bytecode: Bool) -> Bool {
    head = "state n=0 invariant positive=n>=0 step write(x:Int){"
    tail = "} simulate all{depth=1 event write(-3..2)}"
    before = st_unit(head + "next n=x" + tail, bytecode)
    after = st_unit(head + "if x==-3{emit 1/0} if x==-1 or x==0{next n=-1-x}else{next n=x} if x==1{emit x}" + tail, bytecode)
    report = cp_run(before, after, gs_defaults(), "", true)
    counts = j_get(report.body, "counts")
    all = st_assert(report.status == 1 and j_equal(counts, cp_json_counts([1, 1, 1, 1, 1, 1, 0, 0])) and len(j_array(j_get(report.body, "witnesses"))) == 6, "six paired categories and witnesses")
    original = st_unit("state n=1 step go(){next n=1} simulate p{depth=2 event go when 1/n>0}", bytecode)
    broken = st_unit("state n=1 step go(){next n=0} simulate p{depth=2 event go when 1/n>0}", bytecode)
    skipped = cp_run(original, broken, gs_defaults(), "", true)
    unexecuted = st_assert(skipped.status == 2 and j_get(j_get(skipped.body, "counts"), "unexecuted") == "1", "invalid candidate guard")
    head2 = "state n=1 invariant ok=n<2 step enter(){next n="
    tail2 = "} step idle(){} simulate p{depth=2 event enter when n==1 event leave when n<1 event idle when 1/n==42}"
    valid = st_unit(head2 + "-1} step leave(){next n=2" + tail2, bytecode)
    invalid = st_unit(head2 + "0} step leave(){next n=1" + tail2, bytecode)
    stopped = cp_run(valid, invalid, gs_defaults(), "", true)
    unresolved = st_assert(stopped.status == 2 and j_equal(j_get(stopped.body, "counts"), cp_json_counts([0, 0, 0, 0, 0, 0, 0, 1])), "a sibling filter fault prevents claiming a repair")
    branch = "state n=0 step pick(x:Int){next n=x"
    tail_rules = "} step more(y:Int){next n=n+y} simulate p{depth=2 event pick(1..2) when n==0 event more(1..3) when n>0}"
    siblings = cp_run(st_unit(branch + tail_rules, bytecode), st_unit(branch + "-1" + tail_rules, bytecode), gs_defaults(), "", true)
    split = st_assert(j_equal(j_get(siblings.body, "counts"), cp_json_counts([0, 0, 0, 0, 3, 0, 3, 0])), "candidate eligibility across shared prefixes")
    helper = "state n=1 fn valid(x:Int)->Bool{return "
    checks = "} invariant ok=valid(n) step tick(){}"
    left = st_unit(helper + "x>0" + checks, bytecode)
    right = st_unit(helper + "x>=0" + checks, bytecode)
    return st_assert(cp_run(left, right, gs_defaults(), "", true).status == 2, "changed helper changes contract")
}

fn st_shrink(bytecode: Bool) -> Bool {
    guard = st_unit("state x=1 invariant ok=x<2 step setx(i:Int){next x=i} step bad(){next x=2} step noop(){} simulate p{depth=2 event setx(-1..0) when x==1 event bad when x<1 event noop when 1/x==42}", bytecode)
    frozen = ex_settings(guard, gs_defaults())
    original = [ExInput(Call("setx", [ev_int(-1)]), ex_no_outcome()), ExInput(Call("bad", []), ex_no_outcome())]
    altered = red_replace(original, 0, 0, ev_int(0))
    invalid = st_assert(gs_attempt_inputs(guard, frozen, altered).error.code == "FilterFailed", "replay rejects invalid prefixes even when the selected event has a valid guard")
    kept = st_assert(not red_reduce(guard, frozen, original, 32).changed, "shrinking cannot cross invalid prefixes")
    same = st_unit("state mode=0 invalid:=1/0==0 invariant first=mode!=1 or invalid invariant second=mode!=2 or invalid step write(x:Int){next mode=x}", bytecode)
    dual = st_unit(same.file.source + " simulate p{depth=1 event write(1..2)}", bytecode)
    experiment = om_events(dual, dual.decls[gs_lookup(dual, "second")], gs_defaults(), true)
    trigger = st_assert(j_get(experiment.body, "affected") == "1" and j_get(j_get(experiment.body, "first_difference"), "baseline_history") == "2", "invariant-specific observer at shared failure site")
    start = [ExInput(Call("write", [ev_int(2)]), ex_no_outcome())]
    exact = red_reduce(same, ex_settings(same, gs_defaults()), start, 128)
    site = st_assert(not exact.changed and cp_checking(same, gs_active(exact.reduced).error) == "second", "shared fault preserves original invariant")
    unit = st_unit("state x=0 invariant ok=x>=-5000000000 step write(n:Int){next x=n}", bytecode)
    settings = ex_settings(unit, gs_defaults())
    inputs = [ExInput(Call("write", [ev_int(-9223372036854775807 - 1)]), ex_no_outcome())]
    result = red_reduce(unit, settings, inputs, 128)
    replayed = gs_active(gs_replay_record(ev_engine(unit, not bytecode), red_trace(unit, settings, result, true)))
    return st_assert(result.changed and result.attempts == 98 and result.after[0].call.args[0].num == -5000000001 and replayed.error.code == "InvariantFailed", "Int minimum bisection and cross-engine replay")
}

fn st_replay_limits(bytecode: Bool) -> Bool {
    observed = st_assert(gs_instruction_tick(0, "", false) == 0 and gs_instruction_tick(1, "{\"call\":null}", false) == 1, "an omitted capture or expectation retains the tick")
    called = st_assert(gs_instruction_tick(0, "", true) == 1 and gs_instruction_tick(1, "{\"call\":{\"step\":\"take\"}}", false) == 2, "a missing or extra call identifies its attempted tick")
    blocked = st_assert(not gs_trace_can_start("{\"memory_bytes\":0}") and not gs_trace_can_start("{\"timeout_ns\":0}") and not gs_trace_can_start("{\"max_paths\":0}"), "zero resource limits preclude startup evidence")
    startup = st_assert(gs_trace_can_start("{\"sample\":0,\"max_steps\":0,\"timeout_ns\":1,\"memory_bytes\":1}"), "startup may fail before sampling or stepping")
    scope = "step take(x:Int){} scenario first{choose a in -3..-1 expect true}"
    unit = st_unit(scope + " scenario later{choose b in -3..-1 choose c in 4..7 do take(1/(c-5))}", bytecode)
    inputs = [-2, 5]
    run = GsRun("later", inputs, [ev_run(unit, "later", inputs, true)])
    limits = "{\"scenarios\":[\"first\",\"later\"],\"sample\":5,"
    exact = st_assert(gs_verification_limits(unit, limits + "\"max_paths\":6,\"max_steps\":3}", run) == "", "sample includes its last budgeted path")
    path_limit = st_assert(gs_verification_limits(unit, limits + "\"max_paths\":5}", run) != "", "prior scenarios consume the path budget")
    step_limit = st_assert(gs_verification_limits(unit, "{\"max_steps\":0}", run) != "" and gs_active(run).world.tick == 0, "a rejected argument still consumes a step")
    membership = st_assert(gs_verification_limits(unit, "{\"sample\":4}", run) != "" and gs_verification_limits(unit, "{\"sample\":0}", run) != "", "recorded inputs must belong to the sample")
    undersized = st_assert(gs_verification_limits(unit, limits + "\"max_steps\":2}", run) != "", "the first two sampled calls also consume steps")
    history = "step take(x:Int){} scenario earlier{choose k in 0..1 choose ignored in 0..3 do take(k)}"
    shared = st_unit(history + " scenario target{choose a in 0..2 choose b in 0..3 do take(a) do take(b) expect false}", bytecode)
    path = GsRun("target", [0, 3], [ev_run(shared, "target", [0, 3], true)])
    order = "{\"scenarios\":[\"earlier\",\"target\"],\"max_steps\":"
    allows = st_assert(gs_verification_limits(shared, order + "7}", path) == "", "earlier tuples share the same first step")
    denies = st_assert(gs_verification_limits(shared, order + "6}", path) != "", "two earlier prefixes plus the shared first step and four second steps")
    span = "-9223372036854775807..9223372036854775807"
    huge = st_unit("scenario wide{choose a in " + span + " choose b in " + span + " expect true}", bytecode)
    choices = huge.decls[0].params
    total = vr_size(choices)
    var i = 0
    while i < 7 {
        tuple = vr_pick(choices, total, i, 7)
        rank = gs_tuple_rank(choices, tuple)
        recovered = st_assert(gs_sample_rank(total, rank, 7) == text(i), "wide sampled tuple rank")
        set i = i + 1
    }
    item = ExInput(Call("take", [ev_int(1)]), ex_no_outcome())
    reduction = "{\"attempts\":1}"
    retained = st_assert(gs_event_limits(2, [item], [item, item], reduction) == "" and gs_event_limits(1, [item], [item], "{\"attempts\":0}") == "", "valid reduced and unchanged records")
    attempts = st_assert(gs_event_limits(0, [item], [], "null") != "" and gs_event_limits(1, [item], [item, item], reduction) != "", "original event attempts consume the step budget")
    return st_assert(gs_event_limits(2, [item, item], [item], reduction) != "" and gs_event_limits(2, [item], [item, item], "{\"attempts\":0}") != "", "impossible reduction records")
}

fn st_startup_trace(bytecode: Bool) -> Bool {
    unit = st_unit("state n=0 invariant positive=n>0", bytecode)
    raw = gs_startup(unit, "{\"kind\":\"run\",\"workload\":{\"kind\":\"driver\",\"calls\":[]}}", ev_init(unit, false).error)
    name = GsArgs("trace", "init.gtrace", ["positive"], [], [], true, bytecode)
    detail = gs_replay_startup(unit, name, raw)
    static_only = st_assert(detail.status == 0 and j_get(detail.body, "timeline") == "[]" and len(j_array(j_get(detail.body, "dependencies"))) == 1, "failed startup has static dependencies and no timeline")
    outline = GsArgs("trace", "init.gtrace", [], ["outline"], ["true"], true, bytecode)
    report = gs_replay_startup(unit, outline, raw)
    return st_assert(report.status == 0 and len(j_array(j_get(report.body, "outline"))) == 2, "startup trace outline")
}

fn st_goal_samples(bytecode: Bool) -> Bool {
    text_unit = st_unit("state ok=false step enter(name:Text){next ok=name==\"alpha\"} simulate p{depth=1 goal=ok}", bytecode)
    found = sol_run(text_unit, gs_defaults(), "bfs", true)
    trace = gs_event_trace(text_unit, found.settings, found.witness.inputs, sol_json_record(text_unit, found), "null")
    replayed = gs_active(gs_replay_record(ev_engine(text_unit, not bytecode), trace))
    valid = st_assert(replayed.world.tick == 1, "goal replay reconstructs delayed text candidates")
    initial = replayed.start
    empty = Options("", -1, -1, 100, 0, 0, 0, "[]", [], gs_defaults().limits)
    settings = sol_settings(text_unit, empty, "bfs")
    absent = st_assert(gs_goal_sample(text_unit, settings, initial, replayed.frames[0].call) != "", "a nonempty generated argument cannot belong to a zero-length sample")
    explicit = st_assert(gs_attempt_inputs(text_unit, settings, found.witness.inputs).error.code == "", "explicit replay needs eligibility without sampled membership")
    model = "[{\"step\":\"enter\",\"adapter\":\"test\",\"version\":\"1\",\"sampled\":true,\"outcomes\":[{\"name\":\"reply\",\"args\":[\"alpha\"]}]}]"
    bound = Options("", -1, -1, 100, 0, 0, 0, model, [], gs_defaults().limits)
    adapted = sol_run(text_unit, bound, "bfs", true)
    recorded = gs_event_trace(text_unit, adapted.settings, adapted.witness.inputs, sol_json_record(text_unit, adapted), "null")
    allowed = st_assert(gs_active(gs_replay_record(text_unit, recorded)).world.tick == 1, "an adapter owns its own domain")
    seeded = st_unit("step setx(i:Int){} simulate p{depth=1 goal=false}", bytecode)
    stream = sol_run(seeded, gs_defaults(), "bfs", true)
    selected = stream.selections[5].input.call
    other = sol_settings(seeded, st_options(-1, 100, "[]"), "bfs")
    changed = st_assert(gs_goal_sample(seeded, other, ev_init(seeded, false).world, selected) != "", "the seed must generate the recorded argument")
    dynamic = st_unit("state cap=500 step prepare(){next cap=997} step take(i:Int){if i==cap{next cap=0}} simulate p{depth=2 event prepare when cap==500 event take when cap==997 goal=cap==0}", bytecode)
    witness = sol_run(dynamic, gs_defaults(), "bfs", true)
    saved = gs_event_trace(dynamic, witness.settings, witness.witness.inputs, sol_json_record(dynamic, witness), "null")
    full = gs_active(gs_replay_record(dynamic, saved))
    return st_assert(full.world.tick == 2 and full.frames[1].call.args[0].num == 997, "hint membership uses the preceding committed world")
}

fn st_solution_branch(bytecode: Bool) -> Bool {
    unit = st_unit("state n=0 step success(){next n=1} step idle(){} simulate p{goal=n==1}", bytecode)
    result = sol_run(unit, gs_defaults(), "bfs", true)
    raw = gs_event_trace(unit, result.settings, result.witness.inputs, sol_json_record(unit, result), "null")
    original = gs_replay_record(unit, raw)
    child = ev_driver(unit, gs_at(original, 0), [Call("idle", [])], true)
    branched = GsRun("", [], append(original.paths, child))
    saved = gs_trace(unit, branched, j_get(raw, "search"), "null")
    played = gs_replay_record(unit, saved)
    args = GsArgs("replay", "fork.gtrace", [], [], [], false, bytecode)
    view = gs_replay_view(unit, args, saved, played)
    return st_assert(gs_active(played).world.values[0] == ev_int(0) and gs_find(view.body, "Original witness   Goal verified at tick 1") >= 0, "goal evidence belongs to the original witness")
}

fn st_suite(bytecode: Bool) -> Bool {
    return st_guidance(bytecode) and st_goals(bytecode) and st_boundaries(bytecode) and st_graph(bytecode) and st_models(bytecode) and st_compare(bytecode) and st_shrink(bytecode) and st_replay_limits(bytecode) and st_startup_trace(bytecode) and st_goal_samples(bytecode) and st_solution_branch(bytecode)
}

fn gs_search_tests() -> Text {
    interpreter = st_suite(false)
    bytecode = st_suite(true)
    return "PASS  Search, proof boundaries, model replay, comparison and shrinking on both evaluators"
}
