fn ev_opcode(node: Term) -> Int {
    tag = node.tag
    if tag == "steps" {
        return 11
    }
    if tag == "name" {
        return 2
    }
    if tag == "binary" {
        if node.op == "and" or node.op == "or" {
            return 8
        }
        return 7
    }
    if tag == "index" {
        return 5
    }
    if tag == "call" {
        if node.op == "len" {
            return 9
        }
        if node.op == "put" {
            return 10
        }
        return 3
    }
    if tag == "list" {
        return 4
    }
    if tag == "unary" {
        return 6
    }
    if tag == "group" {
        return 0
    }
    return 1
}

fn ev_literal(node: Term) -> Val {
    if node.tag == "int" {
        return ev_int(node.number)
    }
    if node.tag == "bool" {
        return ev_bool(node.number != 0)
    }
    return ev_text(node.op)
}

fn ev_lower(node: Term) -> List<EvOp> {
    opcode = ev_opcode(node)
    if opcode == 0 {
        return ev_lower(node.args[0])
    }
    if opcode == 1 {
        return [EvOp(1, 0, node, ev_literal(node))]
    }
    nil = ev_none()
    if opcode == 8 {
        var prefix = ev_lower(node.args[0])
        if len(prefix) == 1 and prefix[0].opcode == 1 {
            if (prefix[0].literal.num == 1) == (node.op == "or") {
                return prefix
            }
            return ev_lower(node.args[1])
        }
        suffix = ev_lower(node.args[1])
        set prefix = append(prefix, EvOp(8, len(suffix), node, nil))
        var j = 0
        while j < len(suffix) {
            set prefix = append(prefix, suffix[j])
            set j = j + 1
        }
        return prefix
    }
    var ops: List<EvOp> = []
    var i = 0
    var literal = true
    while i < len(node.args) {
        argument = ev_lower(node.args[i])
        if len(argument) != 1 or argument[0].opcode != 1 {
            set literal = false
        }
        var k = 0
        while k < len(argument) {
            set ops = append(ops, argument[k])
            set k = k + 1
        }
        set i = i + 1
    }
    if literal and opcode >= 4 and opcode <= 7 {
        var folded = nil
        if opcode == 6 {
            set folded = ev_unary(node.op, ops[0].literal)
        } else if opcode == 7 {
            set folded = ev_binary(node.op, ops[0].literal, ops[1].literal)
        } else if opcode == 4 {
            var entries: List<Val> = []
            var n = 0
            while n < len(ops) {
                set entries = append(entries, ops[n].literal)
                set n = n + 1
            }
            set folded = ev_list(entries)
        } else if ops[1].literal.num >= 0 and ops[1].literal.num < len(ops[0].literal.items) {
            set folded = ops[0].literal.items[ops[1].literal.num]
        }
        if folded.tag != 0 {
            return [EvOp(1, 0, node, folded)]
        }
    }
    return append(ops, EvOp(opcode, len(node.args), node, nil))
}

fn ev_lower_actions(body: List<Statement>, start: Int) -> List<EvOp> {
    var ops: List<EvOp> = []
    var slot = start
    var i = 0
    nil = ev_none()
    while i < len(body) {
        action = body[i]
        site = Term(action.tag, action.name, action.position, action.args, action.start, action.after)
        if action.tag == "if" {
            yes = ev_lower_actions(action.yes, slot)
            no = ev_lower_actions(action.no, slot)
            set ops = append(ops, EvOp(23, len(yes) + 1, site, nil))
            var j = 0
            while j < len(yes) {
                set ops = append(ops, yes[j])
                set j = j + 1
            }
            set ops = append(ops, EvOp(24, len(no), site, nil))
            set j = 0
            while j < len(no) {
                set ops = append(ops, no[j])
                set j = j + 1
            }
        } else if action.tag == "capture" {
            set ops = append(ops, EvOp(20, slot, site, nil))
            set slot = slot + 1
        } else if action.tag == "next" {
            set ops = append(ops, EvOp(21, 0, site, nil))
        } else {
            set ops = append(ops, EvOp(22, 0, site, nil))
        }
        set i = i + 1
    }
    return ops
}

fn ev_engine(unit: Unit, bytecode: Bool) -> Unit {
    if not bytecode {
        if len(unit.code) == 0 {
            return unit
        }
        return Unit(unit.file, unit.decls, unit.order, unit.warnings, [], unit.layout)
    }
    if len(unit.code) > 0 {
        return unit
    }
    var code: List<EvTape> = []
    empty = EvTape(-1, [])
    while len(code) < len(unit.file.tokens) {
        set code = append(code, empty)
    }
    var roots: List<Term> = []
    var blocks: List<List<Statement>> = []
    var i = 0
    while i < len(unit.decls) {
        d = unit.decls[i]
        if d.value.tag != "" {
            set roots = append(roots, d.value)
        }
        if d.tag == "step" {
            set code = put(code, d.position, EvTape(d.after, ev_lower_actions(d.body, len(d.params))))
        }
        if len(d.body) != 0 {
            set blocks = append(blocks, d.body)
        }
        if d.tag == "plan" {
            spec = d.plan
            set roots = append(roots, spec.goal)
            set roots = append(roots, spec.score)
            set roots = append(roots, spec.hint)
            var k = 0
            while k < len(spec.opt.clauses) {
                set roots = append(roots, spec.opt.clauses[k].value)
                set k = k + 1
            }
            set k = 0
            while k < len(spec.events) {
                set roots = append(roots, spec.events[k].condition)
                set k = k + 1
            }
        }
        set i = i + 1
    }
    set i = 0
    while i < len(blocks) {
        body = blocks[i]
        var j = 0
        while j < len(body) {
            item = body[j]
            if len(item.yes) != 0 {
                set blocks = append(blocks, item.yes)
            }
            if len(item.no) != 0 {
                set blocks = append(blocks, item.no)
            }
            var k = 0
            while k < len(item.args) {
                set roots = append(roots, item.args[k])
                set k = k + 1
            }
            set j = j + 1
        }
        set i = i + 1
    }
    set i = 0
    while i < len(roots) {
        root = roots[i]
        if root.tag != "" {
            set code = put(code, root.start, EvTape(root.after, ev_lower(root)))
        }
        set i = i + 1
    }
    return Unit(unit.file, unit.decls, unit.order, unit.warnings, code, unit.layout)
}
