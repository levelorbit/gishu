state charge = 100
initial = charge
usable := charge - 10

invariant reserve = usable >= 0

step draw(units: Int) {
    next charge = charge - units
}

scenario two_draws {
    choose first in 0..99
    choose second in 0..99
    do draw(first)
    do draw(second)
    expect initial == 100
}

simulate requests {
    depth = 2
    futures = 10000
    event draw(0..99)
}
