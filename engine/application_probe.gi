record AppInterval {
    low: Int,
    high: Int,
    code: Text,
    message: Text
}

fn app_status(message: Text) -> Text {
    if gs_has(["Bounds", "Overflow", "DivideByZero", "Utf8Boundary", "StackLimit", "InvalidUtf8", "OutOfMemory"], message) {
        return message
    }
    return "FunctionFailed"
}

fn app_trace_fields(trace: Text) -> Bool {
    shape = gs_fields(trace, ["kind", "trace_version", "language_version", "source", "program_id", "function", "arguments", "observed"], 8)
    observed = gs_fields(j_get(trace, "observed"), ["exit", "result", "diagnostic"], 3)
    if j_str(j_get(trace, "function")) == "" or j_char(j_get(trace, "arguments"), 0) != 91 {
        fail("InvalidTrace  Expected a function and an argument tuple.")
    }
    return true
}

fn app_call_record(source: Text, entry: Definition, inputs: Text, observed: AppObservation) -> Text {
    header = "{\"kind\":\"native_call\",\"trace_version\":2,\"language_version\":\"0.2\",\"program_id\":" + j_quote(gs_id(source))
    return header + ",\"source\":" + j_quote(source) + ",\"function\":" + j_quote(entry.name) + ",\"arguments\":" + inputs + ",\"observed\":" + app_observed(observed, entry.result) + "}"
}

fn app_trace_tuple(entry: Definition, trace: Text) -> List<Text> {
    inputs = j_array(j_get(trace, "arguments"))
    if len(inputs) != len(entry.fields) {
        fail("InvalidTrace  Wrong number of saved arguments.")
    }
    var values: List<Text> = []
    var i = 0
    while i < len(inputs) {
        field = entry.fields[i]
        raw = inputs[i]
        if field.kind == "Text" and j_char(raw, 0) != 34 {
            fail("InvalidTrace  Expected a string for " + field.name + ".")
        }
        set values = append(values, app_argument(raw, field.kind, field.name))
        set i = i + 1
    }
    return values
}

fn app_replay(folder: Text, entry: Definition, trace: Text, args: GsArgs) -> GsOutput {
    values = app_trace_tuple(entry, trace)
    observed = app_execute(folder, 0, "application", values, gs_unlimited())
    if observed.status < 0 {
        fail("Interrupted  Could not complete the native replay.")
    }
    actual = app_observed(observed, entry.result)
    if not j_equal(actual, j_get(trace, "observed")) {
        fail("ReplayMismatch  The result or failure from " + entry.name + " differs from the saved call.")
    }
    if args.json {
        data = "{\"match\":true,\"kind\":\"native_call\",\"program_id\":" + j_get(trace, "program_id") + ",\"function\":" + j_quote(entry.name)
        return GsOutput(0, data + ",\"arguments\":" + j_get(trace, "arguments") + ",\"observed\":" + actual + "}")
    }
    return GsOutput(0, "MATCH   " + entry.name + " " + j_get(trace, "arguments") + "\nReproduced " + app_display(observed, entry.result))
}

fn app_evidence(raw: List<Text>, execute: Bool) -> Int {
    folder = raw[1]
    profile = raw[2]
    args = app_arguments(raw, 3)
    replay = args.action == "replay"
    var saved = ""
    var source = ""
    var name = ""
    if replay {
        if execute {
            set saved = os_read(folder + "/trace")
        } else {
            set saved = j_parse(os_read(args.file))
            if j_get(saved, "kind") != "\"native_call\"" {
                if profile == "native" {
                    fail("UnsupportedProfile  Use the simulate profile for a model trace.")
                }
                return gs_deliver(gs_open_trace(args, saved), args.json)
            }
            if gs_flag(args, "at") or gs_flag(args, "fork-at") or gs_flag(args, "inspect") or gs_flag(args, "call") {
                fail("UnsupportedHistory  A native call has no step history.")
            }
            original = app_save(folder + "/trace", saved)
        }
        fields = app_trace_fields(saved)
        set name = j_str(j_get(saved, "function"))
        set source = j_str(j_get(saved, "source"))
        if not execute and gs_flag(args, "source") {
            set source = app_source(GsArgs("replay", gs_opt(args, "source"), [], args.flags, args.values, args.json, args.bytecode))
        } else if gs_flag(args, "with") and not gs_flag(args, "source") {
            fail("Arguments  Use --with together with --source.")
        }
        identity = gs_check_identity(source, saved)
    } else {
        set name = args.extra[0]
        if execute {
            set source = os_read(folder + "/probe.gi")
        } else {
            set source = app_source(args)
            filename = gs_filename(args.file, source)
            if profile != "native" and not gs_native(source) {
                checked = ev_engine(syn_compile(source), args.bytecode)
                return gs_deliver(gs_commands(checked, args), args.json)
            }
            stored = app_save(folder + "/probe.gi", source)
        }
    }
    if profile == "simulate" or gs_flag(args, "backend") or gs_flag(args, "max-steps") {
        fail("UnsupportedProfile  Native functions use compiled code and have no model steps.")
    }
    ctx = gs_filename(args.file, source)
    file = syn_scan(source, true)
    parts = app_parts(file)
    if parts.model {
        fail("UnsupportedProfile  Use the simulate profile for a model.")
    }
    program = app_check(file, parts).program
    entry = app_entry(program, name)
    if not execute {
        assembly = compile_native(program, name)
        if replay {
            inputs = app_trace_tuple(entry, saved)
        } else {
            domain = app_inputs(entry, args)
            limits = gs_limits(args)
        }
        valid = app_save(folder + "/subject.s", assembly)
        return 0
    }
    if replay {
        return gs_deliver(app_replay(folder, entry, saved, args), args.json)
    }
    return gs_deliver(app_probe(folder, source, entry, args), args.json)
}

fn app_range_slot(domain: AppInputs) -> Int {
    var slot = -1
    var i = 0
    while i < len(domain.ranges) {
        range = domain.ranges[i].ranges[0]
        if range.low != range.high {
            if slot >= 0 {
                return -1
            }
            set slot = i
        }
        set i = i + 1
    }
    return slot
}

fn app_probe(folder: Text, source: Text, entry: Definition, args: GsArgs) -> GsOutput {
    domain = app_inputs(entry, args)
    limits = gs_limits(args)
    var maximum = vr_min(domain.total, "9223372036854775807")
    if limits.sample >= 0 {
        set maximum = vr_min(maximum, text(limits.sample))
    }
    count = vr_to_int(maximum)
    slot = app_range_slot(domain)
    var tuple = domain.first
    var visited = 0
    var failures = 0
    var ranges: List<AppInterval> = []
    var record_call = ""
    var stopped = ""
    var truncated = false
    while visited < count and stopped == "" {
        set stopped = gs_limit(limits, 0, visited)
        if stopped == "" {
            if limits.sample >= 0 and maximum != domain.total {
                set tuple = vr_pick(domain.ranges, domain.total, visited, count)
            }
            values = app_values(domain, tuple)
            observed = app_execute(folder, 0, "application", values, limits)
            if observed.status < 0 {
                set stopped = observed.diagnostic_text
            } else {
                if observed.status != 0 {
                    set failures = failures + 1
                    if failures == 1 {
                        set record_call = app_call_record(source, entry, app_input_json(domain, values), observed)
                    }
                    if slot >= 0 {
                        n = tuple[slot]
                        message = gs_trim(observed.diagnostic_text)
                        last = len(ranges) - 1
                        if last >= 0 and ranges[last].high < n and ranges[last].high + 1 == n and ranges[last].message == message {
                            set ranges = put(ranges, last, AppInterval(ranges[last].low, n, ranges[last].code, message))
                        } else if len(ranges) < 128 {
                            set ranges = append(ranges, AppInterval(n, n, app_status(message), message))
                        } else {
                            set truncated = true
                        }
                    }
                }
                set visited = visited + 1
                set tuple = tu_next(domain.ranges, tuple)
            }
        }
    }
    complete = text(visited) == domain.total
    var status = "PASS"
    var save = ""
    if not complete and stopped == "" {
        set stopped = "sample limit"
        if limits.sample < 0 {
            set stopped = "path limit"
        }
    }
    if failures > 0 {
        set status = "FAIL"
        set save = gs_opt(args, "save-failure")
        if save != "" {
            saved = gs_save(save, record_call)
        }
    } else if not complete {
        set status = "INCOMPLETE"
    }
    var intervals: List<Text> = []
    var explanation = ""
    var i = 0
    while i < len(ranges) {
        group = ranges[i]
        parameter = entry.fields[slot].name
        item = "{\"parameter\":" + j_quote(parameter) + ",\"low\":" + text(group.low) + ",\"high\":" + text(group.high)
        set intervals = append(intervals, item + ",\"code\":" + j_quote(group.code) + ",\"message\":" + j_quote(group.message) + ",\"site\":null}")
        set explanation = explanation + "\n  " + parameter + "=" + text(group.low)
        if group.high != group.low {
            set explanation = explanation + ".." + text(group.high)
        }
        set explanation = explanation + "   " + group.message
        set i = i + 1
    }
    if args.json {
        var witness = "null"
        if record_call != "" {
            set witness = "{\"inputs\":" + j_get(record_call, "arguments") + ",\"observed\":" + j_get(record_call, "observed") + "}"
        }
        var data = "{\"status\":" + j_quote(status) + ",\"function\":" + j_quote(entry.name) + ",\"arguments\":" + gs_strings(gs_many(args, "arg"))
        set data = data + ",\"source_id\":" + j_quote(gs_id(source)) + ",\"failures_by_range\":" + j_join(intervals) + ",\"ranges_truncated\":" + text(truncated)
        set data = data + ",\"witness\":" + witness + ",\"trace\":" + gs_optional(save) + ",\"verification\":{\"status\":" + j_quote(status) + ",\"backend\":\"native\",\"complete\":" + text(complete)
        set data = data + ",\"total\":" + vr_count(domain.total) + ",\"covered\":" + text(visited) + ",\"passed\":" + text(visited - failures) + ",\"failed\":" + text(failures)
        return GsOutput(gs_exit(status), data + ",\"stopped_by\":" + gs_optional(stopped) + "}}")
    }
    var out = status + "   " + entry.name + "   " + vr_group(text(visited)) + " of " + vr_group(domain.total) + " native calls   " + gs_quantity(failures, "failure")
    set out = out + explanation
    if truncated {
        set out = out + "\nShowing the first 128 failure intervals."
    }
    if record_call != "" {
        set out = out + "\nFirst failure   " + entry.name + " " + j_get(record_call, "arguments") + "   " + gs_trim(j_str(j_get(j_get(record_call, "observed"), "diagnostic")))
    }
    if stopped != "" {
        set out = out + "\nStopped by " + stopped + "."
    }
    if save != "" {
        set out = out + "\nTrace saved to " + save
    }
    return GsOutput(gs_exit(status), out)
}
