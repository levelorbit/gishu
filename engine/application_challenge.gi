record ChallengeHint {
    name: Text,
    kind: Text,
    value: Text
}

fn challenge_label(file: File, term: IrTerm) -> Text {
    if term.op == "local" {
        return word(file, term.target)
    }
    if len(term.args) == 1 or cache_builtin(file, term, "byte_at") or cache_builtin(file, term, "text_find") {
        return challenge_label(file, term.args[0])
    }
    return ""
}

fn challenge_byte(offset: Int, value: Int) -> Text {
    if offset > 128 or value == 0 or value > 244 {
        return ""
    }
    var code = value
    var position = offset
    if value >= 128 and value < 192 {
        if offset == 0 {
            return ""
        }
        set position = offset - 1
    } else if value >= 240 {
        set code = (value - 240) * 262144
        if code == 0 {
            set code = 65536
        }
    } else if value >= 224 {
        set code = (value - 224) * 4096
        if code == 0 {
            set code = 2048
        }
    } else if value >= 194 {
        set code = (value - 192) * 64
    } else if value >= 192 {
        return ""
    }
    probe = text_repeat("x", position) + os_scalar(code)
    if probe == "-" {
        return "-x"
    }
    return probe
}

fn challenge_text(file: File, other: IrTerm, value: Int, label: Text, prior: List<ChallengeHint>) -> List<ChallengeHint> {
    var hints = prior
    if cache_builtin(file, other, "byte_at") and other.args[1].op == "int" {
        probe = challenge_byte(other.args[1].number, value)
        if probe != "" {
            set hints = append(hints, ChallengeHint(label, "Text", probe))
        }
    } else if value <= 128 and (cache_builtin(file, other, "len") or cache_builtin(file, other, "byte_count")) and other.args[0].kind == "Text" {
        set hints = append(hints, ChallengeHint(label, "Text", text_repeat("x", value)))
        set hints = append(hints, ChallengeHint(label, "Text", text_repeat("x", value + 1)))
        if value > 0 {
            set hints = append(hints, ChallengeHint(label, "Text", text_repeat("x", value - 1)))
        }
    } else if value <= 128 and cache_builtin(file, other, "text_find") and other.args[1].op == "text" {
        raw = word(file, other.args[1].start)
        if byte_count(raw) <= 512 {
            pattern = syn_decode(raw)
            if pattern != "" and pattern != "-" and gs_find(pattern, os_scalar(0)) < 0 {
                var filler = "x"
                if byte_at(pattern, 0) == 120 {
                    set filler = "y"
                }
                set hints = append(hints, ChallengeHint(label, "Text", text_repeat(filler, value) + pattern))
                set hints = append(hints, ChallengeHint(label, "Text", text_repeat(filler, value + 1) + pattern))
            }
        }
    }
    return hints
}

fn challenge_term(file: File, term: IrTerm, name: Text, prior: List<ChallengeHint>) -> List<ChallengeHint> {
    if len(prior) >= 128 {
        return prior
    }
    if term.op == "int" {
        return append(prior, ChallengeHint(name, "Int", text(term.number)))
    }
    if term.op == "neg" and term.args[0].op == "int" {
        return append(prior, ChallengeHint(name, "Int", text(-term.args[0].number)))
    }
    if term.op == "text" {
        raw = word(file, term.start)
        if byte_count(raw) <= 512 {
            value = syn_decode(raw)
            if value != "-" and gs_find(value, os_scalar(0)) < 0 {
                return append(prior, ChallengeHint(name, "Text", value))
            }
        }
        return prior
    }
    var hints = prior
    var i = 0
    while i < len(term.args) and len(hints) < 128 {
        arg = term.args[i]
        var label = name
        if len(term.args) == 2 {
            other = term.args[1 - i]
            set label = challenge_label(file, other)
            if arg.op == "int" {
                set hints = challenge_text(file, other, arg.number, label, hints)
            }
        }
        set hints = challenge_term(file, arg, label, hints)
        set i = i + 1
    }
    return hints
}

fn challenge_lines(file: File, lines: List<IrStatement>, prior: List<ChallengeHint>) -> List<ChallengeHint> {
    var hints = prior
    var i = 0
    while i < len(lines) and len(hints) < 128 {
        line = lines[i]
        if line.value.kind == "Bool" {
            set hints = challenge_term(file, line.value, "", hints)
        }
        set hints = challenge_lines(file, line.yes, hints)
        set hints = challenge_lines(file, line.no, hints)
        set i = i + 1
    }
    return hints
}

fn challenge_hints(program: Program, entry: Text, focus: Text) -> List<ChallengeHint> {
    roots = native_roots(program, entry)
    var hints: List<ChallengeHint> = []
    if focus != "" {
        d = app_entry(program, focus)
        set hints = challenge_lines(program.file, backend_body(program, d).lines, hints)
    }
    var i = 0
    while i < len(roots) and len(hints) < 128 {
        d = program.definitions[roots[i]]
        if d.name != focus and not d.shape and d.body != d.end {
            set hints = challenge_lines(program.file, backend_body(program, d).lines, hints)
        }
        set i = i + 1
    }
    return hints
}

fn challenge_add(values: List<Text>, item: Text) -> List<Text> {
    if gs_has(values, item) {
        return values
    }
    return append(values, item)
}

fn challenge_values(field: Binding, hints: List<List<ChallengeHint>>) -> List<Text> {
    if field.kind == "Bool" {
        return ["false", "true"]
    }
    var values = ["0"]
    if field.kind == "Text" {
        set values = [""]
    }
    var pass = 0
    while pass < 2 {
        var i = 0
        while i < 128 {
            var side = 0
            while side < len(hints) {
                if i < len(hints[side]) {
                    hint = hints[side][i]
                    if field.kind == hint.kind and (hint.name == field.name) == (pass == 0) {
                        set values = challenge_add(values, hint.value)
                    }
                }
                set side = side + 1
            }
            set i = i + 1
        }
        set pass = pass + 1
    }
    var extras = ["a", " ", "🙂", "a,b", "0", "A", "a\nb"]
    if field.kind == "Int" {
        n = len(values)
        var i = 0
        while i < n {
            value = j_num(values[i])
            if value < 9223372036854775807 {
                set values = challenge_add(values, text(value + 1))
            }
            if value > -9223372036854775807 - 1 {
                set values = challenge_add(values, text(value - 1))
            }
            set i = i + 1
        }
        set extras = ["2", "-2", "9223372036854775807", "-9223372036854775808"]
    }
    var i = 0
    while i < len(extras) {
        set values = challenge_add(values, extras[i])
        set i = i + 1
    }
    return values
}

fn challenge_tuple(choices: List<List<Text>>, number: Int) -> List<Text> {
    var n = number
    var offset = 0
    var tuple: List<Text> = []
    var i = 0
    while i < len(choices) {
        width = len(choices[i])
        index = n % width
        set tuple = append(tuple, choices[i][(index + offset) % width])
        set offset = index
        set n = n / width
        set i = i + 1
    }
    return tuple
}

fn app_comparison_schedule(folder: Text, program: Program, entry: Definition, args: GsArgs) -> AppSchedule {
    if not gs_flag(args, "challenge") {
        return app_schedule(folder, entry, args, false)
    }
    file = syn_scan(os_read(folder + "/1.gi"), true)
    other = app_check(file, app_parts(file)).program
    target = gs_option(args, "candidate-entry", entry.name)
    var focus = gs_opt(args, "without")
    if args.action == "explain" {
        owner = program.definitions[inf_target(program, gs_opt(args, "why")).owner]
        if not owner.shape {
            set focus = owner.name
        }
    }
    hints = [challenge_hints(program, entry.name, focus), challenge_hints(other, target, "")]
    var choices: List<List<Text>> = []
    var total = "1"
    var defaults: List<Text> = []
    var i = 0
    while i < len(entry.fields) {
        values = challenge_values(entry.fields[i], hints)
        set choices = append(choices, values)
        set defaults = append(defaults, values[0])
        set total = vr_mul(total, text(len(values)))
        set i = i + 1
    }
    domain = app_domain(entry, args, defaults)
    count = vr_to_int(vr_min(total, text(gs_number(args, "cases", 100))))
    return AppSchedule(domain, [domain.values], false, total, count, choices)
}
