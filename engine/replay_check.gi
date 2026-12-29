fn gs_check_identity(source: Text, trace: Text) -> Bool {
    if j_get(trace, "trace_version") != "2" or j_str(j_get(trace, "language_version")) != "0.2" {
        fail("VersionMismatch  Expected Hellfire 0.2 and trace 2.")
    }
    id = j_str(j_get(trace, "program_id"))
    if source != j_str(j_get(trace, "source")) or gs_id(source) != id {
        fail("ProgramMismatch  Trace requires " + id + ". The supplied source or embedded program differs. Replay with the matching source.")
    }
    return true
}

fn gs_fields(raw: Text, names: List<Text>, required: Int) -> Bool {
    if j_char(raw, 0) != 123 or not model_only(raw, names) {
        fail("InvalidTrace  Unexpected fields in the saved trace.")
    }
    var i = 0
    while i < required {
        if j_get(raw, names[i]) == "" {
            fail("InvalidTrace  Missing field '" + names[i] + "'.")
        }
        set i = i + 1
    }
    return true
}

fn gs_trace_uint(raw: Text) -> Int {
    if not j_int(raw) or byte_at(raw, 0) == 45 {
        fail("InvalidTrace  Expected a nonnegative integer.")
    }
    return j_num(raw)
}

fn gs_trace_bound(raw: Text) -> Int {
    if raw == "" or raw == "null" {
        return -1
    }
    return gs_trace_uint(raw)
}

fn gs_trace_names(raw: Text) -> List<Text> {
    if j_char(raw, 0) != 91 {
        fail("InvalidTrace  Expected an array of names.")
    }
    names = j_array(raw)
    var out: List<Text> = []
    var i = 0
    while i < len(names) {
        if j_char(names[i], 0) != 34 {
            fail("InvalidTrace  Expected a name.")
        }
        set out = append(out, j_str(names[i]))
        set i = i + 1
    }
    return out
}

fn gs_trace_equal(a: Text, b: Text) -> Bool {
    if a == b {
        return true
    }
    if gs_find(a, "\"$hellfire\"") < 0 and gs_find(b, "\"$hellfire\"") < 0 {
        return j_equal(a, b)
    }
    if j_get(a, "$hellfire") != "" or j_get(b, "$hellfire") != "" {
        value = gs_read_val(a)
        return value.tag != 0 and value == gs_read_val(b)
    }
    if j_char(a, 0) == 123 and j_char(b, 0) == 123 {
        keys = j_keys(a)
        if len(keys) != len(j_keys(b)) {
            return false
        }
        var k = 0
        while k < len(keys) {
            if not gs_trace_equal(j_get(a, keys[k]), j_get(b, keys[k])) {
                return false
            }
            set k = k + 1
        }
        return true
    }
    if j_char(a, 0) == 91 and j_char(b, 0) == 91 {
        left = j_array(a)
        right = j_array(b)
        if len(left) != len(right) {
            return false
        }
        var k = 0
        while k < len(left) {
            if not gs_trace_equal(left[k], right[k]) {
                return false
            }
            set k = k + 1
        }
        return true
    }
    return j_equal(a, b)
}

fn gs_difference(a: Text, b: Text, label: Text, tick: Int, field: Text) -> Bool {
    if not gs_trace_equal(a, b) {
        fail("ReplayMismatch  Divergence on " + label + " at tick " + text(tick) + " in " + field + ". Expected " + a + ", observed " + b + ".")
    }
    return true
}

fn gs_frozen_settings(unit: Unit, raw: Text, goal: Text) -> ExSettings {
    if not gs_trace_can_start(raw) {
        fail("ReplayMismatch  The recorded resource limits stop the search before initialization.")
    }
    generation = j_get(raw, "generation")
    limits = Limits(-1, -1, gs_trace_bound(j_get(raw, "max_steps")), gs_trace_bound(j_get(raw, "timeout_ns")), gs_trace_bound(j_get(raw, "memory_bytes")), os_now())
    opts = Options(j_str(j_get(raw, "plan")), gs_trace_uint(j_get(raw, "depth")), gs_trace_uint(j_get(raw, "futures")), gs_trace_uint(j_get(raw, "max_frontier")), gs_read_seed(j_get(generation, "seed")), gs_trace_uint(j_get(generation, "max_text")), gs_trace_uint(j_get(generation, "max_list")), j_get(raw, "models"), gs_trace_names(j_get(raw, "required_models")), limits)
    var settings = ex_settings(unit, opts)
    if goal != "" and goal != "null" {
        set settings = sol_settings(unit, opts, j_str(j_get(goal, "strategy")))
    }
    if settings.error.code != "" {
        fail(gs_fault(unit.file, settings.error))
    }
    matched = gs_difference(raw, ex_json_settings(unit, settings), "plan", 0, "settings")
    return settings
}

fn gs_verify_goal(unit: Unit, settings: ExSettings, goal: Text, path: Path) -> Bool {
    fields = gs_fields(goal, ["strategy", "proof_requested", "query", "tick", "score"], 4)
    if not j_equal(j_get(goal, "query"), sol_json_query(unit, settings)) or not gs_has(["true", "false"], j_get(goal, "proof_requested")) {
        fail("ReplayMismatch  The recorded query or search strategy differs from the plan.")
    }
    tick = gs_trace_uint(j_get(goal, "tick"))
    if path.error.code != "" or not path.world.committed or path.world.tick != tick {
        fail("ReplayMismatch  The recorded goal must end at the stated committed tick.")
    }
    if settings.options.limits.max_steps >= 0 and tick > settings.options.limits.max_steps {
        fail("ReplayMismatch  The recorded solution exceeds its step budget.")
    }
    var i = 0
    var world = path.start
    while i <= len(path.frames) {
        if i > 0 {
            frame = path.frames[i - 1]
            mismatch = gs_goal_sample(unit, settings, world, frame.call)
            if mismatch != "" {
                fail("ReplayMismatch  " + mismatch)
            }
            set world = frame.world
        }
        checked = sol_check(unit, settings, world)
        if checked.error.code != "" {
            fail(gs_fault(unit.file, checked.error))
        }
        if world.tick == tick {
            if not checked.matched {
                if settings.query.mode == "pareto" {
                    fail("ReplayMismatch  The recorded endpoint does not satisfy the goal and requirements.")
                }
                fail("ReplayMismatch  The recorded goal is false in the final committed world.")
            }
            score = gs_difference(gs_nonempty(j_get(goal, "score")), gs_val(checked.score), "goal", tick, "score")
        } else if checked.matched and (sol_feasibility(settings.query) or settings.query.mode == "shortest") {
            fail("ReplayMismatch  The recorded solution continued after reaching its goal.")
        }
        set i = i + 1
    }
    return true
}

fn gs_verification_matches(unit: Unit, raw: Text, workload: Text) -> Bool {
    fields = gs_fields(raw, ["scenarios", "search_version", "sample", "max_steps", "max_paths", "memory_bytes", "timeout_ns"], 2)
    selected = gs_trace_names(j_get(raw, "scenarios"))
    names = gs_names(unit, "scenario")
    var invalid = len(selected) == 0 or j_str(j_get(raw, "search_version")) != "lexicographic-prefix/1"
    var i = 0
    var k = 0
    while i < len(selected) {
        while k < len(names) and names[k] != selected[i] {
            set k = k + 1
        }
        if k >= len(names) {
            set invalid = true
        }
        set k = k + 1
        set i = i + 1
    }
    limits = ["sample", "max_steps", "max_paths", "memory_bytes", "timeout_ns"]
    set i = 0
    while i < len(limits) {
        bound = gs_trace_bound(j_get(raw, limits[i]))
        set i = i + 1
    }
    if workload != "" and (j_str(j_get(workload, "kind")) != "scenario" or not gs_has(selected, j_str(j_get(workload, "name")))) {
        set invalid = true
    }
    if not gs_trace_can_start(raw) {
        fail("ReplayMismatch  The recorded path or resource limits stop verification before initialization.")
    }
    if invalid {
        fail("ReplayMismatch  The verification method, selected scenarios or workload do not match this record.")
    }
    return true
}

fn gs_instruction_tick(tick: Int, expected: Text, called: Bool) -> Int {
    if called or gs_nonempty(j_get(expected, "call")) != "null" {
        return tick + 1
    }
    return tick
}

fn gs_compare_record(unit: Unit, expected: Text, path: Path, scenario_name: Text, label: Text) -> Bool {
    schema = gs_fields(expected, ["start", "instructions", "locals", "outcome"], 4)
    var tick = path.start.tick
    from = gs_difference(j_get(expected, "start"), gs_world(unit, path.start), label, tick, "initial state")
    raw = j_get(expected, "instructions")
    if j_char(raw, 0) != 91 {
        fail("InvalidTrace  Expected a sequence of instructions.")
    }
    observations = j_array(raw)
    var i = 0
    while i < len(observations) and i < len(path.frames) {
        a = observations[i]
        frame = path.frames[i]
        b = gs_observation(unit, frame, false)
        if a != b {
            fields = gs_fields(a, ["state", "outputs", "site", "call", "candidate", "failure"], 2)
            attempted = gs_instruction_tick(tick, a, frame.call.name != "")
            site = gs_difference(gs_nonempty(j_get(a, "site")), j_get(b, "site"), label, attempted, "instruction " + text(i + 1))
            called = gs_difference(gs_nonempty(j_get(a, "call")), j_get(b, "call"), label, attempted, "call")
            committed = gs_difference(j_get(a, "state"), j_get(b, "state"), label, attempted, "state")
            outputs = gs_difference(j_get(a, "outputs"), j_get(b, "outputs"), label, attempted, "outputs")
            candidate = gs_difference(gs_nonempty(j_get(a, "candidate")), j_get(b, "candidate"), label, attempted, "candidate")
            failure = gs_difference(gs_nonempty(j_get(a, "failure")), j_get(b, "failure"), label, attempted, "diagnostic")
        }
        set tick = frame.world.tick
        set i = i + 1
    }
    if len(observations) != len(path.frames) {
        var pending = ""
        if i < len(observations) {
            set pending = observations[i]
        }
        attempted = gs_instruction_tick(tick, pending, i < len(path.frames) and path.frames[i].call.name != "")
        fail("ReplayMismatch  Divergence on " + label + " at tick " + text(attempted) + " in next instruction. Expected " + text(len(observations)) + ", observed " + text(len(path.frames)) + ".")
    }
    locals = gs_difference(j_get(expected, "locals"), gs_locals(unit, path, scenario_name), label, tick, "scenario captures")
    var outcome = path.error.code
    if outcome == "" {
        set outcome = "PASS"
    }
    return gs_difference(j_get(expected, "outcome"), j_quote(outcome), label, tick, "terminal outcome")
}
