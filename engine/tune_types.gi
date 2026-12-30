record AppImage {
    code: Int,
    constants: Int
}

record TuCandidate {
    backend: Text,
    arena: Bool,
    equivalent: Bool,
    reason: Text,
    checked: Int,
    pooled: Int,
    mean_ns: Int,
    p50_ns: Int,
    p95_ns: Int,
    p99_ns: Int,
    batch_stats: GsStats,
    max_ns: Int,
    total_ns: Int,
    paths_per_second: Int,
    steps_per_call: Int,
    steps_per_second: Int,
    median_paths_per_second: Int,
    median_steps_per_second: Int,
    peak_bytes: Int,
    executable_bytes: Int,
    image: AppImage,
    samples: List<Int>,
    batch_size: Int,
    allocations: Int,
    requested_bytes: Int,
    heap_allocations: Int,
    heap_requested_bytes: Int
}

record TuReport {
    name: Text,
    inputs: List<Int>,
    total: Text,
    checked: Int,
    complete: Bool,
    attempts: Int,
    failure: Issue,
    candidates: List<TuCandidate>,
    stopped_by: Text
}

record TuObserved {
    initial: Frame,
    path: Path
}

record TuWorkload {
    name: Text,
    inputs: List<Int>,
    attempts: Int,
    failure: Issue
}

record TuCheck {
    checked: Int,
    stop: Text,
    reasons: List<Text>,
    counts: List<Int>
}

record TuSamples {
    raw: List<Int>,
    pooled: Int,
    peak: Int,
    reason: Text,
    allocations: Int,
    requested_bytes: Int,
    heap_allocations: Int,
    heap_requested_bytes: Int
}

fn tu_backend(i: Int) -> Text {
    if i < 2 {
        return "interpreter"
    }
    return "bytecode"
}

fn tu_arena(i: Int) -> Bool {
    return i % 2 == 1
}
