fn tu_send(slot: Int, payload: Text, stop: Bool) -> Int {
    if not os_measure_post(slot, payload) {
        return os_done(2)
    }
    if stop {
        return os_done(3)
    }
    return os_done(0)
}

fn tu_numbers(raw: Text) -> List<Int> {
    entries = j_array(raw)
    var values: List<Int> = []
    var i = 0
    while i < len(entries) {
        set values = append(values, j_num(entries[i]))
        set i = i + 1
    }
    return values
}

fn tu_tick(unit: Unit, d: Decl, workload: TuWorkload) -> Bool {
    initial = ev_init(unit, false)
    if initial.error.code != "" {
        return workload.attempts == 0 and initial.error == workload.failure
    }
    var cursor = ev_cursor(initial.world, workload.inputs)
    var attempts = 0
    while cursor.pc < len(d.body) and cursor.frame.error.code == "" {
        set cursor = ev_advance(unit, d, cursor, false)
        if cursor.frame.call.name != "" {
            set attempts = attempts + 1
        }
    }
    return attempts == workload.attempts and cursor.frame.error == workload.failure
}

fn tu_unmetered(raw: List<Int>, pooled: Int, peak: Int, reason: Text) -> TuSamples {
    return TuSamples(raw, pooled, peak, reason, -1, -1, -1, -1)
}

fn tu_meter(unit: Unit, d: Decl, workload: TuWorkload, arena: Bool, limits: Limits, raw: List<Int>, pooled: Int, peak: Int) -> TuSamples {
    var token = 0
    if arena {
        set token = os_arena_start()
        if token == 0 {
            return tu_unmetered(raw, pooled, peak, tu_scope_failure())
        }
    }
    if not os_meter_start() {
        cleared = os_arena_stop(token)
        return tu_unmetered(raw, pooled, peak, "Allocation measurement already active")
    }
    matched = tu_tick(unit, d, workload)
    count = os_meter_stop()
    released = os_arena_stop(token)
    if arena and released != 1 {
        return tu_unmetered(raw, pooled, peak, tu_scope_failure())
    }
    if not matched {
        return tu_unmetered(raw, pooled, peak, "The workload changed during allocation measurement")
    }
    if count < 0 {
        return tu_unmetered(raw, pooled, peak, "Allocation volume exceeds Int")
    }
    return TuSamples(raw, pooled, peak, gs_limit(limits, -1, -1), count, os_meter_bytes(), os_meter_heap(), os_meter_heap_bytes())
}

fn tu_collect(unit: Unit, d: Decl, workload: TuWorkload, arena: Bool, limits: Limits) -> TuSamples {
    var raw: List<Int> = []
    var pooled = 0
    var i = -20
    var reason = ""
    while i < 1000 and reason == "" {
        set reason = gs_limit(limits, -1, -1)
        if reason == "" {
            before = os_precise()
            var token = 0
            if arena {
                set token = os_arena_start()
                if token == 0 {
                    return tu_unmetered(raw, pooled, os_peak(), tu_scope_failure())
                }
            }
            matched = tu_tick(unit, d, workload)
            var released = 0
            if arena {
                set released = os_arena_stop(token)
            }
            elapsed = os_precise() - before
            if not matched {
                set reason = "The workload changed during measurement"
            } else if arena and released != 1 {
                set reason = tu_scope_failure()
            } else if elapsed <= 0 {
                set reason = "Insufficient timer resolution"
            } else if i >= 0 {
                set raw = append(raw, elapsed)
                set pooled = pooled + released
            }
            set i = i + 1
        }
    }
    peak = os_peak()
    if reason == "" {
        set reason = gs_limit(limits, -1, -1)
    }
    if (peak <= 0 or peak == 9223372036854775807) and reason == "" {
        set reason = "Peak resident memory unavailable"
    }
    var result = tu_unmetered(raw, pooled, peak, reason)
    if reason == "" {
        set result = tu_meter(unit, d, workload, arena, limits, raw, pooled, peak)
    }
    if arena {
        cleared = os_arena_release()
    }
    return result
}

fn tu_interrupted(reason: Text) -> Bool {
    return reason == "timeout" or reason == "memory limit" or reason == "cancelled"
}

fn tu_worker(unit: Unit, d: Decl, workload: TuWorkload, index: Int, limits: Limits) -> Text {
    if os_child() {
        if not os_measure_quiet() {
            failed = os_done(2)
        }
        prepared = ev_engine(unit, index >= 2)
        result = tu_collect(prepared, d, workload, tu_arena(index), limits)
        payload = "[" + j_quote(result.reason) + "," + text(result.pooled) + "," + text(result.peak) + "," + gs_ints(result.raw)
        counts = "," + text(result.allocations) + "," + text(result.requested_bytes) + "," + text(result.heap_allocations) + "," + text(result.heap_requested_bytes) + "]"
        quit = tu_send(index, payload + counts, tu_interrupted(result.reason))
    }
    status = os_child_status()
    if status == 3 * 256 {
        raw = os_measure_result(index)
        if raw != "" {
            return j_str(slice(raw, 1, j_string_after(raw, 1)))
        }
    }
    if status != 0 {
        return "The timing worker did not return a result"
    }
    return ""
}

fn tu_unpack(index: Int) -> TuSamples {
    raw = os_measure_result(index)
    if raw == "" {
        return tu_unmetered([], 0, 0, "The timing worker did not return a result")
    }
    parts = j_array(raw)
    return TuSamples(tu_numbers(parts[3]), j_num(parts[1]), j_num(parts[2]), j_str(parts[0]), j_num(parts[4]), j_num(parts[5]), j_num(parts[6]), j_num(parts[7]))
}

fn tu_rate(count: Int, samples: Int, elapsed: Int) -> Int {
    if count <= 0 or samples <= 0 or elapsed <= 0 {
        return 0
    }
    units = vr_mul(text(count), text(samples)) + "000000000"
    rate = vr_div(units, text(elapsed)).quotient
    return vr_to_int(vr_min(rate, "9223372036854775807"))
}

fn tu_counted(allocations: Int, requested_bytes: Int, heap_allocations: Int, heap_requested_bytes: Int) -> Bool {
    return heap_allocations >= 0 and heap_allocations <= allocations and heap_requested_bytes >= 0 and heap_requested_bytes <= requested_bytes
}

fn tu_eligible(row: TuCandidate) -> Bool {
    timing = len(row.samples) == 1000 and row.total_ns > 0 and row.batch_size > 0
    resources = row.peak_bytes > 0 and row.peak_bytes < 9223372036854775807 and row.executable_bytes > 0
    return row.equivalent and row.reason == "" and timing and resources and tu_counted(row.allocations, row.requested_bytes, row.heap_allocations, row.heap_requested_bytes)
}

fn tu_candidate(index: Int, size: Int, workload: TuWorkload, equivalent: Bool, checked: Int, samples: TuSamples) -> TuCandidate {
    n = len(samples.raw)
    var sum_ns = 0
    var i = 0
    while i < n {
        set sum_ns = sum_ns + samples.raw[i]
        set i = i + 1
    }
    var stats = GsStats(0, 0, 0, 0)
    var mean = 0
    var reason = samples.reason
    if n == 1000 {
        set stats = gs_stats(samples.raw)
        set mean = app_unit_time(sum_ns, n)
    } else if reason == "" {
        set reason = "The measurement ended early"
    }
    if size <= 0 and reason == "" {
        set reason = "Executable size unavailable"
    }
    if reason == "" and not tu_counted(samples.allocations, samples.requested_bytes, samples.heap_allocations, samples.heap_requested_bytes) {
        set reason = "Allocation measurement unavailable"
    }
    if reason == "" and workload.failure.code != "" {
        set reason = "Scenario failed on the timed input"
    }
    return TuCandidate(tu_backend(index), tu_arena(index), equivalent, reason, checked, samples.pooled, mean, stats.p50, stats.p95, stats.p99, stats, stats.maximum, sum_ns, tu_rate(1, n, sum_ns), workload.attempts, tu_rate(workload.attempts, n, sum_ns), tu_rate(1, 1, stats.p50), tu_rate(workload.attempts, 1, stats.p50), samples.peak, size, AppImage(0, 0), samples.raw, 1, samples.allocations, samples.requested_bytes, samples.heap_allocations, samples.heap_requested_bytes)
}

fn tu_measure_limited(unit: Unit, name: Text, inputs: List<Int>, max_cases: Int, limits: Limits) -> TuReport {
    if max_cases <= 0 {
        fail("InvalidLimit  Expected a positive number of equivalence cases.")
    }
    invalid = ev_validate_scenario(unit, name, inputs)
    if invalid.code != "" {
        fail(gs_fault(unit.file, invalid))
    }
    var budget = limits
    if limits.timeout >= 0 and limits.started <= 0 {
        set budget = Limits(limits.sample, limits.max_paths, limits.max_steps, limits.timeout, limits.memory_bytes, os_now())
    }
    interpreted = ev_engine(unit, false)
    d = unit.decls[gs_lookup(unit, name)]
    total = vr_size(d.params)
    count = vr_to_int(vr_min(total, text(max_cases)))
    size = os_executable_bytes()
    var stopped = gs_limit(budget, -1, 0)
    var check = tu_check_failed(stopped)
    var workload = TuWorkload(name, inputs, 0, gs_no_issue())
    if stopped == "" {
        set workload = tu_workload(interpreted, d, inputs)
        set check = tu_check_worker(interpreted, d, inputs, total, count, budget)
        set stopped = check.stop
    }
    ready = stopped == "" and os_measure_open()
    if stopped == "" and not ready {
        set stopped = "Could not reserve shared measurement memory"
    }
    var issues = check.reasons
    var i = 0
    while i < 4 and stopped == "" {
        set stopped = gs_limit(budget, -1, -1)
        if stopped == "" {
            if issues[i] == "" and check.counts[i] == count {
                issue = tu_worker(interpreted, d, workload, i, budget)
                if tu_interrupted(issue) {
                    set stopped = issue
                } else if issue != "" {
                    set issues = put(issues, i, issue)
                }
            }
            set i = i + 1
        }
    }
    measured = i
    var candidates: List<TuCandidate> = []
    set i = 0
    while i < 4 {
        equivalent = check.stop == "" and check.reasons[i] == "" and check.counts[i] == count
        var sample = tu_unmetered([], 0, 0, stopped)
        if issues[i] != "" {
            set sample = tu_unmetered([], 0, 0, issues[i])
        } else if i < measured {
            set sample = tu_unpack(i)
        }
        set candidates = append(candidates, tu_candidate(i, size, workload, equivalent, check.counts[i], sample))
        set i = i + 1
    }
    if ready {
        closed = os_measure_close()
    }
    return TuReport(name, inputs, total, check.checked, text(check.checked) == total and check.stop == "", workload.attempts, workload.failure, candidates, stopped)
}

fn tu_measure(unit: Unit, name: Text, inputs: List<Int>, max_cases: Int) -> TuReport {
    return tu_measure_limited(unit, name, inputs, max_cases, gs_unlimited())
}
