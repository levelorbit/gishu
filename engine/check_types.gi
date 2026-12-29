record CheckScope {
    program: CheckProgram,
    types: List<Text>,
    owner: Int,
    locals: List<Binding>
}

record CheckValue {
    kind: Text,
    node: Term
}

fn check_origin(scope: CheckScope, name: Text, pos: Int, role: Text) -> Int {
    file = scope.program.unit.file
    local = slot_of(scope.locals, name)
    if local >= 0 {
        origin = scope.locals[local].position
        note = syn_note(origin, origin + 1, "declared here")
        if role == "write" {
            fail(syn_related(file, pos, pos + 1, "InvalidTarget", "local `" + name + "` cannot be written by `next`", note))
        }
        if role == "type" {
            fail(syn_related(file, pos, pos + 1, "InvalidType", "local `" + name + "` cannot be used as a type", note))
        }
        if role == "call" {
            fail(syn_related(file, pos, pos + 1, "InvalidCall", "local `" + name + "` cannot be called", note))
        }
        return -1 - local
    }
    index = check_find(scope.program, name)
    if index < 0 {
        owner = scope.program.unit.decls[scope.owner]
        fail(syn_related(file, pos, pos + 1, "UnknownName", "unknown name `" + name + "`", syn_note(owner.position, owner.position + 1, "while checking `" + owner.name + "`")))
    }
    return index
}

fn check_read(scope: CheckScope, expr: Term) -> CheckValue {
    if (expr.op == "steps" or expr.op == "moves") and scope.program.unit.decls[scope.owner].plan.mode == "pareto" and check_find(scope.program, expr.op) < 0 {
        return CheckValue("Int", Term("steps", expr.op, 0, [], expr.start, expr.after))
    }
    slot = check_origin(scope, expr.op, expr.start, "read")
    node = Term(expr.tag, expr.op, slot, [], expr.start, expr.after)
    if slot < 0 {
        return CheckValue(scope.locals[-1 - slot].kind, node)
    }
    unit = scope.program.unit
    tag = unit.decls[slot].tag
    if tag == "state" or tag == "link" {
        if unit.decls[scope.owner].tag == "fn" {
            fail(check_invalid(unit.file, expr.start, "ImpureRead", "pass state and link values as function arguments", unit.decls[slot]))
        }
    } else if tag != "capture" {
        fail(check_invalid(unit.file, expr.start, "InvalidValue", "this declaration cannot be read as a value", unit.decls[slot]))
    }
    return CheckValue(scope.types[slot], node)
}

fn check_expect(scope: CheckScope, expr: Term, expected: Text, context: Text) -> Term {
    return check_expect_at(scope, expr, expected, context, -1, -1)
}

fn check_expect_at(scope: CheckScope, expr: Term, expected: Text, context: Text, start: Int, after: Int) -> Term {
    value = check_infer(scope, expr)
    if value.kind != expected {
        var notes: List<Issue> = []
        if start >= 0 {
            set notes = append(notes, syn_note(start, after, "expected type " + expected + " determined here"))
        }
        if value.node.tag == "name" {
            slot = value.node.number
            var origin = 0
            if slot < 0 {
                set origin = scope.locals[-1 - slot].position
            } else {
                set origin = scope.program.unit.decls[slot].position
            }
            set notes = append(notes, syn_note(origin, origin + 1, "`" + value.node.op + "` has type " + value.kind))
        }
        fail(gs_fault(scope.program.unit.file, Issue("Static", "TypeMismatch", context + " requires " + expected + ", found " + value.kind, expr.start, expr.after, notes)))
    }
    return value.node
}

fn check_element(scope: CheckScope, expr: Term, context: Text) -> CheckValue {
    value = check_infer(scope, expr)
    if not list_type(value.kind) {
        fail(syn_error(scope.program.unit.file, expr.start, expr.after, "TypeMismatch", context + " requires a list, found " + value.kind))
    }
    return CheckValue(element(value.kind), value.node)
}

fn check_arity(file: File, pos: Int, actual: Int, expected: Int, origin: Int) -> Text {
    var noun = " arguments"
    if expected == 1 {
        set noun = " argument"
    }
    message = "`" + word(file, pos) + "` expects " + text(expected) + noun + ", received " + text(actual)
    if origin >= 0 {
        return syn_related(file, pos, pos + 1, "Arity", message, syn_note(origin, origin + 1, "declared here"))
    }
    return syn_error(file, pos, pos + 1, "Arity", message)
}

fn check_builtin(scope: CheckScope, expr: Term) -> CheckValue {
    var count = 1
    if expr.op == "put" {
        set count = 3
    }
    if len(expr.args) != count {
        fail(check_arity(scope.program.unit.file, expr.start, len(expr.args), count, -1))
    }
    list = check_element(scope, expr.args[0], "`" + expr.op + "`")
    if count == 1 {
        return CheckValue("Int", Term("call", expr.op, -1, [list.node], expr.start, expr.after))
    }
    index = check_expect(scope, expr.args[1], "Int", "`put` index")
    value = check_expect_at(scope, expr.args[2], list.kind, "`put` value", list.node.start, list.node.after)
    return CheckValue("List<" + list.kind + ">", Term("call", expr.op, -1, [list.node, index, value], expr.start, expr.after))
}

fn check_param_range(program: CheckProgram, param: ParamSpec) -> List<RangeSpec> {
    if param.domain != "" {
        slot = check_find(program, param.domain)
        if slot >= 0 and program.unit.decls[slot].tag == "type" {
            return program.unit.decls[slot].ranges
        }
    }
    return param.ranges
}

fn check_literal(program: CheckProgram, param: ParamSpec, name: Text, expr: Term) -> Term {
    if param.domain == "" {
        return expr
    }
    ranges = check_param_range(program, param)
    if len(ranges) == 0 {
        return expr
    }
    var cursor = expr
    var sign = 1
    while cursor.tag == "group" or cursor.tag == "unary" and cursor.op == "-" {
        if cursor.tag == "unary" {
            set sign = -sign
        }
        set cursor = cursor.args[0]
    }
    if cursor.tag == "int" {
        bounds = ranges[0]
        n = sign * cursor.number
        if n < bounds.low or n > bounds.high {
            fail(syn_related(program.unit.file, expr.start, expr.after, "ArgumentOutOfRange", "argument `" + param.name + "` to `" + name + "` requires " + param.domain + " in " + text(bounds.low) + ".." + text(bounds.high) + ", received " + text(n), syn_note(bounds.start, bounds.after, "parameter range declared here")))
        }
    }
    return expr
}

fn check_args(scope: CheckScope, d: Decl, position: Int, args: List<Term>) -> List<Term> {
    if len(args) != len(d.params) {
        fail(check_arity(scope.program.unit.file, position, len(args), len(d.params), d.position))
    }
    var values: List<Term> = []
    var i = 0
    while i < len(args) {
        param = d.params[i]
        value = check_expect_at(scope, args[i], param.kind, "argument `" + param.name + "` to `" + d.name + "`", param.position, check_param_after(param))
        set values = append(values, check_literal(scope.program, param, d.name, value))
        set i = i + 1
    }
    return values
}

fn check_call(scope: CheckScope, expr: Term) -> CheckValue {
    if expr.op == "len" or expr.op == "put" {
        return check_builtin(scope, expr)
    }
    slot = check_origin(scope, expr.op, expr.start, "call")
    d = scope.program.unit.decls[slot]
    if d.tag != "fn" {
        fail(check_invalid(scope.program.unit.file, expr.start, "InvalidCall", "only functions and built-ins can be called in an expression", d))
    }
    args = check_args(scope, d, expr.start, expr.args)
    return CheckValue(d.result, Term("call", expr.op, slot, args, expr.start, expr.after))
}

fn check_binary(scope: CheckScope, expr: Term) -> CheckValue {
    op = expr.op
    context = "operator `" + op + "`"
    var operand = "Int"
    var result = "Bool"
    var left = gs_none()
    var origin = -1
    if op == "==" or op == "!=" {
        first = check_infer(scope, expr.args[0])
        set operand = first.kind
        set left = first.node
        set origin = left.start
    } else {
        if op == "and" or op == "or" {
            set operand = "Bool"
        } else if precedence(op) > 4 {
            set result = "Int"
        }
        set left = check_expect(scope, expr.args[0], operand, context)
    }
    right = check_expect_at(scope, expr.args[1], operand, context, origin, left.after)
    return CheckValue(result, Term("binary", op, 0, [left, right], expr.start, expr.after))
}

fn check_list(scope: CheckScope, expr: Term) -> CheckValue {
    head = check_infer(scope, expr.args[0])
    var values = [head.node]
    var i = 1
    while i < len(expr.args) {
        set values = append(values, check_expect_at(scope, expr.args[i], head.kind, "list element", head.node.start, head.node.after))
        set i = i + 1
    }
    if byte_count(head.kind) / 6 >= 128 {
        fail(syn_error(scope.program.unit.file, expr.start, expr.after, "ResourceLimit", "inferred list type exceeds 128 levels"))
    }
    return CheckValue("List<" + head.kind + ">", Term("list", "", 0, values, expr.start, expr.after))
}

fn check_infer(scope: CheckScope, expr: Term) -> CheckValue {
    tag = expr.tag
    if tag == "int" {
        return CheckValue("Int", expr)
    }
    if tag == "bool" {
        return CheckValue("Bool", expr)
    }
    if tag == "text" {
        return CheckValue("Text", expr)
    }
    if tag == "name" {
        return check_read(scope, expr)
    }
    if tag == "call" {
        return check_call(scope, expr)
    }
    if tag == "binary" {
        return check_binary(scope, expr)
    }
    if tag == "group" {
        inner = check_infer(scope, expr.args[0])
        return CheckValue(inner.kind, Term(tag, "", 0, [inner.node], expr.start, expr.after))
    }
    if tag == "list" {
        return check_list(scope, expr)
    }
    if tag == "index" {
        list = check_element(scope, expr.args[0], "indexing")
        index = check_expect(scope, expr.args[1], "Int", "list index")
        return CheckValue(list.kind, Term(tag, "", 0, [list.node, index], expr.start, expr.after))
    }
    var kind = "Int"
    if expr.op == "not" {
        set kind = "Bool"
    }
    arg = check_expect(scope, expr.args[0], kind, "operator `" + expr.op + "`")
    return CheckValue(kind, Term("unary", expr.op, 0, [arg], expr.start, expr.after))
}
