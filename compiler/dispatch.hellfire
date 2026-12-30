fn native_short_result(term: IrTerm) -> Int {
    if term.op == "int" and term.number <= 32767 {
        return term.number
    }
    if term.op == "neg" and term.args[0].op == "int" and term.args[0].number <= 32768 {
        return (65536 - term.args[0].number) % 65536
    }
    return -1
}

record NativeCases {
    body: IrBody,
    mask: Int,
    fallback: Int,
    table: List<NativeCaseTable>
}

record NativeCaseTable {
    first: Int,
    array: NativeArray,
    bits: Int,
    shift: Int,
    mask: Int
}

fn native_pack_word(values: List<Int>, radix: Int) -> Int {
    var bits = 0
    var i = len(values)
    while i > 0 {
        set i = i - 1
        set bits = bits * radix + values[i]
    }
    return bits
}

fn native_interval(term: IrTerm) -> List<Int> {
    left = term.args[0]
    right = term.args[1]
    if term.op == "==" and left.op == "local" and right.op == "int" and right.number <= 4095 {
        return [left.target, right.number, right.number]
    }
    if term.op == "or" and left.op == "==" and right.op == "==" or term.op == "and" and left.op == ">=" and right.op == "<=" {
        value = left.args[0]
        if value.op == "local" and cache_named(right.args[0], value.target) and left.args[1].op == "int" and right.args[1].op == "int" {
            low = left.args[1].number
            high = right.args[1].number
            if high <= 4095 and low < high and (term.op == "and" or high - low == 1) {
                return [value.target, low, high]
            }
        }
    }
    return []
}

fn native_membership(term: IrTerm, minimum: Int) -> List<Int> {
    if term.op != "or" or term.args[0].op != "or" {
        return []
    }
    var pending = term
    var target = -1
    var ranges: List<Int> = []
    var low = 4096
    var high = 0
    var cost = 0
    var more = true
    while more {
        var part = pending
        set more = pending.op == "or"
        if more {
            set part = pending.args[1]
            set pending = pending.args[0]
        }
        if part.op != "and" and part.op != "==" {
            return []
        }
        interval = native_interval(part)
        if len(interval) == 0 or target >= 0 and target != interval[0] {
            return []
        }
        set target = interval[0]
        first = interval[1]
        last = interval[2]
        set low = ir_min(low, first)
        set high = ir_max(high, last)
        if high - low >= 63 or len(ranges) >= 64 {
            return []
        }
        set ranges = append(append(ranges, first), last)
        set cost = cost + 2
        if first != last and first != 0 {
            set cost = cost + 1
        }
    }
    if cost < minimum {
        return []
    }
    var values = check_fill(high - low + 1, 0)
    var i = 0
    while i < len(ranges) {
        var j = ranges[i]
        while j <= ranges[i + 1] {
            set values = put(values, j - low, 1)
            set j = j + 1
        }
        set i = i + 2
    }
    return [target, low, native_pack_word(values, 2)]
}

fn ir_membership(scope: IrContext, code: List<IrAction>, term: IrTerm, minimum: Int) -> IrResult {
    bits = native_membership(term, minimum)
    if len(bits) > 0 {
        slot = ir_slot(scope, bits[0])
        if slot >= 0 {
            return ir_add(code, IrAction("member", [slot], bits[2], text(bits[1]), 0, 1, true))
        }
    }
    return ir_stop()
}

fn ir_bit_test(bits: Int, first: Text, value: Text, target: Text, scratch: Text) -> Text {
    var code = ir_immediate(scratch, bits)
    var input = value
    if first != "0" {
        set code = code + "sub x17, " + value + ", #" + first + "\n"
        set input = "x17"
    }
    set code = code + "cmp " + input + ", #63\nlsr " + scratch + ", " + scratch + ", " + input + "\n"
    return code + "cset " + target + ", lo\nand " + target + ", " + scratch + ", " + target + "\n"
}

fn native_case_table(lines: List<IrStatement>, fallback: Int) -> List<NativeCaseTable> {
    n = len(lines)
    if n < 5 {
        return []
    }
    first = lines[0].value.args[1].number
    span = lines[n - 1].value.args[1].number - first
    if span >= 4095 or span >= n * 8 {
        return []
    }
    var values = check_fill(span + 1, fallback)
    var low = 9223372036854775807
    var high = -9223372036854775807 - 1
    if span + 1 != n {
        set low = fallback
        set high = fallback
    }
    var i = 0
    while i < n {
        index = lines[i].value.args[1].number - first
        value = native_array_constant(lines[i].yes[0].value, 0)[0]
        set values = put(values, index, value)
        set low = ir_min(low, value)
        set high = ir_max(high, value)
        set i = i + 1
    }
    array = NativeArray(values, low, high, native_array_width(low, high))
    if low >= 0 and high <= 255 {
        var radix = 2
        var shift = 0
        var width = 1
        while radix <= high {
            set radix = radix * radix
            set width = width * 2
            set shift = shift + 1
        }
        if len(values) * width <= 63 {
            return [NativeCaseTable(first, array, native_pack_word(values, radix), shift, radix - 1)]
        }
    }
    compare_return = n * 4
    var index_cost = 1
    if first > 4095 {
        set index_cost = index_cost + 4
    }
    var load_cost = 3
    if array.width == 1 {
        set load_cost = load_cost + 4
    }
    dispatch = index_cost + 3 + load_cost + 1
    data = (len(values) * array.width + 63) / 64 * 8
    if dispatch * 4 + data >= compare_return * 4 {
        return []
    }
    return [NativeCaseTable(first, array, 0, 0, 0)]
}

fn native_cases(d: Definition, body: IrBody) -> NativeCases {
    none = NativeCases(body, 0, 0, [])
    lines = body.lines
    n = len(lines) - 1
    if n < 1 or body.after != d.end or len(d.fields) != 1 or d.fields[0].kind != "Int" or not scalar(d.result) or lines[n].op != "return" {
        return none
    }
    other = native_array_constant(lines[n].value, 0)
    if len(other) != 1 {
        return none
    }
    var kept: List<IrStatement> = []
    var previous = -1
    var mask = 0
    var j = 0
    var flag = 1
    var bitset = other[0] == 0 or other[0] == 1
    var i = 0
    while i < n {
        line = lines[i]
        test = line.value
        if line.op != "if" or len(line.yes) != 1 or len(line.no) != 0 or line.yes[0].op != "return" {
            return none
        }
        if test.op != "==" or not cache_named(test.args[0], d.fields[0].position) or test.args[1].op != "int" {
            return none
        }
        key = test.args[1].number
        value = native_array_constant(line.yes[0].value, 0)
        if key <= previous or len(value) != 1 {
            return none
        }
        if value[0] != other[0] {
            set kept = append(kept, line)
            set bitset = bitset and key < 63 and (value[0] == 0 or value[0] == 1)
            if bitset {
                while j < key {
                    set flag = flag * 2
                    set j = j + 1
                }
                set mask = mask + flag
            }
        }
        set previous = key
        set i = i + 1
    }
    var table: List<NativeCaseTable> = []
    if not bitset or len(kept) < 3 {
        set mask = 0
        set table = native_case_table(kept, other[0])
    }
    return NativeCases(IrBody(body.after, append(kept, lines[n])), mask, other[0], table)
}

fn ir_case_table(cases: NativeCases, site: Int) -> Text {
    table = cases.table[0]
    array = table.array
    var index = "x0"
    var code = ""
    if table.first != 0 {
        set index = "x8"
        if table.first > 4095 {
            set code = ir_immediate("x9", table.first) + "sub x8, x0, x9\n"
        } else {
            set code = "sub x8, x0, #" + text(table.first) + "\n"
        }
    }
    var guard = "csel x8, " + index + ", xzr, lo\n"
    var select = "csel x0, x0, xzr, lo\n"
    if cases.fallback == -1 {
        set select = "csinv x0, x0, xzr, lo\n"
    } else if cases.fallback == 1 {
        set select = "csinc x0, x0, xzr, lo\n"
    } else if cases.fallback != 0 {
        if table.mask == 0 and table.first != 0 {
            set code = code + ir_immediate("x0", cases.fallback)
            set guard = "b.hs 1f\n"
            set select = "1:\n"
        } else {
            set code = code + ir_immediate("x1", cases.fallback)
            set select = "csel x0, x0, x1, lo\n"
        }
    }
    set code = code + "cmp " + index + ", #" + text(len(array.values)) + "\n"
    if table.mask > 0 {
        if table.shift != 0 {
            set code = code + "lsl x8, " + index + ", #" + text(table.shift) + "\n"
            set index = "x8"
        }
        set code = code + ir_immediate("x9", table.bits) + "lsr x9, x9, " + index + "\nand x0, x9, #" + text(table.mask) + "\n"
    } else {
        item = IrAction("packed", [], array.width, "", array.low, array.high, true)
        set code = code + guard + native_address(native_table_bytes(native_array_bytes(array), site), 0) + ir_array_load(item, 0, "x0", "x8")
    }
    return code + select + "ret\n"
}

fn ir_case_mask(cases: NativeCases) -> Text {
    bits = ir_bit_test(cases.mask, "0", "x0", "x0", "x8")
    if cases.fallback == 1 {
        return bits + "eor x0, x0, #1\nret\n"
    }
    return bits + "ret\n"
}

fn native_dispatch(program: Program, d: Definition) -> List<Int> {
    if d.shape or d.result != "Int" or len(d.fields) != 1 or d.fields[0].kind != "Text" or d.end - d.body < 96 or word(program.file, d.body + 1) != "if" {
        return []
    }
    lines = backend_body(program, d).lines
    n = len(lines) - 1
    if n < 12 or n > 4096 or lines[n].op != "return" {
        return []
    }
    other = native_short_result(lines[n].value)
    if other < 0 {
        return []
    }
    var width = 32
    while width < n * 2 {
        set width = width * 2
    }
    var data = check_fill(6 + width * 2, 0)
    set data = put(data, 0, (width - 1) % 256)
    set data = put(data, 1, (width - 1) / 256)
    set data = put(data, 2, other % 256)
    set data = put(data, 3, other / 256)
    var largest = 0
    var i = 0
    while i < n {
        line = lines[i]
        if line.op != "if" or len(line.yes) != 1 or len(line.no) != 0 or line.yes[0].op != "return" {
            return []
        }
        test = line.value
        if test.op != "==" or not cache_named(test.args[0], d.fields[0].position) or test.args[1].op != "text" {
            return []
        }
        result = native_short_result(line.yes[0].value)
        if result < 0 {
            return []
        }
        token = word(program.file, test.args[1].start)
        offset = len(data)
        if offset + 2 + byte_count(token) > 65535 {
            return []
        }
        set data = append(append(data, 0), 0)
        set data = append(append(data, result % 256), result / 256)
        var hash = 0
        var j = 1
        while j + 1 < byte_count(token) {
            var c = byte_at(token, j)
            if c == 92 {
                set j = j + 1
                set c = escaped(byte_at(token, j))
            }
            set hash = (hash * 131 + c) % width
            set data = append(data, c)
            set j = j + 1
        }
        bytes = len(data) - offset - 4
        set largest = ir_max(largest, bytes)
        set data = put(data, offset, bytes % 256)
        set data = put(data, offset + 1, bytes / 256)
        while data[6 + hash * 2] != 0 or data[7 + hash * 2] != 0 {
            set hash = (hash + 1) % width
        }
        set data = put(data, 6 + hash * 2, offset % 256)
        set data = put(data, 7 + hash * 2, offset / 256)
        set i = i + 1
    }
    set data = put(data, 4, largest % 256)
    return put(data, 5, largest / 256)
}

fn native_octets(data: List<Int>, line: Text) -> Text {
    var out = ""
    var i = 0
    while i < len(data) {
        if i % 32 == 0 {
            set out = out + line
        }
        set out = out + text(data[i])
        set i = i + 1
        if i < len(data) and (line != "\n.byte " or i % 32 != 0) {
            set out = out + ","
        }
    }
    return out
}

fn native_literal_bytes(data: List<Int>, position: Int) -> Text {
    size = text(len(data))
    return "literal_" + text(position) + ":\n.quad -1,0," + size + "," + size + native_octets(data, "\n.byte ")
}

fn native_table_bytes(data: List<Int>, position: Int) -> Text {
    return "literal_table_" + text(position) + ":" + native_octets(data, "\n.byte ")
}
