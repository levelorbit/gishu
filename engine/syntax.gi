record SynExpr {
    node: Term,
    height: Int
}

record SynItems {
    items: List<Term>,
    height: Int,
    after: Int
}

record SynBody {
    lines: List<Statement>,
    after: Int
}

record SynParams {
    params: List<ParamSpec>,
    after: Int
}

fn syn_error(file: File, start: Int, after: Int, code: Text, message: Text) -> Text {
    if code == "NestingLimit" or code == "ResourceLimit" {
        return gs_fault(file, Issue("Driver", code, message, start, after, []))
    }
    return gs_fault(file, Issue("Static", code, message, start, after, []))
}

fn syn_note(start: Int, after: Int, message: Text) -> Issue {
    return Issue("", "", message, start, after, [])
}

fn syn_related(file: File, start: Int, after: Int, code: Text, message: Text, note: Issue) -> Text {
    return gs_fault(file, Issue("Static", code, message, start, after, [note]))
}

fn syn_expected(file: File, i: Int, what: Text) -> Text {
    actual = word(file, i)
    var found = "end of file"
    if actual != "" {
        if byte_at(actual, 0) == 34 {
            set found = "a text literal"
        } else if byte_count(actual) > 64 {
            set found = "`" + slice(actual, 0, 64) + "…`"
        } else {
            set found = "`" + actual + "`"
        }
    }
    return syn_error(file, i, i + 1, "UnexpectedToken", "expected " + what + ", found " + found)
}

fn syn_need(file: File, i: Int, expected: Text) -> Int {
    if word(file, i) != expected {
        fail(syn_expected(file, i, "`" + expected + "`"))
    }
    return i + 1
}

fn syn_is_name(s: Text) -> Bool {
    return s != "" and letter(byte_at(s, 0))
}

fn syn_reserved(s: Text) -> Bool {
    if s == "state" or s == "invariant" or s == "fn" or s == "return" or s == "step" or s == "next" or s == "emit" or s == "if" or s == "else" {
        return true
    }
    if s == "scenario" or s == "simulate" or s == "depth" or s == "futures" or s == "event" or s == "when" or s == "choose" or s == "in" or s == "do" or s == "expect" {
        return true
    }
    return s == "Int" or s == "Bool" or s == "Text" or s == "List" or s == "and" or s == "or" or s == "not" or s == "true" or s == "false" or s == "len" or s == "put"
}

fn syn_name(file: File, i: Int) -> Text {
    s = word(file, i)
    if not syn_is_name(s) {
        fail(syn_expected(file, i, "an identifier"))
    }
    if syn_reserved(s) {
        fail(syn_error(file, i, i + 1, "ReservedName", "`" + s + "` is reserved. Choose another name"))
    }
    return s
}

fn syn_integer(file: File, i: Int) -> Int {
    raw = word(file, i)
    if raw == "" or not digit(byte_at(raw, 0)) {
        fail(syn_expected(file, i, "a decimal integer"))
    }
    var n = 0
    var j = 0
    while j < byte_count(raw) {
        d = byte_at(raw, j) - 48
        if n > 922337203685477580 or n == 922337203685477580 and d > 7 {
            fail(syn_error(file, i, i + 1, "IntegerOutOfRange", "integer literal exceeds 9223372036854775807. Write the minimum Int as `-9223372036854775807 - 1`"))
        }
        set n = n * 10 + d
        set j = j + 1
    }
    return n
}

fn syn_decode(raw: Text) -> Text {
    end = byte_count(raw) - 1
    var out = ""
    var i = 1
    var part = 1
    while i < end {
        if byte_at(raw, i) == 92 {
            set out = out + slice(raw, part, i)
            set i = i + 1
            c = byte_at(raw, i)
            if c == 110 {
                set out = out + "\n"
            } else if c == 114 {
                set out = out + "\r"
            } else if c == 116 {
                set out = out + "\t"
            } else {
                set out = out + slice(raw, i, i + 1)
            }
            set part = i + 1
        }
        set i = i + 1
    }
    return out + slice(raw, part, end)
}

fn syn_too_deep(file: File, start: Int, after: Int) -> Text {
    return syn_error(file, start, after, "NestingLimit", "syntax exceeds the depth limit of 128. Split it into smaller declarations")
}

fn syn_height(a: Int, b: Int) -> Int {
    if a > b {
        return a
    }
    return b
}

fn syn_items(file: File, open: Int, level: Int, close: Text) -> SynItems {
    var values: List<Term> = []
    var i = open + 1
    var height = 0
    if word(file, i) == close {
        if close == "]" {
            fail(syn_error(file, open, i + 1, "EmptyList", "a list literal needs at least one element to infer its type"))
        }
        return SynItems(values, 0, i + 1)
    }
    var more = true
    while more {
        item = syn_expression(file, i, 1, level)
        set values = append(values, item.node)
        set height = syn_height(height, item.height)
        set i = item.node.after
        set more = word(file, i) == ","
        if more {
            set i = i + 1
        }
    }
    return SynItems(values, height, syn_need(file, i, close))
}

fn syn_primary(file: File, start: Int, level: Int) -> SynExpr {
    s = word(file, start)
    if s == "(" {
        inner = syn_expression(file, start + 1, 1, level + 1)
        after = syn_need(file, inner.node.after, ")")
        return SynExpr(Term("group", "", 0, [inner.node], start, after), inner.height + 1)
    }
    if s == "[" {
        items = syn_items(file, start, level + 1, "]")
        return SynExpr(Term("list", "", 0, items.items, start, items.after), items.height + 1)
    }
    if s == "true" or s == "false" {
        var n = 0
        if s == "true" {
            set n = 1
        }
        return SynExpr(Term("bool", "", n, [], start, start + 1), 1)
    }
    if s != "" and digit(byte_at(s, 0)) {
        return SynExpr(Term("int", "", syn_integer(file, start), [], start, start + 1), 1)
    }
    if s != "" and byte_at(s, 0) == 34 {
        return SynExpr(Term("text", syn_decode(s), 0, [], start, start + 1), 1)
    }
    builtin = s == "len" or s == "put"
    if not syn_is_name(s) or not builtin and syn_reserved(s) {
        fail(syn_expected(file, start, "an expression"))
    }
    if builtin or word(file, start + 1) == "(" {
        open = syn_need(file, start + 1, "(") - 1
        args = syn_items(file, open, level + 1, ")")
        return SynExpr(Term("call", s, -1, args.items, start, args.after), args.height + 1)
    }
    return SynExpr(Term("name", s, -1, [], start, start + 1), 1)
}

fn syn_prefix(file: File, start: Int, level: Int) -> SynExpr {
    s = word(file, start)
    if s == "not" or s == "-" {
        arg = syn_expression(file, start + 1, 7, level + 1)
        return SynExpr(Term("unary", s, 0, [arg.node], start, arg.node.after), arg.height + 1)
    }
    var left = syn_primary(file, start, level)
    while word(file, left.node.after) == "[" {
        sub = syn_expression(file, left.node.after + 1, 1, level + 1)
        after = syn_need(file, sub.node.after, "]")
        height = syn_height(left.height, sub.height) + 1
        if height > 128 {
            fail(syn_too_deep(file, start, after))
        }
        set left = SynExpr(Term("index", "", 0, [left.node, sub.node], start, after), height)
    }
    return left
}

fn syn_expression(file: File, start: Int, minimum_prec: Int, level: Int) -> SynExpr {
    if level > 128 {
        fail(syn_too_deep(file, start, start + 1))
    }
    var left = syn_prefix(file, start, level)
    var power = precedence(word(file, left.node.after))
    while power >= minimum_prec {
        op = word(file, left.node.after)
        right = syn_expression(file, left.node.after + 1, power + 1, level + 1)
        after = right.node.after
        height = syn_height(left.height, right.height) + 1
        if height > 128 {
            fail(syn_too_deep(file, start, after))
        }
        set left = SynExpr(Term("binary", op, 0, [left.node, right.node], start, after), height)
        following = precedence(word(file, after))
        if (power == 3 or power == 4) and following == power {
            fail(syn_error(file, after, after + 1, "ChainedComparison", "comparisons cannot be chained. Use `and` between comparisons or group with parentheses"))
        }
        set power = following
    }
    if left.height > 128 {
        fail(syn_too_deep(file, start, left.node.after))
    }
    return left
}

fn syn_expr(file: File, start: Int, level: Int) -> Term {
    parsed = syn_expression(file, start, 1, level)
    if level - 1 + parsed.height > 128 {
        fail(syn_too_deep(file, start, parsed.node.after))
    }
    return parsed.node
}
