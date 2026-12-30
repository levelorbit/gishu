state alice = 1
state escrow = 0
state bob = 0
state online = true
state pending = false

invariant conservation = alice + escrow + bob == 1

step offer() {
    next alice = 0
    next escrow = 1
    next pending = true
}

step accept() {
    next escrow = 0
    next bob = 1
}

step disconnect() {
    next online = false
}

step reconnect() {
    next online = true
}

step timeout() {
    next pending = false
    if escrow == 1 {
        next alice = 1
        next escrow = 0
    }
}

simulate trade {
    depth = 4
    futures = 10000
    event offer when online and alice == 1
    event accept when online and escrow == 1
    event disconnect when online
    event reconnect when not online
    event timeout when pending and not online
}
