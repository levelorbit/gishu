record AppPair {
    original: Text,
    candidate: Text,
    scale: Text,
    data: Text,
    index: Int
}

record AppTiming {
    stopped: Text,
    violations: Int,
    data: Text,
    shown: Text
}

fn app_timing_count(args: GsArgs, schedule: AppSchedule) -> Int {
    if not gs_flag(args, "max-slowdown-percent") {
        return 0
    }
    if gs_flag(args, "inputs") or gs_flag(args, "workloads") {
        return len(schedule.workloads)
    }
    return schedule.count
}

fn app_block(clock: AppClock) -> Text {
    return "{\"batch_size\":" + text(clock.batch) + ",\"p50_batch_ns\":" + text(clock.stats.p50) + "}"
}

fn app_pair(a: AppClock, b: AppClock, first: Int, shared: Bool, index: Int) -> AppPair {
    var order = "original"
    if shared {
        set order = "shared"
    } else if first == 1 {
        set order = "candidate"
    }
    data = "{\"first\":" + j_quote(order) + ",\"original\":" + app_block(a) + ",\"candidate\":" + app_block(b) + "}"
    return AppPair(vr_mul(text(a.stats.p50), text(b.batch)), vr_mul(text(b.stats.p50), text(a.batch)), text(a.batch * b.batch), data, index)
}

fn app_pair_faster(a: AppPair, b: AppPair) -> Bool {
    return vr_compare(vr_mul(a.candidate, b.original), vr_mul(b.candidate, a.original)) < 0
}

fn app_middle_pair(pairs: List<AppPair>) -> AppPair {
    var low = pairs[0]
    var high = pairs[1]
    if app_pair_faster(high, low) {
        set low = pairs[1]
        set high = pairs[0]
    }
    if app_pair_faster(pairs[2], low) {
        return low
    }
    if app_pair_faster(pairs[2], high) {
        return pairs[2]
    }
    return high
}

fn app_percent(pair: AppPair) -> Text {
    if pair.original == pair.candidate {
        return "0"
    }
    if vr_compare(pair.candidate, pair.original) < 0 {
        return "-" + exp_fraction(vr_diff(pair.original, pair.candidate) + "00", pair.original)
    }
    return exp_fraction(vr_diff(pair.candidate, pair.original) + "00", pair.original)
}

fn app_time_call(folder: Text, sample: AppInvocation, shared: Bool, first: Int, inputs: Text, preview: Text, tolerance: Int, limits: Limits) -> AppTiming {
    if sample.expected.status != 0 {
        return AppTiming("both programs failed on timed input " + preview, 0, "", "")
    }
    var pairs: List<AppPair> = []
    var details: List<Text> = []
    while len(pairs) < 3 {
        side = (first + len(pairs)) % 2
        a = app_clock_result(app_timed(folder, side, sample.values, limits))
        if a.reason != "" {
            return AppTiming(a.reason, 0, "", "")
        }
        var b = a
        if not shared {
            set b = app_clock_result(app_timed(folder, 1 - side, sample.values, limits))
            if b.reason != "" {
                return AppTiming(b.reason, 0, "", "")
            }
        }
        var left = a
        var right = b
        if side == 1 {
            set left = b
            set right = a
        }
        pair = app_pair(left, right, side, shared, len(pairs))
        set pairs = append(pairs, pair)
        set details = append(details, pair.data)
    }
    selected = app_middle_pair(pairs)
    exceeds = vr_compare(selected.candidate + "00", vr_mul(selected.original, vr_sum("100", text(tolerance)))) > 0
    change = app_percent(selected)
    original = exp_fraction(selected.original, selected.scale)
    candidate = exp_fraction(selected.candidate, selected.scale)
    var data = "{\"inputs\":" + inputs + ",\"slowdown_percent\":" + change + ",\"exceeds_limit\":" + text(exceeds)
    set data = data + ",\"original_p50_ns\":" + original + ",\"candidate_p50_ns\":" + candidate
    set data = data + ",\"median_pair\":" + text(selected.index) + ",\"pairs\":" + j_join(details) + "}"
    shown = "\n  " + preview + "   " + original + " → " + candidate + " ns   " + change + "%"
    if exceeds {
        return AppTiming("", 1, data, shown + "   OVER LIMIT")
    }
    return AppTiming("", 0, data, shown)
}

fn app_compare_timing(folder: Text, domain: AppInputs, calls: List<AppInvocation>, count: Int, tolerance: Int, limits: Limits, skip: Text) -> AppTiming {
    digest = gs_trim(os_read(folder + "/0.digest"))
    shared = byte_count(digest) == 64 and digest == gs_trim(os_read(folder + "/1.digest"))
    var stop = skip
    var rows: List<Text> = []
    var violations = 0
    var shown = "\nSlowdown limit   " + text(tolerance) + "% per input, median of three paired p50 ratios, 1000 samples per block."
    if shared and skip == "" {
        set shown = shown + "\nThe executables are identical. Each block measures their common code once."
    }
    var i = 0
    while i < count and stop == "" {
        inputs = app_input_json(domain, calls[i].values)
        preview = exp_input_preview(inputs, domain.ranges)
        result = app_time_call(folder, calls[i], shared, i % 2, inputs, preview, tolerance, limits)
        set stop = result.stopped
        if stop == "" {
            set rows = append(rows, result.data)
            set violations = violations + result.violations
            set shown = shown + result.shown
            set stop = gs_limit(limits, -1, -1)
        }
        set i = i + 1
    }
    if stop != "" {
        set shown = shown + "\nTimed " + text(len(rows)) + " of " + text(count) + " inputs."
    }
    var data = "{\"max_slowdown_percent\":" + text(tolerance) + ",\"metric\":\"median_paired_p50_ratio\",\"samples_per_block\":1000"
    set data = data + ",\"shared_executable\":" + text(shared) + ",\"complete\":" + text(stop == "") + ",\"stopped_by\":" + gs_optional(stop)
    set data = data + ",\"planned\":" + text(count) + ",\"measured\":" + text(len(rows)) + ",\"violations\":" + text(violations) + ",\"workloads\":" + j_join(rows) + "}"
    return AppTiming(stop, violations, data, shown)
}
