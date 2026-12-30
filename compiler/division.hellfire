fn ir_nonnegative_if(code: List<IrAction>, slot: Int, induction: Int, budget: Int) -> Bool {
    item = code[slot]
    if item.low >= 0 or slot == induction {
        return true
    }
    if budget <= 0 {
        return false
    }
    if item.op == "copy" or item.op == "%" {
        return ir_nonnegative_if(code, item.args[0], induction, budget - 1)
    }
    if item.op != "+" and item.op != "*" and item.op != "/" {
        return false
    }
    if not ir_nonnegative_if(code, item.args[0], induction, budget - 1) {
        return false
    }
    if len(item.args) == 1 {
        return item.number >= 0
    }
    return ir_nonnegative_if(code, item.args[1], induction, budget - 1)
}

fn ir_variable_bounds(code: List<IrAction>) -> List<IrAction> {
    var bounds = code
    var i = 0
    while i < len(code) {
        item = code[i]
        if item.op == "var" {
            first = code[item.args[0]]
            set bounds = put(bounds, i, IrAction(item.op, item.args, item.number, item.mark, first.low, first.high, item.pure))
        } else if item.op == "set" {
            slot = item.args[0]
            prev = bounds[slot]
            value = code[item.args[1]]
            var low = ir_min(prev.low, value.low)
            if prev.low >= 0 and low < 0 and ir_nonnegative_if(code, item.args[1], slot, 6) {
                set low = 0
            }
            set bounds = put(bounds, slot, IrAction(prev.op, prev.args, prev.number, prev.mark, low, ir_max(prev.high, value.high), prev.pure))
        }
        set i = i + 1
    }
    return bounds
}

fn ir_divisor_shift(divisor: Int) -> Int {
    if divisor < 9223372036854775807 {
        down = ir_power(divisor + 1)
        if down > 0 {
            return -down
        }
    }
    return ir_power(divisor - 1)
}

fn ir_depends_on(code: List<IrAction>, root: Int, id: Int, budget: Int) -> Bool {
    if root == id {
        return true
    }
    node = code[root]
    if root < id or budget == 0 or node.op == "var" or len(node.args) > 2 {
        return false
    }
    var i = 0
    while i < len(node.args) {
        if ir_depends_on(code, node.args[i], id, budget - 1) {
            return true
        }
        set i = i + 1
    }
    return false
}

fn ir_loop_carried(code: List<IrAction>, at: Int) -> Bool {
    var i = at + 1
    while i < len(code) and i - at < 24 and code[i].op != "back" {
        item = code[i]
        if item.op == "set" and ir_depends_on(code, item.args[1], at, 6) and ir_depends_on(code, at, item.args[0], 6) {
            return true
        }
        set i = i + 1
    }
    return false
}

fn ir_constant_division(code: List<IrAction>, i: Int, value: Int) -> IrAction {
    item = code[i]
    args = item.args
    source = code[args[0]]
    if source.low > -value and source.high < value {
        if item.op == "%" {
            return IrAction("copy", [args[0]], 0, "", source.low, source.high, true)
        }
        return IrAction("const", [], 0, "", 0, 0, true)
    }
    power = ir_power(value)
    var mode = "signed"
    if ir_nonnegative_if(code, args[0], -1, 6) {
        if power > 0 {
            nonnegative = IrAction(source.op, source.args, source.number, source.mark, 0, source.high, source.pure)
            return ir_checked(item.op, args[0], args[1], nonnegative, code[args[1]])
        }
        set mode = "unsigned"
    }
    var operands = args
    if item.op == "/" or power > 0 or ir_divisor_shift(value) != 0 {
        set operands = [args[0]]
    }
    return IrAction(item.op, operands, value, mode, item.low, item.high, true)
}

fn ir_reduce_division(initial: List<IrAction>) -> List<IrAction> {
    var j = 0
    while j < len(initial) and initial[j].op != "%" and initial[j].op != "/" {
        set j = j + 1
    }
    if j == len(initial) {
        return initial
    }
    induction = ir_variable_bounds(initial)
    var ops = ir_variable_bounds(induction)
    var nesting = 0
    var i = 0
    while i < len(initial) {
        item = ops[i]
        args = item.args
        if item.op == "loop" {
            set nesting = nesting + 1
        } else if item.op == "back" {
            set nesting = nesting - 1
        } else if (item.op == "*" or item.op == "+" or item.op == "-") and not item.pure {
            var right = IrAction("const", [], item.number, "", item.number, item.number, true)
            var slot = -1
            if len(args) == 2 {
                set slot = args[1]
                set right = ops[slot]
            }
            refined = ir_checked(item.op, args[0], slot, ops[args[0]], right)
            if refined.pure {
                set ops = put(ops, i, refined)
            }
        } else if (item.op == "%" or item.op == "/") and item.pure and len(args) == 2 and ops[args[1]].op == "const" {
            value = ops[args[1]].number
            if value == 2 or nesting > 0 and value > 1 and (item.op == "/" or ir_power(value) > 0 and ir_nonnegative_if(ops, args[0], -1, 6) or ir_loop_carried(ops, i)) {
                set ops = put(ops, i, ir_constant_division(ops, i, value))
            }
        }
        set i = i + 1
    }
    return ops
}

record IrReciprocal {
    low_bits: Int,
    shift: Int
}

fn ir_reciprocal(divisor: Int) -> IrReciprocal {
    var power = 1
    var shift = 0
    while power <= divisor / 2 {
        set power = power * 2
        set shift = shift + 1
    }
    var rest = power - (divisor - power)
    var multiplier = 0
    var i = 0
    while i < 63 {
        set multiplier = multiplier * 2
        if rest >= divisor - rest {
            set rest = rest - (divisor - rest)
            set multiplier = multiplier + 1
        } else {
            set rest = rest + rest
        }
        set i = i + 1
    }
    return IrReciprocal(multiplier + 1, shift)
}

fn ir_divide(item: IrAction, dst: Text, a: Text, b: Text) -> Text {
    power = ir_power(item.number)
    if power > 0 {
        var biased = "add x9, " + a + ", " + a + ", lsr #63\n"
        if power > 1 {
            set biased = "asr x9, " + a + ", #63\nadd x9, " + a + ", x9, lsr #" + text(64 - power) + "\n"
        }
        if item.op == "/" {
            return biased + "asr " + dst + ", x9, #" + text(power) + "\n"
        }
        return biased + "asr x9, x9, #" + text(power) + "\nsub " + dst + ", " + a + ", x9, lsl #" + text(power) + "\n"
    }
    magic = ir_reciprocal(item.number)
    limb = 65536 * 65536 * 65536
    upper = 32768 + magic.low_bits / limb
    var code = ir_immediate("x9", magic.low_bits % limb) + "movk x9, #" + text(upper) + ", lsl #48\n"
    var target = "x9"
    if item.op == "/" {
        set target = dst
    }
    if item.mark == "unsigned" {
        set code = code + "umulh x9, " + a + ", x9\nlsr " + target + ", x9, #" + text(magic.shift) + "\n"
    } else {
        set code = code + "smulh x9, " + a + ", x9\nadd x9, x9, " + a + "\nasr x9, x9, #" + text(magic.shift) + "\nadd " + target + ", x9, " + a + ", lsr #63\n"
    }
    if item.op == "/" {
        return code
    }
    weight = ir_divisor_shift(item.number)
    if weight < 0 {
        return code + "sub x9, x9, x9, lsl #" + text(-weight) + "\nadd " + dst + ", " + a + ", x9\n"
    }
    if weight > 0 {
        return code + "add x9, x9, x9, lsl #" + text(weight) + "\nsub " + dst + ", " + a + ", x9\n"
    }
    return code + "msub " + dst + ", x9, " + b + ", " + a + "\n"
}
