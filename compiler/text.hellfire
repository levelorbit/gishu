fn native_local_text(program: Program, callee: Definition, caller: Int) -> Bool {
    if callee.result != "Text" and not scalar(callee.result) {
        return false
    }
    roots = native_roots(program, callee.name)
    var i = 0
    while i < len(roots) {
        d = program.definitions[roots[i]]
        if d.body == d.end or d.start == caller {
            return false
        }
        set i = i + 1
    }
    return true
}

fn native_concat(left: Expr, right: Expr) -> Expr {
    var parts = left.parts
    if len(parts) == 0 {
        set parts = [left]
    }
    if len(right.parts) == 0 {
        set parts = append(parts, right)
    } else {
        var index = 0
        while index < len(right.parts) {
            set parts = append(parts, right.parts[index])
            set index = index + 1
        }
    }
    count = len(parts)
    if count > 63 or count == 2 and parts[0].kind == "Text" and parts[1].kind == "Text" {
        pair = left.code + push() + right.code + "mov x1, x0\n" + pop(0)
        code = pair + "bl _gi_add_text\n"
        if count > 63 {
            return native_value("Text", right.after, code)
        }
        return Expr("Text", right.after, code, "", false, parts, false, 0)
    }
    var owned = 0
    var decimal = 0
    var code = ""
    var i = 0
    while i < count {
        item = parts[i]
        if item.loan != "" {
            set code = code + item.loan + push()
        } else {
            set code = code + item.code + push()
        }
        flag = parts[count - i - 1]
        set decimal = decimal * 2
        set owned = owned * 2
        if flag.kind == "Int" {
            set decimal = decimal + 1
        } else if flag.loan == "" {
            set owned = owned + 1
        }
        set i = i + 1
    }
    set code = code + immediate(decimal) + "mov x2, x0\n" + immediate(owned) + "mov x1, x0\n"
    set code = code + "mov x0, #" + text(count) + "\nbl _gi_concat\nadd sp, sp, #" + text(count * 16) + "\n"
    return Expr("Text", right.after, code, "", false, parts, false, 0)
}

fn native_append_text(part: Expr, slot: Int) -> Text {
    suffix = "bl _gi_slice\n"
    end = byte_count(part.code)
    if end >= byte_count(suffix) and slice(part.code, end - byte_count(suffix), end) == suffix {
        args = slice(part.code, 0, end - byte_count(suffix))
        return args + "mov x3, x0\n" + access("ldr", slot) + "bl _gi_add_slice\n"
    }
    if len(part.parts) == 1 and part.parts[0].kind == "Int" {
        return part.parts[0].code + "mov x1, x0\n" + access("ldr", slot) + "bl _gi_add_int\n"
    }
    return part.code + "mov x1, x0\n" + access("ldr", slot) + "bl _gi_add_text\n"
}

fn native_table(program: Program, d: Definition) -> Text {
    matches = native_digits(program, d)
    if len(matches) == 0 {
        return ""
    }
    kernel = matches[0]
    var symbol = "_gi_digits"
    order = native_reorder([kernel.table, 1 - kernel.table])
    if kernel.search {
        set symbol = "_gi_digit_bound"
    } else if kernel.offset == 0 and ir_power(kernel.radix) > 0 {
        return ""
    }
    return order + ir_immediate("x2", kernel.radix) + ir_immediate("x3", kernel.offset) + "b " + symbol + text(kernel.width) + "\n"
}
