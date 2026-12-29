fn ex_seed(n: Int) -> Text {
    if n < 0 {
        return vr_diff("18446744073709551616", vr_magnitude(n))
    }
    return text(n)
}

fn ex_optional(s: Text) -> Text {
    if s == "" {
        return "null"
    }
    return j_quote(s)
}

fn ex_limit_json(n: Int) -> Text {
    if n < 0 {
        return "null"
    }
    return text(n)
}

fn ex_source(unit: Unit, term: Term) -> Text {
    return gs_span(unit.file, term.start, term.after)
}

fn ex_parameters(decl: Decl) -> List<Text> {
    var items: List<Text> = []
    var i = 0
    while i < len(decl.params) {
        param = decl.params[i]
        var kind = param.kind
        if len(param.ranges) > 0 {
            span = param.ranges[0]
            set kind = param.domain + " (" + text(span.low) + ".." + text(span.high) + ")"
        }
        set items = append(items, param.name + ": " + kind)
        set i = i + 1
    }
    return items
}

fn ex_json_event(unit: Unit, spec: ExEvent) -> Text {
    rule = spec.rule
    var ranges: List<Text> = []
    var i = 0
    while i < len(rule.ranges) {
        bounds = rule.ranges[i]
        set ranges = append(ranges, "[" + text(bounds.low) + "," + text(bounds.high) + "]")
        set i = i + 1
    }
    args = gs_strings(ex_parameters(unit.decls[spec.decl]))
    filter = ex_optional(ex_source(unit, rule.condition))
    return "{\"step\":" + j_quote(rule.name) + ",\"parameters\":" + args + ",\"ranges\":" + j_join(ranges) + ",\"filter\":" + filter + ",\"sampled\":" + text(spec.sampled) + "}"
}

fn ex_json_settings(unit: Unit, settings: ExSettings) -> Text {
    opts = settings.options
    var events: List<Text> = []
    var i = 0
    while i < len(settings.events) {
        set events = append(events, ex_json_event(unit, settings.events[i]))
        set i = i + 1
    }
    var out = "{\"plan\":" + ex_optional(settings.plan) + ",\"depth\":" + text(settings.horizon) + ",\"futures\":" + text(settings.budget)
    set out = out + ",\"events\":" + j_join(events) + ",\"omitted_steps\":" + gs_strings(settings.omitted_steps) + ",\"checks\":" + gs_strings(settings.checks)
    set out = out + ",\"models\":" + ex_json_models(settings.models) + ",\"required_models\":" + gs_strings(opts.required)
    set out = out + ",\"generation\":{\"seed\":" + ex_seed(opts.seed) + ",\"max_text\":" + text(opts.max_text) + ",\"max_list\":" + text(opts.max_list) + "}"
    set out = out + ",\"generator_version\":\"boundary-sampling/1\",\"search_version\":" + j_quote(settings.search_version)
    set out = out + ",\"max_steps\":" + ex_limit_json(opts.limits.max_steps) + ",\"max_frontier\":" + text(opts.max_frontier)
    return out + ",\"timeout_ns\":" + ex_limit_json(opts.limits.timeout) + ",\"memory_bytes\":" + ex_limit_json(opts.limits.memory_bytes) + "}"
}

fn ex_json_failures(unit: Unit, failures: List<ExViolation>) -> Text {
    var groups: List<Text> = []
    var i = 0
    while i < len(failures) {
        group = failures[i]
        var item = "{\"diagnostic\":" + gs_issue(unit.file, group.diagnostic) + ",\"histories\":" + text(group.histories)
        set item = item + ",\"inputs\":" + ex_json_inputs(group.inputs) + ",\"committed\":" + gs_world(unit, group.committed)
        set groups = append(groups, item + ",\"candidate\":" + gs_world(unit, group.candidate) + "}")
        set i = i + 1
    }
    return j_join(groups)
}

fn ex_json_selections(items: List<ExSelection>) -> Text {
    if len(items) == 0 {
        return ""
    }
    var out = ",\"selections\":["
    var i = 0
    while i < len(items) {
        selected = items[i]
        if i > 0 {
            set out = out + ","
        }
        set out = out + "{\"prefix\":" + text(selected.prefix) + ",\"parent\":" + text(selected.parent) + ",\"input\":" + ex_json_input(selected.input) + "}"
        set i = i + 1
    }
    return out + "]"
}

fn ex_json_common(unit: Unit, settings: ExSettings, status: Text, complete: Bool, attempts: Int, deepest: Int, sampled: Bool, stop: Text) -> Text {
    var out = "{\"settings\":" + ex_json_settings(unit, settings) + ",\"program_id\":" + j_quote(gs_id(unit.file.source)) + ",\"language_version\":\"0.2\""
    set out = out + ",\"status\":" + j_quote(status) + ",\"complete\":" + text(complete) + ",\"attempts\":" + text(attempts)
    return out + ",\"deepest_attempt\":" + text(deepest) + ",\"sampled\":" + text(sampled) + ",\"stopped_by\":" + ex_optional(stop)
}

fn ex_json_problems(unit: Unit, startup: Issue, configuration: Issue, invalid: List<ExInput>, failures: List<ExViolation>) -> Text {
    var prefix = "null"
    if configuration.code != "" {
        set prefix = ex_json_inputs(invalid)
    }
    var out = ",\"initialization_error\":" + gs_issue(unit.file, startup) + ",\"configuration_error\":" + gs_issue(unit.file, configuration)
    return out + ",\"invalid_prefix\":" + prefix + ",\"failures\":" + ex_json_failures(unit, failures)
}

fn ex_json(unit: Unit, result: Exploration) -> Text {
    if result.error.code != "" {
        return "{\"status\":\"INVALID\",\"location\":null,\"diagnostic\":" + gs_issue(unit.file, result.error) + "}"
    }
    var out = ex_json_common(unit, result.settings, result.status, result.complete, result.attempts, result.deepest_attempt, result.sampled, result.stopped_by)
    set out = out + ",\"terminal_paths\":" + text(result.terminal_paths) + ",\"passed\":" + text(result.passed) + ",\"failed\":" + text(result.failed)
    set out = out + ",\"blocked\":" + text(result.blocked) + ",\"pending_prefixes\":" + text(result.pending_prefixes)
    if result.blocked == 0 {
        set out = out + ",\"first_blocked\":null"
    } else {
        set out = out + ",\"first_blocked\":" + ex_json_inputs(result.first_blocked)
    }
    set out = out + ex_json_problems(unit, result.initialization_error, result.configuration_error, result.invalid_prefix, result.failures)
    return out + ex_json_selections(result.selections) + "}"
}
