fn vr_json_counts(c: VrCounts) -> Text {
    return "\"total\":" + vr_count(c.total) + ",\"covered\":" + vr_count(c.covered) + ",\"passed\":" + vr_count(c.passed) + ",\"failed\":" + vr_count(c.failed) + ",\"step_attempts\":" + text(c.step_attempts) + ",\"failing_prefixes\":" + text(c.failing_prefixes)
}

fn vr_json_scenario(file: File, result: VrScenario) -> Text {
    var choices: List<Text> = []
    var i = 0
    while i < len(result.choices) {
        choice = result.choices[i]
        bounds = choice.ranges[0]
        set choices = append(choices, "{\"name\":" + j_quote(choice.name) + ",\"low\":" + text(bounds.low) + ",\"high\":" + text(bounds.high) + "}")
        set i = i + 1
    }
    var failures: List<Text> = []
    set i = 0
    while i < len(result.failures) {
        group = result.failures[i]
        error = group.diagnostic
        site = gs_span_json(file, error.start, error.after)
        set failures = append(failures, "{\"code\":" + j_quote(error.code) + ",\"site\":" + site + ",\"assignments\":" + vr_count(group.assignments) + ",\"witness\":" + gs_ints(group.witness) + ",\"last_committed_tick\":" + text(group.last_committed_tick) + ",\"diagnostic\":" + gs_issue(file, error) + "}")
        set i = i + 1
    }
    var out = "{\"name\":" + j_quote(result.name) + ",\"choices\":" + j_join(choices) + ",\"status\":" + j_quote(result.status) + "," + vr_json_counts(result.counts) + ",\"failures\":" + j_join(failures)
    if result.sampled {
        var tuples: List<Text> = []
        set i = 0
        while i < len(result.sampled_inputs) {
            set tuples = append(tuples, gs_ints(result.sampled_inputs[i]))
            set i = i + 1
        }
        set out = out + ",\"sampled_inputs\":" + j_join(tuples)
    }
    return out + "}"
}

fn vr_json(unit: Unit, report: VrReport) -> Text {
    if report.error.code != "" {
        return "{\"status\":\"INVALID\",\"error\":" + gs_issue(unit.file, report.error) + "}"
    }
    var rendered: List<Text> = []
    var i = 0
    while i < len(report.scenarios) {
        set rendered = append(rendered, vr_json_scenario(unit.file, report.scenarios[i]))
        set i = i + 1
    }
    var out = "{\"status\":" + j_quote(report.status) + ",\"program_id\":" + j_quote(gs_id(unit.file.source)) + ",\"language_version\":\"0.2\",\"complete\":" + text(report.complete) + "," + vr_json_counts(report.counts) + ",\"scenarios\":" + j_join(rendered)
    if report.stopped_by != "" {
        set out = out + ",\"stopped_by\":" + j_quote(report.stopped_by)
    }
    if report.initialization_error.code != "" {
        set out = out + ",\"initialization_error\":" + gs_issue(unit.file, report.initialization_error)
    }
    return out + "}"
}

fn vr_counts_text(c: VrCounts) -> Text {
    return vr_group(c.covered) + " / " + vr_group(c.total) + " covered   " + vr_group(c.passed) + " passed   " + vr_group(c.failed) + " failed"
}

fn vr_tuple(inputs: List<Int>) -> Text {
    var out = "("
    var i = 0
    while i < len(inputs) {
        if i > 0 {
            set out = out + ", "
        }
        set out = out + text(inputs[i])
        set i = i + 1
    }
    return out + ")"
}

fn vr_location(file: File, filename: Text, pos: Int) -> Text {
    if pos < 0 or pos >= len(file.tokens) {
        return ""
    }
    address = location(file.source, file.tokens[pos].offset)
    return filename + ":" + slice(address, 0, byte_count(address) - 2)
}

fn vr_render_file(unit: Unit, report: VrReport, filename: Text) -> Text {
    if report.error.code != "" {
        return gs_message(unit.file, report.error)
    }
    var out = report.status + "  " + filename
    if len(report.scenarios) > 1 {
        set out = out + "   " + text(len(report.scenarios)) + " scenarios   " + vr_counts_text(report.counts)
    }
    var i = 0
    while i < len(report.scenarios) {
        result = report.scenarios[i]
        set out = out + "\n  " + result.status + "  " + result.name + "  " + vr_counts_text(result.counts)
        var j = 0
        if len(result.choices) != 0 {
            set out = out + "\n  "
        }
        while j < len(result.choices) {
            choice = result.choices[j]
            bounds = choice.ranges[0]
            set out = out + "  " + choice.name + "=" + text(bounds.low) + ".." + text(bounds.high)
            set j = j + 1
        }
        set j = 0
        while j < len(result.failures) {
            group = result.failures[j]
            error = group.diagnostic
            var noun = "assignments"
            if group.assignments == "1" {
                set noun = "assignment"
            }
            var order = "witness"
            if j == 0 and report.complete {
                set order = "earliest witness"
            } else if j == 0 {
                set order = "first observed"
            }
            set out = out + "\n    " + error.code + "  " + vr_group(group.assignments) + " " + noun + "  " + order + " " + vr_tuple(group.witness) + "  " + vr_location(unit.file, filename, error.start)
            set j = j + 1
        }
        set i = i + 1
    }
    c = report.counts
    set out = out + "\n" + vr_group(text(c.step_attempts)) + " step attempt"
    if c.step_attempts != 1 {
        set out = out + "s"
    }
    set out = out + "   " + vr_group(text(c.failing_prefixes)) + " failing prefix"
    if c.failing_prefixes != 1 {
        set out = out + "es"
    }
    if report.stopped_by != "" {
        set out = out + "\nCoverage incomplete. Stopped by " + report.stopped_by + "."
    }
    if report.initialization_error.code != "" {
        set out = out + "\nInitialization failed before tick 0. No scenario ran.\n" + gs_message(unit.file, report.initialization_error)
    }
    return out + "\nHellfire 0.2  " + gs_id(unit.file.source)
}

fn vr_render(unit: Unit, report: VrReport) -> Text {
    return vr_render_file(unit, report, "<input>")
}
