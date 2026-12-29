search_result() {
    expected=$1
    match=$2
    shift 2
    status=0
    ./hellfire solve "$@" >"$sandbox/solution" || status=$?
    if [ "$status" -ne "$expected" ] || ! grep -Fq "$match" "$sandbox/solution"; then
        cat "$sandbox/solution" >&2
        failed "Expected status $expected and '$match' for $*"
    fi
    passed
}

puzzle=examples/cube.gi
moves='rotate(5) → rotate(2) → rotate(1) → rotate(4) → rotate(0) → rotate(3) → rotate(1)'
search_result 0 "$moves" "$puzzle" --plan solve --algorithm bfs --prove
grep -q 'shortest path' "$sandbox/solution" || failed "Missing shortest proof"
./hellfire build "$puzzle" --plan solve -o "$sandbox/standalone" >/dev/null
"$sandbox/standalone" >"$sandbox/standalone-output"
cmp "$sandbox/solution" "$sandbox/standalone-output" || failed "Standalone answer differs"
passed
./hellfire solve "$puzzle" --show-source >"$sandbox/search.gi"
./hellfire check "$sandbox/search.gi" >/dev/null
passed
search_result 1 'no solution within depth 6' "$puzzle" --depth 6
search_result 3 'step limit' "$puzzle" --max-steps 10
search_result 3 'Attempts   0' "$puzzle" --max-steps 0
search_result 3 'futures limit' "$puzzle" --futures 1
reject MissingGoal ./hellfire solve "$puzzle" --plan missing
reject InvalidLimit ./hellfire solve "$puzzle" --depth 0
reject 'Native search uses bfs' ./hellfire solve "$puzzle" --algorithm astar

model="$sandbox/model.gi"
cat >"$model" <<'GI'
type Shift = -2..2
state amount = 0
invariant small = amount >= -3 and amount <= 3

step plus(change: Shift) {
    next amount = amount + change
}

simulate smallest {
    depth = 3
    event plus
    goal = amount != 0
    minimize = amount - 8
}

simulate biggest {
    depth = 3
    event plus
    goal = amount != 0
    maximize = amount - 8
}

simulate impossible {
    depth = 4
    event plus
    goal = amount > 3
    minimize = steps
}

simulate initial {
    event plus
    goal = amount == 0
}

simulate blocked {
    event plus when false
    goal = amount != 0
}
GI
search_result 0 'Score   -11' "$model" --plan smallest
search_result 0 'Score   -5' "$model" --plan biggest
search_result 3 'Best observed' "$model" --plan smallest --max-steps 2
search_result 1 'UNREACHABLE' "$model" --plan impossible
search_result 0 'Steps   0' "$model" --plan initial
search_result 0 'Steps   0' "$model" --plan initial --max-steps 0
search_result 1 'blocked   1' "$model" --plan blocked

cat >"$model" <<'GI'
state left = 2
state right = 5
saved = left
flipped := left == 5 and right == 2
danger := 1 / 0
invariant total = left + right == 7

step swap_now(enabled: Bool) {
    if enabled {
        next left = right
        next right = left
        emit left
    }
}

simulate swap {
    depth = 1
    event swap_now when saved == left
    goal = flipped and saved == 2
    minimize = steps
}
GI
search_result 0 'swap_now(true)' "$model"

cat >"$model" <<'GI'
state value = 0
step set_value(x: Int, y: Int) {
    local = x * 10
    next value = local + y
}
simulate digits {
    event set_value(0..2, 1..4)
    goal = value == 23
}
GI
search_result 0 'set_value(2, 3)' "$model"
printf '%s\n' 'state n = 0 step jump(i: Int){next n = i} simulate reach {event jump goal = n == 4}' >"$model"
reject OpenDomain ./hellfire solve "$model"
printf '%s\n' 'type Size = 0..5 state n = 0 step jump(i: Size){next n = i} simulate reach {event jump(0..6) goal = n == 4}' >"$model"
reject ArgumentOutOfRange ./hellfire solve "$model"
printf '%s\n' 'state n = 0 step jump(){next n = n + 1} simulate reach {event jump goal = n}' >"$model"
reject TypeMismatch ./hellfire solve "$model"
