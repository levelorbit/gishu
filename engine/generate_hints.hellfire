record GenNumber {
    value: Val,
    remaining: Int
}

record GenHints {
    boundaries: List<Val>,
    numbers: List<Val>,
    strings: List<Val>,
    refs: List<Int>
}

record GenContext {
    unit: Unit,
    world: World,
    parameter: Text,
    max_text: Int
}

fn gen_distinct(xs: List<Val>, v: Val) -> List<Val> {
    var i = 0
    while i < len(xs) {
        if xs[i] == v {
            return xs
        }
        set i = i + 1
    }
    return append(xs, v)
}

fn gen_ungroup(item: Term) -> Term {
    var node = item
    while node.tag == "group" {
        set node = node.args[0]
    }
    return node
}

fn gen_integer(ctx: GenContext, item: Term, work: Int) -> GenNumber {
    if work == 0 {
        return GenNumber(ev_none(), 0)
    }
    left = work - 1
    if item.tag == "int" {
        return GenNumber(ev_int(item.number), left)
    }
    if item.tag == "group" {
        return gen_integer(ctx, item.args[0], left)
    }
    if item.tag == "name" and item.number >= 0 {
        slot = ctx.unit.layout.slots[item.number]
        if slot >= 0 {
            current = ctx.world.values[slot]
            if current.tag == 1 {
                return GenNumber(current, left)
            }
        } else if ctx.unit.decls[item.number].tag == "link" {
            return gen_integer(ctx, ctx.unit.decls[item.number].value, left)
        }
    }
    if item.tag == "unary" and item.op == "-" {
        inner = gen_integer(ctx, item.args[0], left)
        if inner.value.tag == 1 {
            return GenNumber(ev_safe("-", 0, inner.value.num), inner.remaining)
        }
    }
    if item.tag == "binary" {
        a = gen_integer(ctx, item.args[0], left)
        if a.value.tag == 1 {
            b = gen_integer(ctx, item.args[1], a.remaining)
            if b.value.tag == 1 {
                return GenNumber(ev_safe(item.op, a.value.num, b.value.num), b.remaining)
            }
        }
    }
    if item.tag == "call" and item.op == "len" {
        target = gen_ungroup(item.args[0])
        if target.tag == "name" and target.number >= 0 and ctx.unit.layout.slots[target.number] >= 0 {
            known = ctx.world.values[ctx.unit.layout.slots[target.number]]
            if known.tag == 4 {
                return GenNumber(ev_int(len(known.items)), left)
            }
        }
    }
    return GenNumber(ev_none(), left)
}

fn gen_fits(s: Text, limit: Int) -> Bool {
    var count = 0
    var i = 0
    while i < byte_count(s) and count <= limit {
        b = byte_at(s, i)
        if b < 128 or b >= 192 {
            set count = count + 1
        }
        set i = i + 1
    }
    return count <= limit
}

fn gen_compare_op(op: Text) -> Bool {
    return op == "==" or op == "!=" or op == "<" or op == ">" or op == "<=" or op == ">="
}

fn gen_push_ref(refs: List<Int>, index: Int) -> List<Int> {
    var i = 0
    while i < len(refs) {
        if refs[i] == index {
            return refs
        }
        set i = i + 1
    }
    return append(refs, index)
}

fn gen_hint_expr(ctx: GenContext, known: GenHints, item: Term) -> GenHints {
    var refs = known.refs
    var numbers = known.numbers
    var strings = known.strings
    var bounds = known.boundaries
    if len(refs) < 48 and (item.tag == "call" or item.tag == "name") and item.number >= 0 {
        kind = ctx.unit.decls[item.number].tag
        if kind == "link" or kind == "fn" {
            set refs = gen_push_ref(refs, item.number)
        }
    }
    if len(strings) < 12 {
        if item.tag == "text" and gen_fits(item.op, ctx.max_text) {
            set strings = gen_distinct(strings, ev_text(item.op))
        }
        if item.tag == "name" and item.number >= 0 and ctx.unit.layout.slots[item.number] >= 0 {
            current = ctx.world.values[ctx.unit.layout.slots[item.number]]
            if current.tag == 3 and gen_fits(current.str, ctx.max_text) {
                set strings = gen_distinct(strings, current)
            }
        }
    }
    if len(numbers) < 12 and (item.tag == "int" or item.tag == "name" or item.tag == "unary" and item.op == "-") {
        n = gen_integer(ctx, item, 48).value
        if n.tag == 1 {
            set numbers = gen_distinct(numbers, n)
        }
    }
    if item.tag == "binary" and gen_compare_op(item.op) {
        var side = 0
        while side < 2 and len(bounds) < 12 {
            compared = gen_ungroup(item.args[side])
            if compared.tag == "name" and compared.op == ctx.parameter {
                threshold = gen_integer(ctx, item.args[1 - side], 48).value
                if threshold.tag == 1 {
                    set bounds = gen_distinct(bounds, threshold)
                }
            }
            set side = side + 1
        }
    }
    var result = GenHints(bounds, numbers, strings, refs)
    var i = 0
    while i < len(item.args) {
        set result = gen_hint_expr(ctx, result, item.args[i])
        set i = i + 1
    }
    return result
}

fn gen_hint_body(ctx: GenContext, known: GenHints, body: List<Statement>) -> GenHints {
    var result = known
    var i = 0
    while i < len(body) {
        action = body[i]
        var j = 0
        while j < len(action.args) {
            set result = gen_hint_expr(ctx, result, action.args[j])
            set j = j + 1
        }
        if action.tag == "if" {
            set result = gen_hint_body(ctx, result, action.yes)
            set result = gen_hint_body(ctx, result, action.no)
        }
        set i = i + 1
    }
    return result
}

fn gen_hints(ctx: GenContext, body: List<Statement>) -> GenHints {
    var result = gen_hint_body(ctx, GenHints([], [], [], []), body)
    var i = 0
    while i < len(ctx.unit.layout.invariants) {
        decl = ctx.unit.decls[ctx.unit.layout.invariants[i]]
        set result = gen_hint_expr(ctx, result, decl.value)
        set i = i + 1
    }
    set i = 0
    while i < len(result.refs) {
        helper = ctx.unit.decls[result.refs[i]]
        set result = gen_hint_body(ctx, result, helper.body)
        set result = gen_hint_expr(ctx, result, helper.value)
        set i = i + 1
    }
    return result
}
