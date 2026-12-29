record ExModels {
    bindings: List<ExModel>,
    error: Issue
}

fn model_builtin_names(adapter: Text) -> List<Text> {
    if adapter == "network" {
        return ["delivery", "delay", "lost_acknowledgement", "disconnect", "duplicate_delivery", "timeout"]
    }
    if adapter == "filesystem" {
        return ["success", "missing", "full"]
    }
    if adapter == "database" {
        return ["commit", "conflict", "unavailable"]
    }
    if adapter == "clock" {
        return ["deadline", "simultaneous", "first_timer", "second_timer"]
    }
    if adapter == "scheduler" {
        return ["first_ready", "second_ready"]
    }
    if adapter == "timeout" {
        return ["timeout"]
    }
    return []
}

fn model_builtin(name: Text, spec: Text) -> ExModels {
    var adapter = spec
    var version = "1"
    var i = 0
    while i < byte_count(spec) and byte_at(spec, i) != 64 {
        set i = i + 1
    }
    if i < byte_count(spec) {
        set adapter = slice(spec, 0, i)
        set version = slice(spec, i + 1, byte_count(spec))
    }
    names = model_builtin_names(adapter)
    if len(names) == 0 or version != "1" {
        return ExModels([], ex_problem("MissingModel", "No offline model named " + adapter + "@" + version + " for step " + name + ". Supply a matching binding."))
    }
    var outcomes: List<ExOutcome> = []
    set i = 0
    while i < len(names) {
        var args: List<Val> = []
        if adapter != "timeout" {
            set args = [ev_text(names[i])]
        }
        set outcomes = append(outcomes, ExOutcome(names[i], args, "", ""))
        set i = i + 1
    }
    return ExModels([ExModel(name, adapter, version, "start", false, outcomes)], gs_no_issue())
}

fn model_blank(value: Text) -> Bool {
    var i = 0
    while i < byte_count(value) {
        width = space_width(value, i)
        if width == 0 {
            return false
        }
        set i = i + width
    }
    return true
}

fn model_index(bindings: List<ExModel>, name: Text) -> Int {
    var i = 0
    while i < len(bindings) {
        if bindings[i].name == name {
            return i
        }
        set i = i + 1
    }
    return -1
}

fn model_invalid(message: Text) -> Issue {
    return ex_problem("InvalidModel", message)
}

fn model_signature(file: File, decl: Decl, adapter: Text, item: ExOutcome) -> Issue {
    context = adapter + " outcome " + item.name
    if len(item.args) != len(decl.params) {
        message = context + " supplies " + text(len(item.args)) + " arguments to " + decl.name + ", which expects " + text(len(decl.params)) + "."
        return Issue("Driver", "ModelSignature", message, decl.position, decl.position + 1, [])
    }
    var i = 0
    while i < len(decl.params) {
        param = decl.params[i]
        arg = item.args[i]
        if not ev_match(param.kind, arg) {
            message = context + " must supply " + param.kind + " for " + decl.name + "." + param.name + "."
            return Issue("Driver", "ModelSignature", message, param.position, ev_arg_end(file, param.position), [])
        }
        if len(param.ranges) > 0 {
            domain = param.ranges[0]
            if arg.num < domain.low or arg.num > domain.high {
                message = context + " supplies " + text(arg.num) + " for " + decl.name + "." + param.name + ", outside " + param.domain + " (" + text(domain.low) + ".." + text(domain.high) + ")."
                note = Issue("", "", "parameter range declared here", domain.start, domain.after, [])
                return Issue("Driver", "ModelSignature", message, param.position, ev_arg_end(file, param.position), [note])
            }
        }
        set i = i + 1
    }
    return gs_no_issue()
}

fn model_validate(unit: Unit, previous: List<ExModel>, binding: ExModel) -> Issue {
    if model_blank(binding.adapter) or model_blank(binding.version) or model_blank(binding.initial) {
        return model_invalid("Model identity, version and initial state must be nonempty.")
    }
    name = binding.name
    if model_index(previous, name) >= 0 {
        return model_invalid("Step " + name + " has more than one input model.")
    }
    id = gs_lookup(unit, name)
    if id < 0 {
        return model_invalid("No step named " + name + " for adapter " + binding.adapter + ".")
    }
    decl = unit.decls[id]
    if decl.tag != "step" {
        return model_invalid(name + " is not a step.")
    }
    var i = 0
    while i < len(previous) {
        old = previous[i]
        if old.adapter == binding.adapter and (old.version != binding.version or old.initial != binding.initial) {
            return model_invalid("Bindings of " + binding.adapter + " must agree on version and initial state.")
        }
        set i = i + 1
    }
    var heads = check_fill(len(binding.outcomes) * 2 + 1, -1)
    var links: List<Int> = []
    set i = 0
    while i < len(binding.outcomes) {
        item = binding.outcomes[i]
        if model_blank(item.name) or item.from != "" and model_blank(item.from) or item.to != "" and model_blank(item.to) {
            return model_invalid(name + " has an empty outcome or state name.")
        }
        slot = (check_hash(item.name, len(heads)) * 131 + check_hash(item.from, len(heads))) % len(heads)
        var j = heads[slot]
        while j >= 0 {
            other = binding.outcomes[j]
            if item.name == other.name and item.from == other.from {
                return model_invalid(name + " has repeated outcome " + item.name + " in the same model state.")
            }
            set j = links[j]
        }
        set links = append(links, heads[slot])
        set heads = put(heads, slot, i)
        problem = model_signature(unit.file, decl, binding.adapter, item)
        if problem.code != "" {
            return problem
        }
        set i = i + 1
    }
    return gs_no_issue()
}

fn model_initial(settings: ExSettings) -> List<Text> {
    var positions: List<Text> = []
    var i = 0
    while i < len(settings.models) {
        set positions = append(positions, settings.models[i].initial)
        set i = i + 1
    }
    return positions
}

fn model_permitted(spec: ExEvent, positions: List<Text>, item: ExOutcome) -> Bool {
    return (item.from == "" or positions[spec.model] == item.from) and gen_in_ranges(spec.rule.ranges, item.args)
}

fn model_move(settings: ExSettings, positions: List<Text>, index: Int, item: ExOutcome) -> List<Text> {
    if item.to == "" {
        return positions
    }
    adapter = settings.models[index].adapter
    var result = positions
    var i = 0
    while i < len(settings.models) {
        if settings.models[i].adapter == adapter {
            set result = put(result, i, item.to)
        }
        set i = i + 1
    }
    return result
}

fn model_contains(binding: ExModel, item: ExOutcome) -> Bool {
    var i = 0
    while i < len(binding.outcomes) {
        if binding.outcomes[i] == item {
            return true
        }
        set i = i + 1
    }
    return false
}

fn model_text_less(a: Text, b: Text) -> Bool {
    var i = 0
    while i < byte_count(a) and i < byte_count(b) {
        if byte_at(a, i) != byte_at(b, i) {
            return byte_at(a, i) < byte_at(b, i)
        }
        set i = i + 1
    }
    return byte_count(a) < byte_count(b)
}

fn model_less(a: List<Val>, b: List<Val>) -> Bool {
    var i = 0
    while i < len(a) and i < len(b) {
        x = a[i]
        y = b[i]
        if x != y {
            if x.tag == 4 {
                return model_less(x.items, y.items)
            }
            if x.tag == 3 {
                return model_text_less(x.str, y.str)
            }
            return x.num < y.num
        }
        set i = i + 1
    }
    return len(a) < len(b)
}

fn model_ordered(rule: PlanEvent, binding: ExModel) -> List<ExOutcome> {
    var ordered: List<ExOutcome> = []
    var i = 0
    while i < len(binding.outcomes) {
        item = binding.outcomes[i]
        if gen_in_ranges(rule.ranges, item.args) {
            set ordered = append(ordered, item)
        }
        set i = i + 1
    }
    var width = 1
    while width < len(ordered) {
        var merged: List<ExOutcome> = []
        set i = 0
        while i < len(ordered) {
            var a = i
            var b = i + width
            var end = b + width
            if end > len(ordered) {
                set end = len(ordered)
            }
            while len(merged) < end {
                if b >= end or a < i + width and not model_less(ordered[b].args, ordered[a].args) {
                    set merged = append(merged, ordered[a])
                    set a = a + 1
                } else {
                    set merged = append(merged, ordered[b])
                    set b = b + 1
                }
            }
            set i = end
        }
        set ordered = merged
        set width = width * 2
    }
    return ordered
}

fn model_next(spec: ExEvent, positions: List<Text>, start: Int) -> Int {
    var i = start
    while i < len(spec.ordered) {
        from = spec.ordered[i].from
        if from == "" or positions[spec.model] == from {
            return i
        }
        set i = i + 1
    }
    return -1
}
