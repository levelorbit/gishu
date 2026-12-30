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

fn app_timed(folder: Text, index: Int, values: List<Text>, limits: Limits) -> AppMeasurement {
    timed = app_execute(folder, index, "timed", values, limits)
    if timed.status < 0 {
        return app_miss(timed.diagnostic_text)
    }
    if timed.status != 0 or timed.diagnostic_text != "" {
        return app_miss("Cannot complete measurement  " + gs_trim(timed.diagnostic_text))
    }
    return AppMeasurement("", timed.output, [], os_trial_peak())
}

fn app_measure(folder: Text, index: Int, values: List<Text>, expected: AppObservation, limits: Limits) -> AppMeasurement {
    timed = app_timed(folder, index, values, limits)
    if timed.reason != "" {
        return timed
    }
    measured = app_execute(folder, index, "counted", values, limits)
    if measured.status < 0 {
        return app_miss(measured.diagnostic_text)
    }
    counts = app_counts(measured, expected)
    if len(counts) != 4 {
        return app_miss("The allocation run failed to reproduce the timed input")
    }
    return AppMeasurement("", timed.samples, counts, timed.peak)
}

record AppClock {
    reason: Text,
    batch: Int,
    elapsed: Int,
    stats: GsStats,
    samples: List<Int>
}

fn app_clock_result(result: AppMeasurement) -> AppClock {
    var samples: List<Int> = []
    var batch = 1
    var elapsed = 0
    var stats = GsStats(0, 0, 0, 0)
    var reason = result.reason
    if reason == "" {
        values = gs_split(gs_trim(result.samples), 10)
        if len(values) != 1002 {
            set reason = "Incomplete measurement"
        } else {
            set batch = j_num(values[0])
            if batch < 1 or batch > 4096 or j_num(values[1]) <= 0 or result.peak <= 0 {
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
    return AppClock(reason, batch, elapsed, stats, samples)
}

fn app_result(folder: Text, index: Int, matches: Bool, checked: Int, result: AppMeasurement, peak: Int, steps: Int, image: AppImage) -> TuCandidate {
    prefix = folder + "/" + text(index)
    label = os_read(prefix + ".name")
    bytes = j_num(gs_trim(os_read(prefix + ".size")))
    counts = result.counts
    clock = app_clock_result(result)
    stats = clock.stats
    batch = clock.batch
    mean = app_unit_time(clock.elapsed, 1000 * batch)
    rate = tu_rate(batch, len(clock.samples), clock.elapsed)
    median_rate = tu_rate(batch, 1, stats.p50)
    return TuCandidate(label, false, matches, clock.reason, checked, 0, mean, app_unit_time(stats.p50, batch), app_unit_time(stats.p95, batch), app_unit_time(stats.p99, batch), stats, app_unit_time(stats.maximum, batch), clock.elapsed, rate, steps, tu_rate(steps * batch, len(clock.samples), clock.elapsed), median_rate, tu_rate(steps * batch, 1, stats.p50), peak, bytes, image, clock.samples, batch, counts[0], counts[1], counts[2], counts[3])
}

record AppBuilds {
    folder: Text,
    ids: List<Text>,
    artifacts: List<Text>,
    images: List<AppImage>,
    entry: Definition,
    case_limit: Int,
    rounds: Int
}

fn app_trial(builds: AppBuilds, schedule: AppSchedule, checks: AppChecks, limits: Limits, index: Int, stopped: Text) -> Experiment {
    count = len(builds.artifacts)
    values = schedule.workloads[index]
    var sample = AppInvocation(values, AppObservation(-1, "", ""), check_fill(count, 0))
    var failure = gs_no_issue()
    if index < len(checks.workloads) {
        set sample = checks.workloads[index]
        if sample.expected.status != 0 {
            set failure = Issue("Execution", "WorkloadFailed", gs_trim(sample.expected.diagnostic_text), -1, -1, [])
        }
    }
    var stop = stopped
    var runs: List<AppRun> = []
    var active: List<Int> = []
    var differences: List<Text> = []
    var i = 0
    while i < count {
        original = exp_duplicate(builds.artifacts, i)
        var reason = app_change(checks.differences[i], builds.entry.result)
        var equivalent = reason == "" and checks.checked[i] == schedule.count
        if original >= 0 {
            set reason = "Same executable as " + os_read(builds.folder + "/" + text(original) + ".name")
            set differences = append(differences, differences[original])
            set equivalent = runs[original].equivalent
        } else {
            set differences = append(differences, app_difference(checks.differences[i], builds.entry.result))
            if reason == "" and stop != "" {
                set reason = stop
            } else if reason == "" and failure.code != "" {
                set reason = "Baseline failed on the timed input"
            }
        }
        if reason == "" {
            set active = append(active, i)
        }
        set runs = append(runs, AppRun(equivalent, reason, []))
        set i = i + 1
    }
    var order: List<List<Int>> = []
    while len(order) < builds.rounds and stop == "" and len(active) > 0 {
        sequence = app_round_order(active, index, len(order))
        var attempted: List<Int> = []
        set i = 0
        while i < len(sequence) and stop == "" {
            id = sequence[i]
            if runs[id].reason == "" {
                set attempted = append(attempted, id)
                run = app_round_measure(builds, id, sample, checks.checked[id], runs[id], limits)
                set runs = put(runs, id, run)
                if tu_interrupted(run.reason) {
                    set stop = run.reason
                } else {
                    set stop = gs_limit(limits, -1, -1)
                }
            }
            set i = i + 1
        }
        set order = append(order, attempted)
    }
    var rows: List<TuCandidate> = []
    var timed_peaks: List<Int> = []
    var chosen: List<Int> = []
    set i = 0
    while i < count {
        run = runs[i]
        if len(run.blocks) == builds.rounds {
            selected = app_representative(run.blocks, false)
            set chosen = append(chosen, selected)
            set timed_peaks = append(timed_peaks, run.blocks[selected].peak)
            set rows = append(rows, app_median_row(run.blocks, selected))
        } else {
            var reason = run.reason
            if reason == "" {
                set reason = stop
            }
            set chosen = append(chosen, -1)
            set timed_peaks = append(timed_peaks, 0)
            row = app_result(builds.folder, i, run.equivalent, checks.checked[i], app_miss(reason), sample.peaks[i], 0, builds.images[i])
            set rows = append(rows, row)
        }
        set i = i + 1
    }
    inputs = app_input_json(schedule.domain, values)
    rounds = AppRounds(builds.rounds, order, runs, chosen)
    return Experiment("native", builds.ids[0], builds.entry.name, inputs, schedule.total, checks.visits, text(checks.visits) == schedule.total, failure, rows, stop, builds.ids, app_parameters(schedule, values), builds.case_limit, differences, builds.artifacts, timed_peaks, rounds)
}

fn app_collect(raw: List<Text>) -> Int {
    folder = raw[1]
    args = app_arguments(raw, 3)
    source = os_read(folder + "/original.gi")
    if gs_flag(args, "with") and not gs_flag(args, "specialize") {
        combined = gs_source_context(os_read(folder + "/original.parts"), source)
    } else {
        context = gs_filename(args.file, source)
    }
    if gs_flag(args, "specialize") {
        return sp_collect(folder, syn_compile(source), args)
    }
    file = syn_scan(source, true)
    app = app_check(file, app_parts(file))
    entry = app_target(app, args)
    if args.action == "compare" or args.action == "explain" {
        comparison = app_comparison_schedule(folder, app.program, entry, args)
        output = app_compare(folder, entry, args, comparison)
        if args.action == "explain" {
            return gs_deliver(impact_output(folder, source, args, entry, output), args.json)
        }
        return gs_deliver(output, args.json)
    }
    schedule = app_schedule(folder, entry, args, false)
    plan = app_plan(app.rules, args)
    count = j_num(os_read(folder + "/count"))
    var ids: List<Text> = []
    var artifacts: List<Text> = []
    var images: List<AppImage> = []
    var i = 0
    while i < count {
        linked = size_map(os_read(folder + "/" + text(i) + ".map"))
        set images = append(images, AppImage(linked.code, linked.constants))
        set ids = append(ids, os_read(folder + "/" + text(i) + ".identity"))
        set artifacts = append(artifacts, "sha256:" + gs_trim(os_read(folder + "/" + text(i) + ".digest")))
        set i = i + 1
    }
    limits = gs_limits(args)
    builds = AppBuilds(folder, ids, artifacts, images, entry, gs_number(args, "cases", 100), gs_number(args, "rounds", 1))
    checks = app_check_cases(folder, schedule, limits, artifacts, false, len(schedule.workloads))
    var stopped = checks.stopped
    var trials: List<Experiment> = []
    set i = 0
    while i < len(schedule.workloads) {
        trial = app_trial(builds, schedule, checks, limits, i, stopped)
        set trials = append(trials, trial)
        set stopped = trial.stopped_by
        set i = i + 1
    }
    if gs_flag(args, "workloads") {
        return gs_deliver(exp_suite(app.rules, args, plan, trials, schedule, folder), args.json)
    }
    return gs_deliver(exp_output(app.rules, args, plan, trials[0], folder), args.json)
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
            if trial.subject == "simulation" or app_source_variant(trial.candidates[index].backend) {
                var path = work + "/" + id + ".gi"
                if trial.subject == "simulation" {
                    set path = work + "/generated.gi"
                }
                generated = os_read(path)
                if gs_id(generated) != trial.source_ids[index] or not os_save(cp_filename(folder, name + ".gi"), generated, false) {
                    fail("FileError  Cannot save the measured source.")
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
