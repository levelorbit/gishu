fn fmt_native_parse(file: File, rules: List<Decl>) -> Program {
    var definitions: List<Definition> = []
    var i = 0
    var j = 0
    while word(file, i) != "" {
        if j < len(rules) and i == rules[j].start {
            set i = rules[j].after
            set j = j + 1
        } else {
            imported = word(file, i) == "host" and word(file, i + 1) == "fn"
            if imported {
                set i = i + 1
            }
            d = read_definition(file, i, imported)
            set definitions = append(definitions, d)
            set i = d.end
        }
    }
    if len(definitions) == 0 {
        fail(syn_expected(file, 0, "at least one declaration"))
    }
    return native_layouts(native_unit(file, definitions, native_slots(definitions)))
}

fn fmt_native_statement(s: Text, before: Text, following: Text) -> Bool {
    if s == "var" or s == "set" or s == "while" or s == "return" or s == "fail" or s == "if" and before != "else" {
        return true
    }
    return syn_is_name(s) and before != "var" and before != "set" and before != ":" and (following == "=" or following == ":")
}

fn fmt_native_program(program: Program) -> Text {
    file = program.file
    var marks = fmt_empty(file)
    var parents = check_fill(len(file.tokens), -1)
    var i = 0
    while i < len(program.definitions) {
        d = program.definitions[i]
        if not d.shape and d.body == d.end and d.start > 0 and word(file, d.start - 1) == "host" {
            set marks = put(marks, d.start - 1, "line")
        } else {
            set marks = put(marks, d.start, "section")
        }
        if d.shape {
            var j = 0
            while j < len(d.fields) {
                set marks = put(marks, d.fields[j].position, "line")
                set j = j + 1
            }
        }
        var k = d.start + 2
        var type_levels = 0
        var parent = -1
        while k < d.end {
            s = word(file, k)
            before = word(file, k - 1)
            following = word(file, k + 1)
            if k > d.body and fmt_native_statement(s, before, following) {
                set marks = put(marks, k, "line")
            }
            if s == "<" and before == "List" {
                set type_levels = type_levels + 1
                set marks = put(marks, k, "attach")
                set marks = put(marks, k + 1, "attach")
            } else if s == ">" and type_levels > 0 {
                set type_levels = type_levels - 1
                set marks = put(marks, k, "attach")
            } else if s == "." or before == "." {
                set marks = put(marks, k, "attach")
            } else if s == "-" and not syn_native_value(before) {
                set marks = put(marks, k + 1, "attach")
            } else if s == "(" or s == "[" {
                if s == "(" and syn_is_name(before) and (not reserved(before) or intrinsic(before)) or s == "[" and syn_native_value(before) {
                    set marks = put(marks, k, "attach")
                }
                set parents = put(parents, k, parent)
                set parent = k
            } else if s == ")" or s == "]" {
                if parent < 0 or (s == ")") != (word(file, parent) == "(") {
                    fail(syn_error(file, k, k + 1, "UnexpectedToken", "mismatched delimiters"))
                }
                if s == "]" and k > parent + 1 and marks[parent] != "attach" and fmt_breaks(file, parent + 1) > 0 and fmt_breaks(file, k) > 0 {
                    set marks = put(marks, parent + 1, "indent")
                    set marks = put(marks, k, "dedent")
                }
                set parent = parents[parent]
            } else if s == "," {
                set parents = put(parents, k, parent)
            }
            set k = k + 1
        }
        if parent >= 0 {
            fail(syn_error(file, parent, parent + 1, "UnexpectedToken", "unclosed delimiter"))
        }
        set i = i + 1
    }
    set i = 0
    while i + 1 < len(file.tokens) {
        if word(file, i) == "," and parents[i] >= 0 and marks[parents[i] + 1] == "indent" and fmt_breaks(file, i + 1) > 0 {
            set marks = put(marks, i + 1, "line")
        }
        set i = i + 1
    }
    return fmt_render(file, marks)
}

fn fmt_native_source(source: Text) -> Text {
    file = syn_scan(source, true)
    parts = app_parts(file)
    if len(parts.rules) > 0 {
        return app_format(file, parts)
    }
    return fmt_native_program(fmt_native_parse(file, []))
}
