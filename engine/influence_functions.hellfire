record InfBodyKey {
    exact: Text,
    similar: Text
}

fn inf_call_name(program: Program, token: Text, aliases: List<Int>) -> Text {
    id = native_lookup(program, token)
    if id >= 0 and aliases[id] >= 0 {
        return program.definitions[aliases[id]].name
    }
    return token
}

fn inf_body_key(program: Program, d: Definition, result: Text, aliases: List<Int>) -> InfBodyKey {
    file = program.file
    var locals = d.fields
    signature = native_signature(d)
    var exact = signature
    var similar = signature
    var literal = false
    var i = d.body + 1
    while i < d.end - 1 {
        token = word(file, i)
        var key = token
        if syn_is_name(token) and word(file, i - 1) != "." {
            var slot = slot_of(locals, token)
            if word(file, i - 1) != "set" and word(file, i - 1) != ":" and (word(file, i + 1) == "=" or word(file, i + 1) == ":") {
                set slot = len(locals)
                set locals = append(locals, native_binding(token, "", false, i))
            }
            if slot >= 0 {
                set key = "$" + text(slot)
            } else if len(aliases) > 0 and word(file, i + 1) == "(" {
                set key = inf_call_name(program, token, aliases)
            }
        }
        set exact = exact + " " + key
        if digit(byte_at(token, 0)) {
            set literal = true
            set key = "#Int"
        } else if byte_at(token, 0) == 34 {
            set literal = true
            set key = "#Text"
        } else if token == "true" or token == "false" {
            set literal = true
            set key = "#Bool"
        }
        set similar = similar + " " + key
        set i = i + 1
    }
    if result != "" {
        set exact = signature + "=>" + result
    }
    if not literal or d.end - d.body < 6 {
        set similar = ""
    }
    return InfBodyKey(exact, similar)
}

fn inf_probe(keys: List<Text>, slots: List<Int>, key: Text) -> Int {
    var at = check_hash(key, len(slots))
    while slots[at] >= 0 and keys[slots[at]] != key {
        set at = (at + 1) % len(slots)
    }
    return at
}

fn inf_named_constant(d: Definition, summary: InfSummary) -> Bool {
    if len(d.fields) != 0 or len(summary.formula) != 1 or summary.formula[0].op != "return" {
        return false
    }
    term = summary.formula[0].value
    return term.op == "text" or term.op == "bool" or term.op == "int" or term.op == "neg" and term.args[0].op == "int"
}

fn inf_near(file: File, a: Definition, b: Definition) -> Bool {
    if a.end - a.body != b.end - b.body {
        return false
    }
    var changes = 0
    var i = 1
    while i + 1 < a.end - a.body {
        token = word(file, a.body + i)
        if digit(byte_at(token, 0)) or byte_at(token, 0) == 34 or token == "true" or token == "false" {
            if token != word(file, b.body + i) {
                set changes = changes + 1
                if changes > 2 {
                    return false
                }
            }
        }
        set i = i + 1
    }
    return changes > 0
}

fn inf_delegate(program: Program, d: Definition, cutoff: Int) -> Bool {
    lines = backend_body(program, d).lines
    if len(lines) != 1 or lines[0].op != "return" {
        return false
    }
    call = lines[0].value
    if call.op != "call" or token_start(program.file, call.target) < cutoff {
        return false
    }
    var i = 0
    while i < len(call.args) {
        if call.args[i].op != "local" {
            return false
        }
        set i = i + 1
    }
    return true
}

fn inf_comparable(d: Definition) -> Bool {
    if not scalar(d.result) and d.result != "Text" {
        return false
    }
    var i = 0
    while i < len(d.fields) {
        kind = d.fields[i].kind
        if not scalar(kind) and kind != "Text" {
            return false
        }
        set i = i + 1
    }
    return true
}

fn inf_match(d: Definition, prior: Definition, shared: Bool, code: Text, message: Text) -> InfLint {
    var note = syn_note(prior.start + 1, prior.start + 2, "Matching implementation")
    if shared {
        set note = syn_note(-1, -1, "Matching implementation in shared source")
    }
    var detail = message
    if code != "DuplicateFunction" and inf_comparable(d) {
        set detail = detail + " Try compare with --entry " + d.name + " --candidate-entry " + prior.name + " --challenge."
    }
    issue = Issue("Static", code, detail, d.start + 1, d.start + 2, [note])
    return InfLint(issue, d.name, code == "DuplicateFunction")
}

fn inf_return_key(program: Program, d: Definition, aliases: List<Int>) -> Text {
    if d.shape or d.body == d.end or d.end - d.body > 192 or len(d.fields) == 0 or not inf_comparable(d) {
        return ""
    }
    file = program.file
    var start = d.body + 1
    if word(file, start) == "if" {
        lines = backend_body(program, d).lines
        if len(lines) != 2 or lines[1].op != "return" or len(lines[0].no) > 0 or len(lines[0].yes) != 1 or lines[0].yes[0].op != "fail" {
            return ""
        }
        set start = lines[1].start
    }
    if word(file, start) != "return" or d.end - start < 5 {
        return ""
    }
    var key = native_signature(d)
    var i = start + 1
    while i < d.end - 1 {
        token = word(file, i)
        var part = token
        if syn_is_name(token) and word(file, i - 1) != "." {
            arg = slot_of(d.fields, token)
            if arg >= 0 {
                set part = "$" + text(arg)
            } else if word(file, i + 1) == "(" {
                set part = inf_call_name(program, token, aliases)
            }
        }
        set key = key + " " + part
        set i = i + 1
    }
    return key
}

fn inf_guards(program: Program, aliases: List<Int>, shared: Int) -> List<InfLint> {
    count = len(program.definitions)
    var slots = check_fill(count * 3 + 1, -1)
    var keys: List<Text> = []
    var out: List<InfLint> = []
    var i = 0
    while i < count {
        id = (shared + i) % count
        d = program.definitions[id]
        key = inf_return_key(program, d, aliases)
        if key != "" {
            at = inf_probe(keys, slots, key)
            if slots[at] < 0 {
                set slots = put(slots, at, i)
            } else if id < shared {
                other = (shared + slots[at]) % count
                previous = program.definitions[other]
                guarded = word(program.file, d.body + 1) == "if"
                if guarded != (word(program.file, previous.body + 1) == "if") {
                    var checked = previous.name
                    if guarded {
                        set checked = d.name
                    }
                    message = "'" + d.name + "' and '" + previous.name + "' have matching return expressions after name normalization. Only '" + checked + "' has a leading failure check. Preserve that distinction."
                    set out = append(out, inf_match(d, previous, other >= shared, "GuardedAlternative", message))
                }
            }
        }
        set keys = append(keys, key)
        set i = i + 1
    }
    return out
}

fn inf_duplicates(program: Program, summaries: List<InfSummary>, parents: List<Int>, cutoff: Int, entry: Text) -> List<InfLint> {
    var exact: List<Text> = []
    var similar: List<Text> = []
    count = len(program.definitions)
    var names = check_fill(count * 3 + 1, -1)
    var aliases = check_fill(count, -1)
    var shapes = names
    var out: List<InfLint> = []
    var shared = 0
    while shared < count and token_start(program.file, program.definitions[shared].start) < cutoff {
        set shared = shared + 1
    }
    var i = 0
    while i < count {
        id = (shared + i) % count
        d = program.definitions[id]
        var key = InfBodyKey("", "")
        if summaries[id].ready and not inf_named_constant(d, summaries[id]) and not (d.name == entry and inf_delegate(program, d, 0)) {
            set key = inf_body_key(program, d, summaries[id].result, [])
            at = inf_probe(exact, names, key.exact)
            var found = names[at]
            exact_match = found >= 0
            if not exact_match {
                set names = put(names, at, i)
                if key.similar != "" {
                    other = inf_probe(similar, shapes, key.similar)
                    set found = shapes[other]
                    if found < 0 {
                        set shapes = put(shapes, other, i)
                    }
                }
            }
            prior = (shared + found) % count
            if exact_match {
                set aliases = put(aliases, id, prior)
            }
            matched = id < shared and found >= 0 and (exact_match or inf_near(program.file, d, program.definitions[prior]))
            if matched and not (prior >= shared and parents[id] == id and inf_delegate(program, d, cutoff)) {
                first = program.definitions[prior]
                var code = "SimilarFunction"
                var message = "The structure of '" + d.name + "' matches '" + first.name + "' with different literals. Review whether one parameterized implementation would clarify the difference."
                if exact_match {
                    set code = "DuplicateFunction"
                    set message = "'" + d.name + "' and '" + first.name + "' have the same normalized implementation. Check whether both interfaces are required."
                }
                set out = append(out, inf_match(d, first, prior >= shared, code, message))
            }
        }
        set exact = append(exact, key.exact)
        set similar = append(similar, key.similar)
        set i = i + 1
    }
    return inf_concat(out, inf_guards(program, aliases, shared))
}

fn inf_fields(program: Program, roots: List<Int>, effective: List<Int>, summaries: List<InfSummary>) -> List<Int> {
    var observed = check_fill(len(program.file.tokens), -1)
    var boundary = check_fill(len(program.definitions), -1)
    var todo: List<Int> = []
    var i = 0
    while i < len(roots) {
        id = roots[i]
        output = inf_type(program, program.definitions[id].result)
        if output >= 0 and boundary[output] < 0 {
            set boundary = put(boundary, output, id)
            set todo = append(todo, output)
        }
        set i = i + 1
    }
    set i = 0
    while i < len(summaries) {
        if effective[i] >= 0 {
            refs = summaries[i].live
            var j = 0
            while j < len(refs) {
                site = refs[j]
                if site >= 0 {
                    set observed = put(observed, site, i)
                } else if boundary[-1 - site] < 0 {
                    set boundary = put(boundary, -1 - site, i)
                    set todo = append(todo, -1 - site)
                }
                set j = j + 1
            }
        }
        set i = i + 1
    }
    set i = 0
    while i < len(todo) {
        id = todo[i]
        fields = program.definitions[id].fields
        var j = 0
        while j < len(fields) {
            set observed = put(observed, fields[j].position, boundary[id])
            inner = inf_type(program, fields[j].kind)
            if inner >= 0 and boundary[inner] < 0 {
                set boundary = put(boundary, inner, boundary[id])
                set todo = append(todo, inner)
            }
            set j = j + 1
        }
        set i = i + 1
    }
    return observed
}

fn inf_imports(program: Program) -> Bool {
    var i = 0
    while i < len(program.definitions) {
        d = program.definitions[i]
        if not d.shape and d.body == d.end {
            return true
        }
        set i = i + 1
    }
    return false
}

fn inf_import(program: Program, d: Definition) -> InfSummary {
    var live: List<Int> = []
    output = inf_type(program, d.result)
    if output >= 0 {
        set live = append(live, -1 - output)
    }
    var i = 0
    while i < len(d.fields) {
        arg = d.fields[i]
        set live = append(live, arg.position)
        shape = inf_type(program, arg.kind)
        if shape >= 0 {
            set live = inf_add(live, -1 - shape)
        }
        set i = i + 1
    }
    return InfSummary(false, true, true, live, [], "", [], 0, [])
}

fn inf_summaries(program: Program, order: List<Int>, observed: List<Int>) -> List<InfSummary> {
    var summaries: List<InfSummary> = []
    while len(summaries) < len(order) {
        set summaries = append(summaries, InfSummary(false, true, false, [], [], "", [], 0, []))
    }
    var i = 0
    while i < len(order) {
        id = order[i]
        d = program.definitions[id]
        if not d.shape and d.body != d.end {
            info = inf_summary(InfScope(program, d.name, summaries, observed), d)
            set summaries = put(summaries, id, info)
        } else if not d.shape {
            set summaries = put(summaries, id, inf_import(program, d))
        }
        set i = i + 1
    }
    return summaries
}

fn inf_hidden_fields(program: Program, parents: List<Int>, observed: List<Int>) -> Int {
    var total = 0
    var i = 0
    while i < len(program.definitions) {
        d = program.definitions[i]
        if d.shape and parents[i] >= 0 {
            var j = 0
            while j < len(d.fields) {
                if observed[d.fields[j].position] < 0 {
                    set total = total + 1
                }
                set j = j + 1
            }
        }
        set i = i + 1
    }
    return total
}

fn inf_analyze(input: Program, entry: Text, cutoff: Int, allocations: Bool, library: Bool, against: Bool) -> InfAudit {
    resources = allocations or against
    var program = input
    if resources and library {
        set program = native_exposed_layouts(input, entry)
    }
    verified = native_validate(program)
    var graph: List<List<Int>> = []
    var calls: List<InfCalls> = []
    var targets: List<List<Int>> = []
    scoped = against and (entry != "" or not library and native_lookup(program, "main") >= 0)
    var roots: List<Int> = []
    var selected = entry
    var i = 0
    while i < len(program.definitions) {
        d = program.definitions[i]
        var code = ""
        if not d.shape and d.body != d.end {
            if resources {
                set code = native_emit_function(program, d, false, false)
            }
            if library or token_start(program.file, d.start) < cutoff {
                set roots = append(roots, i)
            }
            if not library and selected == "" and d.name == "main" {
                set selected = "main"
            }
        }
        if resources {
            emitted = inf_calls(program, d, code, library, scoped)
            set calls = append(calls, emitted)
            set targets = append(targets, emitted.targets)
        }
        set graph = append(graph, inf_edges(program, d))
        set i = i + 1
    }
    if selected != "" {
        set roots = [inf_function(program, selected)]
        target = program.definitions[roots[0]]
        if target.body == target.end {
            fail("MissingEntry  Choose an entry with a Hellfire body.")
        }
    }
    order = native_order(graph)
    parents = inf_reach(program, roots, graph, [])
    var summaries = inf_summaries(program, order, [])
    var effective = inf_reach(program, roots, graph, summaries)
    var observed = inf_fields(program, roots, effective, summaries)
    var hidden = 0
    set i = 0
    while selected != "" and i < 3 and inf_hidden_fields(program, parents, observed) > hidden {
        set hidden = inf_hidden_fields(program, parents, observed)
        set summaries = inf_summaries(program, order, observed)
        set effective = inf_reach(program, roots, graph, summaries)
        set observed = inf_fields(program, roots, effective, summaries)
        set i = i + 1
    }
    var lints: List<InfLint> = []
    set i = 0
    while i < len(program.definitions) and token_start(program.file, program.definitions[i].start) < cutoff {
        d = program.definitions[i]
        if parents[i] < 0 and selected != "" {
            set lints = append(lints, inf_issue("UnreachableDefinition", "'" + d.name + "' has no reference path from entry '" + selected + "'. Check other exported entry points before removal.", d.name, d.start + 1, true))
        } else if parents[i] < 0 and not d.shape and d.body == d.end {
            if len(roots) > 0 {
                set lints = append(lints, inf_issue("UnreachableDefinition", "No exported Hellfire function refers to host function '" + d.name + "'.", d.name, d.start + 1, true))
            }
        } else if not d.shape {
            if effective[i] < 0 {
                var origin = "the exported functions"
                if selected != "" {
                    set origin = "'" + selected + "'"
                }
                set lints = append(lints, inf_issue("IneffectiveFunction", "Calls to '" + d.name + "' have no effect on a result or check reachable from " + origin + ". Keep any effects in evaluated arguments.", d.name, d.start + 1, true))
            }
            set lints = inf_concat(lints, summaries[i].lints)
        } else if selected != "" {
            var j = 0
            while j < len(d.fields) {
                field = d.fields[j]
                if observed[field.position] < 0 and byte_at(field.name, 0) != 95 {
                    symbol = d.name + "." + field.name
                    set lints = append(lints, inf_issue("UnobservedField", "'" + symbol + "' is neither observed nor returned from '" + selected + "'. Preserve any checks in constructor arguments.", symbol, field.position, true))
                }
                set j = j + 1
            }
        }
        set i = i + 1
    }
    set lints = inf_concat(lints, inf_duplicates(program, summaries, parents, cutoff, selected))
    incoming = inf_reverse(targets)
    var footprint = InfFootprint(0, 0)
    if scoped and selected != "" {
        set footprint = inf_footprint(program, roots, calls, targets, incoming)
    }
    return InfAudit(program, selected, cutoff, roots, parents, effective, summaries, observed, inf_allocations(calls, incoming), footprint, lints)
}
