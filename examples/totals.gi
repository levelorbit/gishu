fn total(count: Int) -> Int {
    var amounts: List<Int> = []
    var item = 0
    while item < count {
        set amounts = append(amounts, item % 100)
        set item = item + 1
    }
    var result = 0
    var index = 0
    while index < len(amounts) {
        set result = result + amounts[index]
        set index = index + 1
    }
    return result
}

optimize compact {
    minimize memory
    maximize throughput
    require memory <= baseline_memory / 2
    preserve behavior
}
