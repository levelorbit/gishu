fn ev_driver_error(code: Text, message: Text) -> Issue {
    return Issue("Driver", code, message, -1, -1, [])
}

fn ev_note(error: Issue, message: Text, start: Int, after: Int) -> Issue {
    note = Issue("", "", message, start, after, [])
    return Issue(error.category, error.code, error.message, error.start, error.after, append(error.notes, note))
}

fn ev_fault(term: Term, code: Text, message: Text) -> Issue {
    return Issue("Execution", code, message, term.start, term.after, [])
}

fn ev_type_error(term: Term, expected: Text) -> Issue {
    return Issue("Driver", "TypeMismatch", "the supplied expression inputs must match " + expected, term.start, term.after, [])
}

fn ev_label(tag: Text) -> Text {
    if tag == "fn" {
        return "function"
    }
    return tag
}

fn ev_kind(v: Val) -> Text {
    if v.tag == 1 {
        return "Int"
    }
    if v.tag == 2 {
        return "Bool"
    }
    if v.tag == 3 {
        return "Text"
    }
    if v.tag == 4 {
        return "List"
    }
    return "?"
}

fn ev_safe(op: Text, left: Int, right: Int) -> Val {
    if integer_defined(op, left, right) {
        return ev_int(integer_result(op, left, right))
    }
    return ev_none()
}

fn ev_unary(op: Text, v: Val) -> Val {
    if op == "not" and v.tag == 2 {
        return ev_bool(v.num == 0)
    }
    if op == "-" and v.tag == 1 and v.num != -9223372036854775807 - 1 {
        return ev_int(-v.num)
    }
    return ev_none()
}

fn ev_binary(op: Text, a: Val, b: Val) -> Val {
    if op == "==" {
        return ev_bool(a == b)
    }
    if op == "!=" {
        return ev_bool(a != b)
    }
    if a.tag != 1 or b.tag != 1 {
        return ev_none()
    }
    if op == "<" {
        return ev_bool(a.num < b.num)
    }
    if op == ">" {
        return ev_bool(a.num > b.num)
    }
    if op == "<=" {
        return ev_bool(a.num <= b.num)
    }
    if op == ">=" {
        return ev_bool(a.num >= b.num)
    }
    return ev_safe(op, a.num, b.num)
}

fn ev_math_fault(node: Term, a: Val, b: Val) -> Issue {
    if node.tag == "unary" {
        if node.op == "not" {
            return ev_type_error(node, "Bool")
        }
        if a.tag == 1 {
            return ev_fault(node, "Overflow", "negating " + text(a.num) + " exceeds Int")
        }
    }
    if a.tag != 1 or b.tag != 1 {
        return ev_type_error(node, "Int")
    }
    operation = text(a.num) + " " + node.op + " " + text(b.num)
    if (node.op == "/" or node.op == "%") and b.num == 0 {
        return ev_fault(node, "DivideByZero", operation + " has a zero divisor")
    }
    return ev_fault(node, "Overflow", operation + " exceeds Int")
}

fn ev_bounds(node: Term, xs: Val, offset: Val) -> Issue {
    if xs.tag != 4 {
        if node.tag == "call" {
            return ev_type_error(node, "put(List<T>, Int, T)")
        }
        return ev_type_error(node, "List<T>")
    }
    if offset.tag != 1 {
        return ev_type_error(node, "Int")
    }
    return ev_fault(node, "Bounds", "index " + text(offset.num) + " is outside a list of length " + text(len(xs.items)))
}
