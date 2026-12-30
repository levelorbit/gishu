state grid = [[1, 2], [3, 4]]
saved = grid
corner := grid[0][0]

step paint(value: Int) {
    row = put(grid[0], 0, value)
    next grid = put(grid, 0, row)
}

scenario independent {
    do paint(9)
    expect saved[0][0] == 1
    expect corner == 9
}
