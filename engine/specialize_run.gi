fn sp_untimed(scene: Decl, request: SpRequest, checked: Int, reason: Text, failure: Issue) -> TuReport {
    var rows: List<TuCandidate> = []
    var i = 0
    size = os_executable_bytes()
    workload = TuWorkload(scene.name, request.inputs, 0, failure)
    while i < 4 {
        set rows = append(rows, tu_candidate(i, size, workload, false, 0, tu_unmetered([], 0, 0, reason)))
        set i = i + 1
    }
    return TuReport(scene.name, request.inputs, text(request.total), checked, false, 0, failure, rows, reason)
}

fn sp_collect(folder: Text, unit: Unit, args: GsArgs) -> Int {
    request = sp_request(unit, args)
    scene = request.scene
    limits = gs_limits(args)
    audit = sp_audit(folder, unit, request, limits)
    var stop = audit.stop
    var error = gs_no_issue()
    var checked = audit.checked
    var witness = audit.inputs
    var different = false
    var reference = AppObservation(-1, "", "")
    params = sp_arguments(request.inputs)
    var steps = 0
    if audit.failure == "ScenarioFailed" {
        failure = tu_observe(unit, scene, witness, false).path.error
        error_note = "Specialization requires every input to pass. " + scene.name + gs_ints(witness) + " failed."
        set error = ev_note(failure, error_note, scene.position, scene.position + 1)
    } else if audit.failure != "" {
        set different = true
        set error = Issue("Execution", audit.failure, "Native history or JSON output disagreed with the interpreter for " + scene.name + gs_ints(witness), scene.position, scene.position + 1, [])
    } else if stop == "" {
        actual = tu_observe(unit, scene, request.inputs, false)
        set steps = tu_attempts(actual.path)
        set reference = AppObservation(0, sp_reference(unit, scene, request.inputs, actual.path) + "\n", "")
        result = app_execute(folder, 0, "application", params, limits)
        if result.status < 0 {
            set stop = result.diagnostic_text
        } else if result != reference {
            set witness = request.inputs
            set different = true
            set error = Issue("Execution", "SpecializationMismatch", "The standalone executable did not reproduce " + scene.name + gs_ints(witness), scene.position, scene.position + 1, [])
        }
    }
    var reason = stop
    if error.code != "" {
        set reason = error.code + " on " + gs_ints(witness)
    }
    var actual = sp_untimed(scene, request, checked, reason, error)
    if reason == "" {
        set actual = tu_measure_limited(unit, scene.name, request.inputs, request.limit, limits)
        set stop = actual.stopped_by
        set reason = stop
        set error = actual.failure
        if reason == "" and (not actual.complete or actual.checked != checked or actual.attempts != steps or error.code != "") {
            set reason = "The engine did not reproduce the validation run"
            set stop = reason
        }
    }
    var measurement = app_miss(reason)
    if reason == "" {
        set measurement = app_measure(folder, 0, params, reference, limits)
        if tu_interrupted(measurement.reason) {
            set stop = measurement.reason
        }
    }
    var matched = not different and audit.failure == "" and checked == request.total
    if audit.failure == "ScenarioFailed" {
        set checked = 0
    }
    row = app_result(folder, 0, matched, checked, measurement, measurement.peak, steps, AppImage(0, 0))
    artifact = "sha256:" + gs_trim(os_read(folder + "/0.digest"))
    program = gs_id(unit.file.source)
    sources = [program, program, program, program, os_read(folder + "/0.identity")]
    var evidence = "null"
    if error.code != "" {
        set evidence = "{\"inputs\":" + gs_ints(witness) + ",\"failure\":" + gs_issue(unit.file, error) + "}"
    }
    trial = Experiment("simulation", program, scene.name, gs_ints(request.inputs), actual.total, actual.checked, actual.complete, error, append(actual.candidates, row), stop, sources, scene.params, request.limit, ["null", "null", "null", "null", evidence], ["", "", "", "", artifact], [0, 0, 0, 0, measurement.peak], AppRounds(1, [], [], []))
    return gs_deliver(exp_output(unit, args, request.rule, trial, folder), args.json)
}
