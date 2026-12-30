type Route = 0..4

state delivered = false
state time = 0
state energy = 0
state wear = 0

step deliver(route: Route) {
    next delivered = true
    next time = [2, 5, 8, 7, 1][route]
    next energy = [48, 12, 4, 20, 1][route]
    next wear = [6, 4, 3, 5, 9][route]
}

optimize dispatch {
    depth = 1
    event deliver when not delivered
    goal = delivered
    require wear <= 6
    minimize time
    minimize energy
}
