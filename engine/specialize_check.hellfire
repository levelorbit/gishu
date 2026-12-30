record SpAudit {
    checked: Int,
    inputs: List<Int>,
    failure: Text,
    stop: Text
}

fn sp_word(value: Val, literals: List<Text>) -> Int {
    if value.tag == 1 or value.tag == 2 {
        return value.num
    }
    if value.tag == 3 {
        var i = 0
        while i < len(literals) {
            if literals[i] == value.str {
                return i
            }
            set i = i + 1
        }
    }
    fail("UnsupportedSpecialization  Expected a scalar value in the recorded history.")
}

fn sp_values(values: List<Val>, literals: List<Text>, tagged: Bool) -> List<Int> {
    var words: List<Int> = []
    var i = 0
    while i < len(values) {
        if tagged {
            set words = append(words, values[i].tag)
        }
        set words = append(words, sp_word(values[i], literals))
        set i = i + 1
    }
    return words
}

fn sp_join(left: List<Int>, right: List<Int>) -> List<Int> {
    var result = left
    var i = 0
    while i < len(right) {
        set result = append(result, right[i])
        set i = i + 1
    }
    return result
}

fn sp_history(scene: Decl, path: Path, literals: List<Text>) -> Text {
    var words = sp_values(path.start.values, literals, false)
    var local = len(scene.params)
    var i = 0
    while i < len(path.frames) {
        frame = path.frames[i]
        if scene.body[i].tag == "capture" {
            value = path.locals[local]
            set words = append(append(words, value.tag), sp_word(value, literals))
            set local = local + 1
        } else if frame.call.name != "" {
            set words = sp_join(words, sp_values(frame.call.args, literals, false))
            set words = sp_join(words, sp_values(frame.outputs, literals, true))
            set words = sp_join(append(words, 0), sp_values(frame.world.values, literals, false))
        }
        set i = i + 1
    }
    return gs_ints(words)
}

fn sp_fields(unit: Unit, world: World, tag: Text) -> Text {
    var fields: List<Text> = []
    var i = 0
    while i < len(world.values) {
        d = unit.decls[unit.layout.owners[i]]
        if d.tag == tag {
            set fields = append(fields, j_quote(d.name) + ":" + gs_primitive(world.values[i]))
        }
        set i = i + 1
    }
    return "{" + text_join(fields, ",") + "}"
}

fn sp_reference(unit: Unit, scene: Decl, inputs: List<Int>, path: Path) -> Text {
    var steps: List<Text> = []
    var i = 0
    while i < len(path.frames) {
        frame = path.frames[i]
        if frame.call.name != "" {
            recorded = "{\"step\":" + j_quote(frame.call.name) + ",\"arguments\":" + gs_vals(frame.call.args) + ",\"outputs\":" + gs_vals(frame.outputs)
            set steps = append(steps, recorded + ",\"tick\":" + text(frame.world.tick) + ",\"state\":" + sp_fields(unit, frame.world, "state") + "}")
        }
        set i = i + 1
    }
    head = "{\"scenario\":" + j_quote(scene.name) + ",\"inputs\":" + gs_ints(inputs) + ",\"status\":\"PASS\",\"tick\":" + text(path.world.tick)
    body = ",\"steps\":" + j_join(steps) + ",\"initial\":" + sp_fields(unit, path.start, "state") + ",\"state\":" + sp_fields(unit, path.world, "state")
    return head + body + ",\"captures\":" + sp_fields(unit, path.start, "capture") + "}"
}

fn sp_arguments(inputs: List<Int>) -> List<Text> {
    var words: List<Text> = []
    var i = 0
    while i < len(inputs) {
        set words = append(words, text(inputs[i]))
        set i = i + 1
    }
    return words
}

fn sp_review(folder: Text, unit: Unit, request: SpRequest, limits: Limits) -> SpAudit {
    scene = request.scene
    literals = sp_literals(unit, scene)
    var inputs = vr_first(scene.params)
    var count = 0
    while count < request.total {
        var expected: List<Text> = []
        var size = 0
        var batch = 0
        first = inputs
        while batch < request.total - count and batch < 128 and size < 131072 {
            stopped = gs_limit(limits, -1, -1)
            if stopped != "" {
                return SpAudit(count, [], "", stopped)
            }
            actual = tu_observe(unit, scene, inputs, false)
            if actual.path.error.code != "" {
                return SpAudit(count + batch + 1, inputs, "ScenarioFailed", "")
            }
            line = sp_history(scene, actual.path, literals) + "\t" + sp_reference(unit, scene, inputs, actual.path)
            set expected = append(expected, line)
            set size = size + byte_count(line)
            set inputs = tu_next(scene.params, inputs)
            set batch = batch + 1
        }
        run = app_execute(folder, 0, "batch", [text(count), text(batch)], limits)
        if run.status < 0 {
            return SpAudit(count, [], "", run.diagnostic_text)
        }
        if run.status != 0 or run.diagnostic_text != "" or run.output != text_join(expected, "\n") + "\n" {
            var witness = first
            var i = 0
            while i < batch {
                single = app_execute(folder, 0, "batch", [text(count + i), "1"], limits)
                if single.status < 0 {
                    return SpAudit(count, [], "", single.diagnostic_text)
                }
                if single.status != 0 or single.diagnostic_text != "" or single.output != expected[i] + "\n" {
                    return SpAudit(count + i + 1, witness, "SpecializationMismatch", "")
                }
                set witness = tu_next(scene.params, witness)
                set i = i + 1
            }
            return SpAudit(count + batch, first, "BatchMismatch", "")
        }
        set count = count + batch
    }
    return SpAudit(count, [], "", gs_limit(limits, -1, -1))
}

fn sp_audit(folder: Text, unit: Unit, request: SpRequest, limits: Limits) -> SpAudit {
    if not os_measure_open() {
        return SpAudit(0, [], "", "Could not reserve shared measurement memory")
    }
    if os_child() {
        if not os_measure_quiet() {
            failed = os_done(2)
        }
        audit = sp_review(folder, unit, request, limits)
        payload = "[" + text(audit.checked) + "," + gs_ints(audit.inputs) + "," + j_quote(audit.failure) + "," + j_quote(audit.stop) + "]"
        quit = tu_send(0, payload, false)
    }
    raw = os_measure_result(0)
    closed = os_measure_close()
    if os_child_status() != 0 or raw == "" {
        return SpAudit(0, [], "", "The specialization check did not return a result")
    }
    parts = j_array(raw)
    return SpAudit(j_num(parts[0]), tu_numbers(parts[1]), j_str(parts[2]), j_str(parts[3]))
}
