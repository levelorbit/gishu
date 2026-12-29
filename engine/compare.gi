record CpWitness {
    number: Int,
    history: ExHistory,
    pair: CpPair
}

record CpPairing {
    original: Exploration,
    compared: Int,
    counts: List<Int>,
    initial: CpPoint,
    witnesses: List<CpWitness>,
    stopped: Text
}

record CpReport {
    status: Text,
    complete: Bool,
    original: Exploration,
    candidate: Exploration,
    contract: CpContract,
    compared: Int,
    counts: List<Int>,
    initial: CpPoint,
    witnesses: List<CpWitness>,
    stopped: Text
}

fn cp_category(index: Int) -> Text {
    labels = ["new_failure", "resolved_failure", "changed_failure", "same_failure", "changed_success", "unchanged_success", "ineligible", "unexecuted"]
    return labels[index]
}

fn cp_fresh(opts: Options) -> Options {
    old = opts.limits
    limits = Limits(old.sample, old.max_paths, old.max_steps, old.timeout, old.memory_bytes, os_now())
    return Options(opts.plan, opts.horizon, opts.budget, opts.max_frontier, opts.seed, opts.max_text, opts.max_list, opts.models, opts.required, limits)
}

fn cp_pairing(left: CpSide, right: CpSide, opts: Options, record_selections: Bool) -> CpPairing {
    gathered = ex_gather(left.unit, cp_fresh(opts), true, record_selections)
    baseline = gathered.report
    var counts = [0, 0, 0, 0, 0, 0, 0, 0]
    var compared = 0
    var witnesses: List<CpWitness> = []
    var initial = cp_no_point()
    limits = cp_fresh(opts).limits
    var stop = gs_limit(limits, -1, -1)
    if stop == "" {
        a = ev_init(left.unit, false)
        b = ev_init(right.unit, false)
        set initial = cp_point(0, ex_no_input(), left.contract.cells, cp_initialized(left, a), cp_initialized(right, b))
        if a.error.code != "" or b.error.code != "" {
            set stop = "initialization failed"
        } else {
            var divergence = cp_no_point()
            if len(initial.changed) != 0 {
                set divergence = initial
            }
            root = CpPrefix(a.world, b.world, model_initial(right.settings), divergence, initial)
            var prefix = root
            var parent = -1
            var i = 0
            while i < len(gathered.terminals) and stop == "" {
                leaf = gathered.terminals[i]
                if parent != leaf.parent {
                    set parent = leaf.parent
                    set prefix = root
                    path = ex_history(leaf.trail, ex_no_input())
                    var j = 0
                    while j < len(path) and not cp_ended(prefix) and stop == "" {
                        set stop = gs_limit(limits, -1, -1)
                        if stop == "" {
                            set prefix = cp_follow(left, right, prefix, path[j])
                        }
                        set j = j + 1
                    }
                }
                if stop == "" {
                    set stop = gs_limit(limits, -1, -1)
                }
                if stop == "" {
                    pair = cp_pair(left, right, prefix, leaf.last)
                    category = pair.category
                    if counts[category] == 0 {
                        set witnesses = append(witnesses, CpWitness(i + 1, ex_materialize(leaf), pair))
                    }
                    set counts = put(counts, category, counts[category] + 1)
                    if category < 6 {
                        set compared = compared + 1
                    }
                }
                set i = i + 1
            }
        }
    }
    set counts = put(counts, 7, baseline.terminal_paths - compared - counts[6])
    return CpPairing(baseline, compared, counts, initial, witnesses, stop)
}

fn cp_search(left: CpSide, right: CpSide, opts: Options, record_selections: Bool) -> CpReport {
    paired = cp_pairing(left, right, opts, record_selections)
    baseline = paired.original
    independent = ex_gather(right.unit, cp_fresh(opts), false, record_selections).report
    complete = baseline.complete and independent.complete and paired.compared == baseline.terminal_paths and paired.stopped == ""
    var status = "INCOMPLETE"
    if baseline.status == "INVALID" or independent.status == "INVALID" {
        set status = "INVALID"
    } else if independent.status == "FAIL" or paired.counts[0] > 0 {
        set status = "FAIL"
    } else if complete {
        set status = "PASS"
    }
    return CpReport(status, complete, baseline, independent, left.contract, paired.compared, paired.counts, paired.initial, paired.witnesses, paired.stopped)
}

fn cp_invalid(unit: Unit, error: Issue, json: Bool) -> GsOutput {
    return gs_problem(gs_context_file(os_current()), unit.file.source, gs_issue(unit.file, error), json)
}

fn cp_run(unit: Unit, candidate: Unit, opts: Options, folder: Text, json: Bool) -> GsOutput {
    a = ex_settings(unit, opts)
    if a.error.code != "" {
        return cp_invalid(unit, a.error, json)
    }
    b = ex_settings(candidate, opts)
    if b.error.code != "" {
        cause = b.error
        issue = ex_problem("IncompatibleContract", "The candidate cannot use the selected baseline settings.")
        return cp_invalid(candidate, ev_note(issue, cause.code + "  " + cause.message, cause.start, cause.after), json)
    }
    left = CpSide(unit, a, cp_contract(unit, a))
    right = CpSide(candidate, b, cp_contract(candidate, b))
    problem = cp_require_match(left.contract, right.contract, a, b)
    if problem.code != "" {
        return cp_invalid(unit, problem, json)
    }
    report = cp_search(left, right, opts, json or folder != "")
    var raw = ""
    if json or folder != "" {
        set raw = cp_json(unit, candidate, report)
    }
    var files = ""
    if folder != "" {
        set files = cp_export(folder, unit, candidate, report, raw)
    }
    var out = ""
    if json {
        set out = slice(raw, 0, byte_count(raw) - 1) + ",\"status\":" + j_quote(report.status)
        if folder != "" {
            set out = out + ",\"directory\":" + j_quote(folder) + ",\"traces\":" + files
        }
        set out = out + "}"
    } else {
        set out = cp_render(unit, candidate, report)
        if folder != "" {
            set out = out + "\nComparison and replayable witnesses saved to " + cp_filename(folder, "report.json")
        }
    }
    return GsOutput(gs_exit(report.status), out)
}
