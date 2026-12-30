state a = 2
b = a
c := a * 2
d = c

step advance() {
    next a = a + 1
}

scenario bindings {
    do advance()
    do advance()
    expect a == 4
    expect b == 2
    expect c == 8
    expect d == 4
}
