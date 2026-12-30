record PrSource {
    source: Text,
    name: Text,
    error: Issue
}

fn pr_invalid(message: Text) -> PrSource {
    return PrSource("", "", ev_driver_error("ProbeArguments", message))
}

fn pr_fresh(file: File, base: Text) -> Text {
    var name = base
    var i = 0
    while i < len(file.tokens) {
        if word(file, i) == name {
            set name = name + "_"
            set i = 0
        } else {
            set i = i + 1
        }
    }
    return name
}

fn pr_integer(s: Text) -> Val {
    var raw = s
    if j_char(raw, 0) == 43 {
        set raw = slice(raw, 1, byte_count(raw))
        if not digit(j_char(raw, 0)) {
            return ev_none()
        }
    }
    if not j_int(raw) {
        return ev_none()
    }
    n = j_num(raw)
    if n == -9223372036854775807 - 1 {
        return ev_none()
    }
    return ev_int(n)
}

fn pr_prepare(unit: Unit, name: Text, args: List<Text>) -> PrSource {
    slot = gs_lookup(unit, name)
    if slot < 0 {
        return pr_invalid("Unknown function `" + name + "`.")
    }
    d = unit.decls[slot]
    if d.tag != "fn" {
        message = "`" + name + "` is a " + check_label(d.tag) + "."
        return PrSource("", "", Issue("Driver", "NotAFunction", message, d.position, d.position + 1, []))
    }
    var keys: List<Text> = []
    var values: List<Text> = []
    var taken: List<Bool> = []
    var i = 0
    while i < len(args) {
        arg = args[i]
        split = gs_find(arg, "=")
        if split < 0 {
            return pr_invalid("Use --arg name=value or --arg name=low..high.")
        }
        key = slice(arg, 0, split)
        if gs_has(keys, key) {
            return pr_invalid("Duplicate argument `" + key + "`.")
        }
        set keys = append(keys, key)
        set values = append(values, slice(arg, split + 1, byte_count(arg)))
        set taken = append(taken, false)
        set i = i + 1
    }
    scenario_name = pr_fresh(unit.file, "_probe")
    result_name = pr_fresh(unit.file, "_probe_result")
    var source = unit.file.source + "\n\nscenario " + scenario_name + " {\n"
    var actual: List<Text> = []
    set i = 0
    while i < len(d.params) {
        p = d.params[i]
        var j = 0
        while j < len(keys) and keys[j] != p.name {
            set j = j + 1
        }
        if j == len(keys) {
            return pr_invalid("Supply --arg " + p.name + "=VALUE for parameter " + p.name + " of type " + p.kind + ".")
        }
        set taken = put(taken, j, true)
        raw = values[j]
        split = gs_find(raw, "..")
        if p.kind == "Int" and split >= 0 {
            first = slice(raw, 0, split)
            last = slice(raw, split + 2, byte_count(raw))
            low = pr_integer(first)
            high = pr_integer(last)
            if low.tag != 1 {
                return pr_invalid("Invalid range bound `" + first + "` on " + p.name + ".")
            }
            if high.tag != 1 {
                return pr_invalid("Invalid range bound `" + last + "` on " + p.name + ".")
            }
            if low.num > high.num {
                return pr_invalid("Range for " + p.name + " must be ascending.")
            }
            set source = source + "    choose " + p.name + " in " + text(low.num) + ".." + text(high.num) + "\n"
            set actual = append(actual, p.name)
        } else {
            parsed = pr_literal(raw, 0, p.kind)
            if parsed.after < 0 or j_ws(raw, parsed.after) != byte_count(raw) {
                return pr_invalid("Supply a JSON value expressible as a Hellfire " + p.kind + " for " + p.name + ".")
            }
            set actual = append(actual, parsed.source)
        }
        set i = i + 1
    }
    var unknown = -1
    set i = 0
    while i < len(keys) {
        if not taken[i] and (unknown < 0 or model_text_less(keys[i], keys[unknown])) {
            set unknown = i
        }
        set i = i + 1
    }
    if unknown >= 0 {
        return pr_invalid("Unknown parameter `" + keys[unknown] + "` for " + name + ".")
    }
    set source = source + "    " + result_name + " = " + name + "(" + text_join(actual, ", ") + ")\n}\n"
    return PrSource(source, scenario_name, gs_no_issue())
}

fn pr_run(unit: Unit, name: Text, args: List<Text>, limits: Limits, save: Text, json: Bool) -> GsOutput {
    filename = gs_context_file(os_current())
    generated = pr_prepare(unit, name, args)
    if generated.error.code != "" {
        return gs_problem(filename, unit.file.source, gs_issue(unit.file, generated.error), json)
    }
    checked = ev_engine(syn_compile(generated.source), len(unit.code) > 0)
    subset = vr_scan(checked, [generated.name], limits, vr_blank(), "", true)
    report = subset.report
    if report.error.code != "" {
        return gs_problem(filename, unit.file.source, gs_issue(checked.file, report.error), json)
    }
    if report.status == "FAIL" and save != "" {
        saved = gs_save(save, gs_verification_trace(checked, report, limits))
    }
    status = gs_exit(report.status)
    test = report.scenarios[0]
    var parameter = ""
    if len(test.choices) == 1 {
        set parameter = test.choices[0].name
    }
    if json {
        return GsOutput(status, pr_json(unit, name, args, checked, parameter, subset))
    }
    var out = "Function " + name + "(" + text_join(args, ", ") + ")\n" + vr_render_file(checked, report, filename)
    var i = 0
    while i < len(subset.intervals) {
        interval = subset.intervals[i]
        set out = out + "\n  " + parameter + "=" + text(interval.low)
        if interval.low != interval.high {
            set out = out + ".." + text(interval.high)
        }
        set out = out + "   " + interval.diagnostic.code
        set i = i + 1
    }
    if subset.truncated {
        set out = out + "\nShowing the first 128 failure intervals."
    }
    if len(test.failures) > 0 {
        set out = out + "\n" + gs_explain(filename, unit.file.source, gs_issue(checked.file, test.failures[0].diagnostic))
    }
    if save != "" and report.status == "FAIL" {
        set out = out + "\nTrace saved to " + save
    }
    return GsOutput(status, out)
}

fn pr_json(unit: Unit, name: Text, args: List<Text>, checked: Unit, parameter: Text, subset: VrCompared) -> Text {
    var intervals: List<Text> = []
    var i = 0
    while i < len(subset.intervals) {
        interval = subset.intervals[i]
        issue = interval.diagnostic
        site = gs_span_json(checked.file, issue.start, issue.after)
        set intervals = append(intervals, "{\"parameter\":" + j_quote(parameter) + ",\"low\":" + text(interval.low) + ",\"high\":" + text(interval.high) + ",\"code\":" + j_quote(issue.code) + ",\"site\":" + site + "}")
        set i = i + 1
    }
    return "{\"status\":" + j_quote(subset.report.status) + ",\"function\":" + j_quote(name) + ",\"arguments\":" + gs_strings(args) + ",\"source_id\":" + j_quote(gs_id(unit.file.source)) + ",\"failures_by_range\":" + j_join(intervals) + ",\"ranges_truncated\":" + text(subset.truncated) + ",\"verification\":" + vr_json(checked, subset.report) + "}"
}
