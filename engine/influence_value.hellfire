record InfFact {
    key: Text,
    known: Bool,
    number: Int
}

record InfSlot {
    site: Int,
    fact: InfFact
}

record InfValue {
    fact: InfFact,
    need: List<Int>,
    checks: List<Int>,
    barrier: Bool,
    builds: Bool,
    erased: Int,
    identity: Int
}

fn inf_known(number: Int) -> InfFact {
    return InfFact("#" + text(number), true, number)
}

fn inf_boolean(flag: Bool) -> InfFact {
    if flag {
        return InfFact("true", true, 1)
    }
    return InfFact("false", true, 0)
}

fn inf_slot(slots: List<InfSlot>, site: Int) -> Int {
    var i = len(slots)
    while i > 0 {
        set i = i - 1
        if slots[i].site == site {
            return i
        }
    }
    fail("InternalError  Missing influence binding")
}

fn inf_key(op: Text, kind: Text, args: List<InfValue>) -> Text {
    var key = op + ":" + kind
    var swap = false
    var inverse = false
    if len(args) == 2 and not args[0].barrier and not args[1].barrier {
        if kind == "Int" {
            left = args[0].fact.key
            right = args[1].fact.key
            if op == "-" and left == "#0" {
                return inf_key("neg", kind, [args[1]])
            }
            if op == "+" and left == right or op == "*" and right == "#2" {
                return inf_key("double", kind, [args[0]])
            }
            if op == "*" and left == "#2" {
                return inf_key("double", kind, [args[1]])
            }
        }
        if op == ">" or op == ">=" or op == "<=" {
            set key = "<:" + kind
            set swap = op != ">="
            set inverse = op != ">"
        } else if op == "+" and kind == "Int" or op == "*" or op == "==" or op == "!=" {
            set swap = model_text_less(args[1].fact.key, args[0].fact.key)
            if op == "!=" {
                set key = "==:" + kind
                set inverse = true
            }
        }
    }
    var i = 0
    while i < len(args) {
        var index = i
        if swap {
            set index = 1 - i
        }
        part = args[index].fact.key
        if part == "" or byte_count(key) + byte_count(part) > 1024 {
            return ""
        }
        set key = key + "|" + text(byte_count(part)) + ":" + part
        set i = i + 1
    }
    if inverse {
        if byte_count(key) + 8 > 1024 {
            return ""
        }
        return "not:Bool|" + text(byte_count(key)) + ":" + key
    }
    return key
}

fn inf_formula_cost(scope: InfScope, term: IrTerm) -> Int {
    var cost = 1
    if term.op == "call" {
        id = native_lookup(scope.program, word(scope.program.file, term.start))
        summary = scope.summaries[id]
        if len(summary.formula) == 0 {
            return 65
        }
        set cost = cost + summary.cost
    }
    var i = 0
    while cost <= 64 and i < len(term.args) {
        set cost = cost + inf_formula_cost(scope, term.args[i])
        set i = i + 1
    }
    return cost
}

fn inf_other_return(lines: List<IrStatement>, at: Int) -> IrTerm {
    if len(lines[at].no) > 0 {
        return lines[at].no[0].value
    }
    return lines[at + 1].value
}

fn inf_body_cost(scope: InfScope, lines: List<IrStatement>, prefix: Int) -> Int {
    if prefix >= len(lines) or len(lines) > 64 {
        return 65
    }
    var cost = 0
    var i = 0
    while i <= prefix and cost <= 64 {
        set cost = cost + inf_formula_cost(scope, lines[i].value)
        set i = i + 1
    }
    line = lines[prefix]
    if line.op == "return" and prefix + 1 == len(lines) {
        return cost
    }
    if cost > 64 or line.op != "if" or len(line.yes) != 1 or line.yes[0].op != "return" {
        return 65
    }
    explicit = prefix + 1 == len(lines) and len(line.no) == 1 and line.no[0].op == "return"
    fallthrough = prefix + 2 == len(lines) and len(line.no) == 0 and lines[prefix + 1].op == "return"
    if not explicit and not fallthrough {
        return 65
    }
    return cost + inf_formula_cost(scope, line.yes[0].value) + inf_formula_cost(scope, inf_other_return(lines, prefix))
}

fn inf_apply(scope: InfScope, initial: List<InfSlot>, lines: List<IrStatement>) -> List<InfValue> {
    if len(lines) == 1 and lines[0].op == "return" {
        return [inf_value(scope, initial, lines[0].value)]
    }
    var slots = initial
    var bound: List<InfValue> = []
    var i = 0
    while lines[i].op == "bind" {
        item = inf_value(scope, slots, lines[i].value)
        if item.barrier {
            return []
        }
        set slots = append(slots, InfSlot(lines[i].target, item.fact))
        set bound = append(bound, item)
        set i = i + 1
    }
    line = lines[i]
    var value = inf_value(scope, slots, line.value)
    var needed = value.need
    if line.op == "if" {
        if value.barrier {
            return []
        }
        if value.fact.known {
            if value.fact.number == 0 {
                set value = inf_value(scope, slots, inf_other_return(lines, i))
            } else {
                set value = inf_value(scope, slots, line.yes[0].value)
            }
            set needed = inf_union(needed, value.need)
        } else {
            yes = inf_value(scope, slots, line.yes[0].value)
            no = inf_value(scope, slots, inf_other_return(lines, i))
            if yes.barrier or no.barrier or yes.fact.key == "" or yes.fact.key != no.fact.key {
                return []
            }
            set value = yes
            set needed = inf_union(yes.need, no.need)
        }
    }
    set needed = inf_union(needed, value.checks)
    while i > 0 {
        set i = i - 1
        if has_id(needed, lines[i].target) {
            set needed = inf_union(needed, bound[i].need)
        }
    }
    return [InfValue(value.fact, needed, [], value.barrier, value.builds, value.erased, value.identity)]
}

fn inf_identity(file: File, op: Text, arg: IrTerm, right: Bool) -> Bool {
    if arg.op == "int" {
        return arg.number == 0 and (op == "+" or right and op == "-") or arg.number == 1 and (op == "*" or right and op == "/")
    }
    if arg.op == "bool" {
        return arg.number == 1 and (op == "and" or op == "==") or arg.number == 0 and (op == "or" or op == "!=")
    }
    return op == "+" and arg.op == "text" and byte_count(word(file, arg.start)) == 2
}

fn inf_value(scope: InfScope, slots: List<InfSlot>, term: IrTerm) -> InfValue {
    op = term.op
    file = scope.program.file
    if op == "local" {
        return InfValue(slots[inf_slot(slots, term.target)].fact, [term.target], [], false, false, -1, -1)
    }
    if op == "bool" {
        return InfValue(inf_boolean(term.number == 1), [], [], false, false, -1, -1)
    }
    if op == "int" {
        return InfValue(inf_known(term.number), [], [], false, false, -1, -1)
    }
    if op == "text" {
        return InfValue(InfFact(word(file, term.start), false, 0), [], [], false, false, -1, -1)
    }
    var args: List<InfValue> = []
    var need_value: List<Int> = []
    var checks: List<Int> = []
    var barrier = false
    var builds = op == "record" or op == "list" or op == "+" and term.kind == "Text"
    var erased = -1
    var identity = -1
    var i = 0
    while i < len(term.args) {
        if i == 1 and args[0].fact.known and (op == "and" and args[0].fact.number == 0 or op == "or" and args[0].fact.number == 1) {
            return InfValue(args[0].fact, need_value, checks, barrier, builds, term.start, -1)
        }
        arg = inf_value(scope, slots, term.args[i])
        set args = append(args, arg)
        set need_value = inf_union(need_value, arg.need)
        set checks = inf_union(checks, arg.checks)
        if arg.barrier and i == 1 and (op == "and" or op == "or") {
            set checks = inf_union(checks, args[0].need)
        }
        set barrier = barrier or arg.barrier
        set builds = builds or arg.builds
        if arg.erased >= 0 {
            set erased = arg.erased
        }
        if arg.identity >= 0 {
            set identity = arg.identity
        }
        set i = i + 1
    }
    name = word(file, term.start)
    var label = op
    if op == "call" or op == "builtin" or op == "field" {
        set label = op + "." + name
    }
    var fact = InfFact(inf_key(label, term.kind, args), false, 0)
    var hazard = false
    if op == "call" {
        id = native_lookup(scope.program, name)
        d = scope.program.definitions[id]
        summary = scope.summaries[id]
        set need_value = [term.target]
        set hazard = not summary.ready or summary.barrier
        var relevant = summary.live
        var expanded = len(summary.formula) > 0 and not barrier
        if expanded {
            var bindings: List<InfSlot> = []
            set i = 0
            while i < len(args) {
                set bindings = append(bindings, InfSlot(d.fields[i].position, args[i].fact))
                set i = i + 1
            }
            applied = inf_apply(scope, bindings, summary.formula)
            set expanded = len(applied) > 0
            if expanded {
                inner = applied[0]
                set relevant = inf_union(inner.need, inner.checks)
                set hazard = inner.barrier
                set builds = builds or inner.builds
                set fact = inner.fact
                if hazard and inner.erased >= 0 {
                    set fact = InfFact("", false, 0)
                }
            }
        }
        set i = 0
        while i < len(args) {
            if not summary.ready or has_id(relevant, d.fields[i].position) {
                set need_value = inf_union(need_value, args[i].need)
            } else if expanded and has_id(summary.live, d.fields[i].position) and len(args[i].need) > 0 {
                set erased = term.start
            }
            if not expanded and not hazard and not barrier and summary.result == "p" + text(i) {
                set fact = args[i].fact
            }
            set i = i + 1
        }
        if not expanded and (hazard or barrier) {
            set fact = InfFact("", false, 0)
        } else if not expanded and gs_starts(summary.result, "#") {
            set fact = inf_known(j_num(slice(summary.result, 1, byte_count(summary.result))))
        } else if not expanded and (summary.result == "true" or summary.result == "false") {
            set fact = inf_boolean(summary.result == "true")
        }
    } else if op == "record" and len(scope.observed) > 0 {
        fields = scope.program.definitions[native_lookup(scope.program, name)].fields
        set need_value = []
        set i = 0
        while i < len(fields) {
            if scope.observed[fields[i].position] >= 0 {
                set need_value = inf_union(need_value, args[i].need)
            }
            set i = i + 1
        }
    } else if op == "field" {
        set need_value = inf_add(need_value, term.target)
    } else if op == "index" {
        set hazard = true
    } else if op == "builtin" {
        set hazard = not gs_has(["len", "byte_count", "text", "text_find", "text_matches_at", "text_trim", "text_filter", "append"], name)
        set builds = builds or not scalar(term.kind)
        if name == "len" and term.args[0].op == "list" {
            set fact = inf_known(len(term.args[0].args))
            if len(need_value) > 0 or barrier {
                set erased = term.start
            }
            set need_value = []
        }
    } else if op == "neg" or op == "not" {
        arg = args[0].fact
        if op == "neg" {
            set hazard = not arg.known or not integer_defined("-", 0, arg.number)
            if not hazard {
                set fact = inf_known(-arg.number)
            }
        } else if arg.known {
            set fact = inf_boolean(arg.number == 0)
        }
    } else if precedence(op) > 0 {
        left = args[0].fact
        right = args[1].fact
        same = left.key != "" and left.key == right.key
        rank = precedence(op)
        if rank <= 2 and not barrier and left.key != "" and right.key != "" and (same or left.key == inf_key("not", "Bool", [args[1]]) or right.key == inf_key("not", "Bool", [args[0]])) {
            set erased = term.start
            if same {
                set fact = left
                set need_value = args[0].need
            } else {
                set fact = inf_boolean(op == "or")
                set need_value = []
            }
        } else if same and (rank == 3 or rank == 4 or op == "-") {
            if op == "-" {
                set fact = inf_known(0)
            } else {
                set fact = inf_boolean(fold_compare(op, 0, 0))
            }
            if len(need_value) > 0 or barrier {
                set erased = term.start
            }
            set need_value = []
        } else if op == "*" and (left.known and left.number == 0 or right.known and right.number == 0) or op == "%" and right.known and right.number == 1 or op == "and" and right.known and right.number == 0 or op == "or" and right.known and right.number == 1 {
            if op == "*" or op == "%" {
                set fact = inf_known(0)
            } else {
                set fact = inf_boolean(op == "or")
            }
            if len(need_value) > 0 or barrier or builds {
                set erased = term.start
            }
            if op == "*" and left.known and left.number == 0 {
                set need_value = args[0].need
            } else {
                set need_value = args[1].need
            }
        } else if left.known and right.known {
            if rank <= 2 {
                set fact = right
            } else if rank <= 4 {
                set fact = inf_boolean(fold_compare(op, left.number, right.number))
            } else if integer_defined(op, left.number, right.number) {
                set fact = inf_known(integer_result(op, left.number, right.number))
            } else {
                set hazard = true
            }
        } else if inf_identity(file, op, term.args[1], true) {
            set fact = left
            set identity = term.start
        } else if inf_identity(file, op, term.args[0], false) {
            set fact = right
            set identity = term.start
        } else if right.known and ((op == "+" or op == "-") and right.number == 0 or (op == "*" or op == "/") and right.number == 1 or rank <= 2) {
            set fact = left
        } else if left.known and (op == "+" and left.number == 0 or op == "*" and left.number == 1 or rank <= 2) {
            set fact = right
        } else if rank == 3 {
            var shape = inf_type(scope.program, term.args[0].kind)
            if shape < 0 {
                set shape = inf_type(scope.program, term.args[1].kind)
            }
            if shape >= 0 {
                set need_value = inf_add(need_value, -1 - shape)
            }
        } else if rank > 4 {
            set hazard = true
        }
    }
    if hazard {
        set checks = inf_union(checks, need_value)
    }
    return InfValue(fact, need_value, checks, barrier or hazard, builds, erased, identity)
}
