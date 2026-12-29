record SeriesLocal {
    name: Text,
    initial: Text,
    after: Int
}

fn series_local(file: File, start: Int) -> SeriesLocal {
    if word(file, start) == "var" {
        var i = start + 2
        if word(file, i) == ":" and word(file, i + 1) == "Int" {
            set i = i + 2
        }
        if word(file, i) == "=" {
            return SeriesLocal(word(file, start + 1), word(file, i + 1), i + 2)
        }
    }
    return SeriesLocal("", "", 0)
}

fn series_scalar(d: Definition, name: Text) -> Bool {
    if j_int(name) {
        return true
    }
    slot = slot_of(d.fields, name)
    return slot >= 0 and d.fields[slot].kind == "Int"
}

fn series_sum(counter: Text, first: Int, last: Text, inclusive: Bool, descending: Bool, subtract: Bool, term: Text) -> Text {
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
    } else if first != 0 {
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
    if first == 1 {
        set offset = signed + " + "
    } else if first > 1 {
        set offset = signed + " * " + text(first) + " + "
    }
    even = offset + signed + " / 2 * (" + counter + " - 1)"
    odd = offset + signed + " * ((" + counter + " - 1) / 2)"
    return setup + "    if " + counter + " % 2 == 0 {\n        return " + even + "\n    }\n    return " + odd + "\n}"
}

fn series_periods(counter: Text, sum: Text, stop: Text, period: Int, subtract: Bool) -> Text {
    if period < 1 or period > 4294967296 {
        return ""
    }
    var cycle = period / 2 * (period - 1)
    if period % 2 != 0 {
        set cycle = period * ((period - 1) / 2)
    }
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
    contribution = "    return " + sum + op + counter
    before = "(" + counter + " - 1)"
    even = "    if " + counter + " % 2 == 0 {\n    " + contribution + " / 2 * " + before + "\n    }\n"
    return guard + complete + rest + even + contribution + " * (" + before + " / 2)\n}"
}

fn series_rewrite(file: File, d: Definition) -> Text {
    if d.shape or d.result != "Int" or d.body == d.end {
        return ""
    }
    a = series_local(file, d.body + 1)
    if a.after == 0 {
        return ""
    }
    b = series_local(file, a.after)
    loop = b.after
    if loop == 0 or loop + 21 > d.end or word(file, loop) != "while" or word(file, loop + 4) != "{" {
        return ""
    }
    var index = a
    var sum = b
    if word(file, loop + 1) == b.name {
        set index = b
        set sum = a
    }
    if word(file, loop + 1) != index.name or sum.initial != "0" {
        return ""
    }
    compare = word(file, loop + 2)
    bound = word(file, loop + 3)
    var first = index.initial
    var last = bound
    var inclusive = compare == "<="
    var increment = "+"
    if compare == ">" or compare == ">=" {
        set first = bound
        set last = index.initial
        set increment = "-"
        set inclusive = true
    } else if compare != "<" and compare != "<=" {
        return ""
    }
    if not j_int(first) or not series_scalar(d, last) {
        return ""
    }
    var low = j_num(first)
    if compare == ">" {
        if low == 9223372036854775807 {
            return ""
        }
        set low = low + 1
    }
    if increment == "-" and low == 0 {
        return ""
    }
    tail = ["set", index.name, "=", index.name, increment, "1", "}", "return", sum.name, "}"]
    end = d.end - len(tail)
    if not fusion_match(file, end, tail) {
        return ""
    }
    body = loop + 5
    var update = body
    if word(file, body) != "set" {
        set update = end - 6
        if word(file, body + 1) != "=" or update <= body + 2 {
            return ""
        }
    }
    if not fusion_match(file, update, ["set", sum.name, "="]) {
        return ""
    }
    var op = word(file, update + 4)
    var item = update + 5
    var after = end
    if fusion_match(file, end - 2, ["+", sum.name]) {
        set op = "+"
        set item = update + 3
        set after = end - 2
    } else if word(file, update + 3) != sum.name or op != "+" and op != "-" {
        return ""
    }
    if body != update {
        if word(file, item) != word(file, body) or item + 1 != after {
            return ""
        }
        set item = body + 2
        set after = update
    }
    term = word(file, item)
    header = gs_span(file, d.start, d.body + 1) + "\n"
    if item + 3 == after and term == index.name and low == 0 and compare == "<" and word(file, item + 1) == "%" and j_int(word(file, item + 2)) {
        formula = series_periods(index.name, sum.name, last, j_num(word(file, item + 2)), op == "-")
        if formula != "" {
            return header + formula
        }
    }
    if item + 1 != after or term != index.name and not series_scalar(d, term) {
        return ""
    }
    return header + series_sum(index.name, low, last, inclusive, increment == "-", op == "-", term)
}
