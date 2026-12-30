state charge = 100
initial = charge
usable := charge - 10

invariant reserve = usable >= 0

step draw(units: Int) {
    if units >= 0 and units <= usable {
        next charge = charge - units
        emit "accepted"
    } else {
        emit "declined"
    }
}

scenario two_draws {
    choose first in 0..99
    choose second in 0..99
    do draw(first)
    do draw(second)
    expect initial == 100
}

scenario exact_limit {
    do draw(40)
    do draw(50)
    expect charge == 10
    expect usable == 0
    expect initial == 100
}

scenario declined_requests {
    choose request in 51..99
    do draw(40)
    before = charge
    do draw(request)
    expect charge == before
    expect usable == 50
}
