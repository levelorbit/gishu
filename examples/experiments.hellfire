optimize simulation {
    target = 10000x
    preserve behavior
}

optimize storage {
    minimize heap_allocations
    minimize requested_bytes
    maximize throughput
    require latency < 10ms
    require memory < 64mb
    preserve behavior
}
