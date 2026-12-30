fn om_event_seen(report: Exploration) -> Bool {
    return report.terminal_paths > 0 or report.attempts > 0 or report.configuration_error.code != "" or report.complete or report.stopped_by == "sampled input domain" or report.stopped_by == "step limit"
}

fn om_event_row(label: Text, result: Exploration) -> Text {
    var out = "\n  " + label + "   " + result.status + "   " + ex_number(result.terminal_paths) + " terminal   " + ex_number(result.passed) + " passed   " + ex_number(result.failed) + " failed   " + ex_number(result.blocked) + " blocked"
    if result.stopped_by != "" {
        set out = out + "   stopped by " + result.stopped_by
    }
    error = result.configuration_error
    if error.code != "" {
        set out = out + "\n    " + error.code + "  " + error.message
    }
    return out
}

fn om_history(inputs: List<ExInput>) -> Text {
    var out = ""
    var i = 0
    while i < len(inputs) {
        if i != 0 {
            set out = out + " → "
        }
        item = inputs[i]
        if len(item.call.args) == 0 {
            set out = out + item.call.name
        } else {
            set out = out + ev_show_call(item.call)
        }
        if item.outcome.name != "" {
            set out = out + " [" + item.outcome.name + "]"
        }
        set i = i + 1
    }
    return out
}

fn om_event_difference(unit: Unit, variant: Unit, removed: Decl, inputs: List<ExInput>, index: Int, json: Bool) -> Text {
    if index < 0 {
        if json {
            return "null"
        }
        return ""
    }
    calls = gs_input_calls(inputs)
    before = gs_active(gs_driver_run(unit, calls, true))
    after = gs_active(gs_driver_run(variant, calls, true))
    detail = om_difference(unit, variant, removed.name, "", before, after, json)
    if json {
        return "{\"baseline_history\":" + text(index + 1) + ",\"inputs\":" + ex_json_inputs(inputs) + detail
    }
    return "\nReplaying original history #" + ex_number(index + 1) + "   " + om_history(inputs) + detail
}

fn om_events(unit: Unit, removed: Decl, opts: Options, json: Bool) -> GsOutput {
    baseline = ex_search(unit, om_options(opts), ExWatch(false, json, removed.position, removed.value.start))
    original = baseline.report
    if original.error.code != "" {
        return gs_unit_problem(unit, original.error, json)
    }
    affected = baseline.affected
    variant = om_variant(unit, removed)
    modified = ex_gather(variant, om_options(opts), false, json).report
    if modified.error.code != "" {
        return gs_unit_problem(variant, modified.error, json)
    }
    complete = original.complete and modified.complete
    var status = "INCOMPLETE"
    if original.status == "INVALID" or modified.status == "INVALID" {
        set status = "INVALID"
    } else if complete {
        set status = "PASS"
    }
    initial = om_initial(unit, variant, original.initialization_error, modified.initialization_error, om_event_seen(original), om_event_seen(modified), json)
    difference = om_event_difference(unit, variant, removed, baseline.inputs, baseline.first, json)
    if json {
        summary = om_summary(unit, removed, status, complete, ex_json(unit, original), ex_json(variant, modified), initial, difference, text(affected))
        return GsOutput(gs_exit(status), summary + "}")
    }
    settings = original.settings
    var name = settings.plan
    if name == "" {
        set name = "<implicit>"
    }
    var out = "Without invariant " + om_name(removed.name) + "   " + gs_span(unit.file, removed.value.start, removed.value.after)
    set out = out + "\nExperiment only. Omitting this check changes the contract."
    set out = out + "\nPlan   " + name + "   depth " + ex_number(settings.horizon) + "   futures " + ex_number(settings.budget)
    set out = out + ex_restrictions(settings) + ex_describe_events(unit, settings, false)
    set out = out + om_event_row("Original search", original) + om_event_row("Independent modified search", modified)
    if len(modified.settings.checks) == 0 {
        set out = out + "\nNo invariants remain in the modified program."
    }
    if initial != "" {
        return GsOutput(gs_exit(status), out + initial)
    }
    if not complete {
        set out = out + "\nPartial coverage."
    }
    if original.terminal_paths == 0 {
        return GsOutput(gs_exit(status), out + " The original search reached no terminal histories.")
    }
    var noun = "histories"
    if original.terminal_paths == 1 {
        set noun = "history"
    }
    set out = out + "\n" + ex_number(affected) + " of " + ex_number(original.terminal_paths) + " original terminal " + noun + " stopped at " + om_name(removed.name) + "."
    return GsOutput(gs_exit(status), out + difference)
}
