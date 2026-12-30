record GsRun {
    name: Text,
    inputs: List<Int>,
    paths: List<Path>
}

fn gs_active(run: GsRun) -> Path {
    return run.paths[len(run.paths) - 1]
}

fn gs_call_json(call: Call) -> Text {
    if call.name == "" {
        return "null"
    }
    return "{\"step\":" + j_quote(call.name) + ",\"args\":" + gs_vals(call.args) + "}"
}

fn gs_calls(path: Path) -> Text {
    var calls: List<Text> = []
    var i = 0
    while i < len(path.frames) {
        call = path.frames[i].call
        if call.name != "" {
            set calls = append(calls, gs_call_json(call))
        }
        set i = i + 1
    }
    return j_join(calls)
}

fn gs_locals(unit: Unit, path: Path, scenario_name: Text) -> Text {
    id = gs_lookup(unit, scenario_name)
    if id < 0 or len(path.locals) == 0 {
        return "{}"
    }
    d = unit.decls[id]
    var parts: List<Text> = []
    var i = 0
    while i < len(d.params) and i < len(path.locals) {
        set parts = append(parts, j_quote(d.params[i].name) + ":" + gs_val(path.locals[i]))
        set i = i + 1
    }
    var k = 0
    while k < len(d.body) and i < len(path.locals) {
        item = d.body[k]
        if item.tag == "capture" {
            set parts = append(parts, j_quote(item.name) + ":" + gs_val(path.locals[i]))
            set i = i + 1
        }
        set k = k + 1
    }
    return "{" + text_join(parts, ",") + "}"
}

fn gs_reads(unit: Unit, values: List<EvRead>) -> Text {
    var parts: List<Text> = []
    var i = 0
    while i < len(values) {
        r = values[i]
        part = "{\"tick\":" + text(r.tick) + ",\"owner\":" + j_quote(r.owner) + ",\"name\":" + j_quote(r.name) + ",\"span\":" + gs_span_json(unit.file, r.start, r.after) + ",\"value\":" + gs_val(r.value) + "}"
        set parts = append(parts, part)
        set i = i + 1
    }
    return j_join(parts)
}

fn gs_writes(unit: Unit, values: List<EvWrite>) -> Text {
    var parts: List<Text> = []
    var i = 0
    while i < len(values) {
        w = values[i]
        part = "{\"name\":" + j_quote(w.name) + ",\"span\":" + gs_span_json(unit.file, w.start, w.after) + ",\"expr\":" + gs_span_json(unit.file, w.expr_start, w.expr_after) + ",\"previous\":" + gs_val(w.previous) + ",\"value\":" + gs_val(w.value) + "}"
        set parts = append(parts, part)
        set i = i + 1
    }
    return j_join(parts)
}

fn gs_observation(unit: Unit, frame: Frame, timeline: Bool) -> Text {
    var part = "{\"site\":" + gs_span_json(unit.file, frame.start, frame.after) + ",\"call\":" + gs_call_json(frame.call)
    world = gs_world(unit, frame.world)
    if timeline {
        set part = part + ",\"tick\":" + text(frame.world.tick) + ",\"state\":" + j_get(world, "values")
        set part = part + ",\"reads\":" + gs_reads(unit, frame.reads) + ",\"writes\":" + gs_writes(unit, frame.writes)
    } else {
        set part = part + ",\"state\":" + world
    }
    set part = part + ",\"outputs\":" + gs_vals(frame.outputs) + ",\"candidate\":" + gs_world(unit, frame.candidate)
    return part + ",\"failure\":" + gs_issue(unit.file, frame.error) + "}"
}

fn gs_timeline(unit: Unit, frames: List<Frame>) -> Text {
    var parts: List<Text> = []
    var i = 0
    while i < len(frames) {
        set parts = append(parts, gs_observation(unit, frames[i], true))
        set i = i + 1
    }
    return j_join(parts)
}

fn gs_record(unit: Unit, path: Path, scenario_name: Text) -> Text {
    var parts: List<Text> = []
    var i = 0
    while i < len(path.frames) {
        set parts = append(parts, gs_observation(unit, path.frames[i], false))
        set i = i + 1
    }
    var outcome = path.error.code
    if outcome == "" {
        set outcome = "PASS"
    }
    return "{\"start\":" + gs_world(unit, path.start) + ",\"instructions\":" + j_join(parts) + ",\"locals\":" + gs_locals(unit, path, scenario_name) + ",\"outcome\":" + j_quote(outcome) + "}"
}

fn gs_workload(run: GsRun) -> Text {
    if run.name == "" {
        return "{\"kind\":\"driver\",\"calls\":" + gs_calls(run.paths[0]) + "}"
    }
    return "{\"kind\":\"scenario\",\"name\":" + j_quote(run.name) + ",\"inputs\":" + gs_ints(run.inputs) + "}"
}

fn gs_identity(unit: Unit) -> Text {
    return "{\"trace_version\":2,\"language_version\":\"0.2\",\"program_id\":" + j_quote(gs_id(unit.file.source)) + ",\"source\":" + j_quote(unit.file.source)
}

fn gs_startup(unit: Unit, request: Text, problem: Issue) -> Text {
    return gs_identity(unit) + ",\"request\":" + request + ",\"initialization_error\":" + gs_issue(unit.file, problem) + "}"
}

fn gs_trace(unit: Unit, run: GsRun, search: Text, verification: Text) -> Text {
    if run.paths[0].start.tick < 0 {
        return gs_startup(unit, "{\"kind\":\"run\",\"workload\":" + gs_workload(run) + "}", run.paths[0].error)
    }
    var out = gs_identity(unit) + ",\"workload\":" + gs_workload(run) + ",\"original\":" + gs_record(unit, run.paths[0], run.name)
    var forks: List<Text> = []
    var i = 1
    while i < len(run.paths) {
        path = run.paths[i]
        branch = "{\"tick\":" + text(path.start.tick) + ",\"calls\":" + gs_calls(path) + "}"
        set forks = append(forks, "[" + branch + "," + gs_record(unit, path, "") + "]")
        set i = i + 1
    }
    set out = out + ",\"branches\":" + j_join(forks)
    if search != "" and search != "null" {
        set out = out + ",\"search\":" + search
    }
    if verification != "" and verification != "null" {
        set out = out + ",\"verification\":" + verification
    }
    return out + "}"
}

fn gs_input_calls(inputs: List<ExInput>) -> List<Call> {
    var calls: List<Call> = []
    var i = 0
    while i < len(inputs) {
        set calls = append(calls, inputs[i].call)
        set i = i + 1
    }
    return calls
}

fn gs_driver_run(unit: Unit, calls: List<Call>, trace: Bool) -> GsRun {
    ready = ev_init(unit, false)
    if ready.error.code != "" {
        return GsRun("", [], [ev_path_failure(ready.error)])
    }
    return GsRun("", [], [ev_driver(unit, ready.world, calls, trace)])
}

fn gs_event_trace(unit: Unit, settings: ExSettings, inputs: List<ExInput>, goal: Text, reduction: Text) -> Text {
    run = gs_driver_run(unit, gs_input_calls(inputs), false)
    frozen = ex_json_settings(unit, settings)
    if run.paths[0].start.tick < 0 {
        return gs_startup(unit, "{\"kind\":\"explore\",\"settings\":" + frozen + "}", run.paths[0].error)
    }
    var search = "{\"settings\":" + frozen + ",\"inputs\":" + ex_json_inputs(inputs) + ",\"reduction\":" + reduction
    if goal != "null" and goal != "" {
        set search = search + ",\"goal\":" + goal
    }
    return gs_trace(unit, run, search + "}", "null")
}

fn gs_witness(unit: Unit, report: VrReport) -> GsRun {
    var i = 0
    while i < len(report.scenarios) {
        tested = report.scenarios[i]
        if len(tested.failures) > 0 {
            inputs = tested.failures[0].witness
            path = ev_run(unit, tested.name, inputs, true)
            if path.error.code != tested.failures[0].diagnostic.code {
                fail("ReplayMismatch  The first witness diverged during concrete execution.")
            }
            return GsRun(tested.name, inputs, [path])
        }
        set i = i + 1
    }
    return GsRun("", [], [])
}

fn gs_verification_trace(unit: Unit, report: VrReport, limits: Limits) -> Text {
    var names: List<Text> = []
    var i = 0
    while i < len(report.scenarios) {
        set names = append(names, report.scenarios[i].name)
        set i = i + 1
    }
    var record_data = "{\"scenarios\":" + gs_strings(names) + ",\"search_version\":\"lexicographic-prefix/1\",\"sample\":" + ex_limit_json(limits.sample)
    set record_data = record_data + ",\"max_steps\":" + ex_limit_json(limits.max_steps) + ",\"max_paths\":" + ex_limit_json(limits.max_paths)
    set record_data = record_data + ",\"memory_bytes\":" + ex_limit_json(limits.memory_bytes) + ",\"timeout_ns\":" + ex_limit_json(limits.timeout) + "}"
    if report.initialization_error.code != "" {
        return gs_startup(unit, "{\"kind\":\"verify\",\"verification\":" + record_data + "}", report.initialization_error)
    }
    witness = gs_witness(unit, report)
    if len(witness.paths) == 0 {
        fail("NoWitness  No failure was observed.")
    }
    return gs_trace(unit, witness, "null", record_data)
}

fn gs_evidence(v: EvEvidence) -> Text {
    if v.name == "" {
        return "null"
    }
    return "{\"name\":" + j_quote(v.name) + ",\"left_expression\":" + j_quote(v.left_expression) + ",\"left\":" + gs_val(v.left) + ",\"operator\":" + j_quote(v.operator) + ",\"right_expression\":" + j_quote(v.right_expression) + ",\"right\":" + gs_val(v.right) + "}"
}

fn gs_startup_trace(unit: Unit, settings: ExSettings, problem: Issue) -> Text {
    return gs_startup(unit, "{\"kind\":\"explore\",\"settings\":" + ex_json_settings(unit, settings) + "}", problem)
}
