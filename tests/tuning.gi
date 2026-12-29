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
        set values = append(values, i)
        set i = i + 1
    }
    return len(values)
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
        checked = qt_check(candidate.equivalent and candidate.checked == report.checked and exp_valid(candidate) == success, "candidate eligibility")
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
        rates = qt_check(total == candidate.total_ns and candidate.mean_ns == total / 1000 and candidate.paths_per_second == 1000000000000 / total and candidate.steps_per_second == report.attempts * 1000000000000 / total, "mean and throughput")
        medians = qt_check(candidate.median_paths_per_second == 1000000000 / candidate.p50_ns and candidate.median_steps_per_second == report.attempts * 1000000000 / candidate.p50_ns, "median throughput")
        ranks = qt_check(qt_quantile(raw, candidate.p50_ns, 500) and qt_quantile(raw, candidate.p95_ns, 950) and qt_quantile(raw, candidate.p99_ns, 990) and qt_quantile(raw, candidate.max_ns, 1000), "nearest-rank quantiles")
        exported = tu_candidate_json(candidate)
        ranking = qt_check(j_get(exported, "eligible") == text(success), "candidate JSON matches ranking")
        wire = qt_check(tu_numbers(j_get(exported, "raw_ns")) == raw and j_get(exported, "allocation_samples") == "1" and j_get(exported, "requested_bytes") == text(candidate.requested_bytes), "lossless sample export")
        set i = i + 1
    }
    return true
}

fn qt_row(duration: Int, batch: Int, peak: Int, valid: Bool) -> TuCandidate {
    return TuCandidate("native", false, valid, "", 1, 0, duration / 1000, 1, 1, 1, 1, duration, 1, 1, 1, 1, peak, 1, check_fill(1000, 1), batch, 0, 0, 0, 0)
}

fn qt_shortfall() -> Bool {
    base = qt_row(50000, 1, 1703936, true)
    best = qt_row(4000, 20, 2000000, true)
    goal = qt_check(exp_shortfall(base, best, 10000) == "To reach 10,000× on this input, we’d need about 40.0000× the best measured rate.", "compare whole batches before rounding")
    close = qt_check(exp_shortfall(qt_row(99999999, 1, 1000, true), qt_row(10000, 1, 1000, true), 10000) == "The best measured rate fell less than 0.01% short of the target.", "rounding cannot turn a missed target into a win")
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

fn gs_tuning_tests() -> Text {
    preview = qt_preview()
    gap = qt_shortfall()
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
    unavailable = qt_check(not exp_valid(unknown) and unknown.reason == "Allocation measurement unavailable" and tu_counted(0, 0, 0, 0), "unobserved and observed-zero allocations are distinct")
    expired = tu_measure_limited(unit, "trial", [1, 2], 10, Limits(-1, -1, -1, 0, -1, 0))
    budget = qt_check(expired.stopped_by == "timeout" and not expired.complete and not expired.candidates[0].equivalent and len(expired.candidates[0].samples) == 0, "expired work is never credited")
    missing = tu_candidate_json(expired.candidates[0])
    truthful = qt_check(j_get(missing, "p99_ns") == "null" and j_get(missing, "peak_process_bytes") == "null" and j_get(missing, "samples") == "0", "unobserved metrics are unavailable")
    skipped = qt_check(j_get(missing, "allocation_samples") == "0" and j_get(missing, "allocations") == "null", "no unobserved allocation claims")
    fresh = qt_check(os_measure_open() and os_measure_result(0) == "" and os_measure_result(3) == "", "all worker slots released")
    isolated = qt_check(os_measure_post(3, "β") and os_measure_post(0, "α") and os_measure_result(3) == "β" and os_measure_result(0) == "α" and not os_measure_post(4, "bad") and os_measure_close() == 0, "isolated, bounded result slots")
    return "PASS  Four measured implementations, bounded equivalence, fault preservation, allocation volume, raw timings and throughput"
}
