fn handshakes(guests: Int) -> Int {
    var pairs = 0
    var seated = 1
    while seated < guests {
        set pairs = pairs + seated
        set seated = seated + 1
    }
    return pairs
}

optimize gathering {
    target = 10000x
    preserve behavior
}

optimize smaller {
    minimize memory
    require memory <= baseline_memory / 2
    preserve behavior
}
