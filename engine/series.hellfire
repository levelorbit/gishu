fn series_scalar(file: File, d: Definition, term: IrTerm) -> Text {
    if term.op == "int" {
        return text(term.number)
    }
    if term.op == "local" and term.kind == "Int" and term.target < d.body {
        return word(file, term.target)
    }
    return ""
}

fn series_sum(counter: Text, first: Int, last: Text, inclusive: Bool, descending: Bool, subtract: Bool, term: Text) -> Text {
    include_zero = term == counter and first == 1 and not descending and not inclusive
    var skip = " <= "
    var count = last
    if inclusive {
        set skip = " < "
        set count = last + " + 1"
    }
    if descending {
        set count = last
        if first > 1 {
            set count = last + " - " + text(first - 1)
        }
    } else if first != 0 and not include_zero {
        set count = count + " - " + text(first)
    }
    guard = "    if " + last + skip + text(first) + " {\n        return 0\n    }\n"
    setup = guard + "    " + counter + " = " + count + "\n"
    var signed = counter
    if subtract {
        set signed = "-" + counter
    }
    if term != counter {
        return setup + "    return " + signed + " * " + term + "\n}"
    }
    var offset = ""
    if first == 1 and not include_zero {
        set offset = signed + " + "
    } else if first > 1 {
        set offset = signed + " * " + text(first) + " + "
    }
    return setup + "    return " + offset + signed + " / 2 * (" + series_odd_factor(counter) + ")\n}"
}

fn series_periods(counter: Text, sum: Text, stop: Text, period: Int, subtract: Bool) -> Text {
    if period < 1 or period > 4294967296 {
        return ""
    }
    cycle = period / 2 * (period - 1 + period % 2)
    var sign = ""
    var op = " + "
    if subtract {
        set sign = "-"
        set op = " - "
    }
    divisor = text(period)
    guard = "    if " + stop + " <= 0 {\n        return 0\n    }\n"
    complete = "    " + sum + " = " + sign + "(" + stop + " / " + divisor + ") * " + text(cycle) + "\n"
    rest = "    " + counter + " = " + stop + " % " + divisor + "\n"
    return guard + complete + rest + "    return " + sum + op + counter + " / 2 * (" + series_odd_factor(counter) + ")\n}"
}

fn series_odd_factor(count: Text) -> Text {
    return count + " - 1 + " + count + " % 2"
}

fn series_factors(first: Text, second: Text, count: Text, changing: Bool) -> Text {
    var declare = ""
    if changing {
        set declare = "var "
    }
    return declare + first + " = " + count + " / 2\n" + declare + second + " = " + series_odd_factor(count) + "\n"
}

fn series_moment(file: File, d: Definition, index: Int, stop: Text, compare: Text, item: IrTerm, subtract: Bool) -> Text {
    if item.op != "*" and item.op != "/" or j_int(stop) {
        return ""
    }
    var other = item.args[1]
    if not cache_named(item.args[0], index) {
        if item.op != "*" or not cache_named(other, index) {
            return ""
        }
        set other = item.args[0]
    }
    quotient = item.op == "/" and other.op == "int" and other.number > 0 and (compare == "<" or compare == "<=")
    square = cache_named(other, index)
    cube = other.op == "*" and cache_named(other.args[0], index) and cache_named(other.args[1], index)
    var factor = series_scalar(file, d, other)
    if item.op == "/" and not quotient or not square and not cube and factor == "" {
        return ""
    }
    prefix = cache_prefix(file) + "sum_"
    first = prefix + "a"
    second = prefix + "b"
    third = prefix + "c"
    count = prefix + "count"
    var sign = ""
    var join = " + "
    if subtract {
        set sign = "-"
        set join = " - "
    }
    var code = "if " + stop + " <= 0 { return 0 }\n"
    if factor != "" and (compare == ">" or compare == ">=") {
        set code = code + "if " + factor + " == 0 { return 0 }\n"
    }
    if compare == "<" {
        set code = code + count + " = " + stop + "\n"
    } else {
        set code = code + count + " = " + stop + " + 1\n"
    }
    if quotient {
        blocks = prefix + "blocks"
        set code = code + blocks + " = " + count + " / " + factor + "\n" + series_factors(first, second, blocks, false)
        return code + "return " + sign + first + " * " + second + " * " + factor + join + blocks + " * (" + count + " % " + factor + ")\n}"
    }
    set code = code + series_factors(first, second, count, square)
    if cube {
        return code + third + " = " + first + " * " + second + "\nreturn " + sign + third + " * " + third + "\n}"
    }
    if square {
        set code = code + "var " + third + " = " + count + " + " + count + " - 1\n"
        set code = code + "if " + first + " % 3 == 0 { set " + first + " = " + first + " / 3 }"
        set code = code + " else if " + second + " % 3 == 0 { set " + second + " = " + second + " / 3 }"
        set code = code + " else { set " + third + " = " + third + " / 3 }\n"
        set factor = third
    }
    return code + "return " + sign + first + " * " + factor + " * " + second + "\n}"
}

fn series_filtered(file: File, index: Int, stop: Text, test: IrTerm, item: Text, sign: Text) -> Text {
    if test.op != "==" {
        return ""
    }
    var side = 0
    if test.args[0].op == "int" {
        set side = 1
    }
    modulo = test.args[side]
    residue = test.args[1 - side]
    if modulo.op != "%" or not cache_named(modulo.args[0], index) or modulo.args[1].op != "int" or residue.op != "int" or modulo.args[1].number <= residue.number {
        return ""
    }
    divisor = text(modulo.args[1].number)
    remainder = text(residue.number)
    prefix = cache_prefix(file) + "stride_"
    count = prefix + "count"
    var code = "if " + stop + " <= " + remainder + " { return 0 }\n"
    start = residue.number + 1
    if start == modulo.args[1].number {
        set code = code + count + " = " + stop + " / " + divisor + "\n"
    } else {
        set code = code + count + " = (" + stop + " - " + text(start) + ") / " + divisor + " + 1\n"
    }
    var unary = ""
    if sign == "-" {
        set unary = "-"
    }
    if item != word(file, index) {
        return code + "return " + unary + count + " * " + item + "\n}"
    }
    first = prefix + "a"
    second = prefix + "b"
    set code = code + series_factors(first, second, count, false)
    return code + "return " + unary + first + " * " + second + " * " + divisor + " " + sign + " " + count + " * " + remainder + "\n}"
}

fn series_rewrite(program: Program, d: Definition) -> Text {
    file = program.file
    if d.shape or d.result != "Int" or d.body == d.end or word(file, d.body + 1) != "var" or not ir_body_fits(file, d) or not cache_budget(file, d) {
        return ""
    }
    lines = backend_body(program, d).lines
    if len(lines) != 4 or lines[0].op != "var" or lines[1].op != "var" or lines[3].op != "return" {
        return ""
    }
    loop = lines[2]
    n = len(loop.yes)
    test = loop.value
    if loop.op != "while" or n < 2 or n > 3 or not gs_has(["<", "<=", ">", ">="], test.op) {
        return ""
    }
    advance = loop.yes[n - 1]
    var index = lines[0]
    var sum = lines[1]
    if advance.target == sum.target {
        set index = lines[1]
        set sum = lines[0]
    }
    if not cache_integer(sum.value, 0) or not cache_named(lines[3].value, sum.target) {
        return ""
    }
    var compare = test.op
    var bound = test.args[1]
    if not cache_named(test.args[0], index.target) {
        if not cache_named(bound, index.target) {
            return ""
        }
        set compare = reverse_comparison(compare)
        set bound = test.args[0]
    }
    descending = compare == ">" or compare == ">="
    var first = index.value
    var final = bound
    if descending {
        motion = advance.value
        if advance.op != "set" or advance.target != index.target or motion.op != "-" or not cache_named(motion.args[0], index.target) or not cache_integer(motion.args[1], 1) {
            return ""
        }
        set first = bound
        set final = index.value
    } else if not native_advances(advance, index.target) {
        return ""
    }
    last = series_scalar(file, d, final)
    if first.op != "int" or last == "" {
        return ""
    }
    var low = first.number
    if compare == ">" {
        if low == 9223372036854775807 {
            return ""
        }
        set low = low + 1
    }
    if descending and low == 0 {
        return ""
    }
    var update = loop.yes[n - 2]
    filtered = update.op == "if"
    if filtered {
        if n != 2 or compare != "<" or low != 0 or len(update.yes) != 1 or len(update.no) != 0 {
            return ""
        }
        set update = update.yes[0]
    }
    value = update.value
    if update.op != "set" or update.target != sum.target or value.op != "+" and value.op != "-" {
        return ""
    }
    var item = value.args[1]
    if not cache_named(value.args[0], sum.target) {
        if value.op != "+" or not cache_named(item, sum.target) {
            return ""
        }
        set item = value.args[0]
    }
    if n == 3 {
        binding = loop.yes[0]
        if binding.op != "bind" or not cache_named(item, binding.target) {
            return ""
        }
        set item = binding.value
    }
    header = gs_span(file, d.start, d.body + 1) + "\n"
    name = word(file, index.target)
    subtract = value.op == "-"
    if not filtered and low <= 1 {
        moment = series_moment(file, d, index.target, last, compare, item, subtract)
        if moment != "" {
            return gs_trim(fmt_native_source(header + moment))
        }
    }
    if not filtered and low == 0 and compare == "<" and item.op == "%" and cache_named(item.args[0], index.target) and item.args[1].op == "int" {
        formula = series_periods(name, word(file, sum.target), last, item.args[1].number, subtract)
        if formula != "" {
            return header + formula
        }
    }
    var term = series_scalar(file, d, item)
    if cache_named(item, index.target) {
        set term = name
    }
    if term == "" {
        return ""
    }
    if filtered {
        formula = series_filtered(file, index.target, last, loop.yes[0].value, term, value.op)
        if formula == "" {
            return ""
        }
        return gs_trim(fmt_native_source(header + formula))
    }
    return header + series_sum(name, low, last, descending or compare == "<=", descending, subtract, term)
}
