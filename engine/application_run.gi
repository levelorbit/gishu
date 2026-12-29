host fn os_trial(path: Text, params: List<Text>, stdout: Text, stderr: Text, timeout_ns: Int, memory_bytes: Int) -> Int
host fn os_trial_peak() -> Int
host fn os_copy_build(source: Text, destination: Text) -> Bool

record AppObservation {
    status: Int,
    output: Text,
    diagnostic_text: Text
}

fn app_return(result: AppObservation, kind: Text) -> Text {
    if result.status != 0 or not gs_ends(result.output, "\n") {
        return "null"
    }
    value = slice(result.output, 0, byte_count(result.output) - 1)
    if kind == "Int" and j_int(value) or kind == "Bool" and (value == "true" or value == "false") {
        return value
    }
    return j_quote(value)
}

fn app_observed(result: AppObservation, kind: Text) -> Text {
    return "{\"exit\":" + text(result.status) + ",\"result\":" + app_return(result, kind) + ",\"diagnostic\":" + gs_optional(result.diagnostic_text) + "}"
}

fn app_display(result: AppObservation, kind: Text) -> Text {
    var value = app_return(result, kind)
    if result.status != 0 {
        set value = "exit " + text(result.status) + " " + j_quote(gs_trim(result.diagnostic_text))
    }
    if len(value) > 80 {
        return text(len(value)) + " characters"
    }
    return value
}

fn app_execute(folder: Text, index: Int, executable: Text, params: List<Text>, limits: Limits) -> AppObservation {
    stopped = gs_limit(limits, -1, -1)
    if stopped != "" {
        return AppObservation(-2, "", stopped)
    }
    var timeout = limits.timeout
    if timeout >= 0 {
        set timeout = timeout - (os_now() - limits.started)
        if timeout <= 0 {
            return AppObservation(-2, "", "timeout")
        }
    }
    path = folder + "/" + text(index) + "/" + executable
    out = folder + "/stdout"
    err = folder + "/stderr"
    code = os_trial(path, params, out, err, timeout, limits.memory_bytes)
    if os_cancelled() {
        return AppObservation(-2, "", "cancelled")
    }
    if code == -2 {
        return AppObservation(-2, "", "timeout")
    }
    if code == -3 {
        return AppObservation(-3, "", "memory limit")
    }
    if code < 0 or code == 127 {
        fail("ExecutionError  Cannot run the compiled experiment.")
    }
    return AppObservation(code, os_read(out), os_read(err))
}

fn app_unit_time(total: Int, count: Int) -> Int {
    if total < 1 {
        return 0
    }
    return 1 + (total - 1) / count
}

fn app_counts(actual: AppObservation, expected: AppObservation) -> List<Int> {
    if actual.status != 0 or actual.diagnostic_text != expected.diagnostic_text {
        return []
    }
    var counts: List<Int> = []
    var rest = actual.output
    while len(counts) < 4 {
        after = gs_find(rest, "\n")
        if after < 1 {
            return []
        }
        raw = slice(rest, 0, after)
        if not j_int(raw) or byte_at(raw, 0) == 45 {
            return []
        }
        set counts = append(counts, j_num(raw))
        set rest = slice(rest, after + 1, byte_count(rest))
    }
    if rest != expected.output or counts[2] > counts[0] or counts[3] > counts[1] {
        return []
    }
    return counts
}

record AppMeasurement {
    reason: Text,
    samples: Text,
    counts: List<Int>,
    peak: Int
}

fn app_miss(reason: Text) -> AppMeasurement {
    return AppMeasurement(reason, "", [-1, -1, -1, -1], 0)
}

fn app_measure(folder: Text, index: Int, values: List<Text>, expected: AppObservation, limits: Limits) -> AppMeasurement {
    timed = app_execute(folder, index, "timed", values, limits)
    if timed.status < 0 {
        return app_miss(timed.diagnostic_text)
    }
    if timed.status != 0 {
        return app_miss("Cannot complete measurement  " + gs_trim(timed.diagnostic_text))
    }
    peak = os_trial_peak()
    measured = app_execute(folder, index, "counted", values, limits)
    if measured.status < 0 {
        return app_miss(measured.diagnostic_text)
    }
    counts = app_counts(measured, expected)
    if len(counts) != 4 {
        return app_miss("The allocation run failed to reproduce the timed input")
    }
    return AppMeasurement("", timed.output, counts, peak)
}

fn app_result(folder: Text, index: Int, matches: Bool, checked: Int, result: AppMeasurement, peak: Int, steps: Int) -> TuCandidate {
    issue = result.reason
    measurement = result.samples
    counts = result.counts
    prefix = folder + "/" + text(index)
    label = os_read(prefix + ".name")
    bytes = j_num(gs_trim(os_read(prefix + ".size")))
    var samples: List<Int> = []
    var batch = 1
    var elapsed = 0
    var stats = GsStats(0, 0, 0, 0)
    var reason = issue
    if matches and reason == "" {
        values = gs_split(gs_trim(measurement), 10)
        if len(values) != 1002 {
            set reason = "Incomplete measurement"
        } else {
            set batch = j_num(values[0])
            if batch < 1 or batch > 4096 or j_num(values[1]) <= 0 or peak <= 0 {
                fail("InvalidMeasurement  Invalid batch count or memory reading.")
            }
            var i = 2
            while i < len(values) {
                duration = j_num(values[i])
                if duration <= 0 {
                    fail("InvalidMeasurement  Expected positive observations.")
                }
                set samples = append(samples, duration)
                set elapsed = elapsed + duration
                set i = i + 1
            }
            set stats = gs_stats(samples)
        }
    }
    mean = app_unit_time(elapsed, 1000 * batch)
    rate = tu_rate(batch, len(samples), elapsed)
    median_rate = tu_rate(batch, 1, stats.p50)
    return TuCandidate(label, false, matches, reason, checked, 0, mean, app_unit_time(stats.p50, batch), app_unit_time(stats.p95, batch), app_unit_time(stats.p99, batch), app_unit_time(stats.maximum, batch), elapsed, rate, tu_rate(steps * batch, len(samples), elapsed), median_rate, tu_rate(steps * batch, 1, stats.p50), peak, bytes, samples, batch, counts[0], counts[1], counts[2], counts[3])
}

fn app_collect(raw: List<Text>) -> Int {
    folder = raw[1]
    args = app_arguments(raw, 3)
    source = os_read(folder + "/original.gi")
    context = gs_filename(args.file, source)
    if gs_flag(args, "specialize") {
        return sp_collect(folder, syn_compile(source), args)
    }
    file = syn_scan(source, true)
    app = app_check(file, app_parts(file))
    plan = app_plan(app.rules, args)
    entry = app_subject(app, plan, args)
    domain = app_inputs(entry, args)
    count = j_num(os_read(folder + "/count"))
    var reasons: List<Text> = []
    var differences: List<Text> = []
    var ids: List<Text> = []
    var artifacts: List<Text> = []
    var matches: List<Bool> = []
    var checks = check_fill(count, 0)
    var peaks = check_fill(count, 0)
    var timed_peaks = check_fill(count, 0)
    var i = 0
    while i < count {
        set reasons = append(reasons, "")
        set differences = append(differences, "null")
        set ids = append(ids, os_read(folder + "/" + text(i) + ".identity"))
        set artifacts = append(artifacts, "sha256:" + gs_trim(os_read(folder + "/" + text(i) + ".digest")))
        set matches = append(matches, exp_duplicate(artifacts, i) < 0)
        set i = i + 1
    }
    var failed = gs_no_issue()
    limits = gs_limits(args)
    var stop = gs_limit(limits, -1, -1)
    var visits = 0
    var expected = AppObservation(-1, "", "")
    while visits < domain.count and stop == "" {
        tuple = app_tuple(domain, visits)
        baseline = app_execute(folder, 0, "application", tuple, limits)
        if visits == 0 {
            set expected = baseline
            set peaks = put(peaks, 0, os_trial_peak())
        }
        if baseline.status < 0 {
            set stop = baseline.diagnostic_text
        } else {
            set checks = put(checks, 0, checks[0] + 1)
            if visits == 0 and baseline.status != 0 {
                set failed = Issue("Execution", "WorkloadFailed", gs_trim(baseline.diagnostic_text), -1, -1, [])
            }
            set i = 1
            while i < count and stop == "" {
                if matches[i] {
                    observed = app_execute(folder, i, "application", tuple, limits)
                    if visits == 0 {
                        set peaks = put(peaks, i, os_trial_peak())
                    }
                    if observed.status < 0 {
                        set stop = observed.diagnostic_text
                    } else {
                        set checks = put(checks, i, checks[i] + 1)
                        if observed != baseline {
                            input = app_input_json(domain, tuple)
                            difference = "{\"inputs\":" + input + ",\"expected\":" + app_observed(baseline, entry.result) + ",\"actual\":" + app_observed(observed, entry.result) + "}"
                            set differences = put(differences, i, difference)
                            set reasons = put(reasons, i, "Changed behavior on " + input + "   Expected " + app_display(baseline, entry.result) + "   Got " + app_display(observed, entry.result))
                            set matches = put(matches, i, false)
                        }
                    }
                }
                set i = i + 1
            }
            if stop == "" {
                set visits = visits + 1
            }
        }
    }
    var rows: List<TuCandidate> = []
    set i = 0
    while i < count {
        var reason = reasons[i]
        original = exp_duplicate(artifacts, i)
        if original >= 0 {
            set reason = "Same executable as " + rows[original].backend
            set differences = put(differences, i, differences[original])
        } else if reason == "" and stop != "" {
            set reason = stop
        } else if reason == "" and failed.code != "" {
            set reason = "Baseline failed on the timed input"
        }
        var result = app_miss(reason)
        if reason == "" {
            set result = app_measure(folder, i, domain.values, expected, limits)
            if tu_interrupted(result.reason) {
                set stop = result.reason
            }
            set timed_peaks = put(timed_peaks, i, result.peak)
        }
        var equivalent = matches[i] and checks[i] == domain.count
        if original >= 0 {
            set equivalent = rows[original].equivalent
        }
        row = app_result(folder, i, equivalent, checks[i], result, peaks[i], 0)
        set rows = append(rows, row)
        set i = i + 1
    }
    trial = Experiment("native", ids[0], entry.name, app_input_json(domain, domain.values), domain.total, visits, text(visits) == domain.total, failed, rows, stop, ids, domain.ranges, gs_number(args, "cases", 100), differences, artifacts, timed_peaks)
    return gs_deliver(exp_output(app.rules, args, plan, trial, folder), args.json)
}

fn app_save_builds(work: Text, folder: Text, trial: Experiment, result: ExpResult, report: Text) -> Text {
    if work == "" {
        fail("Arguments  Only a native experiment can save executables.")
    }
    if not os_mkdir(folder) {
        fail("FileError  Choose a new directory for the measured builds. " + folder)
    }
    var files: List<Text> = []
    var i = 0
    while i < len(result.frontier) and (result.status == "MEASURED" or result.status == "TARGET_UNMET") {
        index = result.frontier[i]
        id = text(index)
        name = "candidate-" + id
        if trial.subject == "native" or trial.candidates[index].backend == "specialized" {
            var build = id
            if trial.subject == "simulation" {
                set build = "0"
            }
            if not os_copy_build(work + "/" + build + "/application", cp_filename(folder, name)) {
                fail("FileError  Cannot save " + cp_filename(folder, name) + ".")
            }
            var file = "{\"id\":" + id + ",\"file\":" + j_quote(name) + ",\"executable_id\":" + j_quote(trial.artifacts[index]) + "}"
            if trial.subject == "simulation" {
                generated = os_read(work + "/generated.gi")
                if gs_id(generated) != trial.source_ids[index] or not os_save(cp_filename(folder, name + ".gi"), generated, false) {
                    fail("FileError  Cannot save the verified scenario source.")
                }
                set file = gs_extend(file, "\"source\":" + j_quote(name + ".gi") + ",\"program_id\":" + j_quote(trial.source_ids[index]))
            }
            set files = append(files, file)
        }
        set i = i + 1
    }
    manifest = gs_extend(report, "\"builds\":" + j_join(files))
    saved = gs_save(cp_filename(folder, "report.json"), manifest)
    return manifest
}
