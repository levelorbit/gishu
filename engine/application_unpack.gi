record UnpackPlan {
    owner: Definition,
    item: Definition,
    field: Int,
    prefix: Text,
    local: Int
}

fn unpack_small(d: Definition) -> Bool {
    if not d.shape or len(d.fields) == 0 or len(d.fields) > 8 {
        return false
    }
    var i = 0
    while i < len(d.fields) {
        if not scalar(d.fields[i].kind) {
            return false
        }
        set i = i + 1
    }
    return true
}

fn unpack_parts(plan: UnpackPlan, base: Text, renamed: Bool, signature: Bool) -> Text {
    var parts: List<Text> = []
    var i = 0
    while i < len(plan.item.fields) {
        field = plan.item.fields[i]
        var value = base
        if renamed {
            set value = value + plan.prefix + "field_"
        }
        set value = value + field.name
        if signature {
            set value = value + ": " + field.kind
        }
        set parts = append(parts, value)
        set i = i + 1
    }
    return text_join(parts, ", ")
}

fn unpack_stable(term: IrTerm) -> Bool {
    return term.op == "local" or term.op == "field" and unpack_stable(term.args[0])
}

fn unpack_argument(file: File, term: IrTerm, plan: UnpackPlan, prior: CacheCalls) -> CacheCalls {
    actual = term.args[plan.field]
    var start = term.start + 2
    if plan.field > 0 {
        set start = term.args[plan.field - 1].after + 1
    }
    var edits = prior.edits
    var reads = prior.reads
    if actual.op == "record" {
        close = cache_close(file, actual.start + 1)
        set edits = cache_insert(edits, AppEdit(start, actual.start + 2, ""))
        set edits = cache_insert(edits, AppEdit(close, actual.after, ""))
        set reads = true
    } else if unpack_stable(actual) {
        var base = gs_span(file, start, actual.after) + "."
        var renamed = false
        if plan.owner.shape and actual.op == "field" and actual.target == plan.owner.fields[plan.field].position {
            wrapped = actual.after - actual.start - 1
            set base = gs_span(file, start + wrapped, actual.start)
            set renamed = true
        }
        set edits = cache_insert(edits, AppEdit(start, actual.after, unpack_parts(plan, base, renamed, false)))
    } else if plan.owner.shape {
        return CacheCalls([], false, true)
    } else {
        return prior
    }
    if not plan.owner.shape {
        set edits = cache_insert(edits, AppEdit(term.start, term.start + 1, plan.prefix + "call"))
    }
    return CacheCalls(edits, reads, false)
}

fn unpack_projection(file: File, term: IrTerm, code: Text) -> AppEdit {
    start = term.args[0].start
    close = gs_span(file, start + 1, term.start - 1)
    return AppEdit(start, term.start + 1, code + close)
}

fn unpack_term(file: File, term: IrTerm, plan: UnpackPlan, prior: CacheCalls) -> CacheCalls {
    var slot = plan.local
    if slot < 0 {
        set slot = plan.owner.fields[plan.field].position
    }
    if not plan.owner.shape and cache_named(term, slot) {
        return CacheCalls([], false, true)
    }
    if term.op == "field" {
        base = term.args[0]
        if not plan.owner.shape and cache_named(base, slot) or plan.owner.shape and base.op == "field" and base.target == slot {
            code = plan.prefix + "field_" + plan.item.fields[term.number].name
            updated = CacheCalls(cache_insert(prior.edits, unpack_projection(file, term, code)), prior.reads, false)
            if plan.owner.shape {
                return unpack_term(file, base.args[0], plan, updated)
            }
            return updated
        }
        if plan.owner.shape and term.target == slot {
            if base.op != "local" {
                return CacheCalls([], false, true)
            }
            parts = unpack_parts(plan, word(file, base.start) + ".", true, false)
            code = plan.item.name + "(" + parts + ")"
            return CacheCalls(cache_insert(prior.edits, unpack_projection(file, term, code)), prior.reads, false)
        }
    }
    var calls = prior
    matches = plan.local < 0 and (term.op == "call" or term.op == "record") and term.target == plan.owner.start + 1
    if matches {
        set calls = unpack_argument(file, term, plan, calls)
    }
    var i = 0
    while i < len(term.args) and not calls.blocked {
        arg = term.args[i]
        if not matches or i != plan.field or not unpack_stable(arg) {
            set calls = unpack_term(file, arg, plan, calls)
        } else if not plan.owner.shape and cache_named(arg, slot) {
            return CacheCalls([], false, true)
        }
        set i = i + 1
    }
    return calls
}

fn unpack_lines(file: File, lines: List<IrStatement>, plan: UnpackPlan, prior: CacheCalls) -> CacheCalls {
    var calls = prior
    var i = 0
    while i < len(lines) and not calls.blocked {
        line = lines[i]
        set calls = unpack_term(file, line.value, plan, calls)
        set calls = unpack_lines(file, line.yes, plan, calls)
        set calls = unpack_lines(file, line.no, plan, calls)
        set i = i + 1
    }
    return calls
}

fn unpack_wrapper(file: File, plan: UnpackPlan) -> Text {
    d = plan.owner
    var actuals: List<Text> = []
    var i = 0
    while i < len(d.fields) {
        var name = d.fields[i].name
        if i == plan.field {
            set name = unpack_parts(plan, name + ".", false, false)
        }
        set actuals = append(actuals, name)
        set i = i + 1
    }
    body = " { return " + plan.prefix + "call(" + text_join(actuals, ", ") + ") }"
    return gs_trim(fmt_native_source(gs_span(file, d.start, d.body) + body))
}

fn unpack_apply(program: Program, plan: UnpackPlan) -> Text {
    file = program.file
    var sections: List<Text> = []
    var useful = false
    var i = 0
    while i < len(program.definitions) {
        d = program.definitions[i]
        var edits: List<AppEdit> = []
        if not d.shape and d.body != d.end {
            lines = backend_body(program, d).lines
            calls = unpack_lines(file, lines, plan, CacheCalls([], false, false))
            if calls.blocked {
                return ""
            }
            set useful = useful or calls.reads
            set edits = calls.edits
        }
        if d.start == plan.owner.start {
            if not d.shape {
                set sections = append(sections, unpack_wrapper(file, plan))
                set edits = cache_insert(edits, AppEdit(d.start + 1, d.start + 2, plan.prefix + "call"))
            }
            start = d.fields[plan.field].position
            set edits = cache_insert(edits, AppEdit(start, start + 3, unpack_parts(plan, "", true, true)))
        }
        if len(edits) > 0 {
            changed = cache_emit(file, d, edits)
            if changed == "" {
                return ""
            }
            set sections = append(sections, changed)
        } else {
            set sections = append(sections, app_declaration(file, d))
        }
        set i = i + 1
    }
    if not useful {
        return ""
    }
    return text_join(sections, "\n\n") + "\n"
}

fn unpack_first(program: Program, records: Bool) -> Text {
    prefix = cache_prefix(program.file) + "part_"
    var i = 0
    while i < len(program.definitions) {
        d = program.definitions[i]
        if d.shape == records and (d.compact or d.body != d.end and cache_budget(program.file, d)) {
            var j = 0
            while j < len(d.fields) {
                slot = native_lookup(program, d.fields[j].kind)
                if slot >= 0 and unpack_small(program.definitions[slot]) {
                    item = program.definitions[slot]
                    if not records or len(d.fields) + len(item.fields) <= 64 {
                        result = unpack_apply(program, UnpackPlan(d, item, j, prefix, -1))
                        if result != "" {
                            return result
                        }
                    }
                }
                set j = j + 1
            }
        }
        set i = i + 1
    }
    return ""
}

fn unpack_bindings(program: Program, d: Definition, lines: List<IrStatement>, prefix: Text) -> List<AppEdit> {
    file = program.file
    var i = 0
    while i < len(lines) {
        line = lines[i]
        value = line.value
        if line.op == "bind" and value.op == "record" {
            item = program.definitions[native_lookup(program, value.kind)]
            if unpack_small(item) {
                plan = UnpackPlan(d, item, -1, prefix, line.target)
                calls = unpack_lines(file, lines, plan, CacheCalls([], false, false))
                if not calls.blocked and len(calls.edits) > 0 {
                    var start = value.start + 2
                    var j = 0
                    var code = ""
                    while j < len(item.fields) {
                        field = item.fields[j]
                        arg = value.args[j]
                        set code = code + prefix + "field_" + field.name + " = " + gs_span(file, start, arg.after) + "\n"
                        set start = arg.after + 1
                        set j = j + 1
                    }
                    return cache_insert(calls.edits, AppEdit(line.start, value.after, code))
                }
            }
        }
        yes = unpack_bindings(program, d, line.yes, prefix)
        if len(yes) != 0 {
            return yes
        }
        no = unpack_bindings(program, d, line.no, prefix)
        if len(no) != 0 {
            return no
        }
        set i = i + 1
    }
    return []
}

fn unpack_locals(program: Program) -> Text {
    file = program.file
    prefix = cache_prefix(file) + "local_"
    var sections: List<Text> = []
    var changed = false
    var i = 0
    while i < len(program.definitions) {
        d = program.definitions[i]
        var source = ""
        if not d.shape and d.body != d.end and cache_budget(file, d) {
            edits = unpack_bindings(program, d, backend_body(program, d).lines, prefix)
            set source = cache_emit(file, d, edits)
        }
        if source == "" {
            set source = app_declaration(file, d)
        } else {
            set changed = true
        }
        set sections = append(sections, source)
        set i = i + 1
    }
    if not changed {
        return ""
    }
    return text_join(sections, "\n\n") + "\n"
}

fn app_unpack(program: Program, export: Text) -> Text {
    var current = program
    var result = unpack_first(program, true)
    if result != "" {
        set current = app_rewritten(result, export)
    }
    var i = 0
    while i < 4 {
        split = unpack_first(current, false)
        if split == "" {
            set i = 4
        } else {
            set result = split
            set current = app_rewritten(split, export)
            set i = i + 1
        }
    }
    locals = unpack_locals(current)
    if locals != "" {
        return locals
    }
    return result
}
