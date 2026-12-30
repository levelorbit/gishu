record SpecSlot {
    target: Int,
    value: Val
}

record SpecRun {
    locals: List<SpecSlot>,
    fuel: Int,
    result: Val
}

fn spec_value(file: File, term: IrTerm, locals: List<SpecSlot>) -> Val {
    op = term.op
    if op == "local" {
        var i = len(locals)
        while i > 0 {
            set i = i - 1
            if locals[i].target == term.target {
                return locals[i].value
            }
        }
    } else if op == "int" {
        return ev_int(term.number)
    } else if op == "bool" {
        return ev_bool(term.number != 0)
    } else if op == "text" {
        raw = word(file, term.start)
        if byte_count(raw) <= 4096 {
            return ev_text(syn_decode(raw))
        }
    } else if op == "list" and len(term.args) <= 64 {
        var elements: List<Val> = []
        var i = 0
        while i < len(term.args) {
            item = spec_value(file, term.args[i], locals)
            if item.tag == 0 or item.tag == 4 {
                return ev_none()
            }
            set elements = append(elements, item)
            set i = i + 1
        }
        return ev_list(elements)
    } else if op != "call" and op != "record" and len(term.args) > 0 {
        a = spec_value(file, term.args[0], locals)
        if a.tag == 0 {
            return a
        }
        if op == "neg" {
            return ev_unary("-", a)
        }
        if op == "not" {
            return ev_unary("not", a)
        }
        if cache_builtin(file, term, "byte_count") {
            return ev_int(byte_count(a.str))
        }
        if cache_builtin(file, term, "len") {
            if a.tag == 3 {
                return ev_int(len(a.str))
            }
            return ev_int(len(a.items))
        }
        if op == "and" and a.num == 0 or op == "or" and a.num != 0 {
            return a
        }
        if len(term.args) != 2 {
            return ev_none()
        }
        b = spec_value(file, term.args[1], locals)
        if b.tag == 0 or op == "and" or op == "or" {
            return b
        }
        if op == "index" and b.num >= 0 and b.num < len(a.items) {
            return a.items[b.num]
        }
        if cache_builtin(file, term, "byte_at") and b.num >= 0 and b.num < byte_count(a.str) {
            return ev_int(byte_at(a.str, b.num))
        }
        if cache_builtin(file, term, "text_find") {
            return ev_int(text_find(a.str, b.str))
        }
        if precedence(op) > 2 {
            return ev_binary(op, a, b)
        }
    }
    return ev_none()
}

fn spec_execute(file: File, lines: List<IrStatement>, initial: List<SpecSlot>, budget: Int) -> SpecRun {
    var locals = initial
    var fuel = budget
    var i = 0
    while i < len(lines) and fuel > 0 {
        set fuel = fuel - 1
        line = lines[i]
        value = spec_value(file, line.value, locals)
        if value.tag == 0 or line.op == "fail" {
            return SpecRun([], 0, ev_none())
        }
        if line.op == "return" {
            return SpecRun([], 0, value)
        }
        if line.op == "if" or line.op == "while" {
            var branch = line.no
            if value.num != 0 {
                set branch = line.yes
            }
            inner = spec_execute(file, branch, locals, fuel)
            if inner.fuel == 0 {
                return inner
            }
            set locals = inner.locals
            set fuel = inner.fuel
        } else {
            set locals = append(locals, SpecSlot(line.target, value))
        }
        if line.op != "while" or value.num == 0 {
            set i = i + 1
        }
    }
    return SpecRun(locals, fuel, ev_none())
}

fn spec_literal(value: Val) -> Text {
    if value.tag == 1 and value.num == -9223372036854775807 - 1 {
        return "(-9223372036854775807 - 1)"
    }
    return ev_render(value)
}

record SpecSite {
    target: Int,
    call: IrTerm,
    args: List<Val>,
    result: Val
}

fn spec_binding(file: File, line: IrStatement, locals: List<SpecSlot>) -> List<SpecSlot> {
    if line.op == "bind" {
        value = spec_value(file, line.value, locals)
        if value.tag != 0 {
            return append(locals, SpecSlot(line.target, value))
        }
    }
    return locals
}

fn spec_small_body(file: File, d: Definition) -> Bool {
    return token_start(file, d.end) - token_start(file, d.body) <= 4096
}

fn spec_calls(program: Program, term: IrTerm, start: Int, locals: List<SpecSlot>, prior: List<SpecSite>) -> List<SpecSite> {
    var sites = prior
    if term.op == "call" {
        file = program.file
        target = native_lookup(program, word(file, term.start))
        d = program.definitions[target]
        if d.body != d.end and d.end - d.body <= 192 and len(d.fields) <= 8 {
            var args: List<Val> = []
            var known: List<SpecSlot> = []
            var i = 0
            while i < len(term.args) {
                value = spec_value(file, term.args[i], locals)
                set args = append(args, value)
                if value.tag != 0 {
                    set known = append(known, SpecSlot(d.fields[i].position, value))
                }
                set i = i + 1
            }
            var folded = ev_none()
            if len(known) == len(args) and scalar(d.result) and spec_small_body(file, d) {
                set folded = spec_execute(file, backend_body(program, d).lines, known, 512).result
                if folded.tag == 1 and folded.num < 0 and term.start - start > 126 {
                    set folded = ev_none()
                }
            }
            set sites = append(sites, SpecSite(target, term, args, folded))
            if folded.tag != 0 {
                return sites
            }
        }
    }
    var i = 0
    while i < len(term.args) and len(sites) <= 768 {
        set sites = spec_calls(program, term.args[i], start, locals, sites)
        set i = i + 1
    }
    return sites
}

fn spec_sites(program: Program, lines: List<IrStatement>, initial: List<SpecSlot>, prior: List<SpecSite>) -> List<SpecSite> {
    var sites = prior
    var locals = initial
    var i = 0
    while i < len(lines) and len(sites) <= 768 {
        line = lines[i]
        set sites = spec_calls(program, line.value, line.start, locals, sites)
        set sites = spec_sites(program, line.yes, locals, sites)
        set sites = spec_sites(program, line.no, locals, sites)
        set locals = spec_binding(program.file, line, locals)
        set i = i + 1
    }
    return sites
}

record SpecBody {
    code: Text,
    terminal: Bool,
    reduced: Bool
}

fn spec_body(file: File, lines: List<IrStatement>, initial: List<SpecSlot>) -> SpecBody {
    var locals = initial
    var code = ""
    var reduced = false
    var i = 0
    while i < len(lines) {
        line = lines[i]
        if line.op == "if" or line.op == "while" {
            test = spec_value(file, line.value, locals)
            if test.tag == 2 and (line.op == "if" or test.num == 0) {
                var branch = line.no
                if test.num != 0 {
                    set branch = line.yes
                }
                selected = spec_body(file, branch, locals)
                if selected.terminal {
                    return SpecBody(code + selected.code, true, true)
                }
                var local = 0
                while local < len(branch) and branch[local].op != "var" and branch[local].op != "bind" {
                    set local = local + 1
                }
                if local == len(branch) {
                    set code = code + selected.code
                } else {
                    set code = code + "if true {\n" + selected.code + "}\n"
                }
                set reduced = true
            } else {
                yes = spec_body(file, line.yes, locals)
                no = spec_body(file, line.no, locals)
                set code = code + gs_span(file, line.start, line.value.after) + " {\n" + yes.code + "}\n"
                if no.code != "" {
                    set code = code + "else {\n" + no.code + "}\n"
                }
                set reduced = reduced or yes.reduced or no.reduced
                if yes.terminal and no.terminal {
                    return SpecBody(code, true, reduced)
                }
            }
        } else {
            var after = line.value.after
            if line.op == "fail" {
                set after = after + 1
            }
            set code = code + gs_span(file, line.start, after) + "\n"
            if line.op == "return" or line.op == "fail" {
                return SpecBody(code, true, reduced)
            }
            set locals = spec_binding(file, line, locals)
        }
        set i = i + 1
    }
    return SpecBody(code, false, reduced)
}

fn spec_common(sites: List<SpecSite>, target: Int) -> List<Val> {
    var fixed: List<Val> = []
    var i = 0
    while i < len(sites) {
        site = sites[i]
        if site.target == target and site.result.tag == 0 {
            if len(fixed) == 0 {
                set fixed = site.args
            }
            var j = 0
            var shared = false
            while j < len(fixed) {
                value = fixed[j]
                if value.tag == 4 or byte_count(value.str) > 64 or value != site.args[j] {
                    set fixed = put(fixed, j, ev_none())
                } else if value.tag != 0 {
                    set shared = true
                }
                set j = j + 1
            }
            if not shared {
                return []
            }
        }
        set i = i + 1
    }
    return fixed
}

record SpecClone {
    target: Int,
    name: Text,
    fixed: List<Val>,
    source: Text
}

fn spec_helper(program: Program, target: Int, constants: List<Val>, name: Text, grouped: Bool) -> SpecClone {
    missing = SpecClone(target, name, [], "")
    if len(constants) == 0 {
        return missing
    }
    d = program.definitions[target]
    var known: List<SpecSlot> = []
    var i = 0
    while i < len(constants) {
        set known = append(known, SpecSlot(d.fields[i].position, constants[i]))
        set i = i + 1
    }
    lines = backend_body(program, d).lines
    body = spec_body(program.file, lines, known)
    if not body.reduced or not body.terminal {
        return missing
    }
    var fixed = constants
    if grouped and len(known) > 1 {
        set i = 0
        while i < len(fixed) {
            if fixed[i].tag != 0 {
                trial = put(known, i, SpecSlot(d.fields[i].position, ev_none()))
                if spec_body(program.file, lines, trial) == body {
                    set known = trial
                    set fixed = put(fixed, i, ev_none())
                }
            }
            set i = i + 1
        }
    }
    live = scan(body.code)
    var params: List<Text> = []
    var setup = ""
    set i = 0
    while i < len(fixed) {
        param = d.fields[i]
        key = param.name
        if fixed[i].tag == 0 {
            set params = append(params, key + ": " + param.kind)
        } else {
            var j = 0
            while j + 1 < len(live.tokens) and word(live, j) != key {
                set j = j + 1
            }
            if j + 1 < len(live.tokens) {
                if native_lookup(program, key) >= 0 {
                    return missing
                }
                set setup = setup + key + " = " + spec_literal(fixed[i]) + "\n"
            }
        }
        set i = i + 1
    }
    code = "fn " + name + "(" + text_join(params, ", ") + ") -> " + d.result + " {\n" + setup + body.code + "}"
    if len(params) == len(fixed) or len(scan(code).tokens) - 1 >= d.end - d.start {
        return missing
    }
    return SpecClone(target, name, fixed, gs_trim(fmt_native_source(code)))
}

fn spec_redirect(file: File, term: IrTerm, fixed: List<Val>, name: Text) -> Text {
    var arguments_kept: List<Text> = []
    var start = term.start + 2
    var i = 0
    while i < len(fixed) {
        if fixed[i].tag == 0 {
            set arguments_kept = append(arguments_kept, gs_span(file, start, term.args[i].after))
        }
        set start = term.args[i].after + 1
        set i = i + 1
    }
    return name + "(" + text_join(arguments_kept, ", ") + ")"
}

fn spec_match(clones: List<SpecClone>, site: SpecSite) -> Int {
    var i = 0
    while i < len(clones) {
        clone = clones[i]
        if clone.target == site.target {
            var j = 0
            while j < len(clone.fixed) and (clone.fixed[j].tag == 0 or clone.fixed[j] == site.args[j]) {
                set j = j + 1
            }
            if j == len(clone.fixed) {
                return i
            }
        }
        set i = i + 1
    }
    return -1
}

fn spec_clone(program: Program, sites: List<SpecSite>, site: SpecSite, first: Bool, label: Text) -> SpecClone {
    var fixed: List<Val> = []
    if first {
        set fixed = spec_common(sites, site.target)
        shared = spec_helper(program, site.target, fixed, label, false)
        if shared.source != "" {
            return shared
        }
    }
    d = program.definitions[site.target]
    if spec_small_body(program.file, d) {
        local = spec_common([site], site.target)
        if local != fixed {
            return spec_helper(program, site.target, local, label, true)
        }
    }
    return SpecClone(site.target, label, [], "")
}

fn app_specialize(program: Program, export: Text) -> Text {
    file = program.file
    var sites: List<SpecSite> = []
    var i = 0
    while i < len(program.definitions) {
        d = program.definitions[i]
        if not d.shape and d.body != d.end and ir_body_fits(file, d) {
            set sites = spec_sites(program, backend_body(program, d).lines, [], sites)
            if len(sites) > 768 {
                return ""
            }
        }
        set i = i + 1
    }
    if len(sites) == 0 {
        return ""
    }
    prefix = cache_prefix(file) + "fixed_"
    var attempts = check_fill(len(program.definitions), -1)
    var clones: List<SpecClone> = []
    var sections: List<Text> = []
    var changed = false
    var cursor = 0
    set i = 0
    while i < len(program.definitions) {
        d = program.definitions[i]
        var edits: List<AppEdit> = []
        var end = d.body
        while cursor < len(sites) and sites[cursor].call.start < d.end {
            site = sites[cursor]
            call = site.call
            if call.start >= end {
                var replacement = spec_literal(site.result)
                if replacement == "" and export != "" {
                    var slot = spec_match(clones, site)
                    prior = attempts[site.target]
                    if slot < 0 and len(clones) < 8 and (prior < 0 or sites[prior].args != site.args) {
                        next_clone = spec_clone(program, sites, site, prior < 0, prefix + text(len(clones)))
                        set attempts = put(attempts, site.target, cursor)
                        if next_clone.source != "" {
                            set slot = len(clones)
                            set clones = append(clones, next_clone)
                        }
                    }
                    if slot >= 0 {
                        clone = clones[slot]
                        set replacement = spec_redirect(file, call, clone.fixed, clone.name)
                    }
                }
                if replacement != "" {
                    set end = cache_close(file, call.start + 1) + 1
                    set edits = append(edits, AppEdit(call.start, end, replacement))
                    set changed = true
                }
            }
            set cursor = cursor + 1
        }
        if len(edits) > 0 {
            set sections = append(sections, cache_emit(file, d, edits))
        } else {
            set sections = append(sections, app_declaration(file, d))
        }
        set i = i + 1
    }
    if not changed {
        return ""
    }
    set i = 0
    while i < len(clones) {
        set sections = append(sections, clones[i].source)
        set i = i + 1
    }
    return text_join(sections, "\n\n") + "\n"
}
