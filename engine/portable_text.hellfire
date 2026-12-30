fn port_text_parts(term: IrTerm, initial: List<IrTerm>, capacity: Int) -> List<IrTerm> {
    if capacity > 1 and term.op == "+" and term.kind == "Text" {
        first = port_text_parts(term.args[0], initial, capacity - 1)
        return port_text_parts(term.args[1], first, capacity - (len(first) - len(initial)))
    }
    return append(initial, term)
}

fn port_piece_kind(file: File, term: IrTerm) -> Text {
    if term.op == "builtin" {
        name = word(file, term.start)
        if name == "slice" {
            return "slice"
        }
        if name == "text" and term.args[0].kind == "Int" {
            return "int"
        }
    }
    return "text"
}

fn port_short_argument(scope: PortScope, term: IrTerm) -> Bool {
    if term.op != "call" or len(term.args) != 1 {
        return false
    }
    arg = term.args[0]
    if arg.kind != "Text" or arg.op != "+" or arg.args[0].op != "+" and arg.args[1].op != "+" {
        return false
    }
    callee = scope.program.definitions[native_lookup(scope.program, word(scope.program.file, term.start))]
    return native_local_text(scope.program, callee, scope.caller)
}

fn port_short_call(scope: PortScope, term: IrTerm) -> PortValue {
    temp = "tmp" + text(term.start)
    result = "t" + text(term.start)
    item = port_text(scope, term.args[0], -1, "&" + temp)
    call = port_op(scope.program, term, [item.value], false)
    var body = "GiTemporary " + temp + ";\n" + item.code + result + " = " + call + ";\n"
    if term.kind == "Text" {
        set body = body + "if (" + result + " == gi_word(&" + temp + ")) " + result + " = gi_bytes(" + temp + ".data, (size_t)" + temp + ".head.length);\n"
    }
    set body = body + "gi_drop(" + item.value + ");\n"
    return PortValue("GiWord " + result + ";\n{\n" + port_indent(body) + "}\n", result, term.kind == "Text", false, false)
}

fn port_text(scope: PortScope, term: IrTerm, move: Int, temporary: Text) -> PortValue {
    program = scope.program
    parts = port_text_parts(term, [], 63)
    first = parts[0]
    moved = move >= 0 and first.op == "local" and first.target == move
    pair = len(parts) == 2 and port_piece_kind(program.file, first) == "text"
    result = "t" + text(term.start)
    pieces = "p" + text(term.start)
    var setup = ""
    var releases = ""
    var prefix = "0"
    var start = 0
    if moved {
        set prefix = port_var(move)
        set start = 1
    } else if pair {
        left = port_value(scope, first, -1)
        set prefix = port_take(left, "Text")
        set setup = left.code
        set start = 1
    }
    count = text(len(parts) - start)
    if not pair {
        set setup = setup + "GiFragment " + pieces + "[" + count + "];\n"
    }
    var i = start
    while i < len(parts) {
        part = parts[i]
        kind = port_piece_kind(program.file, part)
        var terms = part.args
        if kind == "text" {
            set terms = [part]
        }
        var terms_out: List<Text> = []
        var j = 0
        while j < len(terms) {
            item = port_value(scope, terms[j], -1)
            set setup = setup + item.code
            set terms_out = append(terms_out, item.value)
            if item.owned {
                set releases = releases + "gi_drop(" + item.value + ");\n"
            }
            set j = j + 1
        }
        args = ", " + text_join(terms_out, ", ") + ");\n"
        if pair {
            var operation = "gi_add_" + kind
            if kind == "text" {
                set operation = "gi_concat"
            }
            set setup = setup + "GiWord " + result + " = " + operation + "(" + prefix + args
        } else {
            set setup = setup + "gi_piece_" + kind + "(&" + pieces + "[" + text(i - start) + "]" + args
        }
        set i = i + 1
    }
    if not pair {
        set setup = setup + "GiWord " + result + " = gi_build(" + prefix + ", " + pieces + ", " + count + ", " + temporary + ");\n"
    }
    return PortValue(setup + releases, result, true, false, moved)
}
