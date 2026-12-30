fn cache_refinement(roles: List<Int>, prefix: Text, actuals: List<Text>, previous: List<Text>, compute: Text) -> Text {
    key = roles[0]
    query = roles[1]
    if actuals[query] == previous[query] {
        return ""
    }
    value = prefix + "value"
    var narrow = prefix + "valid and len(" + value + ") < len(" + actuals[key] + ")"
    set narrow = narrow + " and text_find(" + actuals[query] + ", " + previous[query] + ") >= 0"
    if actuals[key] != previous[key] {
        set narrow = narrow + " and " + actuals[key] + " == " + previous[key]
    }
    hits = prefix + "hits"
    subset = cache_subset(prefix, actuals[key], actuals[query], value, hits)
    var body = "if " + narrow + " {\n" + cache_variable(hits, "List<Int>") + subset
    set body = body + "set " + value + " = " + hits + "\n"
    return body + "} else {\n" + compute + "\n}"
}

fn cache_subset(prefix: Text, keys: Text, query: Text, rows: Text, hits: Text) -> Text {
    pos = prefix + "position"
    idx = prefix + "index"
    predicate = "text_find(" + keys + "[" + idx + "], " + query + ") >= 0"
    var body = cache_variable(pos, "Int")
    set body = body + "while " + pos + " < len(" + rows + ") {\n" + idx + " = " + rows + "[" + pos + "]\n"
    set body = body + "if " + predicate + " { set " + hits + " = append(" + hits + ", " + idx + ") }\n"
    return body + "set " + pos + " = " + pos + " + 1\n}\n"
}

fn app_induction(loop: IrStatement) -> List<IrTerm> {
    test = loop.value
    if loop.op != "while" or len(loop.yes) < 2 or test.op != "<" and test.op != ">" {
        return []
    }
    var side = 0
    if test.op == ">" {
        set side = 1
    }
    cursor = test.args[side]
    if cursor.op != "local" or not native_advances(loop.yes[len(loop.yes) - 1], cursor.target) {
        return []
    }
    return [cursor, test.args[1 - side]]
}

fn cache_normal_guard(file: File, loop: IrStatement, check: IrStatement, hits: Int, index: Int, edits: List<AppEdit>) -> List<AppEdit> {
    if check.op != "if" or len(check.no) > 0 or cache_mutates([check], hits, 0) or cache_mutates([check], index, 0) {
        return []
    }
    var test = check.value
    while test.op == "and" {
        set test = test.args[0]
    }
    if not comparison_operator(test.op) {
        return []
    }
    a = test.args[0]
    b = test.args[1]
    if a.op == "local" and b.op == "int" and cache_stable(a, loop) {
        return edits
    }
    if a.op != "int" or b.op != "local" or not cache_stable(b, loop) {
        return []
    }
    var fixes = append(edits, AppEdit(a.start, a.start + 1, word(file, b.start)))
    set fixes = append(fixes, AppEdit(test.start, test.start + 1, reverse_comparison(test.op)))
    return append(fixes, AppEdit(b.start, b.start + 1, word(file, a.start)))
}

fn cache_pattern(program: Program, loop: IrStatement) -> List<AppEdit> {
    file = program.file
    body = loop.yes
    n = len(body)
    terms = app_induction(loop)
    if n > 4 or len(terms) == 0 {
        return []
    }
    cursor = terms[0]
    upper = terms[1]
    advance = body[n - 1]
    var bound = upper
    if cache_builtin(file, upper, "len") {
        set bound = upper.args[0]
        if not list_type(bound.kind) {
            return []
        }
    }
    if bound.op != "local" or not cache_stable(bound, loop) {
        return []
    }
    var edits: List<AppEdit> = []
    if loop.value.op == ">" {
        var limit = word(file, bound.target)
        if upper.op != "local" {
            set limit = "len(" + limit + ")"
        }
        set edits = append(edits, AppEdit(loop.start + 1, loop.value.after, word(file, cursor.target) + " < " + limit))
    }
    var row = cursor.target
    choice = body[n - 2]
    var addition = choice
    if choice.op == "if" {
        if upper.op == "local" or len(choice.yes) == 0 or len(choice.yes) > 2 or len(choice.no) != 0 {
            return []
        }
        args = cache_predicate(program, choice.value)
        if len(args) != 2 or args[1].op != "local" or not cache_stable(args[1], loop) {
            return []
        }
        var item = args[0]
        var prior = n - 2
        if prior > 0 and item.op == "local" {
            alias = body[prior - 1]
            if alias.op != "bind" or alias.target != item.target or native_uses_after(choice.yes, 0, alias.target) {
                return []
            }
            set item = alias.value
            set prior = prior - 1
            if item.op == "index" and item.args[0].op == "local" and item.args[1].op == "local" {
                key = word(file, item.args[0].target) + "[" + word(file, item.args[1].target) + "]"
                use = args[0].start
                set edits = append(edits, AppEdit(alias.start, choice.start, ""))
                set edits = append(edits, AppEdit(use, use + 1, key))
            }
        }
        if prior == 1 {
            first = body[0]
            if first.op != "bind" or first.value.op != "index" or not cache_named(first.value.args[0], bound.target) or not cache_named(first.value.args[1], row) {
                return []
            }
            set row = first.target
        }
        if prior > 1 or item.op != "index" or item.args[0].op != "local" or not cache_stable(item.args[0], loop) or not cache_named(item.args[1], row) {
            return []
        }
        set addition = choice.yes[len(choice.yes) - 1]
    } else if n > 3 {
        return []
    }
    if addition.op != "set" or not native_forwards(program, addition.value, "append") or not cache_named(addition.value.args[0], addition.target) or not cache_named(addition.value.args[1], row) {
        return []
    }
    if addition.value.op == "call" {
        set edits = append(edits, AppEdit(addition.value.start, addition.value.start + 1, "append"))
    }
    if cache_integer(advance.value.args[0], 1) {
        set edits = append(edits, AppEdit(advance.start + 3, advance.value.after, word(file, cursor.target) + " + 1"))
    }
    if choice.op == "if" and len(choice.yes) == 2 {
        return cache_normal_guard(file, loop, choice.yes[0], addition.target, cursor.target, edits)
    }
    if choice.op != "if" and n == 3 {
        return cache_normal_guard(file, loop, body[0], addition.target, cursor.target, edits)
    }
    return edits
}

fn cache_patterns(program: Program, d: Definition) -> Text {
    if d.shape or d.body == d.end or not ir_body_fits(program.file, d) or not cache_budget(program.file, d) {
        return ""
    }
    var edits: List<AppEdit> = []
    lines = snapshot_lines(backend_body(program, d).lines, [])
    var i = 0
    while i < len(lines) {
        if lines[i].op == "while" {
            changes = cache_pattern(program, lines[i])
            var j = 0
            while j < len(changes) {
                set edits = cache_insert(edits, changes[j])
                set j = j + 1
            }
        }
        set i = i + 1
    }
    return cache_emit(program.file, d, edits)
}

fn app_tally_reads(program: Program, value: IrTerm, target: Int, prior: List<AppEdit>) -> List<AppEdit> {
    if len(value.args) == 1 and cache_named(value.args[0], target) and native_forwards(program, value, "len") {
        file = program.file
        return append(prior, AppEdit(value.start, cache_close(file, value.start + 1) + 1, word(file, target)))
    }
    if cache_named(value, target) {
        return []
    }
    var edits = prior
    var i = 0
    while i < len(value.args) and len(edits) > 0 {
        set edits = app_tally_reads(program, value.args[i], target, edits)
        set i = i + 1
    }
    return edits
}

fn app_tally_edits(program: Program, lines: List<IrStatement>, target: Int) -> List<AppEdit> {
    file = program.file
    name = word(file, target)
    var edits: List<AppEdit> = []
    var i = 0
    while i + 1 < len(lines) {
        line = lines[i]
        value = line.value
        if line.target == target {
            if line.op == "var" and value.op == "list" and len(value.args) == 0 {
                set edits = append(edits, AppEdit(line.start, value.after, "var " + name + " = 0"))
            } else if line.op == "set" and native_forwards(program, value, "append") and cache_named(value.args[0], target) and ir_simple(value.args[1]) {
                set edits = append(edits, AppEdit(line.start, value.after, "set " + name + " = " + name + " + 1"))
            } else {
                return []
            }
        } else if native_reads(value, target) {
            return []
        }
        set i = i + 1
    }
    if len(edits) < 2 {
        return []
    }
    return app_tally_reads(program, lines[len(lines) - 1].value, target, edits)
}

fn app_tally(program: Program, d: Definition) -> Text {
    file = program.file
    if d.shape or d.body == d.end or not ir_body_fits(file, d) or not cache_budget(file, d) {
        return ""
    }
    var at = d.body + 1
    while at + 1 < d.end and (word(file, at) != "[" or word(file, at + 1) != "]") {
        set at = at + 1
    }
    if at + 1 >= d.end {
        return ""
    }
    body = backend_body(program, d).lines
    last = body[len(body) - 1]
    if last.op != "return" {
        return ""
    }
    var lines: List<IrStatement> = []
    var edits: List<AppEdit> = []
    var i = 0
    while i + 1 < len(body) {
        line = body[i]
        if line.op == "var" and line.value.op == "list" and len(line.value.args) == 0 and native_reads(last.value, line.target) {
            if len(lines) == 0 {
                set lines = snapshot_lines(body, [])
            }
            changes = app_tally_edits(program, lines, line.target)
            var j = 0
            while j < len(changes) {
                set edits = cache_insert(edits, changes[j])
                set j = j + 1
            }
        }
        set i = i + 1
    }
    return cache_emit(file, d, edits)
}
