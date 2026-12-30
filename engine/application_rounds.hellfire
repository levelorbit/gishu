record AppBlock {
    row: TuCandidate,
    peak: Int
}

record AppRun {
    equivalent: Bool,
    reason: Text,
    blocks: List<AppBlock>
}

record AppRounds {
    requested: Int,
    order: List<List<Int>>,
    runs: List<AppRun>,
    representative: List<Int>
}

fn app_round_order(active: List<Int>, workload: Int, round: Int) -> List<Int> {
    n = len(active)
    var shift = workload
    if n > 2 {
        set shift = shift + round / 2
    }
    var order: List<Int> = []
    var i = 0
    while i < n {
        var index = i
        if round % 2 == 1 {
            set index = n - 1 - i
        }
        set order = append(order, active[(shift + index) % n])
        set i = i + 1
    }
    return order
}

fn app_block_measure(folder: Text, id: Int, sample: AppInvocation, prior: List<AppBlock>, limits: Limits) -> AppMeasurement {
    if len(prior) == 0 {
        return app_measure(folder, id, sample.values, sample.expected, limits)
    }
    timed = app_timed(folder, id, sample.values, limits)
    first = prior[0].row
    counts = [first.allocations, first.requested_bytes, first.heap_allocations, first.heap_requested_bytes]
    return AppMeasurement(timed.reason, timed.samples, counts, timed.peak)
}

fn app_round_measure(builds: AppBuilds, id: Int, sample: AppInvocation, checked: Int, run: AppRun, limits: Limits) -> AppRun {
    folder = builds.folder
    var peak = sample.peaks[id]
    if len(run.blocks) > 0 {
        repeat_run = app_execute(folder, id, "application", sample.values, limits)
        if repeat_run.status < 0 {
            return AppRun(run.equivalent, repeat_run.diagnostic_text, run.blocks)
        }
        if repeat_run != sample.expected {
            return AppRun(false, "Standalone result changed between rounds", run.blocks)
        }
        set peak = os_trial_peak()
    }
    if peak <= 0 or peak == 9223372036854775807 {
        return AppRun(run.equivalent, "Peak memory unavailable", run.blocks)
    }
    result = app_block_measure(folder, id, sample, run.blocks, limits)
    row = app_result(folder, id, run.equivalent, checked, result, peak, 0, builds.images[id])
    if row.reason != "" {
        return AppRun(run.equivalent, row.reason, run.blocks)
    }
    return AppRun(run.equivalent, "", append(run.blocks, AppBlock(row, result.peak)))
}

fn app_precedes(a: TuCandidate, b: TuCandidate, memory: Bool) -> Bool {
    if memory {
        return a.peak_bytes < b.peak_bytes
    }
    return exp_faster(a, b)
}

fn app_median_row(blocks: List<AppBlock>, selected: Int) -> TuCandidate {
    row = blocks[selected].row
    peak = blocks[app_representative(blocks, true)].row.peak_bytes
    if row.peak_bytes == peak {
        return row
    }
    return TuCandidate(row.backend, row.arena, row.equivalent, row.reason, row.checked, row.pooled, row.mean_ns, row.p50_ns, row.p95_ns, row.p99_ns, row.batch_stats, row.max_ns, row.total_ns, row.paths_per_second, row.steps_per_call, row.steps_per_second, row.median_paths_per_second, row.median_steps_per_second, peak, row.executable_bytes, row.image, row.samples, row.batch_size, row.allocations, row.requested_bytes, row.heap_allocations, row.heap_requested_bytes)
}

fn app_representative(blocks: List<AppBlock>, memory: Bool) -> Int {
    var sorted: List<Int> = []
    var i = 0
    while i < len(blocks) {
        set sorted = append(sorted, i)
        var j = i
        while j > 0 and app_precedes(blocks[i].row, blocks[sorted[j - 1]].row, memory) {
            set sorted = put(sorted, j, sorted[j - 1])
            set j = j - 1
        }
        set sorted = put(sorted, j, i)
        set i = i + 1
    }
    return sorted[len(sorted) / 2]
}
