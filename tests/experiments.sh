json_value() {
    equal "$2" /usr/bin/plutil -extract "$1" raw -o - "$sandbox/report.json"
}

expect_status 0 '"frontier_size":3' ./hellfire optimize examples/routes.hellfire --prove --save-witnesses "$sandbox/frontier" --json
json_value frontier.0.score.0 2
json_value frontier.1.score.1 12
json_value frontier.2.score.0 8
json_value proven true
expect_status 0 '"match":true' ./hellfire replay "$sandbox/frontier/witness-2.gtrace" --source examples/routes.hellfire --json
expect_status 3 '"proven":false' ./hellfire optimize examples/routes.hellfire --max-steps 2 --prove --json
single="$sandbox/one turn.hellfire"
sed 's/^scrambled_cube = .*/scrambled_cube = [14, 3, 6, 1, 19, 15, 11]/' examples/cube.hellfire >"$single"
equal 'PASS  examples/robot.hellfire  20 declarations   0 scenarios   2 plans' ./hellfire check --with examples/cube.hellfire examples/robot.hellfire
expect_status 0 '"plans":["cube","solve"]' ./hellfire check --with examples/cube.hellfire examples/robot.hellfire --json
expect_status 0 '"frontier_size":3' ./hellfire optimize --with "$single" examples/robot.hellfire --plan cube --depth 2 --prove --json
json_value frontier.0.score.0 5
json_value frontier.1.score.1 3
json_value frontier.2.score.2 5
json_value proven true
./hellfire build --with "$single" examples/robot.hellfire --plan cube --depth 2 --prove -o "$sandbox/robot"
"$sandbox/robot" --json >"$sandbox/robot.json"
cmp "$sandbox/robot.json" "$sandbox/report.json" || failed "Robot search changed after packaging"
passed
expect_status 0 '"frontier_size":3' "$sandbox/robot" --save-witnesses "$sandbox/motor speeds" --json
expect_status 0 '"match":true' ./hellfire replay "$sandbox/motor speeds/witness-3.gtrace" --source examples/robot.hellfire --with "$single" --json
expect_status 2 ProgramMismatch ./hellfire replay "$sandbox/motor speeds/witness-3.gtrace" --source examples/robot.hellfire --with examples/cube.hellfire --json
expect_status 2 InvalidUnit ./hellfire check - --json <<'GI'
optimize wrong { minimize memory require memory < 1ms preserve behavior }
GI
expect_status 2 InvalidMetric ./hellfire check - --json <<'GI'
fn main() -> Int { return 1 }
optimize wrong { maximize steps_per_second preserve behavior }
GI

model="$sandbox/measure.hellfire"
cat examples/guarded.hellfire >"$model"
printf '\n%s\n' 'optimize simulation { target = 1000000000x preserve = behavior }' >>"$model"
samples="$sandbox/measurements.json"
expect_status 3 INCOMPLETE ./hellfire optimize "$model" --scenario two_draws --inputs 40,51 --cases 20 --samples "$samples" --json
cmp "$sandbox/report.json" "$samples" || failed "The saved measurements differ from the displayed results"
passed
json_value parameters.0.name first
json_value parameters.1.high 99
json_value stopped_by 'case limit'
json_value candidates.0.eligible false
json_value candidates.0.feasible false
grep -Fq '"target_met":null' "$samples" && grep -Fq '"fastest":null' "$samples" && grep -Fq '"frontier":[]' "$samples" || failed "Selected a strategy after partial scenario coverage"
passed
json_value compiler "Hellfire $(./hellfire --version | awk '{ print $2 }')"
json_value paths_tested 20
status=0
./hellfire optimize "$model" --scenario exact_limit >"$sandbox/ambition" || status=$?
[ "$status" = 3 ] && grep -Fq TARGET_UNMET "$sandbox/ambition" && grep -Fq 'To reach 1,000,000,000× on this input' "$sandbox/ambition" || failed "Missing speedup shortfall"
passed
status=0
./hellfire optimize examples/handshakes.hellfire --plan smaller --arg guests=5 >"$sandbox/memory-gap" || status=$?
[ "$status" = 1 ] && grep -Fq 'Half the baseline is ' "$sandbox/memory-gap" && grep -Fq 'None of the tested versions met every requirement.' "$sandbox/memory-gap" || failed "Missing memory shortfall"
passed
json_value total_paths 10000
json_value complete false
large_text=$(printf '%0500d' 1)
printf 'fn echo(s: Text) -> Text {return s}\n' >"$sandbox/echo.hellfire"
./hellfire optimize "$sandbox/echo.hellfire" --entry echo --arg "s=$large_text" --samples "$sandbox/long.json" >"$sandbox/text-preview"
grep -Fq 'echo [s = <500 bytes>]' "$sandbox/text-preview" || failed "Missing long argument size"
if grep -Fq "$large_text" "$sandbox/text-preview"; then failed "The whole input was printed"; fi
passed
equal "$large_text" /usr/bin/plutil -extract inputs.0 raw -o - "$sandbox/long.json"
json_value proven false
json_value regressions_observed 0
for id in 0 1 2 3; do
    json_value candidates.$id.checked 20
    json_value candidates.$id.samples 1000
    json_value candidates.$id.batch_size 1
done
expect_status 2 FileError ./hellfire optimize "$model" --scenario exact_limit --samples "$samples" --json
equal 20 /usr/bin/plutil -extract paths_tested raw -o - "$samples"
expect_status 3 '"stopped_by":"memory limit"' ./hellfire optimize "$model" --scenario exact_limit --max-memory 0 --json
expect_status 3 INCOMPLETE ./hellfire optimize "$model" --scenario exact_limit --timeout 0ms --json
json_value candidates.0.samples 0
expect_status 2 InvalidLimit ./hellfire optimize "$model" --scenario exact_limit --cases 0 --json

poly="$sandbox/polynomial.hellfire"
cat >"$poly" <<'GI'
fn square(a: Int) -> Int {
    return a * a
}

fn main(x: Int) -> Int {
    return square(x) + 2 * x + 3
}

optimize app {
    minimize binary_size
    minimize memory
    maximize throughput
    require latency < 10ms
    require memory < 64mb
    preserve behavior
}
GI
printf '%s\n' 'fn main(y: Int) -> Int { return (y + 1) * (y + 1) + 2 }' >"$sandbox/same.hellfire"
printf '%s\n' 'fn main(y: Int) -> Int { return y * y + 3 * y + 3 }' >"$sandbox/wrong.hellfire"
expect_status 0 MEASURED ./hellfire --json optimize "$poly" --arg x=0..8 --candidate "$sandbox/same.hellfire" --candidate "$sandbox/wrong.hellfire"
json_value regressions_observed 1
json_value paths_tested 9
json_value proven false
json_value complete true
json_value parameters.0.high 8
json_value candidates.0.samples 1000
json_value candidates.1.name inline
json_value candidates.2.samples 1000
json_value candidates.3.checked 2
json_value candidates.3.counterexample.inputs.0 4
json_value candidates.3.counterexample.expected.result 27
json_value candidates.3.counterexample.actual.result 31
json_value candidates.3.on_frontier false
json_value candidates.3.samples 0
printf '%s\n' '[[2],[3]]' >"$sandbox/rounds.json"
expect_status 0 MEASURED ./hellfire optimize "$poly" --candidate "$sandbox/same.hellfire" --candidate "$poly" --candidate "$sandbox/wrong.hellfire" --rounds 3 --workloads "$sandbox/rounds.json" --samples "$sandbox/rounds-data.json" --json
cmp "$sandbox/report.json" "$sandbox/rounds-data.json" || failed "Lost timing rounds from the saved evidence"
json_value workloads.0.requested_rounds 3
json_value workloads.0.behavior_complete true
json_value workloads.0.candidates.0.allocation_samples 1
json_value workloads.0.candidates.3.duplicate_of 0
json_value workloads.0.candidates.4.counterexample.inputs.0 2
json_value workloads.0.candidates.4.samples 0
json_value workloads.1.candidates.2.rounds.2.samples 1000
grep -Fq '"round_order":[[0,1,2],[2,1,0],[1,2,0]]' "$sandbox/report.json" || failed "Expected reversal and rotation, omitting duplicate and rejected programs"
grep -Fq '"round_order":[[1,2,0],[0,2,1],[2,0,1]]' "$sandbox/report.json" || failed "Expected an independent first candidate on the next workload"
grep -Fq '"representative_round":null,"rounds":[]' "$sandbox/report.json" || failed "Missing unmeasured round evidence"
passed
round_path=workloads.0.candidates.0
round_value() {
    /usr/bin/plutil -extract "$round_path.$1" raw -o - "$sandbox/report.json"
}
representative=$(round_value representative_round)
elapsed=$(round_value total_ns)
batch=$(round_value batch_size)
json_value "$round_path.rounds.$representative.total_ns" "$elapsed"
json_value "$round_path.rounds.$representative.batch_size" "$batch"
/usr/bin/plutil -extract "$round_path.raw_ns" json -o "$sandbox/selected.json" "$sandbox/report.json"
/usr/bin/plutil -extract "$round_path.rounds.$representative.raw_ns" json -o "$sandbox/block.json" "$sandbox/report.json"
cmp "$sandbox/selected.json" "$sandbox/block.json" || failed "Representative observations came from a different round"
below=0
above=0
for round in 0 1 2; do
    duration=$(round_value "rounds.$round.total_ns")
    width=$(round_value "rounds.$round.batch_size")
    if [ "$((duration * batch))" -lt "$((elapsed * width))" ]; then below=$((below + 1)); fi
    if [ "$((duration * batch))" -gt "$((elapsed * width))" ]; then above=$((above + 1)); fi
done
[ "$below" -le 1 ] && [ "$above" -le 1 ] || failed "Expected the median of normalized round means"
passed
expect_status 0 MEASURED ./hellfire optimize examples/add.hellfire --inputs 1,2 --rounds 1 --json
json_value candidates.0.samples 1000
expect_status 3 INCOMPLETE ./hellfire optimize examples/add.hellfire --inputs 1,2 --rounds 9 --timeout 0ms --save-builds "$sandbox/aborted-rounds" --json
json_value stopped_by timeout
json_value requested_rounds 9
json_value complete false
grep -Fq '"fastest":null' "$sandbox/report.json" && grep -Fq '"builds":[]' "$sandbox/report.json" || failed "Accepted a partially timed build"
passed
for rounds in 0 2 11; do
    expect_status 2 InvalidLimit ./hellfire optimize examples/add.hellfire --inputs 1,2 --rounds "$rounds" --json
done
expect_status 2 Arguments ./hellfire optimize examples/add.hellfire --inputs 1,2 --rounds -1 --json
expect_status 2 Arguments ./hellfire compare "$poly" "$poly" --inputs 1 --rounds 3 --json
expect_status 2 Arguments ./hellfire optimize examples/routes.hellfire --rounds 3 --json
expect_status 2 Arguments ./hellfire optimize "$model" --scenario exact_limit --rounds 3 --json
expect_status 2 Arguments ./hellfire optimize "$model" --scenario exact_limit --specialize --rounds 3 --json
expect_status 0 '"mode":"native"' ./hellfire report "$poly" --json
expect_status 0 '"mode":"native"' ./hellfire report --std examples/calculator.hellfire --json
expect_status 0 '"inputs":["6 * 7"]' ./hellfire optimize --std examples/calculator.hellfire --arg 'expression=6 * 7' --json
expect_status 3 INCOMPLETE ./hellfire optimize "$poly" --inputs 4 --timeout 0ms --json
json_value regressions_observed 0
json_value candidates.0.samples 0
expect_status 1 WorkloadFailed ./hellfire optimize "$poly" --arg x=9223372036854775807 --json
json_value candidates.0.samples 0
expect_status 2 MissingArgument ./hellfire optimize "$poly" --json
expect_status 2 InvalidRange ./hellfire optimize "$poly" --arg x=9..1 --json
expect_status 2 ConflictingInputs ./hellfire optimize "$poly" --arg x=2 --inputs 1 --json
expect_status 2 InvalidLimit ./hellfire optimize "$poly" --inputs 1 --cases 0 --json
expect_status 2 BareUnsupported ./hellfire check --std examples/calculator.hellfire --profile bare --json
expect_status 0 '"add":"Int"' ./hellfire check examples/add.hellfire --profile bare --json
expect_status 2 UnsupportedProfile ./hellfire optimize --profile native examples/routes.hellfire --json
expect_status 2 UnsupportedProfile ./hellfire optimize --profile simulate examples/handshakes.hellfire --plan gathering --arg guests=20 --json
expect_status 2 UnsupportedProfile ./hellfire call --profile native examples/add.hellfire add 2 3 --backend bytecode --json
expect_status 2 UnsupportedProfile ./hellfire call --profile bare examples/add.hellfire add 2 3 --backend bytecode --json
expect_status 2 UnsupportedProfile ./hellfire probe --profile native examples/shares.hellfire share --arg total=12 --arg people=2 --json
expect_status 0 '"result":5' ./hellfire call --profile simulate examples/add.hellfire add 2 3 --backend bytecode --json
expect_status 0 '"function":"add"' ./hellfire probe --profile native examples/add.hellfire add --arg a=1 --arg b=2 --json
exported="$sandbox/measured builds"
expect_status 0 MEASURED ./hellfire optimize examples/add.hellfire --arg a=1 --arg b=2 --candidate examples/add.hellfire --save-builds "$exported" --json
json_value candidates.1.duplicate_of 0
json_value candidates.1.samples 0
json_value candidates.1.checked 0
json_value candidates.1.on_frontier false
json_value fastest 0
json_value regressions_observed 0
json_value builds.0.id 0
json_value builds.0.file candidate-0
json_value builds.0.executable_id "sha256:$(shasum -a 256 "$exported/candidate-0" | cut -d ' ' -f 1)"
cmp "$sandbox/report.json" "$exported/report.json" || failed "Build manifest differs from the measured report"
[ ! -e "$exported/candidate-1" ] || failed "Duplicate executable was exported"
equal 42 "$exported/candidate-0" 20 22
expect_status 2 FileError ./hellfire optimize examples/add.hellfire --inputs 2,3 --save-builds "$exported" --json
equal 7 "$exported/candidate-0" 4 3
expect_status 2 Arguments ./hellfire optimize examples/routes.hellfire --save-builds "$sandbox/not-built" --json
expect_status 3 INCOMPLETE ./hellfire optimize examples/add.hellfire --inputs 1,2 --timeout 0ms --save-builds "$sandbox/partial" --json
[ -f "$sandbox/partial/report.json" ] && [ ! -e "$sandbox/partial/candidate-0" ] || failed "Exported a candidate without completed evidence"
passed
expect_status 3 INCOMPLETE ./hellfire optimize "$poly" --candidate "$sandbox/wrong.hellfire" --arg x=0..5 --inputs 0 --cases 1 --save-builds "$sandbox/sampled" --json
json_value complete false
json_value paths_tested 1
json_value total_paths 6
json_value stopped_by 'case limit'
json_value candidates.0.samples 1000
json_value candidates.0.eligible false
json_value candidates.0.on_frontier false
[ "$(/usr/bin/plutil -extract candidates.0.peak_process_bytes raw -o - "$sandbox/report.json")" -gt 0 ] || failed "Lost sampled memory data"
grep -Fq '"fastest":null' "$sandbox/report.json" && grep -Fq '"builds":[]' "$sandbox/report.json" || failed "Accepted a build from a sampled range"
cmp "$sandbox/report.json" "$sandbox/sampled/report.json" || failed "Lost the sampled build report"
[ ! -e "$sandbox/sampled/candidate-0" ] || failed "Exported an incompletely checked executable"
passed
reject 'Remove --entry' ./hellfire emit examples/totals.hellfire --variant stream --show-source nonexistent
expect_status 0 '"result":42' ./hellfire run --std examples/calculator.hellfire '6 * 7' --json
expect_status 0 '"plans":["app"]' ./hellfire check "$poly" --json
equal 123 ./hellfire run "$poly" --variant register 10
equal 123 ./hellfire run "$poly" --variant inline 10
./hellfire build "$poly" --variant inline -o "$sandbox/quadratic"
equal 123 "$sandbox/quadratic" 10
if nm "$sandbox/quadratic" | grep -Eq '_g_(gs_|ev_|os_|ex_|square)|_ga_|_gi_(arena|clock)'; then failed "Inline executable retained unused functions"; fi
passed
reject 'replace the encoder' ./hellfire build "$poly" -o build/hellfire-asm
reject 'replace the planner' ./hellfire build "$poly" -o build/hellfire-plan
reject 'Use --plan' ./hellfire build "$poly" --depth 3 -o "$sandbox/not-built"
reject 'Use --variant' ./hellfire build examples/routes.hellfire --plan dispatch --variant inline -o "$sandbox/not-built"

./hellfire emit examples/handshakes.hellfire --variant series --show-source >"$sandbox/series.hellfire"
./hellfire check "$sandbox/series.hellfire" >/dev/null
equal 4999950000 ./hellfire call "$sandbox/series.hellfire" handshakes 100000
./hellfire build examples/handshakes.hellfire --entry handshakes --variant series -o "$sandbox/handshakes"
equal 0 "$sandbox/handshakes" -9223372036854775808
equal 0 "$sandbox/handshakes" 1
equal 1 "$sandbox/handshakes" 2
equal 45 "$sandbox/handshakes" 10
equal 9223372034707292160 "$sandbox/handshakes" 4294967296
reject Overflow "$sandbox/handshakes" 4294967297
reject NoTransformation ./hellfire emit "$poly" --variant series --show-source
cat >"$sandbox/count.hellfire" <<'GI'
fn main(n: Int, amount: Int) -> Int {
    var count: Int = n
    var acc: Int = 0
    while count > 2 {
        set acc = acc - amount
        set count = count - 1
    }
    return acc
}
GI
./hellfire build "$sandbox/count.hellfire" --variant series -o "$sandbox/count"
equal -30 "$sandbox/count" 5 10
equal 0 "$sandbox/count" -9223372036854775808 10
equal -9223372036854775808 "$sandbox/count" 4 4611686018427387904
reject Overflow "$sandbox/count" 3 -9223372036854775808
./hellfire build examples/totals.hellfire --entry total --variant series -o "$sandbox/repeating"
equal 0 "$sandbox/repeating" -9223372036854775808
equal 4851 "$sandbox/repeating" 99
equal 4950 "$sandbox/repeating" 100
equal 4950 "$sandbox/repeating" 101
equal 4951 "$sandbox/repeating" 102
equal 19800000 "$sandbox/repeating" 400000
reject Overflow "$sandbox/repeating" 9223372036854775807
printf '%s\n' 'fn main(n:Int)->Int {var i=0 var sum=0 while i<n {set sum=sum-i%3 set i=i+1} return sum}' >"$sandbox/cycles.hellfire"
./hellfire build "$sandbox/cycles.hellfire" --variant series -o "$sandbox/negative"
equal -6 "$sandbox/negative" 7
equal -9223372036854775806 "$sandbox/negative" 9223372036854775807
expect_status 0 MEASURED ./hellfire optimize "$sandbox/count.hellfire" --arg n=-5..10 --arg amount=10 --json
json_value candidates.1.name series
json_value regressions_observed 0
json_value paths_tested 16
printf 'PASS     Native experiments, counterexamples, algorithm changes, hardware targets and replayable frontiers\n'

attached="$sandbox/attached.hellfire"
cat >"$attached" <<'GI'
optimize cube { depth=2 goal=solved minimize moves }
state cube=2
solved:=cube==0
step turn(){next cube=cube-1}
GI
expect_status 0 '"proven":true' ./hellfire optimize "$attached" --plan cube --prove --save-solution "$sandbox/cube.gtrace" --json
json_value witness.tick 2
expect_status 0 '"match":true' ./hellfire replay "$sandbox/cube.gtrace" --json
expect_status 0 '"kind":"state"' ./hellfire trace "$attached" cube --json
expect_status 0 '"kind":"plan"' ./hellfire trace "$attached" plan.cube --json
static_error DuplicateName 'state cube=2 simulate cube { depth=2 }'
static_error DuplicateName 'state cube=2 optimize cube {goal=cube==0} optimize cube {goal=cube==2}'
static_error DuplicateName 'optimize cube {goal=cube==0} state cube=2 state cube=3'
expect_status 0 '"workload":"process"' ./hellfire optimize - --json <<'GI'
fn process() -> Int { return 7 }
fn main() -> Int { return 3 }
optimize process { minimize heap_requested_bytes require allocations == 0 preserve behavior }
GI
json_value candidates.0.allocations 0
json_value candidates.0.heap_requested_bytes 0
expect_status 0 '"workload":"charge_once"' ./hellfire optimize - --json <<'GI'
scenario charge_once { expect true }
scenario twice { expect false }
optimize charge_once { maximize throughput preserve behavior }
GI
expect_status 3 INCOMPLETE ./hellfire optimize --with examples/experiments.hellfire examples/guarded.hellfire --plan storage --scenario two_draws --inputs 40,51 --cases 20 --json
json_value candidates.3.heap_allocations 0
json_value candidates.3.allocation_samples 1
json_value candidates.2.requested_bytes "$(/usr/bin/plutil -extract candidates.3.requested_bytes raw -o - "$sandbox/report.json")"
expect_status 1 '"status":"FAIL"' ./hellfire optimize --with examples/experiments.hellfire examples/battery.hellfire --plan storage --scenario two_draws --inputs 40,51 --cases 2 --json
json_value candidates.0.eligible false
json_value candidates.0.on_frontier false
expect_status 0 '"inputs":[3,8]' ./hellfire optimize examples/add.hellfire --arg a=1..5 --inputs 3,8 --json
json_value paths_tested 5
expect_status 2 ConflictingInputs ./hellfire optimize examples/add.hellfire --arg a=0..5 --inputs 6,8 --json
expect_status 0 '"heap_allocations":1' ./hellfire optimize - --arg 'a=🍎' --arg 'b="\n🍎"' --json <<'GI'
fn main(a:Text,b:Text)->Text {return a+b}
GI
json_value candidates.0.requested_bytes 41
json_value candidates.0.heap_requested_bytes 41
expect_status 0 MEASURED env PATH="$limited" ./hellfire optimize - --inputs 'α,2,true,4,5,6,7,β,γ,true,δ' --json <<'GI'
fn concat(a: Text, b: Int, c: Bool, d: Int, e: Int, f: Int, g: Int, h: Text, i: Text, j: Bool, k: Text) -> Text {
    if c and j { return a + h + i + k }
    return ""
}
GI
json_value candidates.0.samples 1000
json_value candidates.0.equivalent true
expect_status 0 MEASURED env PATH="$limited" ./hellfire optimize - --inputs 1,2,3,4,5,6,7,8,9 --json <<'GI'
fn probe(a: Int, b: Int, c: Int, d: Int, e: Int, f: Int, g: Int, h: Int, i: Int) -> Int { return a + i }
GI
json_value candidates.0.samples 1000
printf 'PASS     Attached optimization goals, timed inputs, baseline checks and allocation evidence\n'
