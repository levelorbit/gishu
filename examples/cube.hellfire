type Move = 0..5

solved_cube = [0, 3, 6, 9, 12, 15, 18]
scrambled_cube = [4, 14, 1, 16, 6, 20, 11]

source_slot = [
    [4, 1, 2, 0, 6, 5, 3],
    [3, 1, 2, 6, 0, 5, 4],
    [3, 0, 1, 2, 4, 5, 6],
    [1, 2, 3, 0, 4, 5, 6],
    [1, 5, 2, 3, 0, 4, 6],
    [4, 0, 2, 3, 5, 1, 6]
]

twist = [
    [2, 0, 0, 1, 1, 0, 2],
    [0, 0, 0, 0, 0, 0, 0],
    [1, 2, 0, 0, 2, 1, 0]
]

fn place(before: List<Int>, move: Int, slot: Int) -> Int {
    piece = before[source_slot[move][slot]]
    return piece / 3 * 3 + (piece + twist[move / 2][slot]) % 3
}

fn turn(before: List<Int>, move: Int) -> List<Int> {
    return [
        place(before, move, 0), place(before, move, 1),
        place(before, move, 2), place(before, move, 3),
        place(before, move, 4), place(before, move, 5),
        place(before, move, 6)
    ]
}

state cube = scrambled_cube
solved := cube == solved_cube

step rotate(move: Move) {
    next cube = turn(cube, move)
}

simulate solve {
    depth = 7
    futures = 100000
    event rotate
    goal = solved
    minimize = steps
}
