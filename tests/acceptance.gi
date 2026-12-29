fn qa_check(ok: Bool, label: Text) -> Bool {
    if not ok {
        fail("AcceptanceFailed  " + label)
    }
    return true
}

fn qa_unit(source: Text, bytecode: Bool) -> Unit {
    return ev_engine(syn_compile(source), bytecode)
}

fn qa_example(name: Text, bytecode: Bool) -> Unit {
    return qa_unit(os_read("examples/" + name + ".gi"), bytecode)
}

fn qa_value(unit: Unit, world: World, name: Text) -> Val {
    result = ev_inspect(unit, world, name, true)
    if result.error.code != "" {
        fail(gs_fault(unit.file, result.error))
    }
    return result.value
}

fn qa_worlds(bytecode: Bool) -> Text {
    bindings = qa_example("bindings", bytecode)
    bound = ev_run(bindings, "bindings", [], true)
    g01 = qa_check(bound.error.code == "" and qa_value(bindings, bound.world, "a").num == 4 and qa_value(bindings, bound.world, "b").num == 2 and qa_value(bindings, bound.world, "c").num == 8 and qa_value(bindings, bound.world, "d").num == 4, "G01 live links")
    grid = qa_example("grid", bytecode)
    paint = ev_run(grid, "independent", [], true)
    g02 = qa_check(paint.error.code == "" and qa_value(grid, paint.world, "saved").items[0].items[0].num == 1 and qa_value(grid, paint.world, "grid").items[0].items[0].num == 9, "G02 snapshots")
    swap = qa_example("swap", bytecode)
    moved = ev_step(swap, ev_init(swap, false).world, Call("swap", []), true)
    g03 = qa_check(moved.world.tick == 1 and moved.outputs == [ev_int(1)] and qa_value(swap, moved.world, "left").num == 2 and qa_value(swap, moved.world, "right").num == 1, "G03 atomic swap")
    safe = qa_unit("danger := 1 / 0", bytecode)
    used = qa_unit("danger := 1 / 0 value = danger", bytecode)
    g05 = qa_check(ev_init(safe, false).world.tick == 0 and ev_init(used, false).error.code == "DivideByZero", "G05 lazy demand")
    twice = qa_unit("state a = 0 step twice() { next a = 1 next a = 1 / 0 }", bytecode)
    duplicate = ev_step(twice, ev_init(twice, false).world, Call("twice", []), true)
    g06 = qa_check(duplicate.error.code == "DuplicateWrite" and duplicate.world.tick == 0 and duplicate.world.values[0].num == 0 and duplicate.candidate.tick < 0, "G06 reservation before second evaluation")
    return "Links, nested snapshots, atomic proposals"
}

fn qa_battery(bytecode: Bool) -> Text {
    unit = qa_example("battery", bytecode)
    source = unit.file.source
    at = gs_find(source, "next charge")
    noisy = qa_unit(slice(source, 0, at) + "emit \"attempt\" " + slice(source, at, byte_count(source)), bytecode)
    trial = ev_run(noisy, "two_draws", [40, 51], true)
    g07 = qa_check(trial.error.code == "InvariantFailed" and trial.frames[0].outputs == [ev_text("attempt")] and len(trial.frames[1].outputs) == 0 and trial.world.values[0].num == 60 and trial.frames[1].candidate.values[0].num == 9, "G07 rollback")
    parent = ev_push(unit, ev_history(unit), Call("draw", [ev_int(40)]))
    left = ev_push(unit, parent, Call("draw", [ev_int(50)]))
    right = ev_push(unit, ev_rewind(left, 1), Call("draw", [ev_int(49)]))
    root = ev_rewind(right, 1)
    first = ev_forward(root, ev_position(left))
    second = ev_forward(root, ev_position(right))
    separate = ev_push(unit, parent, Call("draw", [ev_int(48)]))
    distinct = qa_check(ev_forward(root, ev_position(separate)).error.code == "HistoryUnavailable" and ev_forward(root, EvPosition(ev_none(), -1)).error.code == "BranchRequired", "G08 position identity across persistent branches")
    var i = 0
    while i < 3 {
        g08 = qa_check(ev_here(first).tick == 2 and ev_here(second).tick == 2 and qa_value(unit, ev_here(first), "usable").num == 0 and qa_value(unit, ev_here(second), "usable").num == 1 and qa_value(unit, ev_here(root), "usable").num == 50, "G08 sibling independence")
        set i = i + 1
    }
    all = vr_verify(unit, [], gs_unlimited())
    g09 = qa_check(all.complete and all.counts.passed == "4186" and all.counts.failed == "5814" and all.counts.step_attempts == 9200 and all.counts.failing_prefixes == 4923 and all.scenarios[0].failures[0].witness == [0, 91], "G09 prefix sharing")
    guarded = qa_example("guarded", bytecode)
    passing = vr_verify(guarded, [], gs_unlimited())
    g10 = qa_check(passing.status == "PASS" and len(passing.scenarios) == 3 and passing.counts.passed == "10050", "G10 guarded scenarios")
    failed = ev_run(unit, "two_draws", [40, 51], true)
    raw = gs_trace(unit, GsRun("two_draws", [40, 51], [failed]), "null", "null")
    replayed = gs_active(gs_replay_record(ev_engine(unit, not bytecode), raw))
    g11 = qa_check(replayed.error == failed.error and replayed.world == failed.world and ev_inspect(guarded, failed.world, "charge", false).error.code == "ProgramMismatch", "G11 replay and identity")
    sample = vr_verify(guarded, ["two_draws"], Limits(100, -1, -1, -1, -1, 0))
    g12 = qa_check(sample.status == "INCOMPLETE" and sample.counts.passed == "100" and sample.counts.total == "10000", "G12 sampled coverage")
    requests = ex_run(unit, gs_defaults(), false)
    g18 = qa_check(requests.terminal_paths == 9109 and requests.passed == 4186 and requests.failed == 4923 and len(requests.failures[0].inputs) == 1 and requests.failures[0].inputs[0].call == Call("draw", [ev_int(91)]), "G18 event prefixes")
    return "Battery 4,186 passed, 5,814 failed, 9,109 terminal histories. Guarded 10,050 passed"
}

fn qa_failures(bytecode: Bool) -> Text {
    short = qa_unit("v = false and (1 / 0 == 0)", bytecode)
    bounds = qa_unit("v = [5][1]", bytecode)
    g13 = qa_check(ev_init(short, false).world.values[0] == ev_bool(false) and ev_init(bounds, false).error.code == "Bounds", "G13 demand order")
    var samples: List<Int> = []
    while len(samples) < 989 {
        set samples = append(samples, 1)
    }
    while len(samples) < 1000 {
        set samples = append(samples, 100000000)
    }
    stats = gs_stats(samples)
    g14 = qa_check(stats.p99 == 100000000 and not gs_meets(stats, 100000000) and gs_meets(stats, 100000001), "G14 strict p99")
    failed = qa_unit("state n = 1 step go() { next n = 2 } scenario test { do go() expect false }", bytecode)
    path = ev_run(failed, "test", [], true)
    g15 = qa_check(path.error.code == "ExpectationFailed" and path.world.tick == 1 and path.world.values[0].num == 2, "G15 expectation retains commit")
    broken = qa_unit("state n = 0 invariant positive = n > 0 step fix() { next n = 1 } scenario test { do fix() }", bytecode)
    startup = vr_verify(broken, [], gs_unlimited())
    g16 = qa_check(startup.initialization_error.code == "InvariantFailed" and startup.counts.step_attempts == 0 and ev_init(broken, false).world.tick < 0, "G16 no tick zero")
    url = qa_unit("url = \"https://example.org\"", bytecode)
    g17 = qa_check(ev_init(url, false).world.values[0] == ev_text("https://example.org"), "G17 URL as data")
    return "Short circuit, bounds, p99 threshold, committed expectations, startup, URL"
}

fn qa_scope(horizon: Int, budget: Int) -> Options {
    return Options("", horizon, budget, 100000, 0, 16, 8, "[]", [], gs_unlimited())
}

fn qa_trade(bytecode: Bool) -> Text {
    unit = qa_example("trade", bytecode)
    repaired = qa_example("repaired", bytecode)
    short = ex_run(unit, qa_scope(3, -1), false)
    full = ex_run(unit, qa_scope(4, -1), false)
    last = full.failures[0].committed.values
    g19 = qa_check(short.passed == 5 and short.complete and full.passed == 7 and full.failed == 1 and last[0].num + last[1].num + last[2].num == 1, "G19 trade divergence")
    names = ["disconnect", "reconnect", "offer", "accept", "disconnect", "timeout"]
    var calls: List<ExInput> = []
    while len(calls) < len(names) {
        set calls = append(calls, ExInput(Call(names[len(calls)], []), ex_no_outcome()))
    }
    settings = ex_settings(unit, qa_scope(6, -1))
    reduced = red_reduce(unit, settings, calls, 100)
    before = gs_active(gs_replay_record(unit, red_trace(unit, settings, reduced, false)))
    after = gs_active(gs_replay_record(unit, red_trace(unit, settings, reduced, true)))
    dropped = ex_eligible(unit, settings, ev_init(unit, false).world, [], calls[3])
    g20 = qa_check(len(before.frames) == 6 and len(after.frames) == 4 and before.error.code == "InvariantFailed" and gs_same_failure(unit, before.error, after.error) and not dropped.allowed and dropped.error.code == "", "G20 eligible reduction and replay")
    compared = cp_run(unit, repaired, qa_scope(4, -1), "", true)
    counts = j_get(compared.body, "counts")
    g21 = qa_check(j_num(j_get(counts, "resolved_failures")) == 1 and j_num(j_get(counts, "unchanged_successes")) == 7 and j_num(j_get(j_get(compared.body, "candidate"), "passed")) == 8, "G21 repaired trade")
    seven = ex_run(repaired, qa_scope(4, 7), false)
    eight = ex_run(repaired, qa_scope(4, 8), false)
    g22 = qa_check(seven.status == "INCOMPLETE" and seven.pending_prefixes > 0 and seven.passed == 7 and eight.status == "PASS" and eight.passed == 8, "G22 exact budget exhaustion")
    program = unit.file.source
    blocked = qa_unit(slice(program, 0, gs_find(program, "simulate trade")) + "simulate trade { event offer when false }", bytecode)
    none = ex_run(blocked, gs_defaults(), false)
    g27 = qa_check(none.status == "INCOMPLETE" and none.blocked == 1 and none.attempts == 0, "G27 blocked root")
    removed = om_variant(repaired, repaired.decls[gs_lookup(repaired, "conservation")])
    mismatch = cp_run(unit, removed, qa_scope(4, -1), "", true)
    g28 = qa_check(mismatch.status == 2 and j_str(j_get(j_get(mismatch.body, "diagnostic"), "code")) == "IncompatibleContract" and j_get(mismatch.body, "counts") == "", "G28 incompatible comparison")
    return "Trade 6 events reduced to 4, both replayed. Seven unchanged successes and one repair"
}

fn qa_events(bytecode: Bool) -> Text {
    inferred = ex_run(qa_unit("step idle() {}", bytecode), gs_defaults(), false)
    g23 = qa_check(inferred.complete and inferred.passed == 1 and inferred.attempts == 4, "G23 inferred event")
    open = ex_run(qa_unit("step safe(n: Int) {}", bytecode), qa_scope(1, -1), false)
    closed = ex_run(qa_unit("step flag(b: Bool) {}", bytecode), qa_scope(1, -1), false)
    g24 = qa_check(open.sampled and open.status == "INCOMPLETE" and closed.passed == 2 and closed.status == "PASS", "G24 sampled and exact domains")
    unit = qa_unit("state last = \"\" step reply(input: Text) { next last = input emit input }", bytecode)
    opts = Options("", 1, -1, 100000, 0, 16, 8, "[{\"step\":\"reply\",\"builtin\":\"network\"}]", ["reply"], gs_unlimited())
    report = ex_run(unit, opts, true)
    recorded = report.histories[5].inputs
    trace = gs_event_trace(unit, report.settings, recorded, "null", "null")
    replay = gs_active(gs_replay_record(unit, trace))
    direct = ev_driver(unit, ev_init(unit, false).world, [Call("reply", [ev_text("timeout")])], true)
    absent = ex_run(unit, Options("", 1, -1, 100000, 0, 16, 8, "[]", ["reply"], gs_unlimited()), false)
    g25 = qa_check(recorded[0].outcome.name == "timeout" and replay.frames == direct.frames and replay.world.values[0] == ev_text("timeout") and replay.frames[0].outputs == [ev_text("timeout")] and absent.status == "INVALID", "G25 offline adapter replay")
    zero = ex_run(unit, qa_scope(0, -1), false)
    g26 = qa_check(zero.status == "INVALID" and zero.attempts == 0, "G26 zero depth")
    return "Implicit events, sampled domains and offline timeout replay"
}

fn qa_goals(bytecode: Bool) -> Text {
    unit = qa_unit("type Move = 1..2 state n = 0 step add(x: Move) { next n = n + x } simulate target { depth = 3 event add(1..2) goal = n == 4 minimize = steps heuristic = (5 - n) / 2 }", bytecode)
    strategies = ["bfs", "astar", "idastar"]
    var i = 0
    while i < len(strategies) {
        result = sol_run(unit, gs_defaults(), strategies[i], true)
        trace = gs_event_trace(unit, result.settings, result.witness.inputs, sol_json_record(unit, result), "null")
        replay = gs_active(gs_replay_record(unit, trace))
        proven = qa_check(result.status == "FOUND" and result.proven and result.optimal and result.witness.tick == 2 and qa_value(unit, replay.world, "n") == ev_int(4), "Shortest proof and replay " + strategies[i])
        set i = i + 1
    }
    return "BFS, A* and IDA* proved and replayed the two-move optimum"
}

fn qa_stream(bytecode: Bool) -> Text {
    unit = qa_unit("state n = 0 high := n + 1 invariant cap = n < 3 step go() { emit high next n = high }", bytecode)
    calls = [Call("go", []), Call("go", []), Call("go", [])]
    paused = ev_play(unit, ev_history(unit), calls, 1)
    done = ev_play(unit, paused.history, calls, -1)
    stopped = qa_check(paused.consumed == 1 and done.consumed == 2 and ev_outputs(done.history) == [ev_int(1), ev_int(2)] and len(done.history.nodes[2].rejected) == 1, "Pause, resume and rejected output isolation")
    args = gs_arguments(["run", "counter.gi", "--call", "go()", "--call", "go()", "--call", "go()", "--inspect", "missing", "--json"])
    streamed = gs_stream(unit, args)
    full = gs_execute(unit, args)
    same = qa_check(len(streamed.frames) == 1 and gs_render_json(unit, streamed, -1, false) == gs_view_json(unit, full, ["missing"], -1, false), "Streaming preserves calls, emissions, inspection and failed proposals")
    return "Pause, resume and streaming with retained failure evidence"
}

fn qa_engine(bytecode: Bool) -> Text {
    return qa_worlds(bytecode) + "\n  " + qa_battery(bytecode) + "\n  " + qa_failures(bytecode) + "\n  " + qa_trade(bytecode) + "\n  " + qa_events(bytecode) + "\n  " + qa_goals(bytecode) + "\n  " + qa_stream(bytecode)
}

fn gs_acceptance() -> Text {
    return "Interpreter\n  " + qa_engine(false) + "\nBytecode\n  " + qa_engine(true) + "\nPASS  Runtime acceptance"
}
