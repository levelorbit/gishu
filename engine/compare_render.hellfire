fn cp_quantity(n: Int, one: Text, many: Text) -> Text {
    if n == 1 {
        return "1 " + one
    }
    return ex_number(n) + " " + many
}

fn cp_input_label(input: ExInput) -> Text {
    var out = input.call.name
    if len(input.call.args) > 0 {
        set out = ev_show_call(input.call)
    }
    if input.outcome.name != "" {
        set out = out + " [" + input.outcome.name + "]"
    }
    return out
}

fn cp_show_cells(fields: List<CpField>, values: List<Val>) -> Text {
    var out = ""
    var i = 0
    while i < len(values) {
        set out = out + "   " + fields[i].name + " = " + ev_show(values[i])
        set i = i + 1
    }
    return out
}

fn cp_show_observation(fields: List<CpField>, label: Text, item: CpObservation, outputs_changed: Bool) -> Text {
    var out = "\n  " + label + "  " + item.outcome
    if item.failure.code != "" {
        set out = out + "    " + item.failure.code + "  " + item.failure.message
    }
    if item.tick >= 0 {
        if item.outcome == "failed" {
            set out = out + "\n    retained tick " + text(item.tick)
        } else {
            set out = out + " tick " + text(item.tick)
        }
        set out = out + cp_show_cells(fields, item.cells)
    }
    if item.has_proposal {
        set out = out + "\n    proposed tick " + text(item.tick + 1) + cp_show_cells(fields, item.proposed)
    }
    check = item.check
    if check.name != "" {
        set out = out + "\n    " + check.left_expression + " = " + ev_show(check.left) + "    check " + ev_show(check.left) + " " + check.operator + " " + ev_show(check.right)
    }
    if len(item.outputs) > 0 or outputs_changed {
        set out = out + "\n    outputs    " + ev_show(ev_list(item.outputs))
    }
    return out
}

fn cp_show_point(fields: List<CpField>, point: CpPoint) -> Text {
    changed = gs_has(point.changed, "outputs")
    return cp_show_observation(fields, "original  ", point.original, changed) + cp_show_observation(fields, "candidate ", point.candidate, changed)
}

fn cp_show_witness(fields: List<CpField>, witness: CpWitness) -> Text {
    pair = witness.pair
    if pair.category == 5 {
        return ""
    }
    labels = ["new failure", "failure resolved on its recorded prefix", "changed failure", "same failure", "changed successful observation", "unchanged success", "event no longer eligible", "unexecuted"]
    var out = "\n\nBaseline history #" + text(witness.number) + "    " + labels[pair.category]
    var inputs: List<Text> = []
    var i = 0
    while i < len(witness.history.inputs) {
        set inputs = append(inputs, cp_input_label(witness.history.inputs[i]))
        set i = i + 1
    }
    set out = out + "\n" + text_join(inputs, " → ")
    first = pair.first
    if first.attempt >= 0 {
        var where = "initialization"
        if first.attempt > 0 {
            set where = "event " + text(first.attempt) + "  " + cp_input_label(first.input)
        }
        set out = out + "\nFirst difference at " + where + "    " + text_join(first.changed, ", ") + cp_show_point(fields, first)
    }
    if first.attempt != pair.last.attempt {
        if pair.last.attempt > 0 {
            set out = out + "\nPaired history ended at event " + text(pair.last.attempt) + "  " + cp_input_label(pair.last.input)
        }
        set out = out + cp_show_point(fields, pair.last)
    }
    return out
}

fn cp_show_search(label: Text, report: Exploration) -> Text {
    var out = "\n" + label + "    " + report.status + "    " + ex_count(report.terminal_paths, "path") + "    " + ex_count(report.failed, "failure")
    set out = out + "    " + ex_number(report.blocked) + " blocked    " + ex_count(report.attempts, "attempt")
    if report.stopped_by != "" {
        set out = out + "    " + report.stopped_by + "    " + ex_number(report.pending_prefixes) + " pending prefixes"
    }
    if report.configuration_error.code != "" {
        set out = out + "\n  " + report.configuration_error.code + "  " + report.configuration_error.message
    }
    return out
}

fn cp_show_query(query: PlanSpec) -> Text {
    if query.mode == "" {
        return ""
    }
    var out = ""
    if query.goal.tag != "" {
        set out = "\n  goal = " + cp_expression(query.goal)
    }
    if query.mode == "pareto" or query.mode == "measure" {
        var i = 0
        while i < len(query.opt.clauses) {
            clause = query.opt.clauses[i]
            set out = out + "\n  " + clause.direction + " = " + cp_expression(clause.value)
            set i = i + 1
        }
        if query.opt.preserve {
            set out = out + "\n  preserve behavior"
        }
        if query.opt.target > 0 {
            set out = out + "\n  target = " + text(query.opt.target) + "x"
        }
    } else if query.mode == "shortest" {
        set out = out + "\n  minimize = steps"
    } else if query.mode == "minimize" and cp_expression(query.score) == "steps" {
        set out = out + "\n  minimize = (steps)"
    } else if query.mode != "find" {
        set out = out + "\n  " + query.mode + " = " + cp_expression(query.score)
    }
    if query.hint.tag != "" {
        set out = out + "\n  heuristic = " + cp_expression(query.hint)
    }
    return out
}

fn cp_show_scope(report: CpReport) -> Text {
    settings = report.original.settings
    opts = settings.options
    var names: List<Text> = []
    var i = 0
    while i < len(report.contract.cells) {
        set names = append(names, report.contract.cells[i].name)
        set i = i + 1
    }
    if len(names) == 0 {
        set names = ["none"]
    }
    var out = "\n\nScope    " + ex_number(settings.budget) + " futures" + ex_restrictions(settings) + "    boundary-sampling/1"
    set out = out + "\nObserved state    " + text_join(names, ", ") + "    all committed emissions in order"
    if len(settings.checks) == 0 {
        set out = out + "\nChecks    execution faults only"
    } else {
        set out = out + "\nChecks    execution faults, " + text_join(settings.checks, ", ")
    }
    if report.original.sampled or report.candidate.sampled {
        set out = out + "\nGeneration    seed " + ex_seed(opts.seed) + "    text limit " + text(opts.max_text) + "    list limit " + text(opts.max_list)
    }
    set i = 0
    while i < len(settings.events) {
        rule = settings.events[i].rule
        set out = out + "\n  event " + rule.name
        if len(rule.ranges) > 0 {
            var ranges: List<Text> = []
            var j = 0
            while j < len(rule.ranges) {
                span = rule.ranges[j]
                set ranges = append(ranges, text(span.low) + ".." + text(span.high))
                set j = j + 1
            }
            set out = out + "(" + text_join(ranges, ", ") + ")"
        }
        if rule.condition.tag != "" {
            set out = out + " when " + cp_expression(rule.condition)
        }
        set i = i + 1
    }
    if len(settings.omitted_steps) > 0 {
        set out = out + "\nOmitted steps    " + text_join(settings.omitted_steps, ", ")
    }
    domains = report.contract.domains
    keys = j_keys(domains)
    set i = 0
    while i < len(keys) {
        domain = j_get(domains, keys[i])
        set out = out + "\n  " + keys[i] + "    " + j_str(j_get(domain, "name")) + " (" + j_get(domain, "low") + ".." + j_get(domain, "high") + ")"
        set i = i + 1
    }
    set out = out + cp_show_query(settings.query)
    set i = 0
    while i < len(settings.models) {
        binding = settings.models[i]
        set out = out + "\n  " + binding.name + "    " + binding.adapter + "@" + binding.version + "    initial " + binding.initial
        set out = out + "    " + ex_count(len(binding.outcomes), "outcome")
        if binding.sampled {
            set out = out + "   sampled"
        }
        set i = i + 1
    }
    if len(opts.required) != 0 {
        set out = out + "\nRequired models    " + text_join(opts.required, ", ")
    }
    return out
}

fn cp_render(unit: Unit, candidate: Unit, report: CpReport) -> Text {
    settings = report.original.settings
    var plan = settings.plan
    if plan == "" {
        set plan = "All steps"
    }
    var coverage = "incomplete"
    if report.complete {
        set coverage = "complete"
    }
    n = report.counts
    var out = plan + "    depth " + text(settings.horizon) + "    " + coverage
    set out = out + "\n" + cp_quantity(report.compared, "baseline history", "baseline histories") + " compared"
    set out = out + "\n" + cp_quantity(n[5], "unchanged success", "unchanged successes") + "   " + cp_quantity(n[4], "changed success", "changed successes")
    set out = out + "\n" + cp_quantity(n[1], "failure resolved on its recorded prefix", "failures resolved on their recorded prefixes") + "   " + ex_count(n[0], "new failure")
    set out = out + "\n" + ex_count(n[2], "failure") + " changed   " + ex_count(n[3], "failure") + " unchanged"
    set out = out + "\n" + ex_number(n[6]) + " ineligible   " + ex_number(n[7]) + " unexecuted"
    if report.stopped != "" {
        set out = out + "\nPaired execution stopped by " + report.stopped + "."
    }
    if report.initial.original.outcome == "failed" or report.initial.candidate.outcome == "failed" {
        set out = out + "\n\nInitialization" + cp_show_point(report.contract.cells, report.initial)
    }
    var i = 0
    while i < len(report.witnesses) {
        set out = out + cp_show_witness(report.contract.cells, report.witnesses[i])
        set i = i + 1
    }
    set out = out + "\n" + cp_show_search("Baseline search", report.original) + cp_show_search("Independent candidate search", report.candidate)
    set out = out + cp_show_scope(report)
    return out + "\nOriginal    " + gs_id(unit.file.source) + "\nCandidate   " + gs_id(candidate.file.source) + "\nContract    " + gs_id(report.contract.raw)
}
