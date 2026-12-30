failure="$sandbox/calc.gtrace"
expect_status 1 DivideByZero ./hellfire probe --std examples/calculator.hellfire main --arg 'expression=6 / 0' --save-failure "$failure" --json
json_value verification.backend native
json_value verification.failed 1
expect_status 0 '"match":true' ./hellfire replay "$failure" --json
json_value arguments.0 '6 / 0'
json_value kind native_call
expect_status 0 DivideByZero ./hellfire replay --std "$failure" --source examples/calculator.hellfire --json
expect_status 2 ProgramMismatch ./hellfire replay "$failure" --source examples/calculator.hellfire --json
expect_status 2 UnsupportedHistory ./hellfire replay "$failure" --at 0 --json
expect_status 2 UnsupportedHistory ./hellfire shrink "$failure" --json
expect_status 0 '"name":"split"' ./hellfire trace "$failure" main --json
sed 's/DivideByZero/Bounds/' "$failure" >"$sandbox/changed.gtrace"
expect_status 2 ReplayMismatch ./hellfire replay "$sandbox/changed.gtrace" --json
sed 's/"arguments":\["6 \/ 0"\]/"arguments":[17]/' "$failure" >"$sandbox/wrong-type.gtrace"
expect_status 2 InvalidTrace ./hellfire replay "$sandbox/wrong-type.gtrace" --json

cat >"$sandbox/tier.hellfire" <<'GI'
fn tier(value: Int) -> Int {
    if value < -1 {
        fail("Too low")
    }
    if value > 2 {
        fail("Too high")
    }
    return 40 / value
}
GI
expect_status 1 DivideByZero ./hellfire probe "$sandbox/tier.hellfire" tier --arg value=-3..6 --save-failure "$sandbox/tier.gtrace" --json
json_value verification.covered 10
json_value verification.failed 7
json_value failures_by_range.0.low -3
json_value failures_by_range.0.high -2
json_value failures_by_range.1.low 0
json_value failures_by_range.2.low 3
json_value failures_by_range.2.high 6
expect_status 0 'Too low' ./hellfire replay "$sandbox/tier.gtrace" --json
expect_status 3 INCOMPLETE ./hellfire probe "$sandbox/tier.hellfire" tier --arg value=1..4 --max-paths 2 --json
json_value verification.covered 2
expect_status 1 '"covered":4' ./hellfire probe "$sandbox/tier.hellfire" tier --arg value=-100..100 --sample 4 --json
json_value verification.complete false
expect_status 0 '"complete":true' ./hellfire probe "$sandbox/tier.hellfire" tier --arg value=1..2 --json
cat >"$sandbox/limits.hellfire" <<'GI'
fn iterate(count: Int) -> Int {
    var pending = count
    var cursor = 17
    while pending > 0 {
        set cursor = (cursor * 33 + pending) % 1000000007
        set pending = pending - 1
    }
    return cursor
}

fn main(count: Int) -> Int {
    var history: List<Int> = []
    var cursor = 17
    var step_number = 0
    while step_number < count {
        set cursor = (cursor * 33 + step_number) % 1000000007
        set history = append(history, cursor)
        set step_number = step_number + 1
    }
    return history[cursor % count]
}
GI
expect_status 3 timeout ./hellfire probe "$sandbox/limits.hellfire" iterate --arg count=4000000000 --timeout 5ms --json
json_value verification.failed 0
expect_status 3 '"stopped_by":"memory limit"' ./hellfire probe "$sandbox/limits.hellfire" main --arg count=4000000 --max-memory 24 --json
json_value verification.covered 0
json_value verification.failed 0
expect_status 3 '"stopped_by":"memory limit"' ./hellfire optimize "$sandbox/limits.hellfire" --arg count=4000000 --max-memory 24 --json
json_value paths_tested 0
json_value regressions_observed 0
json_value candidates.0.samples 0
expect_status 0 '"complete":true' ./hellfire probe "$sandbox/limits.hellfire" main --arg count=40000 --max-memory 24 --json
expect_status 1 AllocationPossible ./hellfire check "$sandbox/limits.hellfire" --no-alloc main --json
expect_status 2 Arguments ./hellfire probe "$sandbox/tier.hellfire" tier --arg 'wrong' --json

./hellfire emit examples/totals.hellfire --variant stream --show-source >"$sandbox/stream.hellfire"
./hellfire check "$sandbox/stream.hellfire" >/dev/null
equal 19800000 ./hellfire call "$sandbox/stream.hellfire" total 400000
./hellfire build examples/totals.hellfire --entry total --variant stream -o "$sandbox/stream"
equal 0 "$sandbox/stream" -5
equal 19800000 "$sandbox/stream" 400000
if nm -u "$sandbox/stream" | grep -Eq 'alloc|free'; then failed "Stream variant carried a heap dependency"; fi
passed
printf 'PASS     Native probe intervals, bounded execution, trace identity, drift and heap-free streaming\n'
