fn ir_unit_counter(code: List<IrAction>, at: Int, id: Int) -> Bool {
    if code[id].op != "var" or code[code[id].args[0]].op != "const" or code[code[id].args[0]].number != 0 {
        return false
    }
    var start = at
    while start > id and code[start].op != "loop" and at - start < 64 {
        set start = start - 1
    }
    return ir_unit_loop(code, start, at, id)
}

fn ir_unit_loop(code: List<IrAction>, start: Int, at: Int, id: Int) -> Bool {
    if code[start].op != "loop" or code[start + 1].op != ">=" {
        return false
    }
    clock = code[start + 1].args[0]
    if clock == id or code[clock].op != "var" or code[code[clock].args[0]].low < 0 {
        return false
    }
    var first = clock + 1
    if id >= 0 {
        set first = ir_min(clock, id) + 1
    }
    var i = first
    while i < len(code) and i - first < 128 {
        item = code[i]
        if item.op == "loop" and i != start or item.op == "back" {
            return false
        }
        if item.op == "set" {
            rhs = code[item.args[1]]
            if item.args[0] == id and item.args[1] != at and (rhs.op != "const" or rhs.number != 0) {
                return false
            }
            if item.args[0] == clock {
                if i <= at or i + 2 >= len(code) or code[i + 1].op != "back" or code[i + 1].number != start {
                    return false
                }
                done = code[i + 2]
                return done.op == "label" and done.mark == code[start + 1].mark and item.args[1] == i - 1 and rhs.op == "+" and len(rhs.args) == 1 and rhs.args[0] == clock and rhs.number == 1
            }
        }
        set i = i + 1
    }
    return false
}

record IrCounters {
    end: Int,
    body: Text,
    checked: Bool
}

fn ir_counters(code: List<IrAction>, last: List<Int>, slots: List<Int>, at: Int, prefix: Text) -> IrCounters {
    skip = IrCounters(-1, "", false)
    test = code[at]
    source = test.args[0]
    var right = -1
    if len(test.args) == 2 {
        set right = slots[test.args[1]]
        if right < 0 or right >= 28 {
            return skip
        }
    }
    if slots[source] < 0 or slots[source] >= 28 {
        return skip
    }
    var split = -1
    var i = at + 1
    var latest = at
    var down = false
    var body = ""
    var condition = ir_inverse(test.op)
    zero = right < 0 and test.number == 0 and (test.op == "==" or test.op == "!=")
    while i < len(code) and i - at < 32 {
        item = code[i]
        args = item.args
        if item.op == "label" {
            if split < 0 or item.mark != code[split].mark or latest >= i or body == "" {
                return skip
            }
            var probe = 0
            while probe < len(code) {
                if (probe < at or probe > i) and (code[probe].mark == test.mark or code[probe].mark == item.mark) {
                    return skip
                }
                set probe = probe + 1
            }
            name = "x" + text(slots[source])
            if down {
                sub = "subs x9, " + name + ", #1\nb.vs " + prefix + "overflow\n"
                return IrCounters(i, sub + "csel " + name + ", x9, " + name + ", hs\n" + body, true)
            }
            var b = ir_operand_name(right, test.number)
            if zero {
                set b = "#1"
            }
            return IrCounters(i, "cmp " + name + ", " + b + "\n" + body, false)
        }
        if item.op == "jump" and split < 0 and i + 1 < len(code) and code[i + 1].op == "label" and code[i + 1].mark == test.mark {
            if latest >= i or item.mark == test.mark {
                return skip
            }
            set condition = test.op
            set split = i
            set i = i + 1
        } else if item.op == "set" {
            rhs = args[1]
            if code[rhs].op == "const" {
                if args[0] != source or right >= 0 or code[rhs].number != test.number or condition != "==" {
                    return skip
                }
            } else if rhs <= ir_max(at, split) or last[rhs] != i or code[rhs].op != "+" and code[rhs].op != "-" {
                return skip
            }
        } else if item.op == "+" or item.op == "-" {
            id = args[0]
            use = last[i]
            if len(args) != 1 or item.number != 1 or slots[id] < 0 or slots[id] >= 28 or use <= i or code[use].op != "set" or code[use].args[0] != id or code[use].args[1] != i {
                return skip
            }
            if item.op == "-" {
                if down or source != id or not zero or condition != "!=" {
                    return skip
                }
                set down = true
            } else if id == source or not ir_unit_counter(code, i, id) {
                return skip
            } else {
                reg = "x" + text(slots[id])
                var cc = condition_code(condition)
                if zero {
                    set cc = "hs"
                    if condition == "==" {
                        set cc = "lo"
                    }
                }
                set body = body + "cinc " + reg + ", " + reg + ", " + cc + "\n"
            }
        } else if item.op != "const" {
            return skip
        }
        set latest = ir_max(latest, last[i])
        set i = i + 1
    }
    return skip
}

fn ir_hit_test(code: List<IrAction>, last: List<Int>, slots: List<Int>, start: Int) -> Int {
    var divisor = start + 2
    while divisor < len(code) and (code[divisor].op == "copy" or code[divisor].op == "const" and last[divisor] < 0) {
        set divisor = divisor + 1
    }
    if divisor + 3 >= len(code) or code[divisor].op != "const" or last[divisor] != divisor + 1 {
        return -1
    }
    mod = code[divisor + 1]
    period = mod.number
    if mod.op != "%" or not mod.pure or period <= 2 or period > 4095 or ir_power(period) > 0 or len(mod.args) != 2 or mod.args[1] != divisor {
        return -1
    }
    at = last[divisor + 1]
    if at != divisor + 2 and (at != divisor + 3 or code[at - 1].op != "const" or last[at - 1] >= 0) {
        return -1
    }
    test = code[at]
    if test.op != "!=" and test.op != "==" or len(test.args) != 1 or test.args[0] != divisor + 1 or test.number < 0 or test.number >= period or test.op == "==" and test.number == 0 {
        return -1
    }
    if not ir_unit_loop(code, start, at, -1) {
        return -1
    }
    clock = code[start + 1].args[0]
    initial = code[code[clock].args[0]]
    if initial.op != "const" or initial.number > 65535 {
        return -1
    }
    source = mod.args[0]
    if source != clock and (source < start or code[source].op != "copy" or code[source].args[0] != clock) {
        return -1
    }
    if code[at + 1].op == "const" and ir_counters(code, last, slots, at, "").end >= 0 {
        return -1
    }
    var i = 0
    while i < len(code) {
        if slots[i] == 11 or code[i].op == "patch" or code[i].op == "words" {
            return -1
        }
        set i = i + 1
    }
    return divisor + 1
}
