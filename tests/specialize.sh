specialized="$sandbox/native scenario"
checked_model="$sandbox/checked model.hellfire"
cat examples/guarded.hellfire >"$checked_model"
cat >>"$checked_model" <<'GI'

step absent() {
    emit "outside_the_selected_scenario"
}

optimize standalone {
    minimize binary_size
    preserve behavior
}
GI
expect_status 0 MEASURED env PATH="$limited" ./hellfire optimize "$checked_model" --scenario two_draws --inputs 40,51 --specialize --save-builds "$specialized" --json
cmp "$sandbox/report.json" "$specialized/report.json" || failed "Scenario export changed the measurements"
passed
json_value paths_tested 10000
json_value complete true
json_value proven false
json_value regressions_observed 0
json_value candidates.4.backend specialized
json_value candidates.4.equivalent true
json_value candidates.4.checked 10000
json_value candidates.4.samples 1000
json_value candidates.4.allocations 1
json_value candidates.4.requested_bytes 144
json_value candidates.4.on_frontier true
json_value builds.0.id 4
json_value builds.0.source candidate-4.hellfire
json_value builds.0.file candidate-4
runner="$specialized/candidate-4"
json_value builds.0.executable_id "sha256:$(shasum -a 256 "$runner" | cut -d ' ' -f 1)"
json_value builds.0.program_id "sha256:$(shasum -a 256 "$runner.hellfire" | cut -d ' ' -f 1)"
./hellfire fmt --check "$runner.hellfire"
./hellfire build "$runner.hellfire" -o "$specialized/application"
cmp "$runner" "$specialized/application" || failed "Rebuilding a checked scenario changed the binary"
passed
if grep -aq 'outside_the_selected_scenario' "$runner" "$runner.hellfire"; then failed "An unused step was included in a scenario"; fi
if nm "$runner" | grep -Eq '_g_(batch|os_|ev_)|_gi_(arena|clock|count_)'; then failed "The native scenario retained development tools"; fi
passed
expect_status 0 '"status":"PASS"' "$runner" 40 51
json_value steps.0.outputs.0 accepted
json_value steps.1.outputs.0 declined
json_value state.charge 60
json_value captures.initial 100
expect_status 0 '"status":"PASS"' "$runner" 40 49
json_value steps.1.arguments.0 49
json_value state.charge 11
reject InvalidInputs "$runner" 40 100
reject InvalidInputs "$runner" -1 51
expect_status 2 FullDomainRequired ./hellfire optimize "$checked_model" --scenario two_draws --inputs 40,50 --cases 9999 --specialize --json
expect_status 2 InvalidInputs ./hellfire optimize "$checked_model" --scenario two_draws --inputs 40 --specialize --json
expect_status 2 InvalidLimit ./hellfire optimize "$checked_model" --scenario exact_limit --cases 0 --specialize --json
expect_status 2 MeasurementRequired ./hellfire optimize examples/routes.hellfire --specialize --json
expect_status 2 Arguments ./hellfire optimize examples/add.hellfire --specialize --inputs 1,2 --json
expect_status 2 UnsupportedSpecialization ./hellfire optimize - --specialize --json <<'GI'
state items=[1,2]
scenario read { expect items[0] == 1 }
optimize read { minimize binary_size preserve behavior }
GI
expect_status 3 INCOMPLETE ./hellfire optimize "$checked_model" --scenario exact_limit --timeout 0ms --specialize --save-builds "$sandbox/no-time" --json
json_value stopped_by timeout
json_value candidates.4.samples 0
json_value regressions_observed 0
test ! -e "$sandbox/no-time/candidate-4" || failed "An interrupted experiment published a candidate"
passed
expect_status 3 INCOMPLETE ./hellfire optimize "$checked_model" --scenario exact_limit --max-memory 0 --specialize --json
json_value stopped_by 'memory limit'
expect_status 1 InvariantFailed ./hellfire optimize --specialize --with examples/experiments.hellfire examples/battery.hellfire --plan simulation --scenario two_draws --inputs 0,1 --save-builds "$sandbox/unsafe" --json
json_value status FAIL
json_value paths_tested 92
json_value candidates.4.counterexample.inputs.0 0
json_value candidates.4.counterexample.inputs.1 91
json_value candidates.4.samples 0
json_value candidates.0.samples 0
test ! -e "$sandbox/unsafe/candidate-4" || failed "A failing model published a candidate"
passed

uneven="$sandbox/conditional.hellfire"
cat >"$uneven" <<'GI'
state first = 5
state second = 3
state enabled = false
state title = "ready"
saved = first
unneeded := 1 / 0
sum := first + second

fn next_value(n: Int) -> Int {
    return n + saved
}

step exchange(active: Bool, label: Text, n: Int) {
    previous = first
    next first = second
    next second = previous
    next enabled = active
    next title = label
    if active {
        emit n
        emit title
        emit active
    }
    emit sum
}

scenario choices {
    choose x in -2..2
    before = first
    do exchange(x > 0, "α\nβ", next_value(x))
    expect second == before
    expect sum == 8
}

optimize trial {
    minimize binary_size
    preserve behavior
}
GI
expect_status 0 MEASURED ./hellfire optimize "$uneven" --inputs 1 --specialize --save-builds "$sandbox/variable" --json
json_value candidates.4.checked 5
json_value candidates.4.samples 1000
expect_status 0 '"status":"PASS"' "$sandbox/variable/candidate-4" 2
json_value steps.0.arguments.0 true
json_value steps.0.outputs.0 7
json_value steps.0.outputs.1 ready
json_value steps.0.outputs.2 true
json_value steps.0.outputs.3 8
json_value state.first 3
json_value state.second 5
json_value state.title "$(printf 'α\nβ')"
json_value captures.saved 5
expect_status 0 '"outputs":[8]' "$sandbox/variable/candidate-4" 0
json_value state.enabled false

expect_status 0 MEASURED ./hellfire optimize - --specialize --save-builds "$sandbox/empty" --json <<'GI'
scenario zero { expect true }
optimize trial { minimize binary_size preserve behavior }
GI
json_value candidates.4.checked 1
expect_status 0 '"steps":[]' "$sandbox/empty/candidate-4"
json_value tick 0

altered="$sandbox/altered output"
mkdir -p "$altered/0"
build/hellfire-engine @prepare "$altered" auto optimize "$checked_model" --scenario exact_limit --specialize
printf '%s\n' 'fn main(offset: Int, count: Int) -> Text { return "[]" }' >"$altered/wrong.hellfire"
./hellfire build "$altered/wrong.hellfire" -o "$altered/0/batch"
stat -f '%z' "$runner" >"$altered/0.size"
shasum -a 256 "$runner" | cut -d ' ' -f 1 >"$altered/0.digest"
expect_status 1 SpecializationMismatch build/hellfire-engine @collect "$altered" auto optimize "$checked_model" --scenario exact_limit --specialize --save-builds "$sandbox/blocked" --json
json_value regressions_observed 1
json_value candidates.4.samples 0
json_value candidates.0.samples 0
test ! -e "$sandbox/blocked/candidate-4" || failed "A changed record published a candidate"
passed

cat >"$sandbox/typed.hellfire" <<'GI'
fn typed() -> Int {
    var count: Int = 0
    spare: Int = 1
    var ready: Bool = false
    var label: Text = "ok"
    if ready {
        return len(label)
    }
    return count + spare
}
GI
./hellfire fmt --stdout "$sandbox/typed.hellfire" >"$sandbox/typed.after"
cmp "$sandbox/typed.hellfire" "$sandbox/typed.after" || failed "Split the type of a local binding"
passed

expect_status 0 MEASURED ./hellfire optimize - --inputs 16 --specialize --save-builds "$sandbox/empty-record" --json <<'GI'
scenario last { choose n in 16..16 expect n == 16 }
optimize last { minimize binary_size preserve behavior }
GI
json_value candidates.4.allocations 0
printf 'PASS     Native scenario specialization, full-domain checks, exports, rejected histories and variable outputs\n'
