record ByteRole {
    target: Int,
    role: Text
}

fn byte_role(file: File, facts: List<ByteRole>, term: IrTerm) -> Text {
    if term.op == "local" {
        var i = len(facts)
        while i > 0 {
            set i = i - 1
            if facts[i].target == term.target {
                return facts[i].role
            }
        }
        return ""
    }
    if cache_integer(term, 0) {
        return "zero"
    }
    if cache_integer(term, 1) {
        return "one"
    }
    if cache_builtin(file, term, "byte_count") {
        base = byte_role(file, facts, term.args[0])
        if base == "source" {
            return "size"
        }
        if base == "part" {
            return "width"
        }
        return ""
    }
    if term.op != "+" and term.op != "-" and not cache_builtin(file, term, "byte_at") {
        return ""
    }
    a = byte_role(file, facts, term.args[0])
    b = byte_role(file, facts, term.args[1])
    if term.op == "+" {
        if a == "row" or b == "row" {
            var other = b
            if b == "row" {
                set other = a
            }
            if other == "column" {
                return "offset"
            }
            if other == "width" {
                return "past"
            }
            if other == "final" {
                return "back"
            }
        }
        if a == "column" and b == "one" or b == "column" and a == "one" {
            return "next_column"
        }
    } else if term.op == "-" {
        if a == "size" and b == "width" {
            return "end"
        }
        if a == "width" and b == "one" {
            return "final"
        }
        if a == "past" and b == "one" {
            return "back"
        }
    } else if a == "source" {
        if b == "row" {
            return "first_byte"
        }
        if b == "offset" {
            return "body_byte"
        }
        if b == "back" {
            return "last_byte"
        }
    } else if a == "part" {
        if b == "zero" {
            return "head"
        }
        if b == "column" {
            return "middle"
        }
        if b == "final" {
            return "tail"
        }
    }
    return ""
}

fn byte_compare(file: File, facts: List<ByteRole>, value: IrTerm, op: Text, a: Text, b: Text) -> Bool {
    reverse = op == "<" and value.op == ">" or op == "<=" and value.op == ">="
    if not reverse and value.op != op {
        return false
    }
    left = byte_role(file, facts, value.args[0])
    right = byte_role(file, facts, value.args[1])
    return not reverse and left == a and right == b or (reverse or op == "==" or op == "!=") and left == b and right == a
}

fn byte_success(line: IrStatement, row: Int) -> Bool {
    if line.op != "if" or len(line.no) != 0 or len(line.yes) != 1 or line.yes[0].op != "return" {
        return false
    }
    output = line.yes[0].value
    if row < 0 {
        return output.op == "bool" and output.number == 1
    }
    if row == 0 {
        return cache_integer(output, 0)
    }
    return cache_named(output, row)
}

fn byte_miss(line: IrStatement, index: Bool) -> Bool {
    if line.op != "return" {
        return false
    }
    if index {
        return line.value.op == "neg" and cache_integer(line.value.args[0], 1)
    }
    return line.value.op == "bool" and line.value.number == 0
}

fn byte_span(file: File, facts: List<ByteRole>, lines: List<IrStatement>, first: Int, suffix: Bool, hit_row: Int) -> Bool {
    if len(lines) != 3 or lines[0].op != "var" or not cache_integer(lines[0].value, first) or not byte_success(lines[2], hit_row) {
        return false
    }
    inner = lines[1]
    index = lines[0].target
    if inner.op != "while" or inner.value.op != "and" or len(inner.yes) != 1 or not native_advances(inner.yes[0], index) {
        return false
    }
    cols = append(facts, ByteRole(index, "column"))
    if not byte_compare(file, cols, inner.value.args[1], "==", "body_byte", "middle") {
        return false
    }
    test = inner.value.args[0]
    hit = lines[2].value
    if byte_compare(file, cols, test, "<", "column", "width") and byte_compare(file, cols, hit, "==", "column", "width") {
        return true
    }
    if not suffix {
        return false
    }
    bound = byte_compare(file, cols, test, "<", "next_column", "width") or byte_compare(file, cols, test, "<", "column", "final")
    return bound and (byte_compare(file, cols, hit, "==", "next_column", "width") or byte_compare(file, cols, hit, "==", "column", "final"))
}

fn byte_candidates(file: File, facts: List<ByteRole>, loop: IrStatement, row: Int, single: Bool, skip_last: Bool, hit_row: Int) -> Bool {
    if loop.op != "while" or not byte_compare(file, facts, loop.value, "<=", "row", "end") {
        return false
    }
    body = loop.yes
    if len(body) < 2 or not native_advances(body[len(body) - 1], row) {
        return false
    }
    if len(body) == 4 and not single {
        return byte_span(file, facts, [body[0], body[1], body[2]], 0, false, hit_row)
    }
    gate = body[0]
    if len(body) != 2 or gate.op != "if" or len(gate.no) != 0 {
        return false
    }
    var probe = gate.value
    var last = false
    if probe.op == "and" and not single {
        set last = byte_compare(file, facts, probe.args[1], "==", "last_byte", "tail")
        if not last {
            return false
        }
        set probe = probe.args[0]
    }
    if not byte_compare(file, facts, probe, "==", "first_byte", "head") {
        return false
    }
    if single {
        return byte_success(gate, hit_row)
    }
    return byte_span(file, facts, gate.yes, 1, last and skip_last, hit_row)
}

fn byte_search_loop(file: File, lines: List<IrStatement>, source: Int, part: Int, index: Bool) -> Bool {
    if len(lines) < 3 or not byte_miss(lines[len(lines) - 1], index) {
        return false
    }
    var facts = [ByteRole(source, "source"), ByteRole(part, "part")]
    var row = -1
    var hit_row = -1
    var empty = -1
    if index {
        set empty = 0
    }
    var nonempty = false
    var single = false
    var i = 0
    while i + 2 < len(lines) {
        line = lines[i]
        if line.op == "bind" {
            role = byte_role(file, facts, line.value)
            if role != "size" and role != "width" and role != "end" and not (nonempty and (role == "head" or role == "tail" or role == "final")) {
                return false
            }
            set facts = append(facts, ByteRole(line.target, role))
        } else if line.op == "var" and row < 0 and cache_integer(line.value, 0) {
            set row = line.target
            if index {
                set hit_row = row
            }
            set facts = append(facts, ByteRole(row, "row"))
        } else if byte_success(line, empty) and byte_compare(file, facts, line.value, "==", "width", "zero") {
            set nonempty = true
        } else if row >= 0 and nonempty and line.op == "if" and len(line.no) == 0 and byte_compare(file, facts, line.value, "==", "width", "one") {
            if len(line.yes) != 2 or not byte_miss(line.yes[1], index) or not byte_candidates(file, facts, line.yes[0], row, true, false, hit_row) {
                return false
            }
            set single = true
        } else {
            return false
        }
        set i = i + 1
    }
    loop = lines[i]
    if row < 0 or not nonempty and len(loop.yes) != 4 {
        return false
    }
    return byte_candidates(file, facts, loop, row, false, single, hit_row)
}

fn native_find_test(file: File, test: IrTerm) -> List<IrTerm> {
    if test.op != ">=" and test.op != ">" and test.op != "!=" and test.op != "<=" and test.op != "<" {
        return []
    }
    var call = test.args[0]
    var bound = test.args[1]
    var op = test.op
    if call.op != "builtin" {
        set call = test.args[1]
        set bound = test.args[0]
        if op == "<=" {
            set op = ">="
        } else if op == "<" {
            set op = ">"
        } else if op != "!=" {
            return []
        }
    }
    if not cache_builtin(file, call, "text_find") and not (cache_builtin(file, call, "text_find_from") and cache_integer(call.args[2], 0)) {
        return []
    }
    if op == ">=" and cache_integer(bound, 0) or (op == "!=" or op == ">") and bound.op == "neg" and cache_integer(bound.args[0], 1) {
        return [call.args[0], call.args[1]]
    }
    return []
}

fn native_substring(program: Program, d: Definition) -> List<Int> {
    if d.shape or not scalar(d.result) or len(d.fields) != 2 or d.fields[0].kind != "Text" or d.fields[1].kind != "Text" or d.body == d.end or not ir_body_fits(program.file, d) {
        return []
    }
    lines = backend_body(program, d).lines
    a = d.fields[0].position
    b = d.fields[1].position
    if d.result == "Bool" and len(lines) == 1 and lines[0].op == "return" {
        args = native_find_test(program.file, lines[0].value)
        if len(args) == 2 {
            if cache_named(args[0], a) and cache_named(args[1], b) {
                return [0, 1]
            }
            if cache_named(args[0], b) and cache_named(args[1], a) {
                return [1, 0]
            }
        }
    } else if byte_search_loop(program.file, lines, a, b, d.result == "Int") {
        return [0, 1]
    } else if byte_search_loop(program.file, lines, b, a, d.result == "Int") {
        return [1, 0]
    }
    return []
}

fn native_byte_scan(program: Program, d: Definition) -> List<Int> {
    if d.shape or d.body == d.end or d.result != "Int" or len(d.fields) != 3 or d.end - d.body > 128 {
        return []
    }
    var source = 0
    while source < 3 and d.fields[source].kind == "Int" {
        set source = source + 1
    }
    if source == 3 or d.fields[source].kind != "Text" {
        return []
    }
    a = (source + 1) % 3
    b = (source + 2) % 3
    if d.fields[a].kind != "Int" or d.fields[b].kind != "Int" {
        return []
    }
    file = program.file
    lines = backend_body(program, d).lines
    if len(lines) < 3 or len(lines) > 4 {
        return []
    }
    var facts = [ByteRole(d.fields[source].position, "source")]
    var row = -1
    var start = a
    var value = b
    var i = 0
    while i + 2 < len(lines) {
        line = lines[i]
        if line.op == "var" and row < 0 {
            if cache_named(line.value, d.fields[b].position) {
                set start = b
                set value = a
            } else if not cache_named(line.value, d.fields[a].position) {
                return []
            }
            set row = line.target
            set facts = append(facts, ByteRole(row, "row"))
        } else if line.op == "bind" and byte_role(file, facts, line.value) == "size" {
            set facts = append(facts, ByteRole(line.target, "size"))
        } else {
            return []
        }
        set i = i + 1
    }
    loop = lines[i]
    if row < 0 or loop.op != "while" or lines[i + 1].op != "return" or not cache_named(lines[i + 1].value, row) {
        return []
    }
    set facts = append(facts, ByteRole(d.fields[value].position, "target"))
    var bound = loop.value
    if len(loop.yes) == 1 and bound.op == "and" {
        if not byte_compare(file, facts, bound.args[1], "!=", "first_byte", "target") {
            return []
        }
        set bound = bound.args[0]
    } else if len(loop.yes) == 2 {
        hit = loop.yes[0]
        if hit.op != "if" or len(hit.no) != 0 or len(hit.yes) != 1 or hit.yes[0].op != "return" or not cache_named(hit.yes[0].value, row) or not byte_compare(file, facts, hit.value, "==", "first_byte", "target") {
            return []
        }
    } else {
        return []
    }
    if not byte_compare(file, facts, bound, "<", "row", "size") or not native_advances(loop.yes[len(loop.yes) - 1], row) {
        return []
    }
    return [source, start, value]
}

fn native_reorder(roles: List<Int>) -> Text {
    if len(roles) == 2 {
        if roles[0] == 0 {
            return ""
        }
        return "mov x8, x0\nmov x0, x1\nmov x1, x8\n"
    }
    if roles[0] == 0 and roles[1] == 1 {
        return ""
    }
    return "mov x8, x" + text(roles[0]) + "\nmov x9, x" + text(roles[1]) + "\nmov x2, x" + text(roles[2]) + "\nmov x0, x8\nmov x1, x9\n"
}
