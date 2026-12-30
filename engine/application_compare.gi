fn app_model_compare_options(args: GsArgs) -> Bool {
    if gs_flag(args, "without") and gs_flag(args, "save-witnesses") {
        fail("Arguments  Use --save-witnesses with a candidate model.")
    }
    var i = 0
    while i < len(args.flags) {
        key = args.flags[i]
        if gs_has(["entry", "candidate-entry", "workloads", "inputs", "arg", "cases", "challenge", "expect-difference", "max-slowdown-percent"], key) {
            fail("Arguments  --" + key + " applies to native functions. Supply scenario constraints for a model.")
        }
        set i = i + 1
    }
    return true
}

fn app_forwarded(helper: Definition) -> Text {
    var forwarded = ""
    var field = 0
    while field < len(helper.fields) {
        parameter = helper.fields[field]
        if helper.result == parameter.kind {
            if forwarded != "" {
                return ""
            }
            set forwarded = parameter.name
        }
        set field = field + 1
    }
    return forwarded
}

fn app_replace_body(program: Program, entry: Definition, helper: Definition, replacement: Text) -> Text {
    if helper.name == entry.name or helper.body == helper.end or replacement == "" {
        fail("UnsupportedBypass  Choose a helper with exactly one parameter of its return type. Use a candidate file for other edits.")
    }
    roots = native_roots(program, entry.name)
    var i = 0
    while i < len(roots) and program.definitions[roots[i]].name != helper.name {
        set i = i + 1
    }
    if i == len(roots) {
        fail("UnreachableHelper  " + entry.name + " has no call path to " + helper.name + ".")
    }
    file = program.file
    start = token_start(file, helper.body)
    after = token_start(file, helper.end - 1) + 1
    return slice(file.source, 0, start) + "{ return " + replacement + " }" + slice(file.source, after, byte_count(file.source))
}

fn app_prepare_compare(folder: Text, program: Program, entry: Definition, args: GsArgs) -> Int {
    var candidate = ""
    var path = args.file
    if args.action == "explain" {
        set candidate = impact_trial(folder, program, entry, gs_opt(args, "why"))
    } else if gs_flag(args, "without") {
        helper = app_entry(program, gs_opt(args, "without"))
        forwarded = app_forwarded(helper)
        set candidate = app_replace_body(program, entry, helper, forwarded)
        marked = app_save(folder + "/forwarded", forwarded)
    } else if len(args.extra) == 0 {
        set candidate = os_read(folder + "/original.gi")
    } else {
        set path = args.extra[0]
        set candidate = app_source(GsArgs("compare", path, [], args.flags, args.values, args.json, false))
    }
    compiled = app_candidate(folder, entry, gs_option(args, "candidate-entry", entry.name), candidate, path, "candidate", 1)
    saved = app_save(folder + "/count", "2")
    return 0
}

fn app_compare_traces(work: Text, folder: Text, entry: Definition, difference: AppDifference) -> Text {
    if folder == "" or difference.inputs == "" {
        return "null"
    }
    if not os_mkdir(folder) {
        fail("FileError  Choose a new directory for the comparison. " + folder)
    }
    original = app_call_record(os_read(work + "/original.gi"), entry.name, entry.result, difference.inputs, difference.expected)
    candidate = app_call_record(os_read(work + "/1.gi"), os_read(work + "/1.entry"), entry.result, difference.inputs, difference.actual)
    a = gs_save(cp_filename(folder, "original.gtrace"), original)
    b = gs_save(cp_filename(folder, "candidate.gtrace"), candidate)
    return "{\"original\":" + a + ",\"candidate\":" + b + "}"
}

fn app_cost_delta(name: Text, original: Int, candidate: Int) -> Text {
    return j_quote(name) + ":{\"original\":" + text(original) + ",\"candidate\":" + text(candidate) + ",\"delta\":" + text(candidate - original) + "}"
}

fn app_compare_cost(folder: Text, domain: AppInputs, sample: AppInvocation, limits: Limits) -> Text {
    if sample.expected.status != 0 {
        return "null"
    }
    left = app_execute(folder, 0, "counted", sample.values, limits)
    right = app_execute(folder, 1, "counted", sample.values, limits)
    a = app_counts(left, sample.expected)
    b = app_counts(right, sample.expected)
    if len(a) != 4 or len(b) != 4 {
        return "null"
    }
    var raw = "{\"inputs\":" + app_input_json(domain, sample.values)
    names = ["allocations", "requested_bytes", "heap_allocations", "heap_requested_bytes"]
    var i = 0
    while i < 4 {
        set raw = raw + "," + app_cost_delta(names[i], a[i], b[i])
        set i = i + 1
    }
    return raw + "}"
}

fn app_compare(folder: Text, entry: Definition, args: GsArgs, schedule: AppSchedule) -> GsOutput {
    generated = gs_flag(args, "challenge")
    var limits = gs_limits(args)
    if (generated or args.action == "explain") and limits.timeout < 0 {
        set limits = Limits(-1, -1, -1, 5000000000, limits.memory_bytes, limits.started)
    }
    timed = app_timing_count(args, schedule)
    checks = app_check_cases(folder, schedule, limits, ["", ""], true, timed)
    difference = checks.differences[1]
    changed = difference.inputs != ""
    expected = gs_flag(args, "expect-difference")
    var bounded = true
    var i = 0
    while generated and i < len(entry.fields) and bounded {
        set bounded = entry.fields[i].kind == "Bool"
        set i = i + 1
    }
    var complete = bounded and text(checks.visits) == schedule.total
    var status = "MATCH"
    var code = 0
    var stopped = checks.stopped
    if changed {
        set status = "DIFFERENT"
        set code = 1
        if expected {
            set code = 0
        }
        if not complete {
            set stopped = "first difference"
        }
    } else if not complete {
        set status = "INCOMPLETE"
        set code = 3
        if stopped == "" {
            set stopped = "case limit"
            if generated and text(checks.visits) == schedule.total {
                set stopped = "generated probes exhausted"
            }
        }
    } else if expected {
        set code = 1
    }
    var skip = stopped
    if changed {
        set skip = "different behavior"
    }
    var timing = AppTiming("", 0, "null", "")
    if timed > 0 {
        tolerance = j_num(os_read(folder + "/compare-clock"))
        set timing = app_compare_timing(folder, schedule.domain, checks.workloads, timed, tolerance, limits, skip)
        if not changed and timing.stopped != "" {
            set status = "INCOMPLETE"
            set complete = false
            set stopped = timing.stopped
            set code = 3
        } else if timing.violations > 0 {
            set status = "REGRESSION"
            set code = 1
        }
    }
    size_a = j_num(gs_trim(os_read(folder + "/0.size")))
    size_b = j_num(gs_trim(os_read(folder + "/1.size")))
    var costs = "null"
    if not changed and checks.success.expected.status == 0 and checks.stopped == "" and timing.stopped == "" {
        set costs = app_compare_cost(folder, schedule.domain, checks.success, limits)
    }
    destination = gs_opt(args, "save-witnesses")
    traces = app_compare_traces(folder, destination, entry, difference)
    helper = gs_opt(args, "without")
    var forwarded = ""
    if helper != "" {
        set forwarded = os_read(folder + "/forwarded")
    }
    var data = "{\"status\":" + j_quote(status) + ",\"mode\":\"native_compare\",\"function\":" + j_quote(entry.name) + ",\"identity_bypass\":" + gs_optional(helper)
    set data = data + ",\"forwarded_parameter\":" + gs_optional(forwarded)
    other = gs_option(args, "candidate-entry", entry.name)
    set data = data + ",\"candidate_function\":" + j_quote(other)
    set data = data + ",\"original_id\":" + j_quote(os_read(folder + "/0.identity")) + ",\"candidate_id\":" + j_quote(os_read(folder + "/1.identity"))
    var total = vr_count(schedule.total)
    var sampling = "declared"
    if generated {
        if not bounded {
            set total = "null"
        }
        set sampling = "challenge"
    }
    set data = data + ",\"sampling\":" + j_quote(sampling) + ",\"checked\":" + text(checks.visits) + ",\"total\":" + total + ",\"complete\":" + text(complete) + ",\"proven\":false"
    set data = data + ",\"original_failures\":" + text(checks.failures) + ",\"stopped_by\":" + gs_optional(stopped) + ",\"counterexample\":" + app_difference(difference, entry.result)
    if expected {
        set data = data + ",\"expect_difference\":true,\"expectation_met\":" + text(changed)
    }
    if timed > 0 {
        set data = data + ",\"timing\":" + timing.data
    }
    set data = data + ",\"traces\":" + traces + "," + app_cost_delta("executable_bytes", size_a, size_b) + ",\"allocation_sample\":" + costs + "}"
    if traces != "null" {
        if args.action == "explain" {
            set data = "{\"mutation\":" + os_read(folder + "/mutation") + "," + slice(data, 1, byte_count(data))
        }
        manifest = gs_save(cp_filename(destination, "report.json"), data)
    }
    if args.json {
        return GsOutput(code, data)
    }
    var shown = status + "   " + entry.name + "   " + vr_group(text(checks.visits)) + " of " + vr_group(schedule.total) + " calls compared"
    if generated {
        set shown = status + "   " + entry.name + "   " + gs_quantity(checks.visits, "generated probe")
    }
    if other != entry.name {
        set shown = shown + "\nCompared " + entry.name + " with " + other + " by argument position."
    }
    if helper != "" {
        set shown = shown + "\nReplaced the body of " + helper + " with return " + forwarded + ". All call arguments still run."
    }
    if changed {
        set shown = shown + "\n" + app_change(difference, entry.result)
        if expected {
            set shown = shown + "\nThe required difference was observed."
        }
    } else if expected {
        set shown = shown + "\nA distinguishing input was required. None was found among the checked calls."
    } else {
        set shown = shown + "\nCompared exit status, output and diagnostics on these inputs only. General equivalence remains unproven."
    }
    if checks.failures > 0 {
        set shown = shown + "\n" + gs_quantity(checks.failures, "original call") + " failed."
    }
    if status == "INCOMPLETE" {
        set shown = shown + "\nStopped by " + stopped + "."
    }
    set shown = shown + timing.shown
    set shown = shown + "\nExecutable bytes   " + text(size_a) + " → " + text(size_b)
    if costs != "null" {
        requests = j_get(costs, "allocations")
        requested = j_get(costs, "requested_bytes")
        set shown = shown + "\nAllocation requests on " + exp_input_preview(j_get(costs, "inputs"), schedule.domain.ranges) + "   " + j_get(requests, "original") + " → " + j_get(requests, "candidate")
        set shown = shown + "\nRequested bytes   " + j_get(requested, "original") + " → " + j_get(requested, "candidate")
    }
    if traces != "null" {
        set shown = shown + "\nReplay either call with hellfire replay and its .gtrace file in " + destination + "."
    }
    return GsOutput(code, shown)
}
