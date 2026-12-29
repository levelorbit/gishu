state left = 1
state right = 2

step swap() {
    next left = right
    next right = left
    emit left
}
