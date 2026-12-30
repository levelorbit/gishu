record AppInputs {
    ranges: List<ParamSpec>,
    values: List<Text>,
    types: List<Text>,
    first: List<Int>,
    total: Text,
    count: Int
}

record AppSchedule {
    domain: AppInputs,
    workloads: List<List<Text>>,
    holdouts: Bool,
    total: Text,
    count: Int,
    choices: List<List<Text>>
}

fn app_argument(raw: Text, kind: Text, name: Text) -> Text {
    if kind == "Int" and j_int(raw) {
        return text(j_num(raw))
    }
    if kind == "Bool" and (raw == "true" or raw == "false") {
        return raw
    }
    if kind == "Text" {
        var value = raw
        if j_char(raw, 0) == 34 {
            set value = j_str(j_parse(raw))
        }
        if value == "-" or gs_find(value, os_scalar(0)) >= 0 {
            fail("InvalidArgument  Use a fixed Text argument without a NUL or a standard input marker for " + name + ".")
        }
        return value
    }
    fail("InvalidArgument  " + name + " requires " + kind + ".")
}

fn app_inputs(entry: Definition, args: GsArgs) -> AppInputs {
    return app_domain(entry, args, [])
}

fn app_domain(entry: Definition, args: GsArgs, defaults: List<Text>) -> AppInputs {
    named = gs_many(args, "arg")
    positional = gs_many(args, "inputs")
    var labels: List<Text> = []
    var data: List<Text> = []
    var i = 0
    while i < len(named) {
        pair = named[i]
        split_at = gs_find(pair, "=")
        if split_at <= 0 {
            fail("Arguments  Use --arg name=value or --arg name=low..high.")
        }
        key = slice(pair, 0, split_at)
        if slot_of(entry.fields, key) < 0 {
            fail("UnknownArgument  No argument named " + key + " on " + entry.name + ".")
        }
        if gs_has(labels, key) {
            fail("DuplicateArgument  Supply " + key + " once.")
        }
        set labels = append(labels, key)
        set data = append(data, slice(pair, split_at + 1, byte_count(pair)))
        set i = i + 1
    }
    if len(positional) > 0 and len(positional) != len(entry.fields) {
        fail("Arity  Expected " + text(len(entry.fields)) + " values for " + entry.name + ".")
    }
    var ranges: List<ParamSpec> = []
    var first: List<Int> = []
    var values: List<Text> = []
    var types: List<Text> = []
    set i = 0
    while i < len(entry.fields) {
        member = entry.fields[i]
        var raw = ""
        var j = 0
        while j < len(labels) and labels[j] != member.name {
            set j = j + 1
        }
        if j != len(labels) {
            set raw = data[j]
        } else if len(positional) > 0 {
            set raw = positional[i]
        } else if i < len(defaults) {
            set raw = defaults[i]
        } else {
            fail("MissingArgument  Supply --arg " + member.name + "=VALUE for " + member.kind + ".")
        }
        var bounds = RangeSpec(0, 0, 0, 0)
        var chosen = 0
        override = len(positional) > 0 and j != len(labels)
        split_at = gs_find(raw, "..")
        if member.kind == "Int" and split_at >= 0 {
            if j == len(labels) {
                fail("InvalidArgument  --inputs selects one timed value. Use --arg " + member.name + "=" + raw + " for a range.")
            }
            lo = j_num(app_argument(slice(raw, 0, split_at), "Int", member.name))
            hi = j_num(app_argument(slice(raw, split_at + 2, byte_count(raw)), "Int", member.name))
            if lo > hi {
                fail("InvalidRange  Range for " + member.name + " must be ascending.")
            }
            set bounds = RangeSpec(lo, hi, 0, 0)
            set chosen = lo
            if override {
                set chosen = j_num(app_argument(positional[i], member.kind, member.name))
                if chosen < lo or chosen > hi {
                    fail("ConflictingInputs  The timed value for " + member.name + " must be inside " + raw + ".")
                }
            }
            set values = append(values, text(chosen))
        } else {
            value = app_argument(raw, member.kind, member.name)
            if override and app_argument(positional[i], member.kind, member.name) != value {
                fail("ConflictingInputs  Specify the same value for " + member.name + " in --arg and --inputs.")
            }
            if member.kind == "Int" {
                set chosen = j_num(value)
                set bounds = RangeSpec(chosen, chosen, 0, 0)
            }
            set values = append(values, value)
        }
        set first = append(first, chosen)
        set types = append(types, member.kind)
        set ranges = append(ranges, ParamSpec(member.name, member.kind, "", [bounds], member.position))
        set i = i + 1
    }
    total = vr_size(ranges)
    limit = gs_number(args, "cases", 100)
    if limit <= 0 {
        fail("InvalidLimit  Use --cases with a positive number.")
    }
    return AppInputs(ranges, values, types, first, total, vr_to_int(vr_min(total, text(limit))))
}

fn app_json_tuple(entry: Definition, raw: Text, code: Text) -> List<Text> {
    fields = j_array(raw)
    if j_char(raw, 0) != 91 or len(fields) != len(entry.fields) {
        fail(code + "  Expected an array of " + text(len(entry.fields)) + " arguments for " + entry.name + ".")
    }
    var values: List<Text> = []
    var i = 0
    while i < len(fields) {
        field = entry.fields[i]
        if field.kind == "Text" and j_char(fields[i], 0) != 34 {
            fail(code + "  Expected a string for " + field.name + ".")
        }
        set values = append(values, app_argument(fields[i], field.kind, field.name))
        set i = i + 1
    }
    return values
}

fn app_schedule(folder: Text, entry: Definition, args: GsArgs, preparing: Bool) -> AppSchedule {
    if not gs_flag(args, "workloads") {
        domain = app_inputs(entry, args)
        return AppSchedule(domain, [domain.values], false, domain.total, domain.count, [])
    }
    if gs_flag(args, "inputs") {
        fail("Arguments  Choose --inputs or --workloads. Use --arg for extra checks.")
    }
    path = folder + "/workloads.json"
    var raw = ""
    if preparing {
        set raw = j_parse(os_read(gs_opt(args, "workloads")))
        stored = app_save(path, raw)
    } else {
        set raw = os_read(path)
    }
    rows = j_array(raw)
    if len(rows) == 0 {
        fail("InvalidWorkload  Expected a nonempty JSON array of argument tuples.")
    }
    var tuples: List<List<Text>> = []
    var i = 0
    while i < len(rows) {
        set tuples = append(tuples, app_json_tuple(entry, rows[i], "InvalidWorkload"))
        set i = i + 1
    }
    domain = app_domain(entry, args, j_array(rows[0]))
    if not gs_flag(args, "arg") {
        return AppSchedule(domain, tuples, false, text(len(tuples)), len(tuples), [])
    }
    if domain.count > 9223372036854775807 - len(tuples) {
        fail("InvalidLimit  Use a smaller --cases limit for the additional checks.")
    }
    return AppSchedule(domain, tuples, true, vr_sum(domain.total, text(len(tuples))), domain.count + len(tuples), [])
}

fn app_case(schedule: AppSchedule, number: Int) -> List<Text> {
    if len(schedule.choices) > 0 {
        return challenge_tuple(schedule.choices, number)
    }
    if number < len(schedule.workloads) {
        return schedule.workloads[number]
    }
    if schedule.holdouts {
        return app_tuple(schedule.domain, number - len(schedule.workloads))
    }
    return app_tuple(schedule.domain, number)
}

fn app_parameters(schedule: AppSchedule, values: List<Text>) -> List<ParamSpec> {
    var parameters = schedule.domain.ranges
    if schedule.holdouts or len(schedule.workloads) > 1 {
        var i = 0
        while i < len(parameters) {
            field = parameters[i]
            if field.kind == "Int" {
                value = j_num(values[i])
                exact = ParamSpec(field.name, field.kind, "", [RangeSpec(value, value, 0, 0)], field.position)
                set parameters = put(parameters, i, exact)
            }
            set i = i + 1
        }
    }
    return parameters
}

fn app_tuple(domain: AppInputs, number: Int) -> List<Text> {
    tuple = tu_sample(domain.ranges, domain.total, domain.first, number, domain.count)
    return app_values(domain, tuple)
}

fn app_values(domain: AppInputs, tuple: List<Int>) -> List<Text> {
    var values = domain.values
    var i = 0
    while i < len(values) {
        if domain.types[i] == "Int" {
            set values = put(values, i, text(tuple[i]))
        }
        set i = i + 1
    }
    return values
}

fn app_input_json(domain: AppInputs, values: List<Text>) -> Text {
    var fields: List<Text> = []
    var i = 0
    while i < len(values) {
        if domain.types[i] == "Text" {
            set fields = append(fields, j_quote(values[i]))
        } else {
            set fields = append(fields, values[i])
        }
        set i = i + 1
    }
    return j_join(fields)
}
