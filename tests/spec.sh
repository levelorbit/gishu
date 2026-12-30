export MACOSX_DEPLOYMENT_TARGET=14.0
sdk=$(xcrun --show-sdk-path)
for part in host arena service measure trial; do
    xcrun as -arch arm64 "runtime/$part.s" -o "$sandbox/$part.o"
done
{ printf '.set GS_ARENA, 1\n'; cat runtime/values.s runtime/filter.s; } >"$sandbox/pooled.s"
xcrun as -arch arm64 "$sandbox/pooled.s" -o "$sandbox/values.o"

test_program() {
    target=$1
    shift
    cat compiler/*.gi engine/*.gi "$@" >"$sandbox/test.gi"
    build/hellfirec - "@$target" <"$sandbox/test.gi" >"$sandbox/test.s"
    xcrun as -arch arm64 "$sandbox/test.s" -o "$sandbox/test.o"
    xcrun ld -arch arm64 -syslibroot "$sdk" -platform_version macos 14.0 14.0 -dead_strip -lSystem \
        -o "$sandbox/test" "$sandbox/test.o" "$sandbox/host.o" "$sandbox/values.o" "$sandbox/arena.o" "$sandbox/measure.o" "$sandbox/trial.o" "$sandbox/service.o"
    "$sandbox/test"
    passed
}

test_program gs_acceptance "$root/tests/acceptance.gi"
test_program gs_search_tests "$root/tests/search.gi"
test_program gs_encoder_tests "$root/tests/arm64.gi"
test_program gs_register_tests "$root/tests/register.gi"
test_program gs_fusion_tests "$root/tests/fusion.gi"
test_program gs_editor_tests "$root/tests/editor.gi"
test_program gs_native_trace_tests "$root/tests/native_trace.gi"
test_program gs_lifetime_tests "$root/tests/lifetime.gi"
test_program gs_optimization_tests "$root/tests/optimization.gi"
test_program gs_tuning_tests "$root/tests/tuning.gi"

expect_status() {
    expected=$1
    match=$2
    shift 2
    code=0
    "$@" >"$sandbox/report.json" 2>"$sandbox/errors" || code=$?
    if [ "$code" -ne "$expected" ] || ! grep -Fq "$match" "$sandbox/report.json" || [ -s "$sandbox/errors" ]; then
        cat "$sandbox/errors" "$sandbox/report.json" >&2
        failed "Expected exit $expected and $match from $*"
    fi
    passed
}

static_error() {
    printf '%s\n' "$2" >"$sandbox/rejected.gi"
    expect_status 2 "\"code\":\"$1\"" ./hellfire check "$sandbox/rejected.gi" --json
}

static_error CyclicDependency 'x := y y := x'
grep -q 'x -> y -> x' "$sandbox/report.json" || failed 'G04 missing cycle'
saved="$sandbox/battery.gtrace"
expect_status 1 '"charge":9' ./hellfire run examples/battery.gi --inputs 40,51 --save-trace "$saved" --json
expect_status 0 '"match":true' ./hellfire replay "$saved" --source examples/battery.gi --backend bytecode --json
expect_status 2 ProgramMismatch ./hellfire replay "$saved" --source examples/guarded.gi --json
sed 's/"charge":60/"charge":61/' "$saved" >"$sandbox/diverged.gtrace"
expect_status 2 'at tick 1 in state' ./hellfire replay "$sandbox/diverged.gtrace" --json
expect_status 2 FileError ./hellfire run examples/battery.gi --inputs 1,1 --save-trace "$saved" --json
expect_status 0 '"match":true' ./hellfire replay "$saved" --json
static_error CommentsUnsupported 'state count = 0 // text'
static_error CommentsUnsupported '/* text */ state count = 0'
static_error DuplicateEvent 'step wait() {} simulate bad { event wait event wait }'
static_error InvalidLimit 'step wait() {} simulate bad { depth = 0 event wait }'
static_error InvalidRange 'step wait(n:Int) {} simulate bad { event wait(4..1) }'
printf 'PASS     G01–G28, interpreter and bytecode\n'

expect_status 1 '"passed":4186' ./hellfire verify examples/battery.gi --json
expect_status 0 '"passed":10050' ./hellfire verify examples/guarded.gi --backend bytecode --json
expect_status 3 '"covered":100' ./hellfire verify examples/guarded.gi --scenario two_draws --sample 100 --json
expect_status 0 '"affected":5814' ./hellfire compare examples/battery.gi --without reserve --json
expect_status 1 '"low":0' ./hellfire probe examples/shares.gi share --arg total=12 --arg people=-4..4 --save-failure "$sandbox/probe.gtrace" --json
expect_status 0 DivideByZero ./hellfire replay "$sandbox/probe.gtrace" --json
expect_status 1 '"terminal_paths":8' ./hellfire explore examples/trade.gi --depth 4 --save-failure "$sandbox/trade.gtrace" --save-reduced "$sandbox/smaller.gtrace" --json
expect_status 0 '"match":true' ./hellfire replay "$sandbox/smaller.gtrace" --json
expect_status 0 '"phase":"rejected"' ./hellfire trace "$sandbox/trade.gtrace" alice --json
expect_status 1 '"samples":1000' ./hellfire bench examples/guarded.gi --scenario exact_limit --p99-under 0ms --json
LC_ALL=C ./hellfire build examples/battery.gi --profile simulate -o "$sandbox/embedded"
mkdir "$sandbox/locale"
LC_ALL=tr_TR.UTF-8 ./hellfire build examples/battery.gi --profile simulate -o "$sandbox/locale/embedded"
cmp "$sandbox/embedded" "$sandbox/locale/embedded" || failed "Locale changed the packaged model"
passed
expect_status 0 '"usable":0' "$sandbox/embedded" run --inputs 40,50 --json
expect_status 1 '"charge":9' "$sandbox/embedded" simulate --inputs 40,51 --json
expect_status 0 '"match":true' "$sandbox/embedded" replay "$saved" --json
expect_status 0 '"phase":"rejected"' "$sandbox/embedded" trace "$saved" charge --json
expect_status 2 ProgramMismatch "$sandbox/embedded" replay "$sandbox/trade.gtrace" --json
expect_status 0 '"passed":10050' ./hellfire examples/guarded.gi --json
./hellfire lsp </dev/null >"$sandbox/response"
[ ! -s "$sandbox/response" ] || failed 'Expected an empty LSP result on EOF'
passed
. "$root/tests/snapshots.sh"
