record PortValue {
    code: Text,
    value: Text,
    owned: Bool,
    stable: Bool,
    moved: Bool
}

fn port_var(site: Int) -> Text {
    return "v" + text(site)
}

fn port_indent(body: Text) -> Text {
    var out = ""
    var i = 0
    var first = 0
    while i < byte_count(body) {
        if byte_at(body, i) == 10 {
            set out = out + "    " + slice(body, first, i + 1)
            set first = i + 1
        }
        set i = i + 1
    }
    return out
}

fn port_take(item: PortValue, kind: Text) -> Text {
    if scalar(kind) or item.owned {
        return item.value
    }
    return "gi_retain(" + item.value + ")"
}

fn port_constant(bytes: Text, site: Int) -> Text {
    n = byte_count(bytes)
    label = "s" + text(site)
    var code = "static const struct { GiHeader h; unsigned char data[" + text(n) + "]; } " + label + " GI_UNUSED = {\n"
    set code = code + "    {-1, GI_TEXT, " + text(n) + ", " + text(n) + "}, {"
    var i = 0
    while i < n {
        if i % 24 == 0 {
            set code = code + "\n        "
        }
        set code = code + text(byte_at(bytes, i)) + ","
        set i = i + 1
    }
    return code + "}\n};\n"
}

fn port_field(program: Program, kind: Text, base: Text, slot: Int) -> Text {
    if program.definitions[native_lookup(program, kind)].compact {
        return "gi_words(" + base + ")[" + text(slot) + "]"
    }
    return "gi_fields(" + base + ")[" + text(slot) + "].value"
}

fn port_rebuild(term: IrTerm, move: Int) -> Bool {
    var i = 0
    while i < len(term.args) {
        if ir_local_field(term.args[i], move, i) {
            return false
        }
        set i = i + 1
    }
    return true
}

fn port_construct(scope: PortScope, parent: IrTerm, move: Int, member: Int, builder: Int, taken: List<Int>) -> PortValue {
    var term = parent
    if member >= 0 {
        if parent.op == "call" {
            set term = parent.args[1]
        } else {
            set term = parent.args[member]
        }
    }
    record_value = term.op == "record"
    moving = record_value and move >= 0
    name = "t" + text(term.start)
    var kind = "GI_RECORD"
    var group = ""
    if record_value {
        d = scope.program.definitions[native_lookup(scope.program, term.kind)]
        if d.compact {
            mask = native_record_mask(d.fields)
            set group = "GI_PACKED(" + text(mask) + ")"
            set kind = group
            if mask == 0 {
                set group = "GI_SCALAR_GROUP"
                set kind = "GI_INTS"
            }
        } else if builder >= 0 {
            set group = "GI_TAGGED(" + text(native_record_mask(d.fields)) + ")"
        }
    } else {
        set kind = "GI_REFS"
        if scalar(element(term.kind)) {
            set kind = "GI_INTS"
        }
    }
    rebuild = moving and kind != "GI_RECORD" and member < 0 and port_rebuild(term, move)
    var setup = ""
    var stores = ""
    var i = 0
    while i < len(term.args) {
        arg = term.args[i]
        unchanged = moving and member < 0 and ir_local_field(arg, move, i)
        if not unchanged {
            item = port_value(scope, arg, -1)
            set setup = setup + item.code
            var value = port_take(item, arg.kind)
            if has_id(taken, arg.start) {
                set value = item.value
            }
            reference = moving and not scalar(arg.kind)
            if reference and not item.owned {
                slot = "a" + text(arg.start)
                set setup = setup + "GiWord " + slot + " = " + value + ";\n"
                set value = slot
            }
            if kind != "GI_RECORD" {
                field = "gi_words(" + name + ")[" + text(i) + "]"
                if reference and not rebuild {
                    set stores = stores + "gi_drop(" + field + ");\n"
                }
                set stores = stores + field + " = " + value + ";\n"
            } else if not moving {
                field = "gi_fields(" + name + ")[" + text(i) + "]"
                set stores = stores + field + " = (GiField){" + value + ", " + pointer_flag(arg.kind) + "};\n"
            } else if reference {
                set stores = stores + "gi_replace(" + name + ", " + text(i) + ", " + value + ", 1);\n"
            } else {
                set stores = stores + "gi_fields(" + name + ")[" + text(i) + "].value = " + value + ";\n"
            }
        }
        set i = i + 1
    }
    var alloc = "gi_sequence(" + kind + ", " + text(len(term.args)) + ")"
    var result = name
    if builder >= 0 {
        set alloc = "gi_group(" + port_var(builder) + ", " + text(len(term.args)) + ", " + group + ")"
    } else if moving {
        set alloc = port_var(move)
        if rebuild {
            set alloc = "gi_overwrite(" + alloc + ")"
        } else if stores != "" {
            set alloc = "gi_edit_record(" + alloc + ")"
            if member >= 0 {
                set result = "o" + text(term.start)
                set setup = setup + "GiWord " + result + " = " + alloc + ";\n"
                set alloc = "gi_edit_member(&" + port_field(scope.program, parent.kind, result, member) + ")"
            }
        }
    }
    return PortValue(setup + "GiWord " + name + " = " + alloc + ";\n" + stores, result, true, false, moving)
}

fn port_stack_record(scope: PortScope, term: IrTerm) -> PortValue {
    name = "row" + text(term.start)
    width = text(len(term.args))
    var code = ""
    var fields: List<Text> = []
    var i = 0
    while i < len(term.args) {
        item = port_value(scope, term.args[i], -1)
        set code = code + item.code
        set fields = append(fields, item.value)
        set i = i + 1
    }
    layout = "struct { GiHeader header; GiWord fields[" + width + "]; } " + name
    contents = "{{-1, GI_INTS, " + width + ", " + width + "}, {" + text_join(fields, ", ") + "}}"
    return PortValue(code + layout + " = " + contents + ";\n", "gi_word(&" + name + ")", false, true, false)
}

fn port_argument(scope: PortScope, parent: IrTerm, index: Int, move: Int, local: Bool, take: Bool) -> PortValue {
    arg = parent.args[index]
    if take {
        value = "gi_take_member(" + port_var(arg.args[0].target) + ", " + text(arg.number) + ")"
        return PortValue("", value, true, false, false)
    }
    if local {
        return port_stack_record(scope, arg)
    }
    if index == 1 and move >= 0 and arg.op == "record" and len(arg.args) > 0 and len(arg.args) <= 63 {
        if cache_builtin(scope.program.file, parent, "append") and cache_named(parent.args[0], move) {
            return port_construct(scope, arg, -1, -1, move, [])
        }
    }
    return port_value(scope, arg, -1)
}

fn port_shifted_mod(term: IrTerm) -> Bool {
    if term.op != "%" or term.args[1].op != "local" or term.args[0].op != "+" {
        return false
    }
    sum = term.args[0]
    n = term.args[1].target
    return sum.args[0].op == "%" and cache_named(sum.args[0].args[1], n) and cache_named(sum.args[1], n)
}

fn port_aliases_move(arg: IrTerm, move: Int) -> Bool {
    var root = arg
    while root.op == "field" or root.op == "index" {
        set root = root.args[0]
    }
    return cache_named(root, move)
}

fn port_op(program: Program, term: IrTerm, args: List<Text>, consume: Bool) -> Text {
    file = program.file
    op = term.op
    name = word(file, term.start)
    if op == "fill" {
        return "gi_fill(" + args[0] + ", " + args[1] + ")"
    }
    if op == "call" {
        var prefix = "g_"
        if consume {
            set prefix = "go_"
        }
        return prefix + name + "(" + text_join(args, ", ") + ")"
    }
    first = args[0]
    if op == "builtin" {
        var fn_name = name
        var extra = ""
        if name == "len" and list_type(term.args[0].kind) {
            set fn_name = "byte_count"
        } else if name == "put" and scalar(term.args[2].kind) {
            set fn_name = "put_scalar"
        } else if name == "append" or name == "put" {
            set extra = ", " + pointer_flag(term.args[len(args) - 1].kind)
        } else if name == "text" {
            set fn_name = "text_int"
            if term.args[0].kind == "Bool" {
                set fn_name = "text_bool"
            }
        } else if name == "text_find" {
            set fn_name = "text_find_from"
            set extra = ", 0"
        }
        return "gi_" + fn_name + "(" + text_join(args, ", ") + extra + ")"
    }
    if op == "neg" {
        return "gi_sub(0, " + first + ")"
    }
    if op == "not" {
        return "!" + first
    }
    if op == "field" {
        return port_field(program, term.args[0].kind, first, term.number)
    }
    second = args[1]
    pair = "(" + first + ", " + second + ")"
    if op == "probe" {
        return "(uint64_t)" + second + " < (uint64_t)gi_byte_count(" + first + ") ? gi_at" + pair + " : 0"
    }
    if op == "index" {
        return "gi_at" + pair
    }
    if op == "+" {
        return "gi_add" + pair
    }
    if op == "-" {
        return "gi_sub" + pair
    }
    if op == "*" {
        return "gi_mul" + pair
    }
    if op == "/" {
        return "gi_div" + pair
    }
    if op == "%" {
        return "gi_mod" + pair
    }
    if term.args[0].op == "local" and cache_named(term.args[1], term.args[0].target) {
        if fold_compare(op, 0, 0) {
            return "1"
        }
        return "0"
    }
    if not scalar(term.args[0].kind) {
        var equal = "gi_equal"
        if term.args[0].kind == "Text" {
            set equal = "gi_text_equal"
        }
        if op == "!=" {
            return "!" + equal + pair
        }
        return equal + pair
    }
    return first + " " + op + " " + second
}

fn port_rank(program: Program, index: Int, key: Text, exact: Text) -> Text {
    table = program.tables[index]
    if len(table.series) > 0 {
        series = table.series[0]
        args = [key, text(series.first), text(series.last), text(series.stride), text(series.run), text(series.count), exact]
        return "gi_rank_series(" + text_join(args, ", ") + ")"
    }
    return native_rank_helper(table.data) + "(table" + text(index) + ", " + key + ", " + exact + ")"
}

fn port_indexed(program: Program, term: IrTerm) -> Int {
    if term.op != "call" or term.kind != "Int" or len(term.args) != 2 {
        return -1
    }
    file = program.file
    var table = 0
    if term.args[0].kind != "Text" {
        set table = 1
    }
    if term.args[table].kind != "Text" {
        return -1
    }
    token = native_table_token(program, term.args[table])
    if token == "" {
        return -1
    }
    return native_search_index(program, program.definitions[native_lookup(program, word(file, term.start))].start, token)
}

fn port_reader(program: Program, term: IrTerm, target: Int, prior: Int) -> Int {
    var reader = prior
    var i = 0
    while i < len(term.args) and reader >= -1 {
        arg = term.args[i]
        if cache_named(arg, target) {
            if term.op != "call" or term.kind != "Int" or len(term.args) != 2 {
                return -2
            }
            id = native_lookup(program, word(program.file, term.start))
            if reader >= 0 and reader != id or digit_table_slot(program.definitions[id]) != i {
                return -2
            }
            set reader = id
        } else {
            set reader = port_reader(program, arg, target, reader)
        }
        set i = i + 1
    }
    return reader
}

fn port_readers(program: Program, lines: List<IrStatement>, start: Int, target: Int, prior: Int) -> Int {
    var reader = prior
    var i = start
    while i < len(lines) and reader >= -1 {
        line = lines[i]
        if cache_named(line.value, target) {
            return -2
        }
        set reader = port_reader(program, line.value, target, reader)
        set reader = port_readers(program, line.yes, 0, target, reader)
        set reader = port_readers(program, line.no, 0, target, reader)
        set i = i + 1
    }
    return reader
}

fn port_digit_table(scope: PortScope, lines: List<IrStatement>, at: Int) -> NativeArray {
    line = lines[at]
    program = scope.program
    none = NativeArray([], 0, 0, 0)
    site = line.value.start
    token = word(program.file, site)
    if byte_count(token) < 160 or scope.literals[site] != site {
        return none
    }
    var i = site + 1
    while i < len(scope.literals) {
        if scope.literals[i] == site {
            return none
        }
        set i = i + 1
    }
    reader = port_readers(program, lines, at + 1, line.target, -1)
    if reader < 0 {
        return none
    }
    digits = native_digit_parameters(program, program.definitions[reader], 0)
    if len(digits) == 0 {
        return none
    }
    data = native_lookup_bytes(token)
    if len(data) < 160 or len(data) % digits[2] != 0 {
        return none
    }
    var values: List<Int> = []
    var high = 0
    var low = 9223372036854775807
    set i = 0
    while i < len(data) {
        end = i + digits[2]
        var value = 0
        while i < end {
            n = data[i] - digits[1]
            if n < 0 or n >= digits[0] {
                return none
            }
            set value = value * digits[0] + n
            set i = i + 1
        }
        set low = ir_min(low, value)
        set high = ir_max(high, value)
        set values = append(values, value)
    }
    var bytes = 1
    var limit = 256
    while high >= limit and bytes < 7 {
        set bytes = bytes + 1
        set limit = limit * 256
    }
    if high >= limit or len(values) * bytes + 128 > len(data) {
        return none
    }
    return NativeArray(values, low, high, bytes * 8)
}

fn port_array(scope: PortScope, base: IrTerm) -> NativeArray {
    if base.op == "local" {
        var i = len(scope.arrays)
        while i > 0 {
            set i = i - 1
            if scope.arrays[i].site == base.target {
                return scope.arrays[i].data
            }
        }
        return NativeArray([], 0, 0, 0)
    }
    return native_array(scope.program, scope.caller, base)
}

fn port_table(array: NativeArray, site: Int) -> Text {
    return "static const unsigned char compact" + text(site) + "[] GI_UNUSED = {" + native_octets(native_array_bytes(array), "\n    ") + "\n};\n"
}

fn port_array_access(scope: PortScope, term: IrTerm, array: NativeArray) -> PortValue {
    count = text(len(array.values))
    if term.op == "builtin" {
        return PortValue("", "INT64_C(" + count + ")", false, true, false)
    }
    var slot = 0
    if term.op == "call" and term.args[0].kind == "Int" {
        set slot = 1
    }
    var key = port_value(scope, term.args[1 - slot], -1)
    temp = "t" + text(term.start)
    if term.op == "call" {
        reader = scope.program.definitions[native_lookup(scope.program, word(scope.program.file, term.start))]
        digits = native_digit_parameters(scope.program, reader, 0)
        check = "(void)gi_mul(" + key.value + ", " + text(digits[2]) + ");\n"
        set key = PortValue(key.code + check, key.value, false, false, false)
    }
    if native_linear_table(array) {
        first = array.values[0]
        var value = "INT64_C(" + text(first) + ")"
        if first == -9223372036854775807 - 1 {
            set value = "INT64_MIN"
        }
        if array.low != array.high {
            if first == array.low {
                set value = value + " + " + temp
            } else {
                set value = value + " - " + temp
            }
            stride = (array.high - array.low) / (len(array.values) - 1)
            if stride > 1 {
                set value = value + " * INT64_C(" + text(stride) + ")"
            }
        }
        bind = "GiWord " + temp + " = " + key.value + ";\n"
        check = "if ((uint64_t)" + temp + " >= UINT64_C(" + count + ")) gi_fault(\"Bounds\");\n"
        return PortValue(key.code + bind + check + temp + " = " + value + ";\n", temp, false, false, false)
    }
    base = term.args[slot]
    var site = base.target
    var data = ""
    if base.op != "local" {
        set site = base.start
        set data = port_table(array, site)
    }
    var width = array.width
    if array.low < 0 {
        set width = -width
    }
    access_code = "GiWord " + temp + " = gi_compact_at(compact" + text(site) + ", " + count + ", " + key.value + ", " + text(width) + ");\n"
    return PortValue(data + key.code + access_code, temp, false, false, false)
}

fn port_filter_expression(roles: List<Int>, positions: List<Int>, count: Bool) -> Text {
    var operation = "gi_filter_rows"
    if count {
        set operation = "gi_filter_count"
    }
    var rows = "0"
    if len(roles) == 3 {
        set rows = port_var(positions[roles[2]])
    }
    return operation + "(" + port_var(positions[roles[0]]) + ", " + port_var(positions[roles[1]]) + ", " + rows + ")"
}

fn port_filter_count(program: Program, producer: IrTerm) -> Text {
    if producer.kind != "List<Int>" or producer.op != "call" and producer.op != "builtin" {
        return ""
    }
    roles = native_filter_call(program, producer)
    if len(roles) == 0 {
        return ""
    }
    var positions: List<Int> = []
    var i = 0
    while i < len(producer.args) {
        if producer.args[i].op != "local" {
            return ""
        }
        set positions = append(positions, producer.args[i].target)
        set i = i + 1
    }
    return port_filter_expression(roles, positions, true)
}

fn port_value(scope: PortScope, source: IrTerm, move: Int) -> PortValue {
    return port_expression(scope, source, move, [])
}

fn port_expression(scope: PortScope, source: IrTerm, move: Int, live: List<Int>) -> PortValue {
    program = scope.program
    file = program.file
    var term = source
    if source.op == "move" {
        set term = IrTerm(source.kind, "call", source.start, source.after, source.target, source.number, source.args)
    } else if source.op == "call" and list_type(source.kind) and len(source.args) > 0 and source.args[0].kind == source.kind {
        set term = native_forwarded(program, source)
    }
    op = term.op
    if op == "local" {
        return PortValue("", port_var(term.target), false, word(file, term.target - 1) != "var", false)
    }
    if op == "int" or op == "bool" {
        return PortValue("", "INT64_C(" + text(term.number) + ")", false, true, false)
    }
    if op == "call" and term.kind == "Text" and len(term.args) == 0 {
        site = native_table_site(program, term)
        if site > 0 and scope.literals[site] >= 0 {
            return PortValue("", "gi_word(&s" + text(scope.literals[site]) + ".h)", false, true, false)
        }
    }
    if op == "text" {
        site = scope.literals[term.start]
        var literal = "gi_sequence(GI_TEXT, 0)"
        if site >= 0 {
            set literal = "gi_word(&s" + text(site) + ".h)"
        }
        return PortValue("", literal, false, true, false)
    }
    if op == "call" and len(scope.arrays) > 0 and term.kind == "Int" and len(term.args) == 2 {
        var slot = 0
        if term.args[0].kind == "Int" {
            set slot = 1
        }
        base = term.args[slot]
        if base.kind == "Text" and base.op == "local" {
            array = port_array(scope, base)
            if array.width > 0 {
                return port_array_access(scope, term, array)
            }
        }
    }
    if op == "index" or cache_builtin(file, term, "len") {
        array = port_array(scope, term.args[0])
        if array.width > 0 {
            return port_array_access(scope, term, array)
        }
        if op == "builtin" {
            filtered = port_filter_count(program, term.args[0])
            if filtered != "" {
                temp = "t" + text(term.start)
                return PortValue("GiWord " + temp + " = " + filtered + ";\n", temp, false, false, false)
            }
        }
    }
    member = native_nested(program, term, move)
    if member >= 0 or op == "record" or op == "list" {
        return port_construct(scope, term, move, member, -1, [])
    }
    if op == "+" and term.kind == "Text" {
        return port_text(scope, term, move, "NULL")
    }
    if port_short_argument(scope, term) {
        return port_short_call(scope, term)
    }
    var temporary = "t" + text(source.start)
    if op == "builtin" and term.target >= len(file.tokens) {
        set temporary = "t" + text(term.target)
    }
    if port_shifted_mod(term) {
        x = port_value(scope, term.args[0].args[0].args[0], -1)
        code = x.code + "GiWord " + temporary + " = gi_mod_shift(" + x.value + ", " + port_var(term.args[1].target) + ");\n"
        return PortValue(code, temporary, false, false, false)
    }
    if cache_builtin(file, term, "byte_at") or cache_builtin(file, term, "byte_count") {
        token = native_table_token(program, term.args[0])
        if token != "" and (len(term.args) == 1 or term.args[1].op == "int" and term.args[1].number >= 0) {
            var position = -1
            if len(term.args) > 1 {
                set position = term.args[1].number
            }
            byte = native_static_byte(token, position)
            if byte >= 0 {
                return PortValue("", "INT64_C(" + text(byte) + ")", false, true, false)
            }
        }
        id = native_search_index(program, -1, token)
        if id >= 0 {
            key = port_value(scope, term.args[1], -1)
            result = "GiWord " + temporary + " = gi_rank_byte(table" + text(id) + ", " + key.value + ");\n"
            return PortValue(key.code + result, temporary, false, false, false)
        }
    }
    directory = port_indexed(program, term)
    if directory >= 0 {
        var slot = 1
        if term.args[0].kind == "Int" {
            set slot = 0
        }
        key = port_value(scope, term.args[slot], -1)
        result = "GiWord " + temporary + " = " + port_rank(program, directory, key.value, "0") + ";\n"
        return PortValue(key.code + result, temporary, false, false, false)
    }
    if op == "and" or op == "or" {
        membership = native_membership(term, 8)
        if len(membership) > 0 {
            key = "((uint64_t)" + port_var(membership[0]) + " - UINT64_C(" + text(membership[1]) + "))"
            bit = "(UINT64_C(" + text(membership[2]) + ") >> " + key + ") & 1"
            return PortValue("", "(" + key + " < 63 && (" + bit + "))", false, false, false)
        }
        left = port_value(scope, term.args[0], -1)
        right = port_value(scope, term.args[1], -1)
        var test = temporary
        if op == "or" {
            set test = "!" + temporary
        }
        code = left.code + "GiWord " + temporary + " = " + left.value + ";\nif (" + test + ") {\n"
        branch = right.code + temporary + " = " + right.value + ";\n"
        return PortValue(code + port_indent(branch) + "}\n", temporary, false, false, false)
    }
    name = word(file, term.start)
    var takes = op == "builtin" and (name == "append" or name == "put" or name == "reserve")
    var host = false
    var consume = false
    var moved = false
    var setup = ""
    var releases = ""
    var args: List<Text> = []
    projection = op == "field" or op == "index"
    var owned = not scalar(term.kind)
    var stable = false
    var scoped = false
    var i = 0
    while i < len(term.args) {
        arg = term.args[i]
        var local = false
        if not scoped and op == "call" and arg.op == "record" {
            candidate = program.definitions[native_lookup(program, name)]
            set local = native_local_record(program, candidate, i, arg)
            set scoped = local
        }
        item = port_argument(scope, term, i, move, local, i == 0 and source.op == "move")
        set setup = setup + item.code
        if i == 0 {
            alias = move >= 0 and arg.op == "local" and arg.target == move
            if op == "call" {
                callee = program.definitions[native_lookup(program, name)]
                set host = callee.body == callee.end
                set consume = (item.owned or alias) and native_takes(program, callee)
                set takes = consume
            }
            set moved = alias and takes
            if projection and not item.owned {
                set owned = false
                set stable = item.stable
            }
        }
        var actual = item.value
        transfer = host or takes and i == 0 or op == "builtin" and (name == "append" or name == "put") and i + 1 == len(term.args)
        if transfer {
            if i != 0 or not moved {
                set actual = port_take(item, arg.kind)
            }
        } else if item.owned {
            set releases = releases + "gi_drop(" + actual + ");\n"
        } else if consume and moved and not local and not scalar(arg.kind) and (scope.transfer >= 0 or port_aliases_move(arg, move)) {
            if arg.op != "local" or arg.target == move or not has_id(live, arg.target) {
                set actual = "a" + text(arg.start)
                set setup = setup + "GiWord " + actual + " = gi_retain(" + item.value + ");\n"
                set releases = releases + "gi_drop(" + actual + ");\n"
            }
        }
        set args = append(args, actual)
        set i = i + 1
    }
    var value = port_op(program, term, args, consume)
    if op == "builtin" and name == "slice" and scope.literals[term.start] >= 0 {
        set value = "gi_pair_slice(" + text_join(args, ", ") + ")"
    }
    if projection and owned {
        set value = "gi_retain(" + value + ")"
    }
    assignment = temporary + " = " + value + ";\n" + releases
    if scoped {
        set setup = "GiWord " + temporary + ";\n{\n" + port_indent(setup + assignment) + "}\n"
    } else {
        set setup = setup + "GiWord " + assignment
    }
    return PortValue(setup, temporary, owned, stable, moved)
}
