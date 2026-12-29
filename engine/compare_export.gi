fn cp_filename(folder: Text, name: Text) -> Text {
    if gs_ends(folder, "/") {
        return folder + name
    }
    return folder + "/" + name
}

fn cp_save_record(folder: Text, label: Text, unit: Unit, report: Exploration, inputs: List<ExInput>) -> Text {
    raw = gs_event_trace(unit, report.settings, inputs, "null", "null")
    verified = gs_replay_record(unit, raw)
    saved = gs_save(cp_filename(folder, label), raw)
    return j_quote(label)
}

fn cp_independent(folder: Text, label: Text, unit: Unit, report: Exploration) -> Text {
    var files: List<Text> = []
    if report.initialization_error.code != "" and report.status == "FAIL" {
        name = label + "-initialization.gtrace"
        raw = gs_startup_trace(unit, report.settings, report.initialization_error)
        saved = gs_save(cp_filename(folder, name), raw)
        set files = append(files, j_quote(name))
    }
    var i = 0
    while i < len(report.failures) {
        name = label + "-failure-" + text(i + 1) + ".gtrace"
        set files = append(files, cp_save_record(folder, name, unit, report, report.failures[i].inputs))
        set i = i + 1
    }
    return j_join(files)
}

fn cp_export(folder: Text, unit: Unit, candidate: Unit, report: CpReport, raw: Text) -> Text {
    if not os_mkdir(folder) {
        fail("FileError  Choose a new directory for the comparison. " + folder)
    }
    var paired: List<Text> = []
    var i = 0
    while i < len(report.witnesses) {
        witness = report.witnesses[i]
        n = text(witness.number)
        endpoint = witness.pair.last
        var count = endpoint.attempt
        if count > 0 and (endpoint.candidate.outcome == "ineligible" or endpoint.candidate.outcome == "unexecuted") {
            set count = count - 1
        }
        var prefix: List<ExInput> = []
        var j = 0
        while j < count {
            set prefix = append(prefix, witness.history.inputs[j])
            set j = j + 1
        }
        left = cp_save_record(folder, "history-" + n + "-original.gtrace", unit, report.original, witness.history.inputs)
        right = cp_save_record(folder, "history-" + n + "-candidate.gtrace", candidate, report.candidate, prefix)
        part = "{\"baseline_history\":" + n + ",\"category\":" + j_quote(cp_category(witness.pair.category))
        set paired = append(paired, part + ",\"original\":" + left + ",\"candidate\":" + right + ",\"candidate_attempts\":" + text(count) + "}")
        set i = i + 1
    }
    var files = "{\"paired\":" + j_join(paired)
    set files = files + ",\"original_search\":" + cp_independent(folder, "original", unit, report.original)
    set files = files + ",\"candidate_search\":" + cp_independent(folder, "candidate", candidate, report.candidate) + "}"
    manifest = gs_save(cp_filename(folder, "report.json"), "{\"comparison\":" + raw + ",\"traces\":" + files + "}")
    return files
}
