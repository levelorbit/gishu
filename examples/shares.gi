fn share(total: Int, people: Int) -> Int {
    return total / people
}

scenario equal_shares {
    expect share(12, 3) == 4
    expect share(13, 3) == 4
}
