fn cp_json_cells(fields: List<CpField>, values: List<Val>) -> Text {
    var out = "{"
    var i = 0
    while i < len(values) {
        if i > 0 {
            set out = out + ","
        }
        set out = out + j_quote(fields[i].name) + ":" + gs_val(values[i])
        set i = i + 1
    }
    return out + "}"
}

fn cp_json_observation(unit: Unit, fields: List<CpField>, item: CpObservation) -> Text {
    var out = "{\"outcome\":" + j_quote(item.outcome) + ",\"tick\":" + ex_limit_json(item.tick)
    set out = out + ",\"state\":" + cp_json_cells(fields, item.cells)
    if item.has_proposal {
        set out = out + ",\"proposed\":" + cp_json_cells(fields, item.proposed)
    } else {
        set out = out + ",\"proposed\":null"
    }
    set out = out + ",\"outputs\":" + gs_vals(item.outputs) + ",\"failure\":" + gs_issue(unit.file, item.failure)
    return out + ",\"failure_site\":" + ex_optional(item.site) + ",\"invariant\":" + gs_evidence(item.check) + "}"
}

fn cp_json_point(unit: Unit, candidate: Unit, fields: List<CpField>, point: CpPoint) -> Text {
    if point.attempt < 0 {
        return "null"
    }
    var input = "null"
    if point.input.call.name != "" {
        set input = ex_json_input(point.input)
    }
    var out = "{\"attempt\":" + text(point.attempt) + ",\"event\":" + input + ",\"changed\":" + gs_strings(point.changed)
    set out = out + ",\"original\":" + cp_json_observation(unit, fields, point.original)
    return out + ",\"candidate\":" + cp_json_observation(candidate, fields, point.candidate) + "}"
}

fn cp_json_witness(unit: Unit, candidate: Unit, fields: List<CpField>, witness: CpWitness) -> Text {
    var out = "{\"baseline_history\":" + text(witness.number) + ",\"category\":" + j_quote(cp_category(witness.pair.category))
    set out = out + ",\"baseline_terminal\":" + j_quote(witness.history.terminal) + ",\"inputs\":" + ex_json_inputs(witness.history.inputs)
    set out = out + ",\"first_divergence\":" + cp_json_point(unit, candidate, fields, witness.pair.first)
    return out + ",\"stopped_at\":" + cp_json_point(unit, candidate, fields, witness.pair.last) + "}"
}

fn cp_json_counts(counts: List<Int>) -> Text {
    names = ["new_failures", "resolved_failures", "changed_failures", "same_failures", "changed_successes", "unchanged_successes", "ineligible", "unexecuted"]
    var out = "{"
    var i = 0
    while i < len(names) {
        if i > 0 {
            set out = out + ","
        }
        set out = out + j_quote(names[i]) + ":" + text(counts[i])
        set i = i + 1
    }
    return out + "}"
}

fn cp_json(unit: Unit, candidate: Unit, report: CpReport) -> Text {
    fields = report.contract.cells
    var witnesses: List<Text> = []
    var i = 0
    while i < len(report.witnesses) {
        set witnesses = append(witnesses, cp_json_witness(unit, candidate, fields, report.witnesses[i]))
        set i = i + 1
    }
    contract = report.contract.raw
    var out = "{\"complete\":" + text(report.complete) + ",\"original\":" + ex_json(unit, report.original)
    set out = out + ",\"candidate\":" + ex_json(candidate, report.candidate) + ",\"contract\":" + contract + ",\"contract_id\":" + j_quote(gs_id(contract))
    set out = out + ",\"compared\":" + text(report.compared) + ",\"counts\":" + cp_json_counts(report.counts)
    set out = out + ",\"initialization\":" + cp_json_point(unit, candidate, fields, report.initial)
    return out + ",\"witnesses\":" + j_join(witnesses) + ",\"stopped_by\":" + ex_optional(report.stopped) + "}"
}
