fn exp_ratio(base: TuCandidate, elapsed: TuCandidate) -> Text {
    if not tu_eligible(base) or not tu_eligible(elapsed) {
        return "null"
    }
    return exp_fraction(exp_scaled(base, elapsed), exp_scaled(elapsed, base))
}

fn exp_fraction(numerator: Text, denominator: Text) -> Text {
    var value = vr_div(numerator + "0000", denominator).quotient
    while byte_count(value) < 5 {
        set value = "0" + value
    }
    split_at = byte_count(value) - 4
    return slice(value, 0, split_at) + "." + slice(value, split_at, byte_count(value))
}

fn exp_selected(result: ExpResult, id: Int) -> Bool {
    var i = 0
    while i < len(result.frontier) {
        if result.frontier[i] == id {
            return true
        }
        set i = i + 1
    }
    return false
}

fn exp_domain(raw: Text, parameters: List<ParamSpec>) -> Text {
    inputs = j_array(raw)
    var labels: List<Text> = []
    var i = 0
    while i < len(parameters) {
        param = parameters[i]
        var field = "{\"name\":" + j_quote(param.name) + ",\"type\":" + j_quote(param.kind)
        if param.kind == "Int" and len(param.ranges) == 1 {
            bounds = param.ranges[0]
            set field = field + ",\"low\":" + text(bounds.low) + ",\"high\":" + text(bounds.high)
        } else {
            set field = field + ",\"value\":" + inputs[i]
        }
        set labels = append(labels, field + "}")
        set i = i + 1
    }
    return j_join(labels)
}

fn exp_protocol(trial: Experiment) -> Text {
    var sample = "scenario"
    var checks = "outcomes and state transitions for each case, trace on timed inputs"
    var timed = "initialization, scenario steps and checks"
    if trial.subject == "native" {
        set sample = "batch"
        set checks = "exit status, stdout and stderr for each case"
        set timed = "argument restoration, function, result check and release"
    }
    if trial.subject == "simulation" and len(trial.artifacts) > 0 {
        set sample = "batch"
        set checks = "all inputs, calls, outputs, captures and committed states against the interpreter, including the native JSON result"
        set timed = "initialization, scenario steps and checks. The specialized program includes recording, result comparison and release, excluding JSON formatting"
    }
    var fields = "\"parameters\":" + exp_domain(trial.inputs, trial.parameters) + ",\"case_limit\":" + text(trial.case_limit)
    if trial.subject == "native" {
        set fields = fields + ",\"memory_scope\":\"single standalone invocation on timed input\""
        var order: List<Text> = []
        var i = 0
        while i < len(trial.rounds.order) {
            set order = append(order, gs_ints(trial.rounds.order[i]))
            set i = i + 1
        }
        set fields = fields + ",\"requested_rounds\":" + text(trial.rounds.requested) + ",\"round_order\":" + j_join(order)
        if trial.rounds.requested > 1 {
            set fields = fields + ",\"round_selection\":\"median_batch_normalized_mean\",\"memory_selection\":\"median_standalone_peak\""
        }
    } else if len(trial.artifacts) > 0 {
        set fields = fields + ",\"memory_scope\":\"peak resident bytes of each timing worker including warm-ups and timed repetitions\""
    } else {
        set fields = fields + ",\"memory_scope\":\"scenario worker including warm-ups and timed repetitions\""
    }
    set fields = fields + ",\"behavior_check\":" + j_quote(checks) + ",\"sample_unit\":" + j_quote(sample) + ",\"timed\":" + j_quote(timed)
    return fields + ",\"clock\":\"monotonic\",\"compilation_timed\":false,\"tracing_timed\":false,\"workers\":1,\"percentile_method\":\"nearest_rank\""
}

fn exp_rounds(rounds: AppRounds, candidate: Int) -> Text {
    blocks = rounds.runs[candidate].blocks
    chosen = rounds.representative[candidate]
    var data: List<Text> = []
    var i = 0
    while i < len(blocks) {
        measurement = blocks[i]
        fields = "{\"timing_peak_process_bytes\":" + text(measurement.peak) + ",\"peak_process_bytes\":" + text(measurement.row.peak_bytes) + tu_clock_fields(measurement.row)
        set data = append(data, fields + ",\"raw_ns\":" + gs_ints(measurement.row.samples) + "}")
        set i = i + 1
    }
    return ",\"representative_round\":" + tu_metric(chosen >= 0, chosen) + ",\"rounds\":" + j_join(data)
}

fn exp_stop(trial: Experiment) -> Text {
    if not trial.complete and trial.stopped_by == "" and trial.failure.code == "" {
        return "case limit"
    }
    return trial.stopped_by
}

fn exp_json(unit: Unit, d: Decl, trial: Experiment, result: ExpResult) -> Text {
    target = d.plan.opt.target
    var required = "null"
    var reached = "null"
    if target > 0 {
        set required = text(target)
        if result.status != "INCOMPLETE" and result.status != "FAIL" {
            set reached = text(result.target_met)
        }
    }
    var fastest = "null"
    var ratio = "null"
    if result.fastest >= 0 {
        set fastest = text(result.fastest)
        set ratio = exp_ratio(trial.candidates[0], trial.candidates[result.fastest])
    }
    var criteria: List<Text> = []
    var i = 0
    while i < len(d.plan.opt.clauses) {
        clause = d.plan.opt.clauses[i]
        set criteria = append(criteria, "{\"direction\":" + j_quote(clause.direction) + ",\"expression\":" + j_quote(ex_source(unit, clause.value)) + "}")
        set i = i + 1
    }
    var candidates: List<Text> = []
    set i = 0
    while i < len(trial.candidates) {
        row = trial.candidates[i]
        score = result.scores[i]
        var fields = "\"id\":" + text(i) + ",\"name\":" + j_quote(exp_label(row, trial.subject))
        set fields = fields + ",\"feasible\":" + text(score.excluded == "") + ",\"excluded\":" + gs_optional(score.excluded)
        set fields = fields + ",\"scores\":" + gs_ints(score.values) + ",\"on_frontier\":" + text(exp_selected(result, i))
        set fields = fields + ",\"speedup\":" + exp_ratio(trial.candidates[0], row)
        set fields = fields + exp_comparison(result, i) + ",\"vs_baseline\":" + exp_changes_json(result.changes[i])
        if row.image.code > 0 {
            set fields = fields + ",\"code_bytes\":" + text(row.image.code) + ",\"constant_bytes\":" + text(row.image.constants)
            set fields = fields + ",\"code_and_constant_bytes\":" + text(row.image.code + row.image.constants)
        }
        if i < len(trial.source_ids) {
            set fields = fields + ",\"program_id\":" + j_quote(trial.source_ids[i])
        }
        if i < len(trial.artifacts) and trial.artifacts[i] != "" {
            set fields = fields + ",\"executable_id\":" + j_quote(trial.artifacts[i])
            original = exp_duplicate(trial.artifacts, i)
            set fields = fields + ",\"duplicate_of\":" + tu_metric(original >= 0, original)
            set fields = fields + ",\"timing_peak_process_bytes\":" + tu_metric(trial.timed_peaks[i] > 0, trial.timed_peaks[i])
        }
        if i < len(trial.counterexamples) {
            set fields = fields + ",\"counterexample\":" + trial.counterexamples[i]
        }
        if trial.rounds.requested > 1 {
            set fields = fields + exp_rounds(trial.rounds, i)
        }
        set candidates = append(candidates, gs_extend(tu_candidate_json(row, result.status != "INCOMPLETE" and result.status != "FAIL"), fields))
        set i = i + 1
    }
    var out = "{\"status\":" + j_quote(result.status) + ",\"mode\":\"measurement\",\"plan\":" + j_quote(d.name) + ",\"subject\":" + j_quote(trial.subject)
    set out = out + ",\"program_id\":" + j_quote(trial.program_id) + ",\"workload\":" + j_quote(trial.name) + ",\"inputs\":" + trial.inputs
    set out = out + "," + exp_protocol(trial)
    set out = out + ",\"preserve\":\"behavior\",\"paths_tested\":" + text(trial.checked) + ",\"total_paths\":" + vr_count(trial.total)
    set out = out + ",\"complete\":" + text(trial.complete and result.status != "INCOMPLETE") + ",\"behavior_complete\":" + text(trial.complete)
    set out = out + ",\"regressions_observed\":" + text(result.regressions) + ",\"proven\":false"
    set out = out + ",\"criteria\":" + j_join(criteria) + ",\"target\":" + required + ",\"target_met\":" + reached + ",\"baseline\":0,\"fastest\":" + fastest + ",\"speedup\":" + ratio
    set out = out + exp_selection(result, trial.subject == "native", d)
    if result.selected >= 0 {
        set out = out + ",\"selected_speedup\":" + exp_ratio(trial.candidates[0], trial.candidates[result.selected])
    } else {
        set out = out + ",\"selected_speedup\":null"
    }
    set out = out + ",\"requested_warmups\":20,\"requested_samples\":1000,\"latency\":\"p99_ns\",\"throughput\":\"paths_per_second\",\"memory\":\"peak_process_bytes\",\"binary_size\":\"executable_bytes\""
    set out = out + ",\"machine\":" + j_quote(os_info(false)) + ",\"os\":" + j_quote("macOS " + os_info(true)) + ",\"compiler\":\"Hellfire " + gs_version() + "\""
    set out = out + ",\"workload_failure\":" + gs_issue(unit.file, trial.failure) + ",\"stopped_by\":" + gs_optional(exp_stop(trial))
    return out + ",\"frontier\":" + gs_ints(result.frontier) + ",\"candidates\":" + j_join(candidates) + "}"
}

fn exp_pad(s: Text, width: Int) -> Text {
    var field = s
    while len(field) < width {
        set field = field + " "
    }
    return field
}

fn exp_speedup(base: TuCandidate, row: TuCandidate) -> Text {
    return exp_factor(exp_ratio(base, row))
}

fn exp_factor(ratio: Text) -> Text {
    split_at = gs_find(ratio, ".")
    if split_at < 0 {
        return ratio
    }
    return vr_group(slice(ratio, 0, split_at)) + slice(ratio, split_at, byte_count(ratio)) + "×"
}

fn exp_shortfall(base: TuCandidate, fastest: TuCandidate, target: Int) -> Text {
    ratio = exp_fraction(vr_mul(exp_scaled(fastest, base), text(target)), exp_scaled(base, fastest))
    if ratio == "1.0000" {
        return "The selected rate fell less than 0.01% short of the target."
    }
    return "To reach " + vr_group(text(target)) + "× on this input, we’d need about " + exp_factor(ratio) + " the selected rate."
}

fn exp_half_memory(term: Term) -> Bool {
    comparison = gen_ungroup(term)
    if comparison.tag != "binary" or comparison.op != "<=" {
        return false
    }
    metric = gen_ungroup(comparison.args[0])
    limit = gen_ungroup(comparison.args[1])
    if metric.tag != "name" or metric.op != "memory" or limit.tag != "binary" or limit.op != "/" {
        return false
    }
    base = gen_ungroup(limit.args[0])
    factor = gen_ungroup(limit.args[1])
    return base.tag == "name" and base.op == "baseline_memory" and factor.tag == "int" and factor.number == 2
}

fn exp_memory_gap(clauses: List<OptClause>, rows: List<TuCandidate>) -> Text {
    var i = 0
    while i < len(clauses) {
        clause = clauses[i]
        if clause.direction == "require" and exp_half_memory(clause.value) {
            limit = rows[0].peak_bytes / 2
            var lowest = rows[0].peak_bytes
            var j = 1
            while j < len(rows) {
                if tu_eligible(rows[j]) and rows[j].peak_bytes < lowest {
                    set lowest = rows[j].peak_bytes
                }
                set j = j + 1
            }
            if lowest > limit {
                return "\nHalf the baseline is " + vr_group(text(limit)) + " bytes. The lowest peak we measured was " + vr_group(text(lowest)) + " bytes."
            }
        }
        set i = i + 1
    }
    return ""
}

fn exp_opening(d: Decl) -> Text {
    if d.plan.opt.target > 0 {
        return vr_group(text(d.plan.opt.target)) + "× faster? Let’s see how far we can push it."
    }
    var opening = "Let’s explore."
    var i = 0
    while i < len(d.plan.opt.clauses) {
        clause = d.plan.opt.clauses[i]
        if clause.direction == "require" and exp_half_memory(clause.value) {
            return "Can we do it with half the memory? Let’s find out."
        }
        if clause.direction == "minimize" and clause.value.tag == "name" and clause.value.op == "memory" {
            set opening = "Can we use less memory? Let’s find out."
        }
        set i = i + 1
    }
    return opening
}

fn exp_allocations(trial: Experiment) -> Text {
    var table = ""
    var i = 0
    while i < len(trial.candidates) {
        row = trial.candidates[i]
        if row.allocations >= 0 {
            if table == "" {
                set table = "\n\nOne untimed run\n  " + exp_pad("Implementation", 23) + exp_pad("Requests", 13) + exp_pad("Bytes", 13) + exp_pad("Heap calls", 14) + "Heap bytes"
            }
            set table = table + "\n  " + exp_pad(exp_label(row, trial.subject), 23) + exp_pad(vr_group(text(row.allocations)), 13) + exp_pad(vr_group(text(row.requested_bytes)), 13)
            set table = table + exp_pad(vr_group(text(row.heap_allocations)), 14) + vr_group(text(row.heap_requested_bytes))
        }
        set i = i + 1
    }
    return table
}

fn exp_input_preview(inputs: Text, params: List<ParamSpec>) -> Text {
    if byte_count(inputs) <= 120 {
        return inputs
    }
    args = j_array(inputs)
    var fields: List<Text> = []
    var i = 0
    while i < len(args) and i < 4 {
        var value = args[i]
        if j_char(value, 0) == 34 and byte_count(value) > 60 {
            set value = "<" + gs_quantity(byte_count(j_str(value)), "byte") + ">"
        }
        if i < len(params) and byte_count(params[i].name) <= 32 {
            set value = params[i].name + " = " + value
        }
        set fields = append(fields, value)
        set i = i + 1
    }
    if i < len(args) {
        set fields = append(fields, gs_quantity(len(args) - i, "more argument"))
    }
    return "[" + text_join(fields, ", ") + "]"
}

fn exp_round_notice(rounds: AppRounds) -> Text {
    if rounds.requested == 1 {
        return ""
    }
    return "\nRequested " + text(rounds.requested) + " rounds in alternating order, each with 20 warm-ups and 1,000 observations per candidate. Times use the median round by mean time per call. Peak bytes use the median of the standalone runs."
}

fn exp_text(unit: Unit, d: Decl, trial: Experiment, result: ExpResult) -> Text {
    var out = exp_opening(d)
    set out = out + "\n" + result.status + "   " + d.name + "   " + trial.name + " " + exp_input_preview(trial.inputs, trial.parameters)
    set out = out + "\nBehavior   " + vr_group(text(trial.checked)) + " of " + vr_group(trial.total) + " cases tested   " + gs_quantity(result.regressions, "regression") + " observed"
    if trial.subject == "simulation" and len(trial.artifacts) > 0 and not trial.complete {
        if trial.failure.code != "" {
            return out + "\n" + gs_message(unit.file, trial.failure) + "\nThe specialization check failed. No speedup was accepted."
        }
        if trial.stopped_by != "" {
            return out + "\nStopped by " + trial.stopped_by + ". No speedup was accepted."
        }
    }
    if trial.rounds.requested == 1 {
        set out = out + "\n20 warm-ups, 1,000 observations per measured candidate"
    } else {
        set out = out + exp_round_notice(trial.rounds)
    }
    set out = out + "   " + os_info(false) + " · macOS " + os_info(true)
    set out = out + "\n\n  " + exp_pad("Implementation", 23) + exp_pad("Mean ns", 13) + exp_pad("p99 ns", 13) + exp_pad("Runs/s", 14) + exp_pad("Peak bytes", 15) + exp_pad("File bytes", 15) + "Speedup"
    var i = 0
    while i < len(trial.candidates) {
        row = trial.candidates[i]
        score = result.scores[i]
        var marker = "  "
        if exp_selected(result, i) {
            set marker = "★ "
        }
        set out = out + "\n" + marker + exp_pad(exp_label(row, trial.subject), 23)
        if tu_eligible(row) {
            set out = out + exp_pad(vr_group(text(row.mean_ns)), 13) + exp_pad(vr_group(text(row.p99_ns)), 13) + exp_pad(vr_group(text(row.paths_per_second)), 14)
            set out = out + exp_pad(vr_group(text(row.peak_bytes)), 15) + exp_pad(vr_group(text(row.executable_bytes)), 15)
            if tu_eligible(trial.candidates[0]) {
                set out = out + exp_speedup(trial.candidates[0], row)
            }
        }
        if score.excluded != "" {
            set out = out + "   " + score.excluded
        } else {
            set out = out + exp_warning(result.changes[i])
        }
        set i = i + 1
    }
    if result.selected >= 0 {
        chosen = trial.candidates[result.selected]
        set out = out + "\n\n★ Nondominated measurements" + exp_decision(trial, result)
        set out = out + "\nSelected rate   " + exp_speedup(trial.candidates[0], chosen) + " the baseline rate."
        baseline = trial.candidates[0]
        if chosen.peak_bytes < baseline.peak_bytes {
            set out = out + "\nPeak memory fell from " + vr_group(text(baseline.peak_bytes)) + " to " + vr_group(text(chosen.peak_bytes)) + " bytes."
        }
        if result.status == "MEASURED" and d.plan.opt.target > 0 and result.target_met {
            set out = out + "\nTarget reached on this input."
        } else if result.status == "TARGET_UNMET" {
            set out = out + "\n" + exp_shortfall(baseline, chosen, d.plan.opt.target)
        }
        if trial.subject == "native" and (app_source_variant(chosen.backend) or chosen.backend == "register" or chosen.backend == "inline" or chosen.backend == "reuse") {
            if chosen.backend == "reuse" {
                set out = out + "\nReuse keeps up to seven released private record slots until this call returns. Reusing one counts as a request without a new heap allocation."
            } else if chosen.backend == "series" {
                set out = out + "\nThe series rewrite replaces a counting loop with checked arithmetic."
            } else if chosen.backend == "stream" {
                set out = out + "\nThe stream rewrite combines two loops and removes a temporary list."
            } else if chosen.backend == "memo" {
                set out = out + "\nThe memo rewrite reuses a pure call when its arguments repeat."
            } else if chosen.backend == "adaptive" {
                set out = out + "\nThe adaptive rewrite checks prior matches when the new query contains the old query."
            } else if chosen.backend == "lookup" {
                set out = out + "\nThe lookup rewrite indexes immutable sorted tables at compile time."
            } else if chosen.backend == "indexed" {
                set out = out + "\nThe indexed rewrite also retains up to eight short queries per unchanged key list."
            } else if chosen.backend == "postings" {
                set out = out + "\nThe postings rewrite remembers rows matching individual characters and narrows longer searches by their first ASCII character."
            }
            if app_source_variant(chosen.backend) {
                set out = out + "\nInspect it with hellfire emit FILE --variant " + chosen.backend + " --show-source."
            }
            set out = out + "\nTo build that version, add --variant " + chosen.backend + " to hellfire build."
        }
    }
    if result.status == "NO_MATCH" {
        set out = out + "\n" + exp_memory_gap(d.plan.opt.clauses, trial.candidates) + exp_rejection(result)
    }
    set out = out + exp_allocations(trial)
    if trial.failure.code != "" {
        set out = out + "\nThe workload failed with " + trial.failure.code + ". Matching a failure does not make the workload pass."
    }
    if trial.stopped_by != "" {
        set out = out + "\nStopped by " + trial.stopped_by + "."
    } else if exp_stop(trial) == "case limit" {
        set out = out + "\nNo selection. Increase --cases to cover the full range or choose a smaller range."
    }
    if trial.subject == "simulation" and len(trial.artifacts) > 0 {
        set out = out + "\nThe specialized program records each commit. Timing excludes JSON formatting."
        set out = out + "\nPeak memory includes each timing worker. Raw samples are whole batches."
    } else if trial.subject == "simulation" {
        set out = out + "\nAll variants share one engine executable. Peak memory includes the worker process."
    } else {
        set out = out + "\nFile size and peak memory cover the standalone program on the timed input. The timing process is separate.\nRaw samples are whole batches. Per-call times round up to nanoseconds."
    }
    return out + "\nThe comparison covers the cases above. Universal equivalence and optimality remain unproven."
}

fn exp_output(unit: Unit, args: GsArgs, d: Decl, trial: Experiment, workspace: Text) -> GsOutput {
    result = exp_rank(unit, d, trial, gs_flag(args, "allow-tradeoffs"))
    var raw = ""
    var shown = ""
    if args.json or gs_flag(args, "samples") or gs_flag(args, "save-builds") {
        set raw = exp_json(unit, d, trial, result)
    }
    if not args.json {
        set shown = exp_text(unit, d, trial, result)
    }
    return exp_publish(args, trial, result, workspace, raw, shown)
}

fn exp_publish(args: GsArgs, trial: Experiment, result: ExpResult, workspace: Text, data: Text, report: Text) -> GsOutput {
    path = gs_opt(args, "samples")
    folder = gs_opt(args, "save-builds")
    if args.json or path != "" or folder != "" {
        var raw = data
        if folder != "" {
            set raw = app_save_builds(workspace, folder, trial, result, raw)
        }
        if path != "" and (folder == "" or path != cp_filename(folder, "report.json")) {
            saved = gs_save(path, raw)
        }
        if args.json {
            return GsOutput(result.exit_code, raw)
        }
    }
    var shown = report
    if path != "" {
        set shown = shown + "\nSaved measurements to " + path
    }
    if folder != "" {
        set shown = shown + "\nBuild report saved to " + cp_filename(folder, "report.json")
    }
    return GsOutput(result.exit_code, shown)
}
