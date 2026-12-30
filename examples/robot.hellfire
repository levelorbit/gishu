type Speed = 0..2

state turns = 0
state finished = false
state time = 0
state energy = 0
state mechanical_wear = 0

step queue_turn(move: Move) {
    next cube = turn(cube, move)
    next turns = turns + 1
}

step run_motor(speed: Speed) {
    next time = turns * [5, 3, 2][speed]
    next energy = turns * [2, 3, 7][speed]
    next mechanical_wear = turns * [1, 2, 5][speed]
    next finished = true
}

optimize cube {
    depth = 8
    futures = 500000
    event queue_turn when not solved
    event run_motor when solved and not finished
    goal = solved and finished
    minimize time
    minimize energy
    minimize mechanical_wear
}
