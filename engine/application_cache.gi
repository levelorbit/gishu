record AppEdit {
    start: Int,
    after: Int,
    code: Text
}

fn cache_insert(edits: List<AppEdit>, edit: AppEdit) -> List<AppEdit> {
    var i = len(edits)
    var ordered = append(edits, edit)
    while i > 0 and edit.start < ordered[i - 1].start {
        set ordered = put(ordered, i, ordered[i - 1])
        set i = i - 1
    }
    return put(ordered, i, edit)
}

fn cache_emit(file: File, d: Definition, edits: List<AppEdit>) -> Text {
    if len(edits) == 0 {
        return ""
    }
    var start = d.start
    var i = 0
    var pieces: List<Text> = []
    while i < len(edits) {
        edit = edits[i]
        if edit.start < start or edit.after > d.end {
            return ""
        }
        set pieces = append(pieces, gs_span(file, start, edit.start))
        set pieces = append(pieces, edit.code)
        set start = edit.after
        set i = i + 1
    }
    set pieces = append(pieces, gs_span(file, start, d.end))
    return gs_trim(fmt_native_source(text_join(pieces, " ")))
}

fn cache_close(file: File, start: Int) -> Int {
    var i = start + 1
    var level = 1
    while level > 0 and i < len(file.tokens) {
        token = word(file, i)
        if token == "(" or token == "{" {
            set level = level + 1
        } else if token == ")" or token == "}" {
            set level = level - 1
        }
        set i = i + 1
    }
    return i - 1
}

fn cache_prefix(file: File) -> Text {
    var name = "hellfire_cache_"
    var at = text_find(file.source, name)
    while at >= 0 {
        var after = at + byte_count(name)
        while after < byte_count(file.source) and byte_at(file.source, after) == 120 {
            set after = after + 1
        }
        set name = slice(file.source, at, after) + "x"
        set at = text_find_from(file.source, name, after)
    }
    return name
}

fn cache_budget(file: File, d: Definition) -> Bool {
    var slots = len(d.fields)
    var level = 0
    var i = d.body + 1
    while i < d.end {
        token = word(file, i)
        if token == "=" {
            set slots = slots + 1
        } else if token == "{" {
            set level = level + 1
        } else if token == "}" {
            set level = level - 1
        }
        if slots > 224 or level > 56 {
            return false
        }
        set i = i + 1
    }
    return true
}

fn cache_seed(kind: Text) -> Text {
    if kind == "Int" {
        return "0"
    }
    if kind == "Bool" {
        return "false"
    }
    if kind == "Text" {
        return "\"\""
    }
    if list_type(kind) and not needs_element(kind) {
        return "[]"
    }
    return ""
}

fn cache_variable(name: Text, kind: Text) -> Text {
    return "var " + name + ": " + kind + " = " + cache_seed(kind) + "\n"
}

fn cache_stable(term: IrTerm, loop: IrStatement) -> Bool {
    if term.op == "text" or term.op == "int" or term.op == "bool" {
        return true
    }
    if term.op == "field" {
        return cache_stable(term.args[0], loop)
    }
    return term.op == "local" and term.target < loop.start and not cache_mutates(loop.yes, term.target, 0)
}

fn cache_worthwhile(program: Program, callee: Definition) -> Bool {
    if len(native_substring(program, callee)) > 0 or len(native_byte_scan(program, callee)) > 0 {
        return false
    }
    roots = native_roots(program, callee.name)
    var i = 0
    var expensive = false
    while i < len(roots) {
        d = program.definitions[roots[i]]
        if d.body == d.end {
            return false
        }
        var k = d.body + 1
        while not expensive and k < d.end {
            token = word(program.file, k)
            if token == "while" or token == "text_find" or token == "text_find_from" or token == "text_filter" or token != "text" and native_text_result(token) {
                set expensive = true
            }
            set k = k + 1
        }
        set i = i + 1
    }
    return expensive
}

fn cache_call(expr: IrTerm) -> IrTerm {
    if len(expr.args) == 2 and gs_has(["+", "-", "*", "/", "%", "==", "!=", "<", ">", "<=", ">="], expr.op) {
        if gs_has(["local", "int", "bool", "text"], expr.args[0].op) {
            return cache_call(expr.args[1])
        }
        return cache_call(expr.args[0])
    }
    return expr
}

fn cache_site(program: Program, loop: IrStatement, line: IrStatement, prefix: Text, adaptive: Bool) -> List<AppEdit> {
    if not gs_has(["bind", "var", "set", "if"], line.op) {
        return []
    }
    file = program.file
    var subject = cache_call(line.value)
    var call = subject
    if cache_builtin(file, subject, "len") {
        set call = subject.args[0]
        if adaptive {
            set subject = call
        }
    }
    if len(call.args) > 8 or cache_seed(call.kind) == "" {
        return []
    }
    var roles: List<Int> = []
    if adaptive {
        set roles = native_filter_call(program, call)
        if len(roles) != 2 {
            return []
        }
    } else if call.op == "call" {
        callee = program.definitions[native_lookup(program, word(file, call.start))]
        if not cache_worthwhile(program, callee) {
            return []
        }
    } else if not cache_builtin(file, call, "text_filter") {
        return []
    }
    value = prefix + "value"
    valid = prefix + "valid"
    var setup = cache_variable(valid, "Bool") + cache_variable(value, subject.kind)
    var prepare = ""
    var save = ""
    var test = "not " + valid
    var actuals: List<Text> = []
    var previous: List<Text> = []
    var i = 0
    var start = call.start + 2
    while i < len(call.args) {
        arg = call.args[i]
        raw = gs_span(file, start, arg.after)
        if cache_stable(arg, loop) {
            set actuals = append(actuals, raw)
            set previous = append(previous, raw)
        } else {
            kind = arg.kind
            if cache_seed(kind) == "" {
                return []
            }
            key = prefix + "argument" + text(i)
            prior = prefix + "prior" + text(i)
            set setup = setup + cache_variable(prior, kind)
            set prepare = prepare + key + ": " + kind + " = " + raw + "\n"
            set save = save + "set " + prior + " = " + key + "\n"
            set test = test + " or " + prior + " != " + key
            set actuals = append(actuals, key)
            set previous = append(previous, prior)
        }
        set start = arg.after + 1
        set i = i + 1
    }
    var invocation = word(file, call.start) + "(" + text_join(actuals, ", ") + ")"
    if subject.start != call.start {
        set invocation = "len(" + invocation + ")"
    }
    var compute = "set " + value + " = " + invocation
    if adaptive {
        set compute = cache_refinement(roles, prefix, actuals, previous, compute)
        if compute == "" {
            return []
        }
    }
    guard = prepare + "if " + test + " {\n" + compute + "\n" + save + "set " + valid + " = true\n}\n"
    close = cache_close(file, subject.start + 1)
    return [AppEdit(loop.start, loop.start, setup), AppEdit(line.start, line.start, guard), AppEdit(subject.start, close + 1, value)]
}

fn cache_loop(program: Program, lines: List<IrStatement>, prefix: Text, adaptive: Bool) -> List<AppEdit> {
    var i = 0
    while i < len(lines) {
        line = lines[i]
        if line.op == "while" {
            var j = 0
            while j < len(line.yes) {
                site = cache_site(program, line, line.yes[j], prefix, adaptive)
                if len(site) > 0 {
                    return site
                }
                set j = j + 1
            }
        }
        yes = cache_loop(program, line.yes, prefix, adaptive)
        if len(yes) > 0 {
            return yes
        }
        no = cache_loop(program, line.no, prefix, adaptive)
        if len(no) > 0 {
            return no
        }
        set i = i + 1
    }
    return []
}
