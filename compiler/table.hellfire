record TableUse {
    token: Text,
    owner: Int,
    lookup: List<LookupMethod>
}

record RankSeries {
    first: Int,
    last: Int,
    stride: Int,
    run: Int,
    count: Int
}

record SearchTable {
    token: Text,
    methods: List<Int>,
    series: List<RankSeries>,
    data: List<Int>
}

fn native_table_argument(program: Program, term: IrTerm, parent: IrTerm, owner: Int, initial: List<TableUse>) -> List<TableUse> {
    token = native_table_token(program, term)
    if byte_count(token) >= 160 {
        if cache_builtin(program.file, parent, "byte_count") or cache_builtin(program.file, parent, "byte_at") and parent.args[1].op == "int" and parent.args[1].number >= 0 and native_static_byte(token, parent.args[1].number) >= 0 {
            return initial
        }
        if owner >= 0 and cache_builtin(program.file, parent, "byte_at") {
            return append(initial, TableUse(token, owner, []))
        }
        if parent.op == "call" and len(parent.args) == 2 and parent.kind == "Int" {
            id = native_lookup(program, word(program.file, parent.start))
            methods = native_sorted_lookup(program, program.definitions[id])
            if len(methods) == 1 {
                return append(initial, TableUse(token, owner, methods))
            }
        }
        return append(initial, TableUse(token, -1, []))
    }
    var caller = owner
    if term.op == "and" or term.op == "or" {
        set caller = -1
    }
    var uses = initial
    var i = 0
    while i < len(term.args) {
        set uses = native_table_argument(program, term.args[i], term, caller, uses)
        set i = i + 1
    }
    return uses
}

fn native_table_reads(program: Program, lines: List<IrStatement>, owner: Int, initial: List<TableUse>) -> List<TableUse> {
    var uses = initial
    var exact = -1
    var caller = owner
    var i = 0
    while i < len(lines) {
        line = lines[i]
        use = native_rank_use(program, lines, i)
        if len(use) > 0 {
            set exact = use[0].branch
        }
        if line.op == "if" or line.op == "while" {
            set caller = -1
        }
        if i != exact and not (line.op == "bind" and native_table_site(program, line.value) > 0) {
            set uses = native_table_argument(program, line.value, line.value, caller, uses)
        }
        set uses = native_table_reads(program, line.yes, -1, uses)
        set uses = native_table_reads(program, line.no, -1, uses)
        set i = i + 1
    }
    return uses
}

fn native_table_uses(program: Program, selected: List<Int>, portable: Bool) -> List<TableUse> {
    file = program.file
    var uses: List<TableUse> = []
    var i = 0
    while i < len(program.definitions) {
        d = program.definitions[i]
        provider = native_literal_provider(file, d)
        if d.end > d.body and (len(selected) == 0 or selected[i] == 2 or selected[i] == 1 and not provider) {
            var j = d.body + 1
            while j + 1 < d.end {
                var spelling = file.tokens[j]
                if spelling == "(" and word(file, j + 1) == ")" {
                    id = native_lookup(program, word(file, j - 1))
                    if id >= 0 {
                        callee = program.definitions[id]
                        if native_literal_provider(file, callee) {
                            set spelling = word(file, callee.body + 2)
                        }
                    }
                }
                if byte_count(spelling) >= 160 and byte_at(spelling, 0) == 34 {
                    if ir_body_fits(file, d) {
                        parsed = backend_body(program, d)
                        if parsed.after == d.end and (portable or ir_function(program, d, 0, "", parsed).slot >= 0) {
                            set uses = native_table_reads(program, parsed.lines, i, uses)
                            set j = d.end
                        }
                    }
                    if j < d.end {
                        set uses = append(uses, TableUse(spelling, -1, []))
                    }
                }
                set j = j + 1
            }
        }
        set i = i + 1
    }
    return uses
}

fn native_shared_read(program: Program, uses: List<TableUse>, owner: Int, site: TableUse) -> Bool {
    if owner == site.owner {
        return true
    }
    calls = native_callees(program, [owner], true)
    var i = 0
    while i < len(uses) {
        use = uses[i]
        if use.owner >= 0 and use.token == site.token and len(use.lookup) == 1 and native_same_lookup(use.lookup[0], site.lookup[0]) {
            var j = 0
            while j < len(calls) {
                if calls[j] == use.owner {
                    return true
                }
                set j = j + 1
            }
        }
        set i = i + 1
    }
    return false
}

fn native_search_tables(program: Program, uses: List<TableUse>) -> List<SearchTable> {
    var tables: List<SearchTable> = []
    var i = 0
    while i < len(uses) {
        site = uses[i]
        if len(site.lookup) == 1 {
            var raw = false
            var first = true
            var bytes = 0
            var searches = 0
            var methods: List<Int> = []
            var j = 0
            while j < len(uses) and first {
                other = uses[j]
                if other.token == site.token {
                    if len(other.lookup) == 1 and native_same_lookup(other.lookup[0], site.lookup[0]) {
                        if not has_id(methods, other.lookup[0].start) {
                            set methods = append(methods, other.lookup[0].start)
                        }
                        set searches = searches + 1
                        set first = j >= i
                    } else if len(other.lookup) == 0 and other.owner >= 0 and native_shared_read(program, uses, other.owner, site) {
                        set bytes = bytes + 1
                    } else {
                        set raw = true
                    }
                }
                set j = j + 1
            }
            if first {
                plan = native_table_plan(program, methods, site.lookup[0], site.token, raw or bytes > searches, bytes > 0)
                if len(plan) > 0 {
                    set tables = append(tables, plan[0])
                }
            }
        }
        set i = i + 1
    }
    return tables
}

fn native_search_index(program: Program, method: Int, token: Text) -> Int {
    if byte_count(token) >= 160 {
        var i = 0
        while i < len(program.tables) {
            table = program.tables[i]
            if table.token == token and (has_id(table.methods, method) or method < 0 and len(table.data) > 0 and table.data[6] != 0) {
                return i
            }
            set i = i + 1
        }
    }
    return -1
}

fn ir_rank_series(code: List<IrAction>, series: RankSeries, key: Int, exact: Bool) -> IrResult {
    first = ir_const(code, series.first)
    zero = ir_const(first.code, 0)
    count = ir_const(zero.code, series.count)
    if series.first == series.last {
        var test = ">="
        if exact {
            set test = "=="
        }
        return ir_add(count.code, IrAction("select", [key, first.slot, count.slot, zero.slot], 0, test, 0, series.count, true))
    }
    last = ir_const(count.code, series.last)
    stride = ir_const(last.code, series.stride)
    run = ir_const(stride.code, series.run)
    one = ir_const(run.code, 1)
    floor = ir_add(one.code, IrAction("select", [key, first.slot, key, first.slot], 0, ">=", series.first, 9223372036854775807, true))
    cap = ir_add(floor.code, IrAction("select", [floor.slot, last.slot, floor.slot, last.slot], 0, "<=", series.first, series.last, true))
    delta = ir_binary(cap.code, "-", cap.slot, first.slot)
    group = ir_binary(delta.code, "/", delta.slot, stride.slot)
    ordinal = ir_binary(group.code, "+", group.slot, one.slot)
    var rank = ir_binary(ordinal.code, "*", ordinal.slot, run.slot)
    if series.count % series.run != 0 {
        set rank = ir_add(rank.code, IrAction("select", [rank.slot, count.slot, rank.slot, count.slot], 0, "<=", 0, series.count, true))
    }
    if exact {
        var value = IrResult(rank.code, cap.slot)
        if series.stride != 1 {
            product = ir_binary(rank.code, "*", group.slot, stride.slot)
            set value = ir_binary(product.code, "+", first.slot, product.slot)
        }
        return ir_add(value.code, IrAction("select", [key, value.slot, rank.slot, zero.slot], 0, "==", 0, series.count, true))
    }
    return ir_add(rank.code, IrAction("select", [key, first.slot, rank.slot, zero.slot], 0, ">=", 0, series.count, true))
}

fn ir_rank_call(code: List<IrAction>, table: SearchTable, key: Int, exact: Bool, site: Int) -> IrResult {
    if len(table.series) > 0 {
        return ir_rank_series(code, table.series[0], key, exact)
    }
    data = table.data
    base = ir_add(code, ir_unknown("directory", [], site, native_table_bytes(data, site), true))
    mode = ir_bool(base.code, exact)
    return ir_add(mode.code, IrAction("call", [base.slot, key, mode.slot], 0, "_" + native_rank_helper(data), 0, 32767, false))
}

fn ir_rank_member(scope: IrContext, code: List<IrAction>, match: RankMatch, site: Int) -> IrResult {
    key = ir_slot(scope, match.use.query)
    if key < 0 {
        return ir_stop()
    }
    if len(match.digits) > 0 {
        base = ir_lower(scope, code, match.use.table)
        if base.slot < 0 {
            return ir_stop()
        }
        digits = match.digits
        radix = ir_const(base.code, digits[0])
        bias = ir_const(radix.code, digits[3])
        limit = 9223372036854775807 / digits[2]
        found = ir_add(bias.code, IrAction("call", [base.slot, key, radix.slot, bias.slot], 0, "_gi_digit_exact" + text(digits[2]), 0, limit, false))
        return ir_add(found.code, IrAction("-", [found.slot], 1, "", -1, limit - 1, true))
    }
    result = ir_rank_call(code, scope.program.tables[match.index], key, true, site)
    return ir_add(result.code, IrAction("-", [result.slot], 1, "", -1, 32766, true))
}

fn ir_indexed_lookup(program: Program, d: Definition, term: IrTerm, code: List<IrAction>, args: List<Int>) -> IrResult {
    if len(args) != 2 or d.result != "Int" {
        return ir_stop()
    }
    var table = 0
    if code[args[0]].op != "literal" {
        set table = 1
    }
    if code[args[table]].op != "literal" {
        return ir_stop()
    }
    index = native_search_index(program, d.start, code[args[table]].mark)
    if index < 0 {
        return ir_stop()
    }
    return ir_rank_call(code, program.tables[index], args[1 - table], false, term.start)
}
