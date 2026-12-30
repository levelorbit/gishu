record CacheState {
    filter: CacheFilter,
    skip: Text,
    order: List<AppEdit>,
    method: Definition,
    shape: Definition,
    input: Int,
    keys: Int,
    hits: Int,
    constructor: Int,
    prefix: Text,
    mode: Text
}

record CacheCalls {
    edits: List<AppEdit>,
    reads: Bool,
    blocked: Bool
}

fn cache_source(d: Definition, lines: List<IrStatement>, target: Int) -> Int {
    var position = target
    var i = 0
    while i < len(lines) {
        line = lines[i]
        if line.target == target and (line.op == "var" or line.op == "bind") and line.value.op == "local" {
            set position = line.value.target
        }
        set i = i + 1
    }
    set i = 0
    while i < len(d.fields) {
        if d.fields[i].position == position and d.fields[i].kind == "List<Text>" {
            return i
        }
        set i = i + 1
    }
    return -1
}

fn cache_member(output: List<IrTerm>, target: Int) -> Int {
    var i = len(output)
    while i > 0 {
        set i = i - 1
        if cache_named(output[i], target) {
            return i
        }
    }
    return -1
}

fn cache_filters(program: Program, lines: List<IrStatement>, output: List<IrTerm>) -> List<CacheFilter> {
    var i = len(lines)
    while i > 0 {
        set i = i - 1
        line = lines[i]
        if line.op == "while" {
            filters = cache_rows(program, line, false)
            if len(filters) != 0 and cache_member(output, filters[0].hits) >= 0 {
                return filters
            }
        } else if line.value.kind == "List<Int>" and (line.op == "bind" or line.op == "var" or line.op == "set") {
            call = line.value
            if len(call.args) == 2 and call.args[0].op == "local" and call.args[1].op == "local" {
                roles = native_filter_call(program, call)
                if len(roles) == 2 and cache_member(output, line.target) >= 0 {
                    keys = call.args[roles[0]].target
                    return [CacheFilter(line, keys, call.args[roles[1]].target, line.target, -1, keys)]
                }
            }
        } else if line.op == "if" {
            no = cache_filters(program, line.no, output)
            if len(no) != 0 {
                return no
            }
            yes = cache_filters(program, line.yes, output)
            if len(yes) != 0 {
                return yes
            }
        }
    }
    return []
}

fn cache_plan(program: Program, d: Definition, shape: Definition, prefix: Text, mode: Text) -> List<CacheState> {
    if not shape.compact or not cache_budget(program.file, d) {
        return []
    }
    lines = backend_body(program, d).lines
    last = lines[len(lines) - 1]
    if last.op != "return" or last.value.op != "record" {
        return []
    }
    filters = cache_filters(program, lines, last.value.args)
    if len(filters) == 0 {
        return []
    }
    filter = filters[0]
    var skip = "true"
    var after = filter.loop.value.after
    if filter.loop.op == "while" {
        selection = filter.loop.yes[0].yes
        set skip = cache_skip(program.file, selection, filter.loop, len(selection) - 1)
        if mode != "adaptive" and skip == "" {
            return []
        }
        set after = filter.loop.yes[1].value.after
    }
    input = cache_source(d, lines, filter.keys)
    if input < 0 or cache_mutates(lines, filter.keys, after) or cache_mutates(lines, filter.hits, after) {
        return []
    }
    keys = cache_member(last.value.args, filter.keys)
    hits = cache_member(last.value.args, filter.hits)
    if keys < 0 {
        return []
    }
    var order: List<AppEdit> = []
    var added = 3
    if mode != "adaptive" {
        set added = 4
        if mode == "postings" {
            set added = 5
        }
        if filter.loop.op == "while" {
            set order = cache_all(program, lines, filter, prefix)
            if len(order) > 0 {
                set added = added + 1
            }
        }
    }
    if len(shape.fields) + added > 63 {
        return []
    }
    return [CacheState(filter, skip, order, d, shape, input, keys, hits, last.value.start, prefix, mode)]
}

fn cache_nested(kind: Text, types: List<Text>) -> Bool {
    var name = kind
    while list_type(name) {
        set name = element(name)
    }
    return gs_has(types, name)
}

fn cache_types(program: Program, shape: Text) -> List<Text> {
    var types = [shape]
    var changed = true
    while changed {
        set changed = false
        var i = 0
        while i < len(program.definitions) {
            d = program.definitions[i]
            if d.shape and not gs_has(types, d.name) {
                var j = 0
                while j < len(d.fields) and not cache_nested(d.fields[j].kind, types) {
                    set j = j + 1
                }
                if j < len(d.fields) {
                    set types = append(types, d.name)
                    set changed = true
                }
            }
            set i = i + 1
        }
    }
    return types
}

fn cache_owner(file: File, term: IrTerm, plan: CacheState, field: Int) -> Text {
    if term.op == "field" and term.number == field and term.args[0].kind == plan.shape.name and term.args[0].op == "local" {
        return word(file, term.args[0].target)
    }
    return ""
}

fn cache_argument(details: Text, field: Text, empty: Text) -> Text {
    if details == "" {
        return ", " + empty
    }
    return ", " + details + field
}

fn cache_sites(file: File, term: IrTerm, plan: CacheState, types: List<Text>, prior: CacheCalls) -> CacheCalls {
    if (term.op == "==" or term.op == "!=") and (cache_nested(term.args[0].kind, types) or cache_nested(term.args[1].kind, types)) {
        return CacheCalls([], false, true)
    }
    var calls = prior
    var i = 0
    while i < len(term.args) and not calls.blocked {
        set calls = cache_sites(file, term.args[i], plan, types, calls)
        set i = i + 1
    }
    if calls.blocked {
        return calls
    }
    var extra = ""
    var details = ""
    var reads = calls.reads
    if term.op == "record" and term.kind == plan.shape.name {
        owner = cache_owner(file, term.args[plan.keys], plan, plan.keys)
        if term.start == plan.constructor {
            set extra = plan.prefix + "result, " + plan.prefix + "older, " + plan.prefix + "history"
            set details = plan.prefix
        } else if owner != "" and cache_owner(file, term.args[plan.hits], plan, plan.hits) == owner {
            field = owner + "." + plan.prefix
            set extra = field + "query, " + field + "older, " + field + "history"
            set details = field
        } else {
            set extra = "\"\", \"\", []"
        }
    } else if term.op == "call" and term.target == plan.method.start + 1 {
        owner = cache_owner(file, term.args[plan.input], plan, plan.keys)
        if owner == "" {
            set extra = "\"\", [], \"\", []"
        } else {
            field = owner + "." + plan.prefix
            set extra = field + "query, " + owner + "." + plan.shape.fields[plan.hits].name + ", " + field + "older, " + field + "history"
            set details = field
            set reads = true
        }
    }
    if extra == "" {
        return calls
    }
    if plan.mode != "adaptive" {
        if len(plan.order) != 0 {
            set extra = extra + cache_argument(details, "all", "[]")
        }
        set extra = extra + cache_argument(details, "terms", "[]")
        if plan.mode == "postings" {
            set extra = extra + cache_argument(details, "letters", "\"\"")
        }
    }
    close = cache_close(file, term.start + 1)
    return CacheCalls(append(calls.edits, AppEdit(close, close, ", " + extra)), reads, false)
}

fn cache_scan(file: File, lines: List<IrStatement>, plan: CacheState, types: List<Text>, prior: CacheCalls) -> CacheCalls {
    var calls = prior
    var i = 0
    while i < len(lines) and not calls.blocked {
        line = lines[i]
        set calls = cache_sites(file, line.value, plan, types, calls)
        set calls = cache_scan(file, line.yes, plan, types, calls)
        set calls = cache_scan(file, line.no, plan, types, calls)
        set i = i + 1
    }
    return calls
}

fn cache_skip(file: File, statements: List<IrStatement>, loop: IrStatement, extra: Int) -> Text {
    if extra == 0 {
        return "true"
    }
    guards = cache_guard(statements, loop, extra)
    if len(guards) == 0 {
        return ""
    }
    test = guards[0]
    return "not (" + word(file, test.args[0].target) + " " + test.op + " " + text(test.args[1].number) + ")"
}

fn cache_all(program: Program, lines: List<IrStatement>, filter: CacheFilter, prefix: Text) -> List<AppEdit> {
    file = program.file
    var i = 0
    while i < len(lines) {
        loop = lines[i]
        if loop.start >= filter.loop.start {
            return []
        }
        if loop.op == "while" and native_progression(program, loop) == [filter.hits, filter.counter, filter.bound, 1] {
            n = len(loop.yes)
            inc = loop.yes[n - 1]
            skip = cache_skip(file, loop.yes, loop, n - 2)
            if skip != "" {
                hits = word(file, filter.hits)
                size = "len(" + word(file, filter.bound) + ")"
                counter = word(file, filter.counter)
                cached = prefix + "all"
                clean = prefix + "ordered"
                var exact = counter + " == 0 and len(" + hits + ") == 0"
                if n > 2 and (cache_mutates([loop.yes[0]], filter.counter, 0) or cache_mutates([loop.yes[0]], filter.hits, 0) or cache_mutates([loop.yes[0]], filter.bound, 0)) {
                    set exact = exact + " and " + skip
                }
                guard = clean + " and " + skip + " and len(" + cached + ") == " + size
                header = clean + " = " + exact + "\nif " + guard + " { set " + hits + " = " + cached + " set " + counter + " = " + size + " } else {\n"
                footer = "if " + clean + " { set " + cached + " = " + hits + " }\n}"
                after = inc.value.after + 1
                return [AppEdit(loop.start, loop.start, header), AppEdit(after, after, footer)]
            }
        } else if loop.op == "if" {
            yes = cache_all(program, loop.yes, filter, prefix)
            if len(yes) != 0 {
                return yes
            }
            no = cache_all(program, loop.no, filter, prefix)
            if len(no) != 0 {
                return no
            }
        }
        set i = i + 1
    }
    return []
}

fn cache_archive(plan: CacheState, order: Text, terms: Text, letters: Text) -> Text {
    prefix = plan.prefix
    var first = ""
    if len(plan.order) != 0 {
        set first = prefix + order + ": List<Int>, "
    }
    if plan.mode == "postings" {
        return first + prefix + terms + ": List<List<Int>>, " + prefix + letters + ": Text"
    }
    return first + prefix + terms + ": List<" + prefix + "entry>"
}

fn cache_postings(prefix: Text, keys: Text, query: Text, hits: Text) -> Text {
    terms = prefix + "terms"
    letters = prefix + "letters"
    width = prefix + "width"
    single = prefix + "single"
    slot = prefix + "slot"
    offset = prefix + "offset"
    var body = "else {\n" + width + " = byte_count(" + query + ")\n"
    set body = body + single + " = " + width + " == 1 or " + width + " <= 4 and len(" + query + ") == 1\n"
    set body = body + "var " + slot + " = -1\nif " + single + " { set " + slot + " = text_find(" + letters + ", " + query + ") }\n"
    set body = body + "else if " + width + " > 1 and len(" + terms + ") > 0 and byte_at(" + query + ", 0) < 128 { set " + slot + " = " + prefix + "find(" + letters + ", 0, byte_at(" + query + ", 0)) }\n"
    set body = body + "if " + slot + " >= 0 and " + slot + " < len(" + terms + ") {\nset " + hits + " = " + terms + "[" + slot + "]\n"
    set body = body + "if not " + single + " { set " + hits + " = " + prefix + "subset(" + keys + ", " + query + ", " + hits + ") }\n"
    set body = body + "} else {\nset " + hits + " = text_filter(" + keys + ", " + query + ")\n"
    set body = body + "if " + single + " and len(" + terms + ") + " + width + " <= 32 {\n"
    set body = body + "set " + letters + " = " + letters + " + " + query + "\nvar " + offset + " = 0\n"
    set body = body + "while " + offset + " < " + width + " {\nset " + terms + " = append(" + terms + ", " + hits + ")\nset " + offset + " = " + offset + " + 1\n"
    return body + "}\n}\n}\n}\n"
}

fn cache_letter_scan(prefix: Text) -> Text {
    letters = prefix + "letters"
    start = prefix + "start"
    code = prefix + "code"
    pos = prefix + "pos"
    signature = "fn " + prefix + "find(" + letters + ": Text, " + start + ": Int, " + code + ": Int) -> Int {\n"
    loop = "var " + pos + " = " + start + "\nwhile " + pos + " < byte_count(" + letters + ") and byte_at(" + letters + ", " + pos + ") != " + code
    return fmt_native_source(signature + loop + " { set " + pos + " = " + pos + " + 1 }\nreturn " + pos + "\n}")
}

fn cache_specialize(file: File, plan: CacheState, sites: List<AppEdit>) -> List<AppEdit> {
    filter = plan.filter
    loop = filter.loop
    keys = word(file, filter.keys)
    var hits = word(file, filter.hits)
    query = word(file, filter.query)
    var counter = ""
    source = plan.method.fields[plan.input].name
    size = "len(" + word(file, filter.bound) + ")"
    prior = plan.prefix + "previous"
    indexes = plan.prefix + "indexes"
    result = plan.prefix + "result"
    older = plan.prefix + "older"
    history = plan.prefix + "history"
    previous = plan.prefix + "previous_query"
    saved = plan.prefix + "previous_hits"
    valid = plan.prefix + "valid"
    reusable = plan.prefix + "reusable"
    narrow = plan.prefix + "narrow"
    count = plan.prefix + "count"
    pos = plan.prefix + "position"
    params = cache_close(file, plan.method.start + 2)
    var signature = ", " + prior + ": Text, " + indexes + ": List<Int>, " + previous + ": Text, " + saved + ": List<Int>"
    begin = plan.method.body + 1
    var setup = cache_variable(result, "Text") + cache_variable(older, "Text") + cache_variable(history, "List<Int>")
    terms = plan.prefix + "terms"
    if plan.mode != "adaptive" {
        if len(plan.order) != 0 {
            set setup = setup + "var " + plan.prefix + "all = " + plan.prefix + "order\n"
        }
        set signature = signature + ", " + cache_archive(plan, "order", "archive", "charset")
        set setup = setup + "var " + terms + " = " + plan.prefix + "archive\n"
        if plan.mode == "postings" {
            set setup = setup + "var " + plan.prefix + "letters = " + plan.prefix + "charset\n"
        }
    }
    var edits = cache_insert(sites, AppEdit(params, params, signature))
    set edits = cache_insert(edits, AppEdit(begin, begin, setup))
    var same = "true"
    var original = "true"
    var header = ""
    if keys != source {
        set same = plan.prefix + "same"
        set original = source + " == " + keys
        set header = same + " = " + original + "\n"
    }
    guard = valid + " and byte_count(" + prior + ") > 0 and " + same
    if loop.op == "while" {
        set counter = word(file, filter.counter)
        set header = header + valid + " = " + counter + " == 0 and len(" + hits + ") == 0 and len(" + keys + ") == " + size + "\n"
    } else {
        set hits = plan.prefix + "matches"
        set header = header + cache_variable(hits, "List<Int>") + valid + " = true\n"
    }
    if plan.mode != "adaptive" {
        var ending = plan.constructor - 1
        while word(file, ending) == "(" {
            set ending = ending - 1
        }
        var ending_code = "if byte_count(" + result + ") == 0 and byte_count(" + prior + ") > 0 and " + original + " { set " + older + " = " + prior + " set " + history + " = " + indexes + " }\n"
        if keys != source {
            var clear = " { set " + terms + " = []"
            if plan.mode == "postings" {
                set clear = clear + " set " + plan.prefix + "letters = \"\""
            }
            set clear = clear + " }\n"
            set header = header + "if not " + same + clear
            set ending_code = ending_code + "if byte_count(" + result + ") == 0 and " + source + " != " + keys + clear
        }
        set edits = cache_insert(edits, AppEdit(ending, ending, ending_code))
    }
    set header = header + "if " + valid + " { set " + result + " = " + query + " }\n" + reusable + " = " + guard + "\n"
    set header = header + "if " + reusable + " { set " + older + " = " + prior + " set " + history + " = " + indexes + " }\n"
    skip = plan.skip
    test = reusable + " and text_find(" + query + ", " + prior + ") >= 0"
    if skip != "" {
        longer = "byte_count(" + query + ") > byte_count(" + prior + ")"
        set header = header + narrow + " = " + longer + " and " + test + "\n"
        if loop.op == "while" {
            set header = header + "if " + valid + " and " + skip + " {\n"
        }
        short = plan.prefix + "short"
        slot = plan.prefix + "slot"
        var may_reuse = reusable
        if plan.mode != "adaptive" {
            set may_reuse = same
        }
        if plan.mode == "indexed" {
            set header = header + short + " = not " + narrow + " and (len(" + terms + ") > 0 or byte_count(" + prior + ") == 0 and byte_count(" + previous + ") > 0) and byte_count(" + query + ") > 0 and byte_count(" + query + ") <= 4\n"
            set header = header + "var " + slot + " = 0\nwhile " + short + " and " + slot + " < len(" + terms + ") and " + terms + "[" + slot + "].query != " + query + " { set " + slot + " = " + slot + " + 1 }\n"
            set header = header + "if " + short + " and " + slot + " < len(" + terms + ") { set " + hits + " = " + terms + "[" + slot + "].hits } else "
        }
        set header = header + "if " + narrow + " { set " + hits + " = " + plan.prefix + "subset(" + keys + ", " + query + ", " + indexes + ") }\n"
        set header = header + "else if " + reusable + " and " + query + " == " + prior + " { set " + hits + " = " + indexes + " }\n"
        set header = header + "else if " + may_reuse + " and byte_count(" + previous + ") > 0 and " + query + " == " + previous + " { set " + hits + " = " + saved + " }\n"
        if plan.mode == "postings" {
            set header = header + cache_postings(plan.prefix, keys, query, hits)
        } else {
            set header = header + "else { set " + hits + " = text_filter(" + keys + ", " + query + ") }\n"
        }
        if plan.mode == "indexed" {
            set header = header + "if " + short + " and " + slot + " == len(" + terms + ") and " + slot + " < 8 { set " + terms + " = append(" + terms + ", " + plan.prefix + "entry(" + query + ", " + hits + ")) }\n"
        }
        if loop.op != "while" {
            set edits = cache_insert(edits, AppEdit(loop.start, loop.start, header))
            return cache_insert(edits, AppEdit(loop.value.start, cache_close(file, loop.value.start + 1) + 1, hits))
        }
        set header = header + "set " + counter + " = " + size + "\n} else {\n"
        set edits = cache_insert(edits, AppEdit(loop.start, loop.start, header))
        after = loop.yes[1].value.after + 1
        return cache_insert(edits, AppEdit(after, after, "}"))
    }
    set header = header + narrow + " = " + test + "\nvar " + count + " = " + size + "\nif " + narrow + " { set " + count + " = len(" + indexes + ") }\n"
    set header = header + "var " + pos + " = " + counter + "\nwhile " + pos + " < " + count + " {\n"
    set header = header + "if " + narrow + " { set " + counter + " = " + indexes + "[" + pos + "] } else { set " + counter + " = " + pos + " }\n"
    set edits = cache_insert(edits, AppEdit(loop.start, loop.yes[0].start, header))
    var footer = "set " + pos + " = " + pos + " + 1\n}\n"
    set footer = footer + "if " + narrow + " { set " + counter + " = " + size + " } else { set " + counter + " = " + pos + " }"
    return cache_insert(edits, AppEdit(loop.yes[1].start, loop.yes[1].value.after + 1, footer))
}

fn cache_record(program: Program, plan: CacheState) -> Text {
    file = program.file
    types = cache_types(program, plan.shape.name)
    var sections: List<Text> = []
    var reads = false
    var i = 0
    while i < len(program.definitions) {
        d = program.definitions[i]
        var edits: List<AppEdit> = []
        if d.start == plan.shape.start {
            var fields = ", " + plan.prefix + "query: Text, " + plan.prefix + "older: Text, " + plan.prefix + "history: List<Int>"
            if plan.mode != "adaptive" {
                set fields = fields + ", " + cache_archive(plan, "all", "terms", "letters")
            }
            set edits = [AppEdit(d.end - 1, d.end - 1, fields)]
        } else if not d.shape and d.body != d.end {
            lines = backend_body(program, d).lines
            calls = cache_scan(file, lines, plan, types, CacheCalls([], false, false))
            if calls.blocked {
                return ""
            }
            set reads = reads or calls.reads
            set edits = calls.edits
            if d.start == plan.method.start {
                set edits = cache_specialize(file, plan, edits)
                all = plan.order
                var j = 0
                while j < len(all) {
                    set edits = cache_insert(edits, all[j])
                    set j = j + 1
                }
            }
        }
        if len(edits) > 0 {
            replacement = cache_emit(file, d, edits)
            if replacement == "" {
                return ""
            }
            set sections = append(sections, replacement)
        } else {
            set sections = append(sections, app_declaration(file, d))
        }
        set i = i + 1
    }
    if not reads {
        return ""
    }
    if plan.mode == "postings" {
        set sections = append(sections, cache_letter_scan(plan.prefix))
    } else if plan.mode == "indexed" {
        set sections = append(sections, fmt_native_source("record " + plan.prefix + "entry { query: Text, hits: List<Int> }"))
    }
    if plan.skip != "" {
        keys = plan.prefix + "keys"
        query = plan.prefix + "query"
        rows = plan.prefix + "rows"
        hits = plan.prefix + "hits"
        signature = "fn " + plan.prefix + "subset(" + keys + ": List<Text>, " + query + ": Text, " + rows + ": List<Int>) -> List<Int> {\n"
        body = cache_variable(hits, "List<Int>") + cache_subset(plan.prefix, keys, query, rows, hits)
        set sections = append(sections, fmt_native_source(signature + body + "return " + hits + "\n}"))
    }
    return text_join(sections, "\n\n") + "\n"
}

fn cache_history(program: Program, prefix: Text, mode: Text) -> Text {
    var i = 0
    while i < len(program.definitions) {
        d = program.definitions[i]
        shape = native_lookup(program, d.result)
        if not d.shape and d.body != d.end and shape >= 0 and program.definitions[shape].shape {
            plans = cache_plan(program, d, program.definitions[shape], prefix, mode)
            if len(plans) == 1 {
                result = cache_record(program, plans[0])
                if result != "" {
                    return result
                }
            }
        }
        set i = i + 1
    }
    return ""
}
