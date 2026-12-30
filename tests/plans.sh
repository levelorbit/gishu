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

printf 'scenario demo { expect true }\n' >"$sandbox/scenario.hellfire"
reject 'ReferenceFeature  The native planner does not accept scenarios.' ./hellfire solve "$sandbox/scenario.hellfire" --show-source

puzzle=examples/cube.hellfire
moves='rotate(5) → rotate(2) → rotate(1) → rotate(4) → rotate(0) → rotate(3) → rotate(1)'
search_result 0 "$moves" "$puzzle" --plan solve --algorithm bfs --prove
grep -q 'Optimal within the stated bounds and model.' "$sandbox/solution" || failed "Missing shortest proof"
./hellfire build "$puzzle" --plan solve -o "$sandbox/standalone" >/dev/null
"$sandbox/standalone" >"$sandbox/standalone-output"
cmp "$sandbox/solution" "$sandbox/standalone-output" || failed "Standalone answer differs"
passed
./hellfire solve "$puzzle" --show-source >"$sandbox/search.hellfire"
./hellfire check "$sandbox/search.hellfire" >/dev/null
passed
search_result 1 'UNREACHABLE   solve   BFS   depth 6' "$puzzle" --depth 6
search_result 3 'step limit' "$puzzle" --max-steps 10
search_result 3 '0 attempts' "$puzzle" --max-steps 0
search_result 3 'futures limit' "$puzzle" --futures 1
reject UnknownPlan ./hellfire solve "$puzzle" --plan missing
reject InvalidLimit ./hellfire solve "$puzzle" --depth 0
reject InvalidLimit ./hellfire build "$puzzle" --plan solve --depth 0 -o "$sandbox/rejected-plan"
reject InvalidLimit ./hellfire build "$puzzle" --plan solve --depth -1 -o "$sandbox/rejected-plan"
reject InvalidLimit ./hellfire build "$puzzle" --plan solve --futures -1 -o "$sandbox/rejected-plan"
reject InvalidLimit ./hellfire build "$puzzle" --plan solve --max-steps -1 -o "$sandbox/rejected-plan"
reject 'Choose bfs' ./hellfire build "$puzzle" --plan solve --algorithm greedy -o "$sandbox/rejected-plan"
reject 'Duplicate --plan' ./hellfire build "$puzzle" --plan missing --plan solve -o "$sandbox/rejected-plan"
reject 'Remove --show-source' ./hellfire solve "$puzzle" --show-source --prove
reject 'Remove --entry' ./hellfire solve "$puzzle" --show-source --entry other
[ ! -e "$sandbox/rejected-plan" ] || failed "Wrote an executable for an invalid search"
search_result 0 "$moves" "$puzzle" --algorithm astar --prove
grep -Fq 'Optimal within the stated bounds and model.' "$sandbox/solution" || failed "Missing A* proof"
search_result 0 "$moves" "$puzzle" --algorithm idastar --prove
grep -Fq 'Optimal within the stated bounds and model.' "$sandbox/solution" || failed "Missing IDA* proof"
reject 'Choose bfs, astar or idastar' ./hellfire solve "$puzzle" --algorithm other

model="$sandbox/model.hellfire"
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
search_result 0 'score -11' "$model" --plan smallest
search_result 0 'score -5' "$model" --plan biggest
search_result 3 'Best observed' "$model" --plan smallest --max-steps 2 --prove
search_result 1 'UNREACHABLE' "$model" --plan impossible
search_result 0 'Witness   tick 0' "$model" --plan initial
search_result 0 'Witness   tick 0' "$model" --plan initial --max-steps 0
search_result 1 '1 blocked' "$model" --plan blocked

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
search_result 3 'sampled input domain' "$model"
printf '%s\n' 'type Size = 0..5 state n = 0 step jump(i: Size){next n = i} simulate reach {event jump(0..6) goal = n == 4}' >"$model"
reject InvalidRange ./hellfire solve "$model"
printf '%s\n' 'state n = 0 step jump(){next n = n + 1} simulate reach {event jump goal = n}' >"$model"
reject TypeMismatch ./hellfire solve "$model"
