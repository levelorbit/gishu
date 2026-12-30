fn ex_json_outcome(item: ExOutcome) -> Text {
    if item.name == "" {
        return "null"
    }
    var data = "{\"name\":" + j_quote(item.name) + ",\"args\":" + gs_vals(item.args)
    if item.from != "" {
        set data = data + ",\"from\":" + j_quote(item.from)
    }
    if item.to != "" {
        set data = data + ",\"to\":" + j_quote(item.to)
    }
    return data + "}"
}

fn ex_json_input(input: ExInput) -> Text {
    call = "{\"step\":" + j_quote(input.call.name) + ",\"args\":" + gs_vals(input.call.args) + "}"
    return "{\"call\":" + call + ",\"outcome\":" + ex_json_outcome(input.outcome) + "}"
}

fn ex_json_inputs(inputs: List<ExInput>) -> Text {
    var parts: List<Text> = []
    var i = 0
    while i < len(inputs) {
        set parts = append(parts, ex_json_input(inputs[i]))
        set i = i + 1
    }
    return j_join(parts)
}

fn ex_json_models(models: List<ExModel>) -> Text {
    var parts: List<Text> = []
    var i = 0
    while i < len(models) {
        binding = models[i]
        var outcomes: List<Text> = []
        var j = 0
        while j < len(binding.outcomes) {
            set outcomes = append(outcomes, ex_json_outcome(binding.outcomes[j]))
            set j = j + 1
        }
        var data = "{\"step\":" + j_quote(binding.name) + ",\"adapter\":" + j_quote(binding.adapter)
        set data = data + ",\"version\":" + j_quote(binding.version) + ",\"initial\":" + j_quote(binding.initial)
        set data = data + ",\"sampled\":" + text(binding.sampled) + ",\"outcomes\":" + j_join(outcomes) + "}"
        set parts = append(parts, data)
        set i = i + 1
    }
    return j_join(parts)
}

fn model_only(raw: Text, allowed: List<Text>) -> Bool {
    keys = j_keys(raw)
    var i = 0
    while i < len(keys) {
        var j = 0
        while j < len(allowed) and allowed[j] != keys[i] {
            set j = j + 1
        }
        if j == len(allowed) {
            return false
        }
        set i = i + 1
    }
    return true
}

fn model_array(raw: Text) -> Bool {
    return byte_count(raw) > 0 and byte_at(raw, 0) == 91
}

fn model_string(raw: Text) -> Bool {
    return byte_count(raw) > 0 and byte_at(raw, 0) == 34
}

fn model_args(raw: Text) -> List<Val> {
    if raw != "" and not model_array(raw) {
        return [ev_none()]
    }
    values = j_array(raw)
    var result: List<Val> = []
    var i = 0
    while i < len(values) {
        set result = append(result, gs_read_val(values[i]))
        set i = i + 1
    }
    return result
}

fn model_optional_name(raw: Text) -> Text {
    if raw == "" or raw == "null" {
        return ""
    }
    if not model_string(raw) or j_str(raw) == "" {
        return " "
    }
    return j_str(raw)
}

fn ex_outcome(raw: Text) -> ExOutcome {
    if raw == "" or raw == "null" {
        return ex_no_outcome()
    }
    name = j_str(j_get(raw, "name"))
    if name == "" or not model_only(raw, ["name", "args", "from", "to"]) {
        return ExOutcome(" ", [], "", "")
    }
    args = model_args(j_get(raw, "args"))
    return ExOutcome(name, args, model_optional_name(j_get(raw, "from")), model_optional_name(j_get(raw, "to")))
}

fn ex_input(raw: Text) -> ExInput {
    call = j_get(raw, "call")
    if not model_only(raw, ["call", "outcome"]) or not model_only(call, ["step", "args"]) {
        return ex_no_input()
    }
    return ExInput(Call(j_str(j_get(call, "step")), model_args(j_get(call, "args"))), ex_outcome(j_get(raw, "outcome")))
}

fn ex_inputs(raw: Text) -> List<ExInput> {
    values = j_array(raw)
    var result: List<ExInput> = []
    var i = 0
    while i < len(values) {
        set result = append(result, ex_input(values[i]))
        set i = i + 1
    }
    return result
}

fn model_read(raw: Text) -> ExModels {
    name = j_str(j_get(raw, "step"))
    builtin = j_get(raw, "builtin")
    if builtin != "" and model_only(raw, ["step", "builtin"]) {
        return model_builtin(name, j_str(builtin))
    }
    if not model_only(raw, ["step", "adapter", "version", "initial", "sampled", "outcomes"]) {
        return ExModels([], model_invalid("Unexpected model field in binding for " + name + "."))
    }
    adapter = j_get(raw, "adapter")
    version = j_get(raw, "version")
    start = j_get(raw, "initial")
    flag = j_get(raw, "sampled")
    edges = j_get(raw, "outcomes")
    if not model_string(j_get(raw, "step")) or not model_string(adapter) or not model_string(version) or not model_array(edges) {
        return ExModels([], model_invalid("Each binding requires a step, adapter, version and outcomes array."))
    }
    if flag != "" and flag != "true" and flag != "false" or start != "" and not model_string(start) {
        return ExModels([], model_invalid("Expected a text initial state and boolean sampled flag."))
    }
    var initial = "start"
    if start != "" {
        set initial = j_str(start)
    }
    rows = j_array(edges)
    var outcomes: List<ExOutcome> = []
    var i = 0
    while i < len(rows) {
        item = ex_outcome(rows[i])
        if not model_only(rows[i], ["name", "args", "from", "to"]) {
            return ExModels([], model_invalid("Unexpected field in model outcome for " + name + "."))
        }
        var j = 0
        while j < len(item.args) {
            if item.args[j].tag == 0 {
                return ExModels([], model_invalid("Invalid argument in model outcome for " + name + "."))
            }
            set j = j + 1
        }
        set outcomes = append(outcomes, item)
        set i = i + 1
    }
    binding = ExModel(name, j_str(adapter), j_str(version), initial, flag == "true", outcomes)
    return ExModels([binding], gs_no_issue())
}

fn model_bindings(unit: Unit, opts: Options) -> ExModels {
    if not model_array(opts.models) {
        return ExModels([], model_invalid("Expected an array of model bindings."))
    }
    rows = j_array(opts.models)
    var bindings: List<ExModel> = []
    var i = 0
    while i < len(rows) {
        parsed = model_read(rows[i])
        if parsed.error.code != "" {
            return parsed
        }
        binding = parsed.bindings[0]
        problem = model_validate(unit, bindings, binding)
        if problem.code != "" {
            return ExModels([], problem)
        }
        set bindings = append(bindings, binding)
        set i = i + 1
    }
    set i = 0
    while i < len(opts.required) {
        if model_index(bindings, opts.required[i]) < 0 {
            return ExModels([], ex_problem("MissingModel", "Step `" + opts.required[i] + "` requires a simulation model."))
        }
        set i = i + 1
    }
    return ExModels(bindings, gs_no_issue())
}
