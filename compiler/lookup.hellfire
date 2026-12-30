record LookupMethod {
    start: Int,
    decoder: Definition,
    width: Int
}

fn native_bound_pair(term: IrTerm, op: Text, a: Int, b: Int) -> Bool {
    return term.op == op and cache_named(term.args[0], a) and cache_named(term.args[1], b)
}

fn native_half(term: IrTerm, op: Text, a: Int, b: Int) -> Bool {
    return term.op == "/" and cache_integer(term.args[1], 2) and native_bound_pair(term.args[0], op, a, b)
}

fn native_sorted_lookup(program: Program, d: Definition) -> List<LookupMethod> {
    file = program.file
    role = digit_table_slot(d)
    if role < 0 or d.end - d.body > 128 or word(file, d.body + 1) != "var" {
        return []
    }
    lines = backend_body(program, d).lines
    if len(lines) != 4 or lines[1].op != "var" or lines[2].op != "while" or len(lines[2].yes) != 2 or lines[3].op != "return" {
        return []
    }
    low = lines[0].target
    high = lines[1].target
    limit = lines[1].value
    if not cache_integer(lines[0].value, 0) or limit.op != "/" or limit.args[1].op != "int" or cache_integer(limit.args[1], 0) {
        return []
    }
    table = d.fields[role].position
    if not cache_builtin(file, limit.args[0], "byte_count") or not cache_named(limit.args[0].args[0], table) or not cache_named(lines[3].value, low) {
        return []
    }
    if not native_bound_pair(lines[2].value, "<", low, high) {
        return []
    }
    mid = lines[2].yes[0]
    branch = lines[2].yes[1]
    if not native_half(mid.value, "+", low, high) and not (mid.value.op == "+" and cache_named(mid.value.args[0], low) and native_half(mid.value.args[1], "-", high, low)) {
        return []
    }
    if mid.op != "bind" or branch.op != "if" or len(branch.yes) != 1 or len(branch.no) != 1 {
        return []
    }
    test = branch.value
    var upper = branch.no[0]
    var lower = branch.yes[0]
    if test.op == ">" or test.op == "<" {
        set upper = branch.yes[0]
        set lower = branch.no[0]
    } else if test.op != "<=" and test.op != ">=" {
        return []
    }
    if lower.target != low or not native_incremented(lower, mid.target) or upper.op != "set" or upper.target != high or not cache_named(upper.value, mid.target) {
        return []
    }
    var side = 0
    if test.op == ">=" or test.op == "<" {
        set side = 1
    }
    call = test.args[side]
    if not cache_named(test.args[1 - side], d.fields[1 - role].position) or call.op != "call" or len(call.args) != 2 {
        return []
    }
    if not native_bound_pair(call, "call", table, mid.target) and not native_bound_pair(call, "call", mid.target, table) {
        return []
    }
    decoder = program.definitions[native_lookup(program, word(file, call.start))]
    return [LookupMethod(d.start, decoder, limit.args[1].number)]
}

fn native_same_lookup(a: LookupMethod, b: LookupMethod) -> Bool {
    return a.decoder.start == b.decoder.start and a.width == b.width
}

fn lookup_eval(file: File, term: IrTerm, data: List<Int>, decoder: Definition, lines: List<IrStatement>, values: List<Int>) -> Int {
    unknown = -9223372036854775807 - 1
    if term.kind != "Int" {
        return unknown
    }
    if term.op == "int" {
        return term.number
    }
    if term.op == "local" {
        if term.target < decoder.body {
            return values[0]
        }
        var i = 1
        while i < len(values) {
            if lines[i - 1].target == term.target {
                return values[i]
            }
            set i = i + 1
        }
    } else if cache_builtin(file, term, "byte_at") and term.args[0].op == "local" and term.args[0].target < decoder.body {
        index = lookup_eval(file, term.args[1], data, decoder, lines, values)
        if index >= 0 and index < len(data) {
            return data[index]
        }
    } else if term.op == "neg" {
        value = lookup_eval(file, term.args[0], data, decoder, lines, values)
        if value != unknown {
            return -value
        }
    } else if precedence(term.op) >= 5 and len(term.args) == 2 {
        left = lookup_eval(file, term.args[0], data, decoder, lines, values)
        right = lookup_eval(file, term.args[1], data, decoder, lines, values)
        if left != unknown and right != unknown and integer_defined(term.op, left, right) {
            return integer_result(term.op, left, right)
        }
    }
    return unknown
}

fn native_static_byte(token: Text, index: Int) -> Int {
    var count = 0
    var i = 1
    while i + 1 < byte_count(token) {
        var value = byte_at(token, i)
        if value == 92 {
            set i = i + 1
            set value = escaped(byte_at(token, i))
        }
        if count == index {
            return value
        }
        set count = count + 1
        set i = i + 1
    }
    if index < 0 {
        return count
    }
    return -1
}

fn native_lookup_bytes(literal: Text) -> List<Int> {
    if byte_count(literal) < 2 or byte_count(literal) > 262142 or byte_at(literal, 0) != 34 {
        return []
    }
    var data: List<Int> = []
    var i = 1
    while i + 1 < byte_count(literal) {
        var byte = byte_at(literal, i)
        if byte == 92 {
            set i = i + 1
            set byte = escaped(byte_at(literal, i))
        }
        set data = append(data, byte)
        set i = i + 1
    }
    return data
}

fn native_lookup_values(program: Program, method: LookupMethod, data: List<Int>) -> List<Int> {
    decoder = method.decoder
    if decoder.body == decoder.end or decoder.end - decoder.body > 128 {
        return []
    }
    count = len(data) / method.width
    if count < 4 or count > 4095 {
        return []
    }
    lines = backend_body(program, decoder).lines
    if len(lines) == 0 or lines[len(lines) - 1].op != "return" {
        return []
    }
    var keys: List<Int> = []
    while len(keys) < count {
        var values = [len(keys)]
        var i = 0
        while i < len(lines) {
            if i + 1 < len(lines) and lines[i].op != "bind" {
                return []
            }
            value = lookup_eval(program.file, lines[i].value, data, decoder, lines, values)
            if value == -9223372036854775807 - 1 {
                return []
            }
            set values = append(values, value)
            set i = i + 1
        }
        key = values[len(lines)]
        if key < 0 or len(keys) > 0 and key < keys[len(keys) - 1] {
            return []
        }
        set keys = append(keys, key)
    }
    return keys
}

fn native_literal_provider(file: File, d: Definition) -> Bool {
    return d.end == d.body + 4 and len(d.fields) == 0 and word(file, d.body + 1) == "return" and byte_at(word(file, d.body + 2), 0) == 34
}

fn native_table_site(program: Program, table: IrTerm) -> Int {
    file = program.file
    if table.op == "text" {
        return table.start
    }
    if table.op == "local" and table.kind == "Text" {
        return table.number
    }
    if table.op == "call" and len(table.args) == 0 and table.kind == "Text" {
        d = program.definitions[native_lookup(program, word(file, table.start))]
        if native_literal_provider(file, d) {
            return d.body + 2
        }
    }
    return 0
}

fn native_table_token(program: Program, table: IrTerm) -> Text {
    site = native_table_site(program, table)
    if site > 0 {
        return word(program.file, site)
    }
    return ""
}

fn native_reads(term: IrTerm, target: Int) -> Bool {
    return ir_reads_field(term, target, -1)
}

fn native_uses_after(lines: List<IrStatement>, start: Int, target: Int) -> Bool {
    return ir_uses_field(lines, start, len(lines), target, -1, false)
}

record RankUse {
    branch: Int,
    query: Int,
    table: IrTerm,
    token: Text,
    lookup: LookupMethod
}

record RankMatch {
    use: RankUse,
    index: Int,
    digits: List<Int>
}

fn native_rank_use(program: Program, lines: List<IrStatement>, start: Int) -> List<RankUse> {
    line = lines[start]
    diff = line.value
    if line.op != "bind" or diff.op != "-" or not cache_integer(diff.args[1], 1) {
        return []
    }
    call = diff.args[0]
    if call.op != "call" or len(call.args) != 2 or call.kind != "Int" {
        return []
    }
    var table = 0
    if call.args[0].kind != "Text" {
        set table = 1
    }
    if call.args[table].kind != "Text" or call.args[1 - table].op != "local" {
        return []
    }
    key = call.args[1 - table].target
    position = line.target
    var i = start + 1
    while i < len(lines) and (lines[i].op == "bind" or lines[i].op == "var") {
        if native_reads(lines[i].value, position) {
            return []
        }
        set i = i + 1
    }
    if i == len(lines) or lines[i].op != "if" or lines[i].value.op != "and" {
        return []
    }
    guard = lines[i].value.args[0]
    test = lines[i].value.args[1]
    if not (guard.op == ">=" and cache_named(guard.args[0], position) and cache_integer(guard.args[1], 0) or guard.op == "<=" and cache_integer(guard.args[0], 0) and cache_named(guard.args[1], position)) {
        return []
    }
    if test.op != "==" {
        return []
    }
    var side = 0
    if cache_named(test.args[0], key) {
        set side = 1
    } else if not cache_named(test.args[1], key) {
        return []
    }
    decode = test.args[side]
    if decode.op != "call" or len(decode.args) != 2 {
        return []
    }
    var data_slot = 0
    if decode.args[0].kind != "Text" {
        set data_slot = 1
    }
    if not cache_named(decode.args[1 - data_slot], position) {
        return []
    }
    if native_uses_after(lines[i].no, 0, position) or native_uses_after(lines, i + 1, position) {
        return []
    }
    token = native_table_token(program, call.args[table])
    if token == "" {
        if call.args[table].op != "local" or not cache_named(decode.args[data_slot], call.args[table].target) {
            return []
        }
    } else if native_table_token(program, decode.args[data_slot]) != token {
        return []
    }
    file = program.file
    method = program.definitions[native_lookup(program, word(file, call.start))]
    methods = native_sorted_lookup(program, method)
    if len(methods) != 1 or methods[0].decoder.name != word(file, decode.start) {
        return []
    }
    return [RankUse(i, key, call.args[table], token, methods[0])]
}

fn native_rank_at(program: Program, lines: List<IrStatement>, start: Int) -> List<RankMatch> {
    uses = native_rank_use(program, lines, start)
    if len(uses) != 1 {
        return []
    }
    use = uses[0]
    index = native_search_index(program, use.lookup.start, use.token)
    if index >= 0 {
        return [RankMatch(use, index, [])]
    }
    digits = native_digit_parameters(program, use.lookup.decoder, use.lookup.width)
    if len(digits) == 0 {
        return []
    }
    return [RankMatch(use, -1, digits)]
}
