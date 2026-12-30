fn qt_check(ok: Bool, label: Text) -> Bool {
    if not ok {
        fail("TuningFailure  " + label)
    }
    return true
}

fn qt_quantile(raw: List<Int>, value: Int, rank: Int) -> Bool {
    var below = 0
    var through = 0
    var i = 0
    while i < len(raw) {
        if raw[i] < value {
            set below = below + 1
        }
        if raw[i] <= value {
            set through = through + 1
        }
        set i = i + 1
    }
    return below < rank and through >= rank
}

fn qt_grow(n: Int) -> Int {
    var values: List<Int> = []
    var i = 0
    while i < n {
        set values = append(values, i + 1)
        set i = i + 1
    }
    return len(values)
}

fn qt_range(n: Int) -> List<Int> {
    var values: List<Int> = []
    var i = 0
    while i < n {
        set values = append(values, i)
        set i = i + 1
    }
    return values
}

fn qt_allocation(n: Int, arena: Bool, expected: List<Int>) -> Bool {
    var token = 0
    if arena {
        set token = os_arena_start()
    }
    started = os_meter_start()
    nested = os_meter_start()
    count = qt_grow(n)
    requests = os_meter_stop()
    closed = os_arena_stop(token)
    actual = [requests, os_meter_bytes(), os_meter_heap(), os_meter_heap_bytes()]
    clean = qt_check(started and not nested and count == n and (not arena or closed == 1) and os_arena_release() == 1, "allocation scope isolation")
    return qt_check(actual == expected, "allocation counts and full growth capacities")
}

fn qt_candidates(report: TuReport) -> Bool {
    variants = qt_check(len(report.candidates) == 4 and report.stopped_by == "", "candidate count")
    var i = 0
    while i < 4 {
        candidate = report.candidates[i]
        raw = candidate.samples
        success = report.failure.code == ""
        checked = qt_check(candidate.equivalent and candidate.checked == report.checked and tu_eligible(candidate) == success, "candidate eligibility")
        if not success {
            excluded = qt_check(candidate.reason == "Scenario failed on the timed input", "failed workload is never ranked")
        }
        mode = qt_check(candidate.backend == tu_backend(i) and candidate.arena == tu_arena(i) and candidate.pooled == i % 2 * 1000 and candidate.batch_size == 1, "execution mode")
        measured = qt_check(len(raw) == 1000 and candidate.peak_bytes > 0 and candidate.executable_bytes == os_executable_bytes() and candidate.executable_bytes > 0, "observed memory and executable bytes")
        allocation = qt_check(candidate.allocations > 0 and candidate.requested_bytes > 0 and candidate.heap_allocations >= 0 and candidate.heap_allocations <= candidate.allocations and candidate.heap_requested_bytes >= 0 and candidate.heap_requested_bytes <= candidate.requested_bytes, "observed allocation requests")
        if not candidate.arena {
            heap = qt_check(candidate.allocations == candidate.heap_allocations and candidate.requested_bytes == candidate.heap_requested_bytes, "heap request accounting")
        }
        var total = 0
        var k = 0
        while k < len(raw) {
            duration = qt_check(raw[k] > 0, "raw timing")
            set total = total + raw[k]
            set k = k + 1
        }
        rates = qt_check(total == candidate.total_ns and candidate.mean_ns == (total + 999) / 1000 and candidate.paths_per_second == 1000000000000 / total and candidate.steps_per_second == report.attempts * 1000000000000 / total, "mean and throughput")
        medians = qt_check(candidate.median_paths_per_second == 1000000000 / candidate.p50_ns and candidate.median_steps_per_second == report.attempts * 1000000000 / candidate.p50_ns, "median throughput")
        ranks = qt_check(qt_quantile(raw, candidate.p50_ns, 500) and qt_quantile(raw, candidate.p95_ns, 950) and qt_quantile(raw, candidate.p99_ns, 990) and qt_quantile(raw, candidate.max_ns, 1000), "nearest-rank quantiles")
        exported = tu_candidate_json(candidate, report.complete)
        ranking = qt_check(j_get(exported, "eligible") == text(report.complete and success), "candidate JSON matches ranking")
        wire = qt_check(tu_numbers(j_get(exported, "raw_ns")) == raw and j_get(exported, "allocation_samples") == "1" and j_get(exported, "requested_bytes") == text(candidate.requested_bytes), "lossless sample export")
        set i = i + 1
    }
    return true
}

fn qt_row(duration: Int, batch: Int, peak: Int, valid: Bool) -> TuCandidate {
    return TuCandidate("native", false, valid, "", 1, 0, duration / 1000, 1, 1, 1, GsStats(batch, batch, batch, batch), 1, duration, 1, 1, 1, 1, 1, peak, 1, AppImage(0, 0), check_fill(1000, 1), batch, 0, 0, 0, 0)
}

fn qt_shortfall() -> Bool {
    base = qt_row(50000, 1, 1703936, true)
    best = qt_row(4000, 20, 2000000, true)
    goal = qt_check(exp_shortfall(base, best, 10000) == "To reach 10,000× on this input, we’d need about 40.0000× the selected rate.", "compare whole batches before rounding")
    close = qt_check(exp_shortfall(qt_row(99999999, 1, 1000, true), qt_row(10000, 1, 1000, true), 10000) == "The selected rate fell less than 0.01% short of the target.", "rounding cannot turn a missed target into a win")
    wide = qt_check(gs_find(exp_shortfall(best, best, 9223372036854775807), "9,223,372,036,854,775,807.0000×") >= 0, "avoid overflow at the largest speedup target")
    plan = syn_compile("optimize compact { minimize memory require memory <= baseline_memory / 2 preserve behavior }")
    conditions = plan.decls[0].plan.opt.clauses
    rejected = qt_row(1000, 1, 1, false)
    gap = qt_check(exp_memory_gap(conditions, [base, best, rejected]) == "\nHalf the baseline is 851,968 bytes. The lowest peak we measured was 1,703,936 bytes.", "excluded candidates never count toward the memory result")
    return qt_check(exp_memory_gap(conditions, [base, qt_row(1000, 1, 851968, true)]) == "" and exp_memory_gap([], [base]) == "", "no memory shortfall after meeting the cap")
}

fn qt_preview() -> Bool {
    var long_text = ""
    var i = 0
    while i < 80 {
        set long_text = long_text + "猫\n"
        set i = i + 1
    }
    short = qt_check(exp_input_preview("[40,51]", []) == "[40,51]", "short inputs are shown in full")
    inputs = j_join([j_quote(long_text), "true", j_quote("x"), "0", "1", "2"])
    return qt_check(exp_input_preview(inputs, []) == "[<320 bytes>, true, \"x\", 0, 2 more arguments]", "UTF-8 byte length and argument count")
}

fn qt_measured(time: Int, batch: Int, costs: List<Int>) -> TuCandidate {
    rate = tu_rate(batch, 1000, time)
    var image = AppImage(0, 0)
    var p95 = 1
    if len(costs) >= 9 {
        set image = AppImage(costs[7], 0)
        set p95 = costs[8]
    }
    return TuCandidate("native", false, true, "", 1, 0, app_unit_time(time, 1000 * batch), 1, p95, app_unit_time(costs[1], batch), GsStats(batch, p95 * batch, costs[1], 500 * batch), 500, time, rate, 0, 0, rate, 0, costs[2], costs[0], image, check_fill(1000, time / 1000), batch, costs[3], costs[4], costs[5], costs[6])
}

fn qt_experiment(rows: List<TuCandidate>) -> Experiment {
    var examples: List<Text> = []
    while len(examples) < len(rows) {
        set examples = append(examples, "null")
    }
    return Experiment("native", "", "subject", "[]", "1", 1, true, gs_no_issue(), rows, "", [], [], 1, examples, [], [], AppRounds(1, [], [], []))
}

fn qt_evidence(costs: List<Int>) -> Bool {
    crash = AppObservation(139, "", "")
    guard = qt_check(app_baseline_stop(crash, false) != "" and app_baseline_stop(crash, true) == "", "a signal on a holdout stops selection even when no candidate remains active")
    faults = qt_check(app_baseline_stop(AppObservation(1, "", "Bounds"), false) == "" and app_baseline_stop(AppObservation(-2, "", "timeout"), false) == "timeout", "checked failures are comparable, interrupted runs are incomplete")
    samples = TuSamples(put(check_fill(1000, 100), 0, 101), 0, 1024, "", 0, 0, 0, 0)
    scenario_row = tu_candidate(0, 4096, TuWorkload("test", [], 0, gs_no_issue()), true, 1, samples)
    rounding = qt_check(scenario_row.mean_ns == 101 and scenario_row.batch_stats.p99 == 100, "round a fractional scenario mean up like a native call")
    a = qt_measured(400020, 4, put(costs, 1, 401))
    b = qt_measured(600001, 6, put(costs, 1, 601))
    tied = qt_check(a.mean_ns == b.mean_ns and a.p99_ns == b.p99_ns and b.paths_per_second == 9999983, "displayed metrics round to integers")
    strict = syn_compile("optimize fast { require (mean) < baseline_mean and not (p99 >= baseline_latency) require mean < 101ns require 100 < mean or 1 / 0 == 0 require throughput > 9999983 require mean + 1 == 102 minimize mean preserve behavior }")
    accepted = exp_rank(strict, strict.decls[0], qt_experiment([a, b]), false)
    faster = qt_check(accepted.selected == 1, "direct timing requirements use raw ratios and preserve short-circuiting and checked integer arithmetic")
    inclusive = syn_compile("optimize fair { require mean <= baseline_mean require latency <= baseline_p99 minimize mean preserve behavior }")
    rejected = exp_rank(inclusive, inclusive.decls[0], qt_experiment([b, a]), true)
    slower = qt_check(rejected.scores[1].excluded != "" and rejected.selected == 0, "rounding cannot turn a small regression into a passing requirement")
    tails = syn_compile("optimize tails { minimize p99 preserve behavior }")
    trade = qt_measured(800040, 8, put(put(costs, 0, 1025), 1, 801))
    policy = exp_rank(tails, tails.decls[0], qt_experiment([a, trade]), true)
    return qt_check(a.p99_ns == trade.p99_ns and policy.selected == 1, "the direct timing objective breaks a rounded tie when trade-offs are allowed")
}

fn qt_distribution(low: Int, middle: Int, high: Int, last: Int) -> TuCandidate {
    var raw = check_fill(499, low)
    while len(raw) < 940 {
        set raw = append(raw, middle)
    }
    while len(raw) < 980 {
        set raw = append(raw, high)
    }
    while len(raw) < 999 {
        set raw = append(raw, 180)
    }
    samples = TuSamples(append(raw, last), 0, 1024, "", 1, 100, 1, 100)
    return tu_candidate(0, 4096, TuWorkload("test", [], 1, gs_no_issue()), true, 1, samples)
}

fn qt_objectives() -> Bool {
    base = qt_distribution(90, 100, 120, 200)
    uneven = qt_experiment([base, qt_distribution(60, 105, 130, 210)])
    tails = syn_compile("optimize tails { minimize p95 preserve behavior }")
    strict = exp_rank(tails, tails.decls[0], uneven, false)
    loose = exp_rank(tails, tails.decls[0], uneven, true)
    requested = qt_check(strict.selected == 0 and loose.selected == 0 and loose.frontier == [0, 1] and strict.changes[1].regressions == ["p95_ns"], "an improved mean cannot override the sole requested objective")

    good = qt_experiment([base, qt_distribution(50, 80, 90, 190)])
    trials = [good, uneven]
    joint = exp_suite_rank(trials, [exp_rank(tails, tails.decls[0], good, false), strict], tails.decls[0], [exp_floor(trials, 0), exp_floor(trials, 1)])
    combined = qt_check(joint.selected == 0 and joint.changes[1].regressions == ["p95_ns"], "a large p95 gain cannot hide a loss on another workload")

    mixed = syn_compile("optimize mixed { minimize p50 minimize p95 minimize maximum maximize throughput minimize p95 + maximum preserve behavior }")
    held = exp_rank(mixed, mixed.decls[0], uneven, false)
    trade = exp_rank(mixed, mixed.decls[0], uneven, true)
    conflict = qt_check(held.selected == 0 and held.changes[1].regressions == ["p50_ns", "p95_ns", "max_ns", "objective_5"] and trade.frontier == [0, 1] and trade.selected == 1, "incomparable objectives require explicit trade-offs")

    constrained = syn_compile("optimize pass { require mean < baseline_mean minimize p95 preserve behavior }")
    blocked = exp_rank(constrained, constrained.decls[0], uneven, false)
    accepted = exp_rank(constrained, constrained.decls[0], uneven, true)
    qualified = qt_check(blocked.status == "NO_MATCH" and blocked.frontier == [1] and blocked.changes[1].regressions == ["p95_ns"] and accepted.selected == 1, "protect the measured baseline even when it fails a requirement")

    guarded = syn_compile("optimize guarded { require mean < baseline_mean minimize 1 / (baseline_mean - mean) minimize p95 + 0 preserve behavior }")
    protected = exp_rank(guarded, guarded.decls[0], uneven, false)
    remaining = qt_check(protected.status == "NO_MATCH" and gs_starts(protected.scores[0].excluded, "Unmet requirement") and protected.changes[1].regressions == ["objective_2"], "an undefined objective cannot mask another loss")

    simple = syn_compile("optimize measured { maximize throughput preserve behavior }")
    ordinary = exp_rank(simple, simple.decls[0], uneven, false)
    return qt_check(ordinary.selected == 1 and len(ordinary.changes[1].regressions) == 0, "avoid adding unrequested objectives to the default plan")
}

fn qt_step_rates() -> Bool {
    workload = TuWorkload("test", [], 1, gs_no_issue())
    raw = check_fill(1000, 1000000)
    base = tu_candidate(0, 4096, workload, true, 1, TuSamples(raw, 0, 1024, "", 1, 100, 1, 100))
    faster = tu_candidate(2, 4096, workload, true, 1, TuSamples(put(raw, 0, 999999), 0, 1024, "", 1, 100, 1, 100))
    trial = qt_experiment([base, faster])
    tied = qt_check(base.steps_per_second == faster.steps_per_second and base.steps_per_second == 1000, "integer step rates tie")
    reported = qt_check(j_get(tu_candidate_json(faster, true), "steps_per_call") == "1", "report the step count for recomputing exact rates")
    cap = syn_compile("optimize cap { require steps_per_second <= 1000 maximize throughput preserve behavior }")
    limited = exp_rank(cap, cap.decls[0], trial, true)
    rejected = qt_check(limited.selected == 0 and limited.scores[1].excluded != "", "trade-offs cannot override an exact step rate limit")
    floor = syn_compile("optimize floor { require (steps_per_second) > baseline_steps_per_second minimize mean preserve behavior }")
    gain = exp_rank(floor, floor.decls[0], trial, false)
    accepted = qt_check(gain.selected == 1, "raw improvement over the baseline step rate")
    other = tu_candidate(0, 4096, workload, true, 1, TuSamples(raw, 0, 1024, "", 1000000, 1000000, 1, 100))
    mixed = syn_compile("optimize count { require mean >= baseline_allocations minimize mean preserve behavior }")
    restriction = exp_rank(mixed, mixed.decls[0], qt_experiment([other, faster]), false)
    bounds = qt_check(restriction.selected == 0 and restriction.scores[1].excluded != "", "compare raw timing with a direct integer metric")
    plan = syn_compile("optimize cost { minimize steps_per_second preserve behavior }")
    result = exp_rank(plan, plan.decls[0], trial, false)
    return qt_check(result.selected == 0 and result.changes[1].regressions == ["minimize steps_per_second"], "protect a step rate objective before rounding")
}

fn qt_policy() -> Bool {
    rates = qt_step_rates()
    objectives = qt_objectives()
    plan = syn_compile("optimize compete { maximize throughput preserve behavior }")
    d = plan.decls[0]
    costs = [1024, 200, 4096, 8, 128, 4, 64]
    evidence = qt_evidence(costs)
    base = qt_measured(100000, 1, costs)
    larger = qt_measured(1000, 1, put(costs, 0, 1025))
    faster = qt_measured(150000, 3, put(costs, 1, costs[1] * 3))
    both = qt_measured(90000, 1, put(costs, 0, 1010))
    lean = qt_measured(95000, 1, [1023, 200, 4096, 8, 127, 4, 64])
    choice = exp_rank(plan, d, qt_experiment([base, larger, faster, both, lean]), true)
    joint = qt_check(choice.fastest == 1 and choice.selected == 4 and choice.frontier == [1, 2, 3, 4] and exp_class(choice.changes[4], 4) == "faster_smaller_leaner", "prefer joint improvements even when trade-offs are allowed")
    shared = exp_rank(plan, d, qt_experiment([base, larger, faster, both]), false)
    preferred = qt_check(shared.selected == 3 and exp_class(shared.changes[3], 3) == "faster_smaller", "improve speed and size together before speed alone")
    fallback = exp_rank(plan, d, qt_experiment([base, larger, faster]), true)
    safe = qt_check(fallback.selected == 2, "exhaust protected improvements before considering a larger file")
    pair = qt_experiment([base, larger])
    strict = exp_rank(plan, d, pair, false)
    loose = exp_rank(plan, d, pair, true)
    opt_in = qt_check(strict.selected == 0 and loose.selected == 1 and strict.frontier == [0, 1], "trade-offs require explicit opt-in")
    var i = 0
    while i < len(costs) {
        change = qt_measured(80000, 1, put(costs, i, costs[i] + 1))
        protected = exp_rank(plan, d, qt_experiment([base, change]), false)
        exact = qt_check(protected.selected == 0 and protected.changes[1].regressions == [exp_metrics(false)[i]], "one increased unit blocks recommendation")
        set i = i + 1
    }
    slow = qt_measured(300001, 3, put(exp_costs(both), 1, costs[1] * 3))
    first = qt_experiment([base, both, lean])
    second = qt_experiment([base, slow, lean])
    trials = [first, second]
    joint_run = exp_suite_rank(trials, [exp_rank(plan, d, first, false), exp_rank(plan, d, second, false)], d, [exp_floor(trials, 0), exp_floor(trials, 1), exp_floor(trials, 2)])
    blocked = qt_check(joint_run.selected == 2 and joint_run.changes[1].regressions == ["mean_time_per_call"] and joint_run.changes[1].faster == 1 and joint_run.changes[1].slower == 1, "one slow workload cannot be hidden by averaging or batch rounding")
    a = qt_measured(400020, 4, put(costs, 1, 401))
    b = qt_measured(360860, 4, put(costs, 1, 403))
    tails = exp_rank(plan, d, qt_experiment([a, b]), false)
    precision = qt_check(a.p99_ns == b.p99_ns and tails.selected == 0 and tails.changes[1].regressions == ["p99_ns"] and exp_tail_delta(b, a) == 1, "preserve a sub-nanosecond p99 increase")

    layout = append(append(costs, 512), 100)
    matched = qt_measured(100000, 1, layout)
    masked = qt_measured(98000, 1, put(layout, 7, 513))
    layout_test = exp_rank(plan, d, qt_experiment([matched, masked]), false)
    padding = qt_check(layout_test.selected == 0 and layout_test.changes[1].regressions == ["code_and_constant_bytes"], "page padding cannot hide code or constant growth")
    tail_plan = syn_compile("optimize tails { require p95 < baseline_p95 minimize p95 preserve behavior }")
    safe_gain = qt_measured(100000, 1, put(layout, 8, 90))
    costly = qt_measured(100000, 1, put(put(layout, 8, 80), 0, 1025))
    preferred_tail = exp_rank(tail_plan, tail_plan.decls[0], qt_experiment([matched, safe_gain, costly]), true)
    explicit = qt_check(preferred_tail.selected == 1 and exp_outcome(preferred_tail, 1) == "improvement", "prefer a requested gain with protected costs unchanged")
    fallback_tail = exp_rank(tail_plan, tail_plan.decls[0], qt_experiment([matched, costly]), true)
    trade = qt_check(fallback_tail.selected == 1 and exp_outcome(fallback_tail, 1) == "tradeoff", "allow an explicit fallback for a requested gain")

    target = syn_compile("optimize speed { target = 2x preserve behavior }")
    shortfall = exp_rank(target, target.decls[0], pair, false)
    target_check = qt_check(not shortfall.target_met and shortfall.status == "TARGET_UNMET" and shortfall.fastest == 1, "only the recommended implementation may satisfy the target")
    shorter = syn_compile("optimize short { require binary_size < baseline_binary_size maximize throughput preserve behavior }")
    held = exp_rank(shorter, shorter.decls[0], qt_experiment([base, slow]), false)
    return qt_check(held.selected < 0 and held.status == "NO_MATCH" and held.frontier == [1], "constraints cannot silently override protected metrics")
}

fn gs_tuning_tests() -> Text {
    choices = qt_policy()
    preview = qt_preview()
    gap = qt_shortfall()
    opened = os_meter_start()
    sequence = qt_range(65537)
    calls = os_meter_stop()
    ordered = qt_check(opened and calls == 1 and os_meter_bytes() == 32 + 65537 * 8 and len(sequence) == 65537 and sequence[65536] == 65536, "one allocation for consecutive integers")
    heap = qt_allocation(5, false, [2, 160, 2, 160])
    pooled = qt_allocation(5, true, [2, 160, 0, 0])
    spill = qt_allocation(65537, true, [16, 2097632, 1, 1048608])
    source = "state n = 0 state grid = [[\"é\"], [\"猫\"]] invariant cap = n <= 2 step add(k: Int) { emit grid[n % 2] next n = n + k next grid = put(grid, 1, [\"λ\"]) } scenario trial { choose a in 0..2 choose b in 0..2 do add(a) saved = grid do add(b) expect saved[1][0] == \"λ\" }"
    unit = syn_compile(source)
    full = tu_measure(unit, "trial", [1, 2], 10000)
    failure = qt_check(full.checked == 9 and full.complete and full.attempts == 2 and full.failure.code == "InvariantFailed", "full-domain failure")
    tested = qt_candidates(full)
    d = unit.decls[gs_lookup(unit, "trial")]
    first = tu_observe(unit, d, [0, 0], true)
    rejected = qt_check(tu_match(unit, d, [2, 1], true, first, true) != "", "reject a changed run")
    original = first.path.frames[0]
    changed = Frame(original.start, original.after, original.call, original.world, original.reads, original.writes, [ev_text("wrong")], original.candidate, original.error)
    altered = Path(first.path.start, put(first.path.frames, 0, changed), first.path.locals, first.path.world, first.path.error)
    output = qt_check(tu_match(unit, d, [0, 0], true, TuObserved(first.initial, altered), true) != "", "reject an output-only mismatch")
    var covered = [false, false, false, false, false, false, false, false, false]
    var i = 0
    while i < 8 {
        tuple = tu_sample(d.params, "9", [2, 2], i, 8)
        slot = 3 * tuple[0] + tuple[1]
        distinct = qt_check(not covered[slot] and (i != 0 or slot == 8), "bounded cases include requested tuple exactly once")
        set covered = put(covered, slot, true)
        set i = i + 1
    }
    huge = syn_compile("scenario wide { choose x in -9223372036854775807..9223372036854775807 expect x == 3 }")
    partial = tu_measure(huge, "wide", [3], 8)
    bounded = qt_check(not partial.complete and partial.checked == 8 and partial.total == "18446744073709551615" and partial.attempts == 0 and partial.failure.code == "", "bounded coverage and requested input")
    sampled = qt_candidates(partial)
    row = partial.candidates[0]
    unknown = tu_candidate(0, row.executable_bytes, TuWorkload("wide", [3], 0, gs_no_issue()), true, 8, tu_unmetered(row.samples, 0, row.peak_bytes, ""))
    unavailable = qt_check(not tu_eligible(unknown) and unknown.reason == "Allocation measurement unavailable" and tu_counted(0, 0, 0, 0), "unobserved and observed-zero allocations are distinct")
    expired = tu_measure_limited(unit, "trial", [1, 2], 10, Limits(-1, -1, -1, 0, -1, 0))
    budget = qt_check(expired.stopped_by == "timeout" and not expired.complete and not expired.candidates[0].equivalent and len(expired.candidates[0].samples) == 0, "expired work is never credited")
    missing = tu_candidate_json(expired.candidates[0], expired.complete)
    truthful = qt_check(j_get(missing, "p99_ns") == "null" and j_get(missing, "peak_process_bytes") == "null" and j_get(missing, "samples") == "0", "unobserved metrics are unavailable")
    skipped = qt_check(j_get(missing, "allocation_samples") == "0" and j_get(missing, "allocations") == "null", "no unobserved allocation claims")
    fresh = qt_check(os_measure_open() and os_measure_result(0) == "" and os_measure_result(3) == "", "all worker slots released")
    isolated = qt_check(os_measure_post(3, "β") and os_measure_post(0, "α") and os_measure_result(3) == "β" and os_measure_result(0) == "α" and not os_measure_post(4, "bad") and os_measure_close() == 0, "isolated, bounded result slots")
    return "PASS  Four measured implementations, bounded equivalence, fault preservation, allocation volume, raw timings and throughput"
}
