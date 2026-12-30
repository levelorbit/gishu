fn app_capacity_name(file: File, term: IrTerm) -> Text {
    if term.op == "field" {
        return app_capacity_name(file, term.args[0]) + "." + word(file, term.start)
    }
    return word(file, term.start)
}

fn app_capacity_hint(file: File, items: IrStatement, writer: IrStatement, loop: IrStatement) -> Text {
    if items.op != "var" or items.value.op != "list" or len(items.value.args) != 0 or writer.op != "var" or not cache_integer(writer.value, 0) {
        return ""
    }
    terms = app_induction(loop)
    if len(terms) == 0 or terms[0].target != writer.target {
        return ""
    }
    limit = terms[1]
    var bound = limit
    if cache_builtin(file, limit, "len") or cache_builtin(file, limit, "byte_count") {
        set bound = limit.args[0]
    }
    if not cache_stable(bound, loop) {
        return ""
    }
    var i = 0
    var pushed = false
    while i + 1 < len(loop.yes) {
        line = loop.yes[i]
        if line.op == "set" and line.target == items.target and not pushed {
            addition = line.value
            if not cache_builtin(file, addition, "append") or not cache_named(addition.args[0], items.target) or native_reads(addition.args[1], items.target) {
                return ""
            }
            set pushed = true
        } else if line.op != "bind" or native_reads(line.value, items.target) {
            return ""
        }
        set i = i + 1
    }
    if not pushed {
        return ""
    }
    name = word(file, items.target)
    var n = app_capacity_name(file, bound)
    if limit.op == "builtin" {
        set n = word(file, limit.start) + "(" + n + ")"
    }
    reserve_list = "set " + name + " = reserve(" + name + ", " + n + ")"
    if limit.op == "int" {
        if limit.number <= 4 or limit.number > 65536 {
            return ""
        }
        return reserve_list
    }
    return "if " + n + " > 4 and " + n + " <= 65536 { " + reserve_list + " }"
}

fn app_capacity(file: File, lines: List<IrStatement>, edits: List<AppEdit>) -> List<AppEdit> {
    var changes = edits
    var i = 0
    while i < len(lines) {
        line = lines[i]
        if i >= 2 and line.op == "while" {
            var a = lines[i - 2]
            var b = lines[i - 1]
            if b.value.op == "list" {
                set a = lines[i - 1]
                set b = lines[i - 2]
            }
            hint = app_capacity_hint(file, a, b, line)
            if hint != "" {
                set changes = append(changes, AppEdit(line.start, line.start, hint))
            }
        }
        if len(line.yes) > 0 {
            set changes = app_capacity(file, line.yes, changes)
        }
        if len(line.no) > 0 {
            set changes = app_capacity(file, line.no, changes)
        }
        set i = i + 1
    }
    return changes
}
