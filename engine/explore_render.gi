fn ex_number(n: Int) -> Text {
    return vr_group(text(n))
}

fn ex_count(n: Int, noun: Text) -> Text {
    var label = noun
    if n != 1 {
        if gs_ends(noun, "prefix") {
            set label = label + "es"
        } else {
            set label = label + "s"
        }
    }
    return ex_number(n) + " " + label
}

fn ex_show_history(inputs: List<ExInput>) -> Text {
    if len(inputs) == 0 {
        return "initial world"
    }
    var out = ""
    var i = 0
    while i < len(inputs) {
        if i != 0 {
            set out = out + " → "
        }
        set out = out + ev_show_call(inputs[i].call)
        if inputs[i].outcome.name != "" {
            set out = out + " [" + inputs[i].outcome.name + "]"
        }
        set i = i + 1
    }
    return out
}

fn ex_describe_events(unit: Unit, settings: ExSettings, solving: Bool) -> Text {
    var out = ""
    var sampled = false
    var i = 0
    while i < len(settings.events) {
        spec = settings.events[i]
        rule = spec.rule
        var args: List<Text> = []
        if len(rule.ranges) == 0 {
            set args = ex_parameters(unit.decls[spec.decl])
        } else {
            var j = 0
            while j < len(rule.ranges) {
                bounds = rule.ranges[j]
                set args = append(args, text(bounds.low) + ".." + text(bounds.high))
                set j = j + 1
            }
        }
        set out = out + "\n  event " + rule.name + "(" + text_join(args, ", ") + ")"
        if rule.condition.tag != "" {
            set out = out + " when " + ex_source(unit, rule.condition)
        }
        if spec.sampled {
            set out = out + "   sampled"
            set sampled = true
        }
        set i = i + 1
    }
    if len(settings.omitted_steps) > 0 {
        set out = out + "\nExcluded steps   " + text_join(settings.omitted_steps, ", ")
    }
    if solving {
        if len(settings.checks) > 0 {
            set out = out + "\nInvariants   " + text_join(settings.checks, ", ")
        } else {
            set out = out + "\nChecks   execution faults only"
        }
    } else if len(settings.checks) > 0 {
        set out = out + "\nChecks   execution faults and " + text_join(settings.checks, ", ")
    } else {
        set out = out + "\nChecks   execution faults only"
    }
    set i = 0
    while i < len(settings.models) {
        binding = settings.models[i]
        set out = out + "\nModel   " + binding.name + " = " + binding.adapter + "@" + binding.version
        set out = out + "   " + ex_count(len(binding.outcomes), "outcome") + "   initial " + binding.initial
        if binding.sampled {
            set out = out + "   sampled"
        }
        set i = i + 1
    }
    if len(settings.options.required) != 0 {
        set out = out + "\nRequired models   " + text_join(settings.options.required, ", ")
    }
    if sampled and not solving {
        set out = out + "\nGenerator   " + ex_generation(settings.options)
    }
    return out
}

fn ex_generation(opts: Options) -> Text {
    return "boundary-sampling/1   seed " + ex_seed(opts.seed) + "   text up to " + text(opts.max_text) + "   lists up to " + text(opts.max_list)
}

fn ex_restrictions(settings: ExSettings) -> Text {
    limits = settings.options.limits
    var out = "   frontier limit " + ex_number(settings.options.max_frontier) + "   " + settings.search_version
    if limits.max_steps >= 0 {
        set out = out + "   step limit " + ex_number(limits.max_steps)
    }
    if limits.timeout >= 0 {
        set out = out + "   timeout " + ex_number(limits.timeout) + "ns"
    }
    if limits.memory_bytes >= 0 {
        set out = out + "   memory limit " + text(limits.memory_bytes / 1048576) + " MiB"
    }
    return out
}

fn ex_scope(unit: Unit, settings: ExSettings) -> Text {
    out = "\nDepth " + text(settings.horizon) + "   futures " + ex_number(settings.budget)
    return out + ex_restrictions(settings) + ex_describe_events(unit, settings, false)
}

fn ex_describe(unit: Unit, result: Exploration, file: Text) -> Text {
    if result.error.code != "" {
        return gs_message(unit.file, result.error)
    }
    var plan = result.settings.plan
    if plan == "" {
        set plan = "all steps"
    }
    var out = result.status + "  "
    if file != "" {
        set out = out + file + "  "
    }
    set out = out + plan
    if result.complete {
        set out = out + "   complete within these bounds"
    } else {
        set out = out + "   incomplete"
    }
    set out = out + "\nHellfire 0.2   " + gs_id(unit.file.source) + ex_scope(unit, result.settings)
    set out = out + "\n\n" + ex_count(result.terminal_paths, "terminal path") + "   " + ex_number(result.passed) + " passed   " + ex_number(result.failed) + " failed   " + ex_number(result.blocked) + " blocked"
    set out = out + "\n" + ex_count(result.attempts, "distinct prefix") + " attempted   deepest attempt " + text(result.deepest_attempt) + "   " + ex_count(result.pending_prefixes, "pending prefix")
    if result.stopped_by != "" {
        set out = out + "\nStopped   " + result.stopped_by
    }
    if result.sampled {
        set out = out + "\nSampled inputs leave part of the domain unexplored."
    }
    if result.blocked > 0 {
        set out = out + "\nFirst blocked path   " + ex_show_history(result.first_blocked)
    }
    if result.initialization_error.code != "" {
        set out = out + "\nInitialization failed\n" + gs_message(unit.file, result.initialization_error)
    }
    if result.configuration_error.code != "" {
        set out = out + "\nInvalid configuration at   " + ex_show_history(result.invalid_prefix)
        set out = out + "\n" + gs_message(unit.file, result.configuration_error)
    }
    var i = 0
    while i < len(result.failures) {
        group = result.failures[i]
        set out = out + "\n  " + group.diagnostic.code + "  "
        if group.diagnostic.start >= 0 and group.diagnostic.after > group.diagnostic.start {
            if file != "" {
                set out = out + file + ":"
            }
            set out = out + location(unit.file.source, token_start(unit.file, group.diagnostic.start))
        }
        set out = out + "  " + ex_count(group.histories, "failing path")
        set i = i + 1
    }
    return out
}

fn ex_render(unit: Unit, result: Exploration, json: Bool) -> Text {
    if json {
        return ex_json(unit, result)
    }
    return ex_describe(unit, result, "")
}
