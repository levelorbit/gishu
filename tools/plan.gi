record Interval {
    low: Int,
    high: Int,
    after: Int
}

record Global {
    binding: Binding,
    linked: Bool,
    start: Int,
    after: Int
}

record Model {
    unit: Program,
    globals: List<Global>,
    scope: List<Binding>,
    actions: List<Definition>,
    domains: List<Binding>,
    plans: List<Binding>,
    checks: List<Global>
}

record Closure {
    name: Text,
    captures: List<Binding>,
    linked: Bool
}

record EventSpec {
    action: Definition,
    axes: List<Interval>,
    filter: Text,
    after: Int
}

record Request {
    actions: List<EventSpec>,
    horizon: Int,
    budget: Int,
    predicate: Text,
    mode: Text,
    score: Text
}

fn plan_integer(file: File, i: Int) -> Int {
    negative = word(file, i) == "-"
    var position = i
    if negative {
        set position = position + 1
    }
    number = word(file, position)
    if number == "" or not digit(byte_at(number, 0)) {
        fail(diagnostic(file, position, "ExpectedInteger  Expected an integer bound"))
    }
    var n = 0
    var j = 0
    while j < byte_count(number) {
        set n = n * 10 + (byte_at(number, j) - 48)
        set j = j + 1
    }
    if negative {
        return -n
    }
    return n
}

fn after_integer(file: File, i: Int) -> Int {
    if word(file, i) == "-" {
        return i + 2
    }
    return i + 1
}

fn interval_at(file: File, i: Int) -> Interval {
    low = plan_integer(file, i)
    upper = need(file, need(file, after_integer(file, i), "."), ".")
    high = plan_integer(file, upper)
    if high < low {
        fail(diagnostic(file, i, "InvalidRange  Lower bound exceeds upper bound"))
    }
    return Interval(low, high, after_integer(file, upper))
}

fn after_body(file: File, start: Int) -> Int {
    var i = need(file, start, "{")
    var nest = 1
    while nest > 0 {
        token = word(file, i)
        if token == "" {
            fail(diagnostic(file, start, "UnexpectedEnd  Missing closing brace"))
        }
        if token == "{" {
            set nest = nest + 1
        }
        if token == "}" {
            set nest = nest - 1
        }
        set i = i + 1
    }
    return i
}

fn read_action(file: File, start: Int) -> Definition {
    name = identifier(file, start + 1)
    var i = need(file, start + 2, "(")
    var fields: List<Binding> = []
    var more = word(file, i) != ")"
    while more {
        key = identifier(file, i)
        kind = type_at(file, need(file, i + 1, ":"))
        if slot_of(fields, key) >= 0 {
            fail(diagnostic(file, i, "DuplicateName  Duplicate step parameter '" + key + "'"))
        }
        set fields = append(fields, native_binding(key, kind.kind, false, i))
        set i = kind.after
        set more = word(file, i) == ","
        if more {
            set i = i + 1
        }
    }
    body = need(file, i, ")")
    return Definition(name, fields, "", false, start, body, after_body(file, body), false)
}

fn gather_functions(file: File) -> Program {
    var declarations: List<Definition> = []
    var i = 0
    while word(file, i) != "" {
        token = word(file, i)
        if byte_count(token) >= 4 and byte_at(token, 0) == 95 and byte_at(token, 1) == 103 and byte_at(token, 2) == 115 and byte_at(token, 3) == 95 {
            fail(diagnostic(file, i, "ReservedName  The native solver reserves the _gs_ prefix"))
        }
        if token == "fn" or token == "record" {
            set declarations = append(declarations, read_definition(file, i, false))
        }
        set i = i + 1
    }
    return native_unit(file, declarations, native_slots(declarations))
}

fn scan_model(file: File) -> Model {
    unit = gather_functions(file)
    var globals: List<Global> = []
    var scope: List<Binding> = []
    var actions: List<Definition> = []
    var domains: List<Binding> = []
    var plans: List<Binding> = []
    var checks: List<Global> = []
    var seen: List<Binding> = []
    var i = 0
    while word(file, i) != "" {
        token = word(file, i)
        if token == "scenario" {
            fail(diagnostic(file, i, "ReferenceFeature  The native planner does not accept scenarios."))
        }
        is_type = token == "type" and word(file, i + 1) != "=" and word(file, i + 1) != ":"
        var position = i
        if is_type or token == "state" or token == "invariant" or token == "simulate" or token == "step" or token == "fn" or token == "record" {
            set position = i + 1
        }
        name = identifier(file, position)
        if slot_of(seen, name) >= 0 {
            fail(diagnostic(file, position, "DuplicateName  '" + name + "' is already declared"))
        }
        tag = native_binding(name, token, false, position)
        set seen = append(seen, tag)
        if token == "fn" or token == "record" {
            set i = read_definition(file, i, false).end
        } else if is_type {
            set domains = append(domains, tag)
            set i = interval_at(file, need(file, i + 2, "=")).after
        } else if token == "step" {
            action = read_action(file, i)
            set actions = append(actions, action)
            set i = action.end
        } else if token == "simulate" {
            set plans = append(plans, tag)
            set i = after_body(file, i + 2)
        } else {
            linked = position == i and word(file, position + 1) == ":"
            var equal = position + 1
            if linked {
                set equal = equal + 1
            }
            start = need(file, equal, "=")
            value = expression(unit, scope, start, 1, 0, "")
            if needs_element(value.kind) {
                fail(diagnostic(file, start, "UnknownElementType  A world needs typed storage"))
            }
            binding = native_binding(name, value.kind, token == "state", position)
            item = Global(binding, linked, start, value.after)
            if token == "invariant" {
                checked = match_type(file, start, "Bool", value.kind)
                set checks = append(checks, item)
            } else {
                set globals = append(globals, item)
                set scope = append(scope, binding)
            }
            set i = value.after
        }
    }
    if len(actions) == 0 {
        fail("NoSteps  The model must define at least one step")
    }
    return Model(unit, globals, scope, actions, domains, plans, checks)
}

fn storage(model: Model, stop: Int) -> List<Binding> {
    var result: List<Binding> = []
    var i = 0
    while i < stop {
        item = model.globals[i]
        if not item.linked {
            set result = append(result, item.binding)
        }
        set i = i + 1
    }
    return result
}

fn capture_set(model: Model, root: Definition) -> List<Binding> {
    var work = [root]
    var used: List<Binding> = []
    var visit = 0
    file = model.unit.file
    while visit < len(work) {
        current = work[visit]
        var i = current.body + 1
        while i < current.end - 1 {
            token = word(file, i)
            if word(file, i - 1) != "." {
                call = native_lookup(model.unit, token)
                if call >= 0 and not model.unit.definitions[call].shape and lookup(work, token) < 0 {
                    set work = append(work, model.unit.definitions[call])
                }
                field = slot_of(model.scope, token)
                if field >= 0 and slot_of(used, token) < 0 {
                    item = model.globals[field]
                    if item.linked or item.binding.changeable {
                        fail(diagnostic(file, i, "StateInFunction  Pass '" + token + "' as an argument"))
                    }
                    set used = append(used, item.binding)
                }
            }
            set i = i + 1
        }
        set visit = visit + 1
    }
    return used
}

fn closures_for(model: Model) -> List<Closure> {
    var closed: List<Closure> = []
    var i = 0
    while i < len(model.unit.definitions) {
        item = model.unit.definitions[i]
        if not item.shape {
            set closed = append(closed, Closure(item.name, capture_set(model, item), false))
        }
        set i = i + 1
    }
    set i = 0
    while i < len(model.globals) {
        item = model.globals[i]
        if item.linked {
            set closed = append(closed, Closure(item.binding.name, storage(model, i), true))
        }
        set i = i + 1
    }
    return closed
}

fn columns(fields: List<Binding>, typed: Bool, updated: Bool) -> Text {
    var code = ""
    var i = 0
    while i < len(fields) {
        field = fields[i]
        if i != 0 {
            set code = code + ", "
        }
        if updated and field.changeable {
            set code = code + "_gs_next_"
        }
        set code = code + field.name
        if typed {
            set code = code + ": " + field.kind
        }
        set i = i + 1
    }
    return code
}

fn rewrite(file: File, start: Int, after: Int, closed: List<Closure>) -> Text {
    var code = ""
    var i = start
    while i < after {
        token = word(file, i)
        var j = 0
        while j < len(closed) and closed[j].name != token {
            set j = j + 1
        }
        if j == len(closed) or i > start and word(file, i - 1) == "." {
            set code = code + " " + token
        } else {
            item = closed[j]
            args = columns(item.captures, false, false)
            if item.linked {
                set code = code + " _gs_link_" + token + "(" + args + ")"
            } else {
                set i = need(file, i + 1, "(") - 1
                set code = code + " " + token + "(" + args
                if args != "" and word(file, i + 1) != ")" {
                    set code = code + ","
                }
            }
        }
        set i = i + 1
    }
    return code
}

fn bind_world(fields: List<Binding>) -> Text {
    var code = ""
    var i = 0
    while i < len(fields) {
        key = fields[i].name
        set code = code + key + " = _gs_w." + key + "\n"
        set i = i + 1
    }
    return code
}

fn lower_globals(model: Model, closed: List<Closure>, fields: List<Binding>) -> Text {
    file = model.unit.file
    var code = "record _gs_World {" + columns(fields, true, false) + "}\n"
    var initial = "fn _gs_initial() -> _gs_World {\n"
    var i = 0
    while i < len(model.unit.definitions) {
        item = model.unit.definitions[i]
        if item.shape {
            set code = code + slice(file.source, file.offsets[item.start], file.offsets[item.end]) + "\n"
        } else {
            captures = capture_set(model, item)
            params = columns(captures, true, false)
            set code = code + "fn " + item.name + "(" + params
            if params != "" and len(item.fields) > 0 {
                set code = code + ", "
            }
            set code = code + columns(item.fields, true, false) + ") -> " + item.result + rewrite(file, item.body, item.end, closed) + "\n"
        }
        set i = i + 1
    }
    set i = 0
    while i < len(model.globals) {
        item = model.globals[i]
        value = rewrite(file, item.start, item.after, closed)
        key = item.binding.name
        if item.linked {
            args = columns(storage(model, i), true, false)
            set code = code + "fn _gs_link_" + key + "(" + args + ") -> " + item.binding.kind + " {return " + value + "}\n"
        } else {
            set initial = initial + key + " = " + value + "\n"
        }
        set i = i + 1
    }
    set code = code + initial + "return _gs_World(" + columns(fields, false, false) + ")\n}\n"
    set code = code + "fn _gs_valid(_gs_w: _gs_World) -> Bool {\n" + bind_world(fields) + "return true"
    set i = 0
    while i < len(model.checks) {
        rule = model.checks[i]
        set code = code + " and (" + rewrite(file, rule.start, rule.after, closed) + ")"
        set i = i + 1
    }
    return code + "}\n"
}

fn domain_of(model: Model, param: Binding) -> Interval {
    if param.kind == "Bool" {
        return Interval(0, 1, 0)
    }
    index = slot_of(model.domains, param.kind)
    if index < 0 {
        fail(diagnostic(model.unit.file, param.position, "OpenDomain  Give '" + param.name + "' a finite integer range"))
    }
    return interval_at(model.unit.file, model.domains[index].position + 2)
}

fn action_body(model: Model, action: Definition, closed: List<Closure>) -> Text {
    file = model.unit.file
    var i = action.body + 1
    var segment = i
    var code = ""
    while i < action.end - 1 {
        token = word(file, i)
        if token == "set" or token == "var" or token == "while" or token == "return" or token == "fail" {
            fail(diagnostic(file, i, "InvalidAction  A step may capture, branch, propose and emit"))
        }
        if token == "next" or token == "emit" {
            set code = code + rewrite(file, segment, i, closed) + "\n"
            if token == "next" {
                key = identifier(file, i + 1)
                slot = slot_of(model.scope, key)
                if slot < 0 or not model.scope[slot].changeable {
                    fail(diagnostic(file, i + 1, "InvalidTarget  'next' needs a state cell"))
                }
                check = "_gs_wrote_" + key
                set code = code + "if " + check + " {fail(\"DuplicateWrite  " + key + "\")}\n"
                set code = code + "set " + check + " = true\nset _gs_next_" + key + " = "
                set i = need(file, i + 2, "=")
            } else {
                set code = code + "_gs_output_" + text(i) + " = "
                set i = i + 1
            }
            set segment = i
        } else {
            set i = i + 1
        }
    }
    return code + rewrite(file, segment, i, closed) + "\n"
}

fn lower_action(model: Model, action: Definition, closed: List<Closure>, fields: List<Binding>) -> Text {
    var code = "fn _gs_step_" + action.name + "(_gs_w: _gs_World"
    var i = 0
    while i < len(action.fields) {
        field = action.fields[i]
        var kind = field.kind
        if slot_of(model.domains, kind) >= 0 {
            set kind = "Int"
        }
        if kind != "Bool" and kind != "Int" {
            fail(diagnostic(model.unit.file, field.position, "OpenDomain  Native search supports Bool and finite integer inputs"))
        }
        set code = code + ", " + field.name + ": " + kind
        set i = i + 1
    }
    set code = code + ") -> _gs_World {\n" + bind_world(fields)
    set i = 0
    while i < len(fields) {
        field = fields[i]
        if field.changeable {
            set code = code + "var _gs_next_" + field.name + " = " + field.name + "\n"
            set code = code + "var _gs_wrote_" + field.name + " = false\n"
        }
        set i = i + 1
    }
    set code = code + action_body(model, action, closed)
    return code + "return _gs_World(" + columns(fields, false, true) + ")\n}\n"
}

fn event_at(model: Model, action: Definition, start: Int, closed: List<Closure>) -> EventSpec {
    file = model.unit.file
    var i = start
    explicit = start > 0 and word(file, i) == "("
    var axes: List<Interval> = []
    if explicit {
        set i = i + 1
        if len(action.fields) == 0 {
            fail(diagnostic(file, i, "Arity  Omit parentheses for a step without parameters"))
        }
    }
    var j = 0
    while j < len(action.fields) {
        param = action.fields[j]
        if explicit {
            if j != 0 {
                set i = need(file, i, ",")
            }
            axis = interval_at(file, i)
            if param.kind == "Bool" {
                fail(diagnostic(file, i, "TypeMismatch  Explicit ranges require integer parameters"))
            }
            if param.kind != "Int" {
                domain = domain_of(model, param)
                if axis.low < domain.low or axis.high > domain.high {
                    fail(diagnostic(file, i, "ArgumentOutOfRange  Range exceeds " + param.kind))
                }
            }
            set axes = append(axes, axis)
            set i = axis.after
        } else {
            set axes = append(axes, domain_of(model, param))
        }
        set j = j + 1
    }
    if explicit {
        set i = need(file, i, ")")
    }
    var filter = "true"
    if start > 0 and word(file, i) == "when" {
        test = expression(model.unit, model.scope, i + 1, 1, 0, "Bool")
        checked = match_type(file, i + 1, "Bool", test.kind)
        set filter = rewrite(file, i + 1, test.after, closed)
        set i = test.after
    }
    return EventSpec(action, axes, filter, i)
}

fn read_request(model: Model, selection: Text, closed: List<Closure>) -> Request {
    file = model.unit.file
    var position = slot_of(model.plans, selection)
    if selection == "" and len(model.plans) == 1 {
        set position = 0
    }
    if position < 0 {
        fail("MissingGoal  Select a simulation with --plan NAME")
    }
    var i = model.plans[position].position + 2
    var horizon = 4
    var budget = 10000
    if word(file, i) == "depth" {
        set horizon = plan_integer(file, need(file, i + 1, "="))
        set i = i + 3
    }
    if word(file, i) == "futures" {
        set budget = plan_integer(file, need(file, i + 1, "="))
        set i = i + 3
    }
    if horizon <= 0 or budget <= 0 {
        fail(diagnostic(file, i, "InvalidLimit  Bounds must be positive"))
    }
    var events: List<EventSpec> = []
    var used: List<Definition> = []
    while word(file, i) == "event" {
        name = identifier(file, i + 1)
        index = lookup(model.actions, name)
        if index < 0 {
            fail(diagnostic(file, i + 1, "UnknownStep  No step named '" + name + "'"))
        }
        if lookup(used, name) >= 0 {
            fail(diagnostic(file, i + 1, "DuplicateEvent  Repeated step '" + name + "'"))
        }
        item = event_at(model, model.actions[index], i + 2, closed)
        set events = append(events, item)
        set used = append(used, item.action)
        set i = item.after
    }
    if len(events) == 0 {
        var j = 0
        while j < len(model.actions) {
            set events = append(events, event_at(model, model.actions[j], 0, closed))
            set j = j + 1
        }
    }
    start = need(file, need(file, i, "goal"), "=")
    condition = expression(model.unit, model.scope, start, 1, 0, "Bool")
    checked_goal = match_type(file, start, "Bool", condition.kind)
    predicate = rewrite(file, start, condition.after, closed)
    set i = condition.after
    var mode = "find"
    var score = "0"
    if word(file, i) == "minimize" or word(file, i) == "maximize" {
        set mode = word(file, i)
        set i = need(file, i + 1, "=")
        if mode == "minimize" and word(file, i) == "steps" and (word(file, i + 1) == "}" or word(file, i + 1) == "heuristic") {
            set mode = "shortest"
            set i = i + 1
        } else {
            value = expression(model.unit, model.scope, i, 1, 0, "Int")
            checked = match_type(file, i, "Int", value.kind)
            set score = rewrite(file, i, value.after, closed)
            set i = value.after
        }
    }
    if word(file, i) == "heuristic" {
        hint = expression(model.unit, model.scope, need(file, i + 1, "="), 1, 0, "Int")
        checked = match_type(file, i, "Int", hint.kind)
        set i = hint.after
    }
    end = need(file, i, "}")
    return Request(events, horizon, budget, predicate, mode, score)
}

fn axis_size(axis: Interval) -> Int {
    return axis.high - axis.low + 1
}

fn combinations(axes: List<Interval>, start: Int) -> Int {
    var size = 1
    var j = start
    while j < len(axes) {
        set size = size * axis_size(axes[j])
        set j = j + 1
    }
    return size
}

fn lower_event(item: EventSpec, base: Int) -> Text {
    action = item.action
    var code = ""
    var call = "_gs_step_" + action.name + "(_gs_w"
    var label = "\"" + action.name + "(\""
    var i = 0
    while i < len(item.axes) {
        axis = item.axes[i]
        stride = combinations(item.axes, i + 1)
        key = "_gs_arg" + text(i)
        value = "(_gs_n - " + text(base) + ") / " + text(stride) + " % " + text(axis_size(axis))
        if action.fields[i].kind == "Bool" {
            set code = code + key + " = " + value + " != 0\n"
        } else {
            set code = code + key + " = " + value + " + " + text(axis.low) + "\n"
        }
        set call = call + ", " + key
        if i > 0 {
            set label = label + " + \", \""
        }
        set label = label + " + text(" + key + ")"
        set i = i + 1
    }
    return code + "return _gs_Trial(_gs_n + 1, true, " + call + "), " + label + " + \")\")\n"
}

fn lower_events(request: Request, fields: List<Binding>) -> Text {
    var enabled = "fn _gs_enabled(_gs_w: _gs_World, _gs_start: Int) -> Int {\n" + bind_world(fields) + "var _gs_i = _gs_start\n"
    var dispatch = "fn _gs_try(_gs_w: _gs_World, _gs_n: Int) -> _gs_Trial {\n"
    var base = 0
    var i = 0
    while i < len(request.actions) {
        item = request.actions[i]
        upper = base + combinations(item.axes, 0)
        set enabled = enabled + "if _gs_i < " + text(upper) + " {\nif " + item.filter + " {return _gs_i}\nset _gs_i = " + text(upper) + "\n}\n"
        set dispatch = dispatch + "if _gs_n < " + text(upper) + " {\n" + lower_event(item, base) + "}\n"
        set base = upper
        set i = i + 1
    }
    count = "fn _gs_count() -> Int {return " + text(base) + "}\n"
    return count + enabled + "return _gs_i\n}\n" + dispatch + "fail(\"Invalid event index\")\n}\n"
}

fn hash_mix(value: Text) -> Text {
    return "set _gs_h = (_gs_h * 257 + ((" + value + ") % 1000000007 + 1000000007)) % 1000000007\n"
}

fn hash_part(kind: Text, value: Text, level: Int) -> Text {
    if kind == "Int" {
        return hash_mix(value)
    }
    if kind == "Bool" {
        return "if " + value + " {\n" + hash_mix("1") + "} else {\n" + hash_mix("0") + "}\n"
    }
    if not list_type(kind) and kind != "Text" {
        return ""
    }
    var length = "len(" + value + ")"
    if kind == "Text" {
        set length = "byte_count(" + value + ")"
    }
    if level >= 3 {
        return hash_mix(length)
    }
    index = "_gs_idx" + text(level)
    var code = "if true {\nvar " + index + " = 0\n" + hash_mix(length)
    set code = code + "while " + index + " < " + length + " and " + index + " < 16 {\n"
    if kind == "Text" {
        set code = code + hash_mix("byte_at(" + value + ", " + index + ")")
    } else {
        set code = code + hash_part(element(kind), value + "[" + index + "]", level + 1)
    }
    return code + "set " + index + " = " + index + " + 1\n}\n}\n"
}

fn lower_hash(fields: List<Binding>) -> Text {
    var code = "fn _gs_hash(_gs_w: _gs_World) -> Int {\nvar _gs_h = 1\n"
    var i = 0
    while i < len(fields) {
        field = fields[i]
        if field.changeable {
            set code = code + hash_part(field.kind, "_gs_w." + field.name, 0)
        }
        set i = i + 1
    }
    return code + "return _gs_h\n}\n"
}

fn compile_query(source: Text, selection: Text, horizon: Int, budget: Int, attempts: Int) -> Text {
    model = scan_model(scan(source))
    closed = closures_for(model)
    fields = storage(model, len(model.globals))
    request = read_request(model, selection, closed)
    var limit = request.horizon
    var cap = request.budget
    if horizon >= 0 {
        set limit = horizon
    }
    if budget >= 0 {
        set cap = budget
    }
    if limit <= 0 or cap <= 0 or attempts < 0 {
        fail("InvalidLimit  Depth and futures must be positive. Step limits start at zero.")
    }
    var code = lower_globals(model, closed, fields)
    var i = 0
    while i < len(model.actions) {
        set code = code + lower_action(model, model.actions[i], closed, fields)
        set i = i + 1
    }
    set code = code + lower_events(request, fields) + lower_hash(fields)
    set code = code + "fn _gs_limit() -> Int {return " + text(limit) + "}\n"
    set code = code + "fn _gs_budget() -> Int {return " + text(cap) + "}\n"
    set code = code + "fn _gs_attempt_limit() -> Int {return " + text(attempts) + "}\n"
    set code = code + "fn _gs_mode() -> Text {return \"" + request.mode + "\"}\n"
    bindings = bind_world(fields)
    set code = code + "fn _gs_goal(_gs_w: _gs_World) -> Bool {\n" + bindings + "return " + request.predicate + "\n}\n"
    return code + "fn _gs_score(_gs_w: _gs_World) -> Int {\n" + bindings + "return " + request.score + "\n}"
}
