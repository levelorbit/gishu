record IndexNative {
    program: Program,
    unit: Unit
}

fn index_native_document(file: File, checked: Bool) -> IndexNative {
    parts = app_parts(file)
    var rules = parts.rules
    var program = Program(file, [])
    if checked and len(rules) == 0 {
        set program = analyze(file)
    } else {
        if checked {
            application = app_check(file, parts)
            set rules = application.rules.decls
        }
        set program = fmt_native_parse(file, rules)
    }
    if checked {
        valid = index_native_check(program)
    }
    var decls: List<Decl> = []
    var i = 0
    var k = 0
    while i < len(program.definitions) {
        d = program.definitions[i]
        while k < len(rules) and rules[k].start < d.start {
            set decls = append(decls, rules[k])
            set k = k + 1
        }
        var tag = "fn"
        if d.shape {
            set tag = "record"
        }
        var params: List<ParamSpec> = []
        var j = 0
        while j < len(d.fields) {
            field = d.fields[j]
            set params = append(params, ParamSpec(field.name, field.kind, "", [], field.position))
            set j = j + 1
        }
        set decls = append(decls, Decl(tag, d.name, d.start + 1, d.result, params, [], gs_none(), [], gs_empty_plan(), d.start, d.end))
        set i = i + 1
    }
    while k < len(rules) {
        set decls = append(decls, rules[k])
        set k = k + 1
    }
    return IndexNative(program, Unit(file, decls, [], [], [], ev_unprepared()))
}

fn index_native_check(program: Program) -> Bool {
    var i = 0
    while i < len(program.definitions) {
        d = program.definitions[i]
        if not d.shape {
            verified = emit_function(program, d, false)
        }
        set i = i + 1
    }
    return true
}

record IndexReceiver {
    kind: Text,
    start: Int
}

fn index_native_symbols(document: IndexNative) -> SynIndex {
    program = document.program
    decls = document.unit.decls
    file = program.file
    var symbols: List<SynSymbol> = []
    var uses: List<SynUse> = []
    var scopes: List<List<Binding>> = []
    var receivers: List<IndexReceiver> = []
    var i = 0
    var k = 0
    while k < len(program.definitions) {
        d = program.definitions[k]
        while decls[i].tag == "plan" {
            plan = decls[i]
            set symbols = append(symbols, SynSymbol(plan.name, plan.tag, "", i, plan.position, plan.start, plan.after))
            set i = i + 1
        }
        var param_tag = "parameter"
        if d.shape {
            set param_tag = "field"
        }
        set symbols = append(symbols, SynSymbol(d.name, decls[i].tag, d.result, i, d.start + 1, d.start, d.end))
        var j = 0
        while j < len(d.fields) {
            p = d.fields[j]
            after = type_at(file, p.position + 2).after
            set symbols = append(symbols, SynSymbol(p.name, param_tag, p.kind, i, p.position, p.position, after))
            set j = j + 1
        }
        set j = d.start + 2
        while j < d.body {
            s = word(file, j)
            if syn_is_name(s) and word(file, j + 1) != ":" {
                slot = lookup(program.definitions, s)
                if slot >= 0 and program.definitions[slot].shape {
                    set uses = append(uses, SynUse(i, j, program.definitions[slot].start + 1, "type"))
                }
            }
            set j = j + 1
        }
        var locals = d.fields
        var receiver = ""
        var nesting = 0
        var blocks = 0
        set j = d.body + 1
        while j < d.end - 1 {
            s = word(file, j)
            before = word(file, j - 1)
            following = word(file, j + 1)
            if s == "{" {
                if blocks == len(scopes) {
                    set scopes = append(scopes, locals)
                } else {
                    set scopes = put(scopes, blocks, locals)
                }
                set blocks = blocks + 1
            } else if s == "}" {
                set blocks = blocks - 1
                set locals = scopes[blocks]
            } else if s == "(" or s == "[" {
                var result = ""
                var start = j
                if s == "[" and list_type(receiver) {
                    set result = element(receiver)
                } else if s == "(" and intrinsic(before) {
                    set start = j - 1
                } else if s == "(" and syn_is_name(before) {
                    set result = receiver
                }
                context = IndexReceiver(result, start)
                if nesting == len(receivers) {
                    set receivers = append(receivers, context)
                } else {
                    set receivers = put(receivers, nesting, context)
                }
                set nesting = nesting + 1
                set receiver = ""
            } else if s == ")" or s == "]" {
                set nesting = nesting - 1
                context = receivers[nesting]
                set receiver = context.kind
                if receiver == "" and (following == "." or following == "[") {
                    set receiver = primary(program, locals, context.start, 0, "").kind
                }
            } else if syn_is_name(s) and not reserved(s) {
                if before == "." {
                    target = lookup(program.definitions, receiver)
                    if target >= 0 {
                        fields = program.definitions[target].fields
                        slot = slot_of(fields, s)
                        if slot >= 0 {
                            set receiver = fields[slot].kind
                            set uses = append(uses, SynUse(i, j, fields[slot].position, "read"))
                        }
                    }
                } else if before != "set" and before != ":" and (following == ":" or following == "=") {
                    var annotated = ""
                    var equals = j + 1
                    if following == ":" {
                        annotation = type_at(file, j + 2)
                        set annotated = annotation.kind
                        set equals = annotation.after
                    }
                    item = expression(program, locals, equals + 1, 1, 0, annotated)
                    mutable = before == "var"
                    var kind = "capture"
                    var start = j
                    if mutable {
                        set kind = "var"
                        set start = j - 1
                    }
                    set symbols = append(symbols, SynSymbol(s, kind, item.kind, i, j, start, item.after))
                    set locals = append(locals, native_binding(s, item.kind, mutable, j))
                } else {
                    slot = slot_of(locals, s)
                    if slot >= 0 {
                        var role = "read"
                        if before == "set" {
                            set role = "write"
                        }
                        set receiver = locals[slot].kind
                        set uses = append(uses, SynUse(i, j, locals[slot].position, role))
                    } else {
                        global = lookup(program.definitions, s)
                        if global >= 0 {
                            var role = "type"
                            if following == "(" {
                                set role = "call"
                            }
                            set receiver = program.definitions[global].result
                            set uses = append(uses, SynUse(i, j, program.definitions[global].start + 1, role))
                        }
                    }
                }
            } else if s != "." {
                set receiver = ""
            }
            set j = j + 1
        }
        set i = i + 1
        set k = k + 1
    }
    while i < len(decls) {
        plan = decls[i]
        set symbols = append(symbols, SynSymbol(plan.name, plan.tag, "", i, plan.position, plan.start, plan.after))
        set i = i + 1
    }
    return SynIndex(symbols, uses)
}
