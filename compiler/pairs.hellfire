fn native_literal_layout(program: Program, selected: List<Int>, portable: Bool) -> Program {
    file = program.file
    var raw: List<Text> = []
    var tables = false
    var i = 0
    while i < len(program.definitions) {
        d = program.definitions[i]
        if not tables and (len(selected) == 0 or selected[i] != 0) and digit_table_slot(d) >= 0 and len(native_sorted_lookup(program, d)) > 0 {
            set tables = true
        }
        if d.end > d.body and (len(selected) == 0 or selected[i] != 0) and file.offsets[d.end - 1] - file.offsets[d.body] >= 8194 {
            var j = d.body + 1
            while j + 1 < d.end {
                token = file.tokens[j]
                if byte_count(token) >= 8194 and byte_at(token, 0) == 34 and native_pair_site(file, j) < 0 {
                    set raw = append(raw, token)
                }
                set j = j + 1
            }
        }
        set i = i + 1
    }
    var uses: List<SearchTable> = []
    if tables {
        set uses = native_search_tables(program, native_table_uses(program, selected, portable))
    }
    return Program(file, program.definitions, program.slots, raw, uses, [])
}

fn native_pair_target(program: Program, site: Int) -> Int {
    target = native_pair_site(program.file, site)
    if target >= 0 {
        var i = 0
        while i < len(program.raw_literals) {
            if program.raw_literals[i] == word(program.file, site) {
                return -1
            }
            set i = i + 1
        }
    }
    return target
}

fn native_pair_site(file: File, site: Int) -> Int {
    if site < 3 or byte_count(word(file, site)) < 8194 or byte_at(word(file, site), 0) != 34 {
        return -1
    }
    var call_at = site - 2
    var name = ""
    if word(file, site - 1) == "=" {
        if word(file, site - 3) == "var" or word(file, site - 3) == "set" {
            return -1
        }
        set name = word(file, site - 2)
        if word(file, site + 4) != name {
            return -1
        }
        set call_at = site + 2
    }
    if word(file, call_at - 1) != "return" or word(file, call_at) != "slice" or word(file, call_at + 1) != "(" or word(file, call_at + 3) != "," {
        return -1
    }
    var nesting = 1
    var i = call_at + 4
    while nesting > 0 {
        token = word(file, i)
        if token == name or token == "" or token == "}" {
            return -1
        }
        if token == "(" {
            set nesting = nesting + 1
        }
        if token == ")" {
            set nesting = nesting - 1
        }
        set i = i + 1
    }
    if word(file, i) != "}" {
        return -1
    }
    return call_at
}

fn native_store_size(data: List<Int>, at: Int, size: Int) -> List<Int> {
    var out = data
    var i = 0
    var rest = size
    while i < 4 {
        set out = put(out, at + i, rest % 256)
        set rest = rest / 256
        set i = i + 1
    }
    return out
}

fn native_pair_data(token: Text) -> List<Int> {
    return native_pair_layout(token, false)
}

fn native_pair_layout(token: Text, portable: Bool) -> List<Int> {
    if byte_count(token) > 16777218 {
        return []
    }
    var used = check_fill(256, 0)
    var counts = check_fill(65536, 0)
    var keys: List<Int> = []
    var input: List<Int> = []
    var i = 1
    while i + 1 < byte_count(token) {
        var c = byte_at(token, i)
        if c == 92 {
            set i = i + 1
            set c = escaped(byte_at(token, i))
        }
        if len(input) % 128 != 0 {
            pair = input[len(input) - 1] * 256 + c
            if counts[pair] == 0 {
                set keys = append(keys, pair)
            }
            set counts = put(counts, pair, counts[pair] + 1)
        }
        set used = put(used, c, 1)
        set input = append(input, c)
        set i = i + 1
    }
    size = len(input)
    if size < 8192 {
        return []
    }
    var table = native_store_size(check_fill(516, 0), 0, size)
    var codes = check_fill(65536, -1)
    var symbol = 0
    while symbol < 256 {
        if used[symbol] == 1 {
            set table = put(table, 4 + symbol * 2, symbol)
        } else {
            var best = -1
            var freq = 1
            set i = 0
            while i < len(keys) {
                if counts[keys[i]] > freq {
                    set best = keys[i]
                    set freq = counts[best]
                }
                set i = i + 1
            }
            if best >= 0 {
                set counts = put(counts, best, 0)
                set codes = put(codes, best, symbol)
                set table = put(table, 4 + symbol * 2, best / 256)
                set table = put(table, 5 + symbol * 2, best % 256)
            }
        }
        set symbol = symbol + 1
    }
    var positions: List<Int> = []
    var payload: List<Int> = []
    set i = 0
    while i < size {
        if i % 128 == 0 {
            set positions = append(positions, len(payload))
        }
        var code = -1
        if i + 1 < size and i % 128 != 127 {
            set code = codes[input[i] * 256 + input[i + 1]]
        }
        if code < 0 {
            set payload = append(payload, input[i])
            set i = i + 1
        } else {
            set payload = append(payload, code)
            set i = i + 2
        }
    }
    var width = 4
    if portable and len(table) + len(positions) * 2 + len(payload) <= 65535 {
        set width = 2
    }
    header = len(table) + len(positions) * width
    if len(payload) + header + 512 > size - size / 8 {
        return []
    }
    set i = 0
    while i < len(positions) {
        var offset = header + positions[i]
        var j = 0
        while j < width {
            set table = append(table, offset % 256)
            set offset = offset / 256
            set j = j + 1
        }
        set i = i + 1
    }
    set i = 0
    while i < len(payload) {
        set table = append(table, payload[i])
        set i = i + 1
    }
    return table
}

fn ir_pair_source(scope: IrContext, code: List<IrAction>, source: IrTerm, call_at: Int) -> IrResult {
    var site = source.start
    if source.op == "local" {
        slot = ir_slot(scope, source.target)
        if slot < 0 or code[slot].op != "literal" {
            return ir_stop()
        }
        set site = code[slot].number
    } else if source.op != "text" {
        return ir_stop()
    }
    file = scope.program.file
    if native_pair_target(scope.program, site) == call_at {
        pairs = native_pair_data(word(file, site))
        if len(pairs) > 0 {
            data = native_literal_bytes(pairs, call_at)
            return ir_add(code, ir_unknown("directory", [], len(pairs), data, true))
        }
    }
    return ir_stop()
}
