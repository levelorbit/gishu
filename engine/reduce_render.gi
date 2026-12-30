fn red_json(result: RedResult) -> Text {
    var out = "{\"changed\":" + text(result.changed) + ",\"attempts\":" + text(result.attempts) + ",\"budget\":" + text(result.budget)
    set out = out + ",\"exhausted\":" + text(result.attempts >= result.budget) + ",\"cancelled\":" + text(result.cancelled)
    return out + ",\"original_inputs\":" + ex_json_inputs(result.before) + ",\"reduced_inputs\":" + ex_json_inputs(result.after) + "}"
}

fn red_show(result: RedResult) -> Text {
    var out = "\nUnchanged"
    if result.changed {
        set out = "\nReduced"
    }
    set out = out + "   " + ex_show_history(result.after) + "\n" + ex_count(result.attempts, "trial replay") + "   budget " + ex_number(result.budget)
    if result.cancelled {
        return out + "   cancelled"
    }
    if result.attempts >= result.budget {
        return out + "   budget reached"
    }
    return out
}

fn red_trace(unit: Unit, settings: ExSettings, result: RedResult, reduced: Bool) -> Text {
    var run = result.original
    var inputs = result.before
    var record_data = "null"
    if reduced {
        set run = result.reduced
        set inputs = result.after
        set record_data = "{\"original_inputs\":" + ex_json_inputs(result.before) + ",\"original\":" + gs_record(unit, gs_active(result.original), "")
        set record_data = record_data + ",\"budget\":" + text(result.budget) + ",\"attempts\":" + text(result.attempts) + "}"
    }
    search = "{\"settings\":" + ex_json_settings(unit, settings) + ",\"inputs\":" + ex_json_inputs(inputs) + ",\"reduction\":" + record_data + "}"
    return gs_trace(unit, run, search, "null")
}

fn red_save(unit: Unit, settings: ExSettings, result: RedResult, reduced: Bool, file: Text) -> Text {
    if file == "" {
        return "null"
    }
    raw = red_trace(unit, settings, result, reduced)
    verified = gs_replay_record(unit, raw)
    return gs_save(file, raw)
}

fn gs_explore(unit: Unit, args: GsArgs) -> GsOutput {
    original = gs_opt(args, "save-failure")
    reduced = gs_opt(args, "save-reduced")
    budget = gs_number(args, "shrink-budget", 128)
    if original != "" and original == reduced {
        fail("ConflictingOutputs  Use distinct paths for the original and the reduced trace.")
    }
    report = ex_gather(unit, gs_options(args), false, args.json).report
    if report.error.code != "" {
        fail(gs_fault(unit.file, report.error))
    }
    var out = ""
    if args.json {
        set out = ex_json(unit, report)
    } else {
        set out = ex_describe(unit, report, args.file)
    }
    if len(report.failures) == 0 {
        if report.status == "FAIL" and report.initialization_error.code != "" and original != "" {
            saved = gs_save(original, gs_startup_trace(unit, report.settings, report.initialization_error))
            if args.json {
                set out = gs_extend(out, "\"trace\":" + saved)
            } else {
                set out = out + "\nTrace saved to " + original
            }
        }
        return GsOutput(gs_exit(report.status), out)
    }
    failure = report.failures[0]
    result = red_reduce(unit, report.settings, failure.inputs, budget)
    if not gs_same_failure(unit, gs_active(result.original).error, failure.diagnostic) {
        fail("ReplayMismatch  The first failure did not reproduce on its recorded inputs.")
    }
    trace = red_save(unit, report.settings, result, false, original)
    minimized = red_save(unit, report.settings, result, true, reduced)
    if args.json {
        view = gs_view_json(unit, result.original, [], -1, true)
        fields = "\"witness\":" + view + ",\"trace\":" + trace + ",\"reduced_trace\":" + minimized + ",\"reduction\":" + red_json(result)
        set out = gs_extend(out, fields)
    } else {
        if report.complete {
            set out = out + "\n\nShortest failing history"
        } else {
            set out = out + "\n\nFirst observed failure"
        }
        set out = out + "   " + ex_show_history(failure.inputs) + "\n" + gs_view_text(unit, args.file, result.original, [], -1, true)
        if budget > 0 {
            set out = out + red_show(result)
        }
        if original != "" {
            set out = out + "\nOriginal trace saved to " + original
        }
        if reduced != "" {
            set out = out + "\nTrace with both histories saved to " + reduced
        }
    }
    return GsOutput(gs_exit(report.status), out)
}

fn gs_shrink(unit: Unit, args: GsArgs, trace: Text, run: GsRun) -> GsOutput {
    if len(run.paths) != 1 {
        fail("UnsupportedHistory  Shrink a single failing driver history or search result. This trace has forks.")
    }
    plan = gs_opt(args, "plan")
    search = j_get(trace, "search")
    if search != "" and search != "null" {
        frozen = j_get(search, "settings")
        if plan != "" and plan != j_str(j_get(frozen, "plan")) {
            fail("PlanMismatch  The trace must be reduced under its original plan.")
        }
        settings = gs_frozen_settings(unit, frozen, j_get(search, "goal"))
        return gs_reduce_history(unit, args, settings, ex_inputs(j_get(search, "inputs")))
    } else if run.name == "" {
        var inputs: List<ExInput> = []
        frames = gs_active(run).frames
        var i = 0
        while i < len(frames) {
            if frames[i].call.name != "" {
                set inputs = append(inputs, ExInput(frames[i].call, ex_no_outcome()))
            }
            set i = i + 1
        }
        var horizon = len(inputs)
        if horizon == 0 {
            set horizon = 1
        }
        base = gs_defaults()
        opts = Options(plan, horizon, base.budget, base.max_frontier, base.seed, base.max_text, base.max_list, base.models, base.required, base.limits)
        return gs_reduce_history(unit, args, ex_settings(unit, opts), inputs)
    }
    fail("UnsupportedHistory  Shrink a failing exploration trace or a single driver history. Scenario checks and forks cannot be dropped.")
}

fn gs_reduce_history(unit: Unit, args: GsArgs, settings: ExSettings, inputs: List<ExInput>) -> GsOutput {
    if settings.error.code != "" {
        fail(gs_fault(unit.file, settings.error))
    }
    budget = gs_number(args, "budget", gs_number(args, "shrink-budget", 256))
    result = red_reduce(unit, settings, inputs, budget)
    target = gs_opt(args, "save-reduced")
    saved = red_save(unit, settings, result, true, target)
    id = gs_id(unit.file.source)
    if args.json {
        var out = "{\"status\":\"PASS\",\"program_id\":" + j_quote(id) + ",\"settings\":" + ex_json_settings(unit, settings)
        set out = out + ",\"reduction\":" + red_json(result) + ",\"recorded\":" + gs_view_json(unit, result.reduced, [], -1, true)
        return GsOutput(0, out + ",\"reduced_trace\":" + saved + "}")
    }
    var message = "MATCH  " + args.file + "   " + id + "\nOriginal   " + ex_show_history(result.before) + red_show(result)
    set message = message + "\n\n" + gs_view_text(unit, args.file + " [embedded]", result.reduced, [], -1, true)
    if target != "" {
        set message = message + "\nTrace with both histories saved to " + target
    }
    return GsOutput(0, message)
}
