record SynSymbol {
    name: Text,
    tag: Text,
    kind: Text,
    owner: Int,
    position: Int,
    start: Int,
    after: Int
}

record SynUse {
    owner: Int,
    position: Int,
    target: Int,
    kind: Text
}

record SynIndex {
    symbols: List<SynSymbol>,
    uses: List<SynUse>
}

record SynBlockIndex {
    locals: List<Binding>,
    symbols: List<SynSymbol>,
    uses: List<SynUse>
}

fn syn_term_kind(unit: Unit, locals: List<Binding>, node: Term) -> Text {
    if node.tag == "int" {
        return "Int"
    }
    if node.tag == "bool" {
        return "Bool"
    }
    if node.tag == "text" {
        return "Text"
    }
    if node.tag == "binary" or node.tag == "unary" {
        if precedence(node.op) >= 5 {
            return "Int"
        }
        return "Bool"
    }
    if node.tag == "group" {
        return syn_term_kind(unit, locals, node.args[0])
    }
    if node.tag == "list" {
        return "List<" + syn_term_kind(unit, locals, node.args[0]) + ">"
    }
    if node.tag == "index" {
        return element(syn_term_kind(unit, locals, node.args[0]))
    }
    if node.tag == "call" {
        if node.op == "len" {
            return "Int"
        }
        if node.op == "put" {
            return syn_term_kind(unit, locals, node.args[0])
        }
    }
    if node.number >= 0 {
        return unit.decls[node.number].result
    }
    return locals[-1 - node.number].kind
}

fn syn_uses(unit: Unit, owner: Int, locals: List<Binding>, node: Term) -> List<SynUse> {
    var uses: List<SynUse> = []
    if node.tag == "name" {
        var target = 0
        if node.number < 0 {
            set target = locals[-1 - node.number].position
        } else {
            set target = unit.decls[node.number].position
        }
        set uses = append(uses, SynUse(owner, node.start, target, "read"))
    } else if node.tag == "call" and node.number >= 0 {
        set uses = append(uses, SynUse(owner, node.start, unit.decls[node.number].position, "call"))
    }
    var i = 0
    while i < len(node.args) {
        child = syn_uses(unit, owner, locals, node.args[i])
        var j = 0
        while j < len(child) {
            set uses = append(uses, child[j])
            set j = j + 1
        }
        set i = i + 1
    }
    return uses
}

fn syn_block_index(program: CheckProgram, owner: Int, initial: List<Binding>, lines: List<Statement>) -> SynBlockIndex {
    unit = program.unit
    var locals = initial
    var symbols: List<SynSymbol> = []
    var uses: List<SynUse> = []
    var i = 0
    while i < len(lines) {
        line = lines[i]
        if line.tag == "do" or line.tag == "next" {
            target = unit.decls[check_find(program, line.name)].position
            var role = "call"
            if line.tag == "next" {
                set role = "write"
            }
            set uses = append(uses, SynUse(owner, line.position, target, role))
        }
        var k = 0
        while k < len(line.args) {
            refs = syn_uses(unit, owner, locals, line.args[k])
            var j = 0
            while j < len(refs) {
                set uses = append(uses, refs[j])
                set j = j + 1
            }
            set k = k + 1
        }
        if line.tag == "capture" {
            kind = syn_term_kind(unit, locals, line.args[0])
            set symbols = append(symbols, SynSymbol(line.name, "capture", kind, owner, line.position, line.start, line.after))
            set locals = append(locals, native_binding(line.name, kind, false, line.position))
        } else if line.tag == "if" {
            branches = [line.yes, line.no]
            var b = 0
            while b < 2 {
                sub = syn_block_index(program, owner, locals, branches[b])
                var j = 0
                while j < len(sub.symbols) {
                    set symbols = append(symbols, sub.symbols[j])
                    set j = j + 1
                }
                set j = 0
                while j < len(sub.uses) {
                    set uses = append(uses, sub.uses[j])
                    set j = j + 1
                }
                set b = b + 1
            }
        }
        set i = i + 1
    }
    return SynBlockIndex(locals, symbols, uses)
}

fn syn_decl_index(program: CheckProgram, owner: Int) -> SynIndex {
    unit = program.unit
    d = unit.decls[owner]
    var symbols = [SynSymbol(d.name, d.tag, d.result, owner, d.position, d.start, d.after)]
    var uses: List<SynUse> = []
    var locals: List<Binding> = []
    var i = 0
    while i < len(d.params) {
        p = d.params[i]
        var tag = "parameter"
        var start = p.position
        var after = check_param_after(p)
        if d.tag == "scenario" {
            set tag = "choice"
            set start = start - 1
            set after = p.ranges[0].after
        } else if p.domain != "" {
            target = unit.decls[check_find(program, p.domain)].position
            set uses = append(uses, SynUse(owner, p.position + 2, target, "type"))
        }
        set symbols = append(symbols, SynSymbol(p.name, tag, p.kind, owner, p.position, start, after))
        set locals = append(locals, native_binding(p.name, p.kind, false, p.position))
        set i = i + 1
    }
    if len(d.body) > 0 {
        body = syn_block_index(program, owner, locals, d.body)
        set locals = body.locals
        set i = 0
        while i < len(body.symbols) {
            set symbols = append(symbols, body.symbols[i])
            set i = i + 1
        }
        set i = 0
        while i < len(body.uses) {
            set uses = append(uses, body.uses[i])
            set i = i + 1
        }
    }
    set i = 0
    while i < len(d.plan.events) {
        item = d.plan.events[i]
        target = unit.decls[check_find(program, item.name)].position
        set uses = append(uses, SynUse(owner, item.position, target, "call"))
        refs = syn_uses(unit, owner, locals, item.condition)
        var j = 0
        while j < len(refs) {
            set uses = append(uses, refs[j])
            set j = j + 1
        }
        set i = i + 1
    }
    terms = syn_plan_terms(unit.file, d)
    set i = 0
    while i < len(terms) {
        refs = syn_uses(unit, owner, locals, terms[i])
        var j = 0
        while j < len(refs) {
            set uses = append(uses, refs[j])
            set j = j + 1
        }
        set i = i + 1
    }
    return SynIndex(symbols, uses)
}

fn syn_index(unit: Unit) -> SynIndex {
    program = CheckProgram(unit, check_names(unit))
    var symbols: List<SynSymbol> = []
    var uses: List<SynUse> = []
    var i = 0
    while i < len(unit.decls) {
        part = syn_decl_index(program, i)
        var j = 0
        while j < len(part.symbols) {
            set symbols = append(symbols, part.symbols[j])
            set j = j + 1
        }
        set j = 0
        while j < len(part.uses) {
            set uses = append(uses, part.uses[j])
            set j = j + 1
        }
        set i = i + 1
    }
    return SynIndex(symbols, uses)
}

fn check_lints(program: CheckProgram) -> List<Issue> {
    var warnings: List<Issue> = []
    var used: List<Int> = []
    var i = 0
    while i < len(program.unit.decls) {
        d = program.unit.decls[i]
        if len(d.params) > 0 or len(d.body) > 0 {
            if len(used) == 0 {
                set used = check_fill(len(program.unit.file.tokens), 0)
            }
            part = syn_decl_index(program, i)
            var j = 0
            while j < len(part.uses) {
                set used = put(used, part.uses[j].target, 1)
                set j = j + 1
            }
            set j = 1
            while j < len(part.symbols) {
                sym = part.symbols[j]
                if used[sym.position] == 0 and byte_at(sym.name, 0) != 95 {
                    set warnings = append(warnings, Issue("Static", "UnusedLocal", "`" + sym.name + "` is never read in `" + d.name + "`", sym.position, sym.position + 1, []))
                }
                set j = j + 1
            }
        }
        set i = i + 1
    }
    return warnings
}
