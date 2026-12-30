fn tu_metric(ready: Bool, value: Int) -> Text {
    if ready {
        return text(value)
    }
    return "null"
}

fn tu_clock_fields(candidate: TuCandidate) -> Text {
    n = len(candidate.samples)
    ready = n == 1000 and candidate.total_ns > 0 and candidate.batch_size > 0
    steps = ready and (candidate.backend == "interpreter" or candidate.backend == "bytecode" or candidate.backend == "specialized")
    var out = ",\"batch_size\":" + text(candidate.batch_size) + ",\"samples\":" + text(n) + ",\"total_ns\":" + tu_metric(n > 0, candidate.total_ns) + ",\"mean_ns\":" + tu_metric(ready, candidate.mean_ns)
    set out = out + ",\"p50_ns\":" + tu_metric(ready, candidate.p50_ns) + ",\"p95_ns\":" + tu_metric(ready, candidate.p95_ns) + ",\"p99_ns\":" + tu_metric(ready, candidate.p99_ns) + ",\"batch_p99_ns\":" + tu_metric(ready, candidate.batch_stats.p99) + ",\"max_ns\":" + tu_metric(ready, candidate.max_ns)
    set out = out + ",\"paths_per_second\":" + tu_metric(ready, candidate.paths_per_second) + ",\"steps_per_call\":" + tu_metric(steps, candidate.steps_per_call) + ",\"steps_per_second\":" + tu_metric(steps, candidate.steps_per_second)
    return out + ",\"median_paths_per_second\":" + tu_metric(ready, candidate.median_paths_per_second) + ",\"median_steps_per_second\":" + tu_metric(steps, candidate.median_steps_per_second)
}

fn tu_candidate_json(candidate: TuCandidate, complete: Bool) -> Text {
    peak = candidate.peak_bytes > 0 and candidate.peak_bytes != 9223372036854775807
    size = candidate.executable_bytes > 0
    eligible = complete and tu_eligible(candidate)
    counted = tu_counted(candidate.allocations, candidate.requested_bytes, candidate.heap_allocations, candidate.heap_requested_bytes)
    var observations = 0
    if counted {
        set observations = 1
    }
    var out = "{\"backend\":" + j_quote(candidate.backend) + ",\"arena\":" + text(candidate.arena)
    set out = out + ",\"equivalent\":" + text(candidate.equivalent) + ",\"eligible\":" + text(eligible) + ",\"reason\":" + gs_optional(candidate.reason)
    set out = out + ",\"checked\":" + text(candidate.checked) + ",\"pooled\":" + text(candidate.pooled)
    set out = out + tu_clock_fields(candidate)
    set out = out + ",\"peak_process_bytes\":" + tu_metric(peak, candidate.peak_bytes) + ",\"executable_bytes\":" + tu_metric(size, candidate.executable_bytes)
    set out = out + ",\"allocation_samples\":" + text(observations)
    set out = out + ",\"allocations\":" + tu_metric(counted, candidate.allocations) + ",\"requested_bytes\":" + tu_metric(counted, candidate.requested_bytes)
    set out = out + ",\"heap_allocations\":" + tu_metric(counted, candidate.heap_allocations) + ",\"heap_requested_bytes\":" + tu_metric(counted, candidate.heap_requested_bytes)
    return out + ",\"raw_ns\":" + gs_ints(candidate.samples) + "}"
}
