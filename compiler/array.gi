fn ir_array_end(file: File, start: Int, limit: Int) -> Int {
    var first = start + 1
    var i = first
    while i < limit and i - first <= 24 {
        token = word(file, i)
        if token == "]" {
            return i
        }
        if token == "," {
            set first = i + 1
        } else if not digit(byte_at(token, 0)) and token != "true" and token != "false" and token != "(" and token != ")" and precedence(token) < 5 {
            return start
        }
        set i = i + 1
    }
    return start
}

fn ir_body_fits(file: File, d: Definition) -> Bool {
    if d.end - d.body <= 768 {
        return true
    }
    var i = d.body
    var remaining = 1536
    var span = 0
    while i < d.end and remaining > 0 and span < 768 {
        token = word(file, i)
        if token == "=" or token == "{" or token == "}" {
            set span = 0
        } else if token == "[" {
            end = ir_array_end(file, i, d.end)
            if end - i > 64 {
                set i = end
            }
        }
        set remaining = remaining - 1
        set span = span + 1
        set i = i + 1
    }
    return i == d.end
}

record NativeArray {
    values: List<Int>,
    low: Int,
    high: Int,
    width: Int
}

fn native_array_width(low: Int, high: Int) -> Int {
    if low >= 0 {
        if high <= 1 {
            return 1
        }
        if high <= 255 {
            return 8
        }
        if high <= 65535 {
            return 16
        }
        if high <= 4294967295 {
            return 32
        }
    } else {
        if low >= -128 and high <= 127 {
            return 8
        }
        if low >= -32768 and high <= 32767 {
            return 16
        }
        if low >= -2147483648 and high <= 2147483647 {
            return 32
        }
    }
    return 64
}

fn native_array_constant(term: IrTerm, level: Int) -> List<Int> {
    if level > 128 {
        return []
    }
    if term.op == "bool" or term.op == "int" {
        return [term.number]
    }
    if term.kind == "Int" and term.op == "neg" {
        value = native_array_constant(term.args[0], level + 1)
        if len(value) == 1 and value[0] != -9223372036854775807 - 1 {
            return [-value[0]]
        }
    } else if term.kind == "Int" and precedence(term.op) >= 5 {
        left = native_array_constant(term.args[0], level + 1)
        right = native_array_constant(term.args[1], level + 1)
        if len(left) == 1 and len(right) == 1 and integer_defined(term.op, left[0], right[0]) {
            return [integer_result(term.op, left[0], right[0])]
        }
    }
    return []
}

fn native_array(program: Program, caller: Int, term: IrTerm) -> NativeArray {
    none = NativeArray([], 0, 0, 0)
    if term.kind != "List<Int>" and term.kind != "List<Bool>" {
        return none
    }
    var literal = term
    if term.op == "call" and len(term.args) == 0 {
        name = word(program.file, term.start)
        d = program.definitions[native_lookup(program, name)]
        if d.start == caller or d.body == d.end or word(program.file, d.body + 1) != "return" or word(program.file, d.body + 2) != "[" {
            return none
        }
        if not ir_body_fits(program.file, d) {
            return none
        }
        body = backend_body(program, d)
        if len(body.lines) != 1 or body.after != d.end {
            return none
        }
        set literal = body.lines[0].value
    }
    if literal.op != "list" or len(literal.args) == 0 {
        return none
    }
    var values: List<Int> = []
    var low = 9223372036854775807
    var high = -9223372036854775807 - 1
    var i = 0
    while i < len(literal.args) {
        value = native_array_constant(literal.args[i], 0)
        if len(value) != 1 {
            return none
        }
        set values = append(values, value[0])
        set low = ir_min(low, value[0])
        set high = ir_max(high, value[0])
        set i = i + 1
    }
    return NativeArray(values, low, high, native_array_width(low, high))
}

fn native_array_binding(program: Program, caller: Int, line: IrStatement) -> NativeArray {
    if line.op == "bind" and (line.value.op == "list" or line.value.op == "call") {
        array = native_array(program, caller, line.value)
        if array.width > 0 and native_projections(program.file, word(program.file, line.target), line.value.after, true, 0) {
            return array
        }
    }
    return NativeArray([], 0, 0, 0)
}

fn native_array_bytes(array: NativeArray) -> List<Int> {
    var data: List<Int> = []
    var i = 0
    while i < len(array.values) {
        var value = array.values[i]
        if array.width == 1 {
            var bit = 2
            while bit <= 128 and i + 1 < len(array.values) {
                set i = i + 1
                set value = value + bit * array.values[i]
                set bit = bit * 2
            }
            set data = append(data, value)
        } else {
            negative = value < 0
            if negative {
                set value = -(value + 1)
            }
            var bits = array.width
            while bits > 0 {
                var octet = value % 256
                if negative {
                    set octet = 255 - octet
                }
                set data = append(data, octet)
                set value = value / 256
                set bits = bits - 8
            }
        }
        set i = i + 1
    }
    return data
}

fn native_linear_table(array: NativeArray) -> Bool {
    n = len(array.values)
    if n < 8 {
        return false
    }
    if array.low == array.high {
        return true
    }
    if not integer_defined("-", array.high, array.low) {
        return false
    }
    span = array.high - array.low
    stride = span / (n - 1)
    if span % (n - 1) != 0 or stride != 1 and ir_power(stride) == 0 and ir_divisor_shift(stride) == 0 {
        return false
    }
    var i = 0
    while i < n {
        var want = array.low + i * stride
        if array.values[0] != array.low {
            set want = array.high - i * stride
        }
        if array.values[i] != want {
            return false
        }
        set i = i + 1
    }
    return true
}

fn ir_array(code: List<IrAction>, array: NativeArray, site: Int) -> IrResult {
    if native_linear_table(array) {
        start = ir_const(code, array.values[0])
        return ir_add(start.code, IrAction("directory", [start.slot], len(array.values), "", array.low, array.high, true))
    }
    data = native_table_bytes(native_array_bytes(array), site)
    return ir_add(code, IrAction("directory", [], len(array.values), data, array.low, array.high, true))
}

fn ir_array_source(scope: IrContext, code: List<IrAction>, term: IrTerm) -> IrResult {
    if term.op == "local" {
        return IrResult(code, ir_slot(scope, term.target))
    }
    if term.op == "list" or term.op == "call" {
        array = native_array(scope.program, scope.caller, term)
        if array.width > 0 {
            return ir_array(code, array, term.start)
        }
    }
    return ir_lower(scope, code, term)
}

fn ir_array_read(code: List<IrAction>, base: Int, index: Int) -> IrResult {
    array = code[base]
    width = native_array_width(array.low, array.high)
    count = ir_const(code, array.number)
    if len(array.args) > 0 {
        initial = array.args[0]
        var form = 0
        if array.low != array.high {
            stride = (array.high - array.low) / (array.number - 1)
            set form = 1 - 2 * stride
            if code[initial].number == array.high {
                set form = form - 1
            }
        }
        return ir_add(count.code, IrAction("packed", [initial, index, count.slot], form, "", array.low, array.high, false))
    }
    return ir_add(count.code, IrAction("packed", [base, index, count.slot], width, "", array.low, array.high, false))
}

fn ir_array_check(code: List<IrAction>, item: IrAction, at: Int) -> IrAction {
    args = item.args
    index = code[args[1]]
    limit = code[args[2]].number
    nonnegative = index.low >= 0 or index.op == "%" and ir_nonnegative(code, index.args[0])
    if nonnegative and index.high < limit or ir_bounded(code, at, args[1], args[2]) {
        return IrAction("packed", [args[0], args[1]], item.number, "", item.low, item.high, true)
    }
    if limit <= 4095 {
        return IrAction("packed", [args[0], args[1]], item.number, "#" + text(limit), item.low, item.high, false)
    }
    return item
}

fn ir_array_load(item: IrAction, result: Int, base: Text, index: Text) -> Text {
    width = item.number
    target = text(result)
    if width == 0 {
        return "mov x" + target + ", " + base + "\n"
    }
    if width < 0 {
        stride = (1 - width) / 2
        shift = ir_power(stride)
        var code = ""
        var scaled = index
        var subtract = width % 2 == 0
        if shift == 0 and stride > 1 {
            power = ir_divisor_shift(stride)
            var mix = "add"
            if power < 0 {
                set mix = "sub"
                set subtract = not subtract
            }
            set code = mix + " x9, " + index + ", " + index + ", lsl #" + text(ir_max(power, -power)) + "\n"
            set scaled = "x9"
        } else if shift > 0 {
            set scaled = scaled + ", lsl #" + text(shift)
        }
        var op = "add"
        if subtract {
            set op = "sub"
        }
        return code + op + " x" + target + ", " + base + ", " + scaled + "\n"
    }
    if width == 1 {
        address = "lsr x9, " + index + ", #3\n"
        shift = "and x15, " + index + ", #7\nldrb w9, [" + base + ", x9]\nlsr x9, x9, x15\n"
        return address + shift + "and x" + target + ", x9, #1\n"
    }
    var shift = ""
    var load = "ldrb w"
    if width == 8 {
        if item.low < 0 {
            set load = "ldrsb x"
        }
    } else if width == 16 {
        set shift = ", lsl #1"
        set load = "ldrh w"
        if item.low < 0 {
            set load = "ldrsh x"
        }
    } else if width == 32 {
        set shift = ", lsl #2"
        set load = "ldr w"
        if item.low < 0 {
            set load = "ldrsw x"
        }
    } else {
        set shift = ", lsl #3"
        set load = "ldr x"
    }
    return load + target + ", [" + base + ", " + index + shift + "]\n"
}
