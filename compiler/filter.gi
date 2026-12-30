record CacheFilter {
    loop: IrStatement,
    keys: Int,
    query: Int,
    hits: Int,
    counter: Int,
    bound: Int
}

fn cache_builtin(file: File, term: IrTerm, name: Text) -> Bool {
    return term.op == "builtin" and word(file, term.start) == name
}

fn cache_named(term: IrTerm, target: Int) -> Bool {
    return term.op == "local" and term.target == target
}

fn cache_integer(term: IrTerm, n: Int) -> Bool {
    return term.op == "int" and term.number == n
}

fn cache_predicate(program: Program, test: IrTerm) -> List<IrTerm> {
    if test.op == "call" {
        d = program.definitions[native_lookup(program, word(program.file, test.start))]
        roles = native_substring(program, d)
        if len(roles) == 2 {
            return [test.args[roles[0]], test.args[roles[1]]]
        }
        return []
    }
    return native_find_test(program.file, test)
}

fn cache_rows(program: Program, loop: IrStatement, sparse: Bool) -> List<CacheFilter> {
    file = program.file
    test = loop.value
    var steps = 2
    if sparse {
        set steps = 3
    }
    if loop.op != "while" or len(loop.yes) != steps or test.op != "<" or test.args[0].op != "local" or not cache_builtin(file, test.args[1], "len") {
        return []
    }
    bound = test.args[1].args[0]
    index = test.args[0].target
    selection = loop.yes[steps - 2]
    inc = loop.yes[steps - 1]
    if bound.op != "local" or not list_type(bound.kind) or selection.op != "if" or len(selection.no) != 0 or len(selection.yes) == 0 {
        return []
    }
    if inc.op != "set" or inc.target != index or inc.value.op != "+" or not cache_named(inc.value.args[0], index) or not cache_integer(inc.value.args[1], 1) {
        return []
    }
    var row = index
    if sparse {
        alias = loop.yes[0]
        if alias.op != "bind" or alias.value.op != "index" or not cache_named(alias.value.args[0], bound.target) or not cache_named(alias.value.args[1], index) {
            return []
        }
        set row = alias.target
    }
    calls = cache_predicate(program, selection.value)
    if len(calls) != 2 {
        return []
    }
    item = calls[0]
    query = calls[1]
    if item.op != "index" or item.args[0].op != "local" or not cache_named(item.args[1], row) or query.op != "local" {
        return []
    }
    keys = item.args[0].target
    end = selection.yes[len(selection.yes) - 1]
    if end.op != "set" or not cache_builtin(file, end.value, "append") or not cache_named(end.value.args[0], end.target) or not cache_named(end.value.args[1], row) {
        return []
    }
    tracked = [keys, query.target, bound.target, index]
    var i = 0
    while i < len(tracked) {
        if cache_mutates(selection.yes, tracked[i], 0) {
            return []
        }
        set i = i + 1
    }
    set i = 0
    while i + 1 < len(selection.yes) {
        if cache_mutates([selection.yes[i]], end.target, 0) {
            return []
        }
        set i = i + 1
    }
    return [CacheFilter(loop, keys, query.target, end.target, index, bound.target)]
}

fn cache_mutates(lines: List<IrStatement>, target: Int, after: Int) -> Bool {
    var i = 0
    while i < len(lines) {
        line = lines[i]
        if line.op == "set" and line.target == target and line.start >= after {
            return true
        }
        if cache_mutates(line.yes, target, after) or cache_mutates(line.no, target, after) {
            return true
        }
        set i = i + 1
    }
    return false
}

fn native_filter_roles(program: Program, callee: Definition) -> List<Int> {
    if callee.body == callee.end or callee.result != "List<Int>" and callee.result != "Int" {
        return []
    }
    sparse = len(callee.fields) == 3
    if not sparse and len(callee.fields) != 2 {
        return []
    }
    var keys = -1
    var query = -1
    var rows = -1
    var i = 0
    while i < len(callee.fields) {
        kind = callee.fields[i].kind
        if kind == "List<Text>" {
            set keys = i
        } else if kind == "Text" {
            set query = i
        } else if kind == "List<Int>" {
            set rows = i
        }
        set i = i + 1
    }
    if keys < 0 or query < 0 or sparse and rows < 0 or not ir_body_fits(program.file, callee) {
        return []
    }
    lines = backend_body(program, callee).lines
    if len(lines) != 1 and len(lines) != 4 or lines[len(lines) - 1].op != "return" {
        return []
    }
    var output = lines[len(lines) - 1].value
    if callee.result == "Int" {
        if not cache_builtin(program.file, output, "len") {
            return []
        }
        set output = output.args[0]
    }
    key_slot = callee.fields[keys].position
    query_slot = callee.fields[query].position
    if len(lines) == 1 {
        if not sparse and cache_builtin(program.file, output, "text_filter") and cache_named(output.args[0], key_slot) and cache_named(output.args[1], query_slot) {
            return [keys, query]
        }
        return []
    }
    matches = cache_rows(program, lines[2], sparse)
    if len(matches) != 1 {
        return []
    }
    filter = matches[0]
    body = filter.loop.yes
    if filter.keys != key_slot or filter.query != query_slot or len(body[len(body) - 2].yes) != 1 or not cache_named(output, filter.hits) {
        return []
    }
    if not sparse and filter.bound != key_slot or sparse and filter.bound != callee.fields[rows].position {
        return []
    }
    set i = 0
    while i < 2 {
        line = lines[i]
        if line.op != "var" {
            return []
        }
        if line.target == filter.counter {
            if not cache_integer(line.value, 0) {
                return []
            }
        } else if line.target != filter.hits or line.value.op != "list" or len(line.value.args) != 0 {
            return []
        }
        set i = i + 1
    }
    if sparse {
        return [keys, query, rows]
    }
    return [keys, query]
}

fn native_filter_call(program: Program, term: IrTerm) -> List<Int> {
    if cache_builtin(program.file, term, "text_filter") {
        return [0, 1]
    }
    if term.op == "call" and term.kind == "List<Int>" {
        return native_filter_roles(program, program.definitions[native_lookup(program, word(program.file, term.start))])
    }
    return []
}

fn ir_filter_call(scope: IrContext, code: List<IrAction>, producer: IrTerm, roles: List<Int>, count: Bool) -> IrResult {
    var ops = code
    var arguments_in_order: List<Int> = []
    var temporaries: List<Int> = []
    var i = 0
    while i < len(roles) {
        actual = producer.args[i]
        var item = ir_lower(scope, ops, actual)
        if item.slot < 0 {
            if not ir_fresh_reference(actual) {
                return ir_stop()
            }
            set item = ir_owned(scope, ops, actual)
            if item.slot < 0 {
                return ir_stop()
            }
            set temporaries = append(temporaries, item.slot)
        }
        set ops = item.code
        set arguments_in_order = append(arguments_in_order, item.slot)
        set i = i + 1
    }
    var args = [arguments_in_order[roles[0]], arguments_in_order[roles[1]]]
    var kernel = "_gi_borrow_filter"
    if count {
        set kernel = "_gi_borrow_filter_count"
        if len(roles) == 3 {
            set args = append(args, arguments_in_order[roles[2]])
        } else {
            none = ir_const(ops, 0)
            set ops = none.code
            set args = append(args, none.slot)
        }
    }
    return ir_call_with_cleanup(ops, kernel, args, 0, temporaries)
}

fn native_filter(program: Program, d: Definition) -> Text {
    count = d.result == "Int"
    roles = native_filter_roles(program, d)
    if len(roles) == 0 {
        return ""
    }
    var kernel = "_gi_borrow_filter"
    var setup = native_reorder(roles)
    if count {
        set kernel = "_gi_borrow_filter_count"
        if len(roles) == 2 {
            set setup = setup + "mov x2, #0\n"
        }
    } else if len(roles) == 3 {
        set kernel = "_gi_borrow_filter_rows"
    }
    return setup + "b " + kernel + "\n"
}

fn cache_guard(statements: List<IrStatement>, loop: IrStatement, extra: Int) -> List<IrTerm> {
    if extra != 1 or statements[0].op != "if" or len(statements[0].no) > 0 {
        return []
    }
    var test = statements[0].value
    while test.op == "and" {
        set test = test.args[0]
    }
    rank = precedence(test.op)
    if rank != 3 and rank != 4 {
        return []
    }
    left = test.args[0]
    if left.op != "local" or left.target >= loop.start or cache_mutates(loop.yes, left.target, 0) or test.args[1].op != "int" {
        return []
    }
    return [test]
}

fn native_filter_loop(program: Program, d: Definition, locals: List<Binding>, start: Int, stock: Text) -> Text {
    file = program.file
    if word(file, start + 2) != "<" or word(file, start + 3) != "len" {
        return stock
    }
    sparse = word(file, start + 8) != "if"
    if sparse and (word(file, start + 9) != "=" or word(file, start + 11) != "[") {
        return stock
    }
    loop = ir_control(IrScope(program, d.result, locals, []), start).lines[0]
    filters = cache_rows(program, loop, sparse)
    if len(filters) != 1 {
        return stock
    }
    filter = filters[0]
    keys = slot_of(locals, word(file, filter.keys))
    query = slot_of(locals, word(file, filter.query))
    hits = slot_of(locals, word(file, filter.hits))
    counter = slot_of(locals, word(file, filter.counter))
    bound = slot_of(locals, word(file, filter.bound))
    if keys < 0 or query < 0 or hits < 0 or counter < 0 or bound < 0 or locals[keys].width != 0 or locals[bound].width != 0 {
        return stock
    }
    fallback = "Lloop" + text(start) + "\n"
    var code = ""
    selection = loop.yes[len(loop.yes) - 2].yes
    if len(selection) > 1 {
        guards = cache_guard(selection, loop, len(selection) - 1)
        if len(guards) == 0 or guards[0].args[1].number > 4095 {
            return stock
        }
        guard = guards[0]
        slot = slot_of(locals, word(file, guard.args[0].target))
        if slot < 0 {
            return stock
        }
        set code = access("ldr", slot) + "cmp x0, #" + text(guard.args[1].number) + "\nb." + condition_code(guard.op) + " " + fallback
    }
    set code = code + access("ldr", counter) + "cbnz x0, " + fallback
    set code = code + access("ldr", hits) + "ldr x8, [x0, #16]\ncbnz x8, " + fallback
    var kernel = "_gi_borrow_filter"
    if sparse {
        set kernel = "_gi_borrow_filter_rows"
        set code = code + access("ldr", bound) + "mov x2, x0\n"
    } else if keys != bound {
        set code = code + access("ldr", keys) + "ldr x8, [x0, #16]\n" + access("ldr", bound) + "ldr x9, [x0, #16]\ncmp x8, x9\nb.ne " + fallback
    }
    set code = code + access("ldr", query) + "mov x1, x0\n" + access("ldr", keys) + "bl " + kernel + "\n"
    set code = code + "mov x1, x0\n" + access("ldr", hits) + "mov x2, x0\nmov x0, x1\n" + access("str", hits) + "mov x0, x2\nbl _gi_drop\n"
    set code = code + access("ldr", bound) + "ldr x0, [x0, #16]\n" + access("str", counter)
    return code + "b Lend" + text(start) + "\n" + stock
}
