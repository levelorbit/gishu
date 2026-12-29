fn fmt_breaks(file: File, i: Int) -> Int {
    if i == 0 {
        return 0
    }
    prev = file.tokens[i - 1]
    var cursor = prev.offset + byte_count(prev.spelling)
    after = file.tokens[i].offset
    var breaks = 0
    while cursor < after and breaks < 2 {
        if line_break(file.source, cursor) {
            if byte_at(file.source, cursor) != 10 or cursor == 0 or byte_at(file.source, cursor - 1) != 13 {
                set breaks = breaks + 1
            }
        }
        set cursor = cursor + 1
    }
    return breaks
}

fn fmt_empty(file: File) -> List<Text> {
    var marks: List<Text> = []
    while len(marks) < len(file.tokens) {
        set marks = append(marks, "")
    }
    return marks
}

fn fmt_render(file: File, marks: List<Text>) -> Text {
    var out = ""
    var indent = 0
    var previous = ""
    var i = 0
    while i + 1 < len(file.tokens) {
        token = word(file, i)
        mode = marks[i]
        newline = mode == "line" or mode == "section" or mode == "indent" or mode == "dedent"
        close = token == "}"
        if close or mode == "dedent" {
            set indent = indent - 1
        } else if mode == "indent" {
            set indent = indent + 1
        }
        empty = close and previous == "{"
        if newline or close and not empty {
            if i > 0 {
                set out = out + "\n"
                if mode == "section" or newline and fmt_breaks(file, i) > 1 {
                    set out = out + "\n"
                }
            }
            var j = 0
            while j < indent {
                set out = out + "    "
                set j = j + 1
            }
        } else if i > 0 and not empty and mode != "attach" and previous != "(" and previous != "[" and previous != ".." and token != ")" and token != "]" and token != "," and token != ":" and token != ".." {
            set out = out + " "
        }
        set out = out + token
        if token == "{" {
            set indent = indent + 1
        }
        set previous = token
        set i = i + 1
    }
    return out + "\n"
}

fn fmt_block(tag: Text) -> Bool {
    return tag == "step" or tag == "fn" or tag == "scenario" or tag == "plan"
}

fn fmt_section(tag: Text, previous: Text) -> Text {
    if fmt_block(tag) or fmt_block(previous) or (tag == "invariant") != (previous == "invariant") {
        return "section"
    }
    return "line"
}

fn fmt_plan_options(file: File, d: Decl) -> List<OptClause> {
    plan = d.plan
    var options: List<OptClause> = []
    if d.tag != "plan" {
        return options
    }
    var i = d.start + 3
    if len(plan.events) > 0 {
        set i = plan.events[len(plan.events) - 1].after
    } else {
        while word(file, i) == "depth" or word(file, i) == "futures" {
            set i = i + 3
        }
    }
    var j = 0
    while i < d.after - 1 {
        key = word(file, i)
        var value = gs_none()
        var after = i + 1
        if j < len(plan.opt.clauses) and plan.opt.clauses[j].position == i {
            clause = plan.opt.clauses[j]
            set value = clause.value
            set after = clause.after
            set j = j + 1
        } else if key == "target" {
            set after = i + 4
        } else if key == "preserve" {
            set after = i + 2
            if word(file, i + 1) == "=" {
                set after = i + 3
            }
        } else if key == "goal" {
            set value = plan.goal
            set after = value.after
        } else if key == "heuristic" {
            set value = plan.hint
            set after = value.after
        } else if plan.mode == "shortest" {
            set value = Term("steps", "steps", 0, [], i + 2, i + 3)
            set after = i + 3
        } else {
            set value = plan.score
            set after = value.after
        }
        if after <= i or after >= d.after {
            fail(syn_error(file, i, i + 1, "InvalidPlanSetting", "invalid plan clause"))
        }
        set options = append(options, OptClause(key, value, i, after))
        set i = after
    }
    return options
}

fn fmt_plan_suffix(file: File, clause: OptClause) -> Bool {
    if clause.direction == "target" {
        return true
    }
    last = clause.after - 1
    return opt_factor(word(file, last)) > 0 and digit(byte_at(word(file, last - 1), 0))
}

fn fmt_program(unit: Unit) -> Text {
    file = unit.file
    var marks = fmt_empty(file)
    var terms: List<Term> = []
    var blocks: List<List<Statement>> = []
    var ranges: List<RangeSpec> = []
    var previous = ""
    var i = 0
    while i < len(unit.decls) {
        d = unit.decls[i]
        set marks = put(marks, d.start, fmt_section(d.tag, previous))
        set previous = d.tag
        if d.value.tag != "" {
            set terms = append(terms, d.value)
        }
        if len(d.body) > 0 {
            set blocks = append(blocks, d.body)
        }
        if d.tag == "type" {
            set ranges = append(ranges, d.ranges[0])
        } else if d.tag == "fn" or d.tag == "step" {
            set marks = put(marks, d.position + 1, "attach")
            var j = d.position + 2
            while j < d.after and word(file, j) != "{" {
                s = word(file, j)
                if s == "<" or s == ">" or word(file, j - 1) == "<" {
                    set marks = put(marks, j, "attach")
                }
                set j = j + 1
            }
            if d.tag == "fn" {
                set marks = put(marks, d.value.start - 1, "line")
            }
        } else if d.tag == "scenario" {
            var j = 0
            while j < len(d.params) {
                p = d.params[j]
                set marks = put(marks, p.position - 1, "line")
                set ranges = append(ranges, p.ranges[0])
                set j = j + 1
            }
        } else if d.tag == "plan" {
            var j = d.position + 2
            while word(file, j) == "depth" or word(file, j) == "futures" {
                set marks = put(marks, j, "line")
                set j = j + 3
            }
            set j = 0
            while j < len(d.plan.events) {
                item = d.plan.events[j]
                set marks = put(marks, item.position - 1, "line")
                if len(item.ranges) > 0 {
                    set marks = put(marks, item.position + 1, "attach")
                    var k = 0
                    while k < len(item.ranges) {
                        set ranges = append(ranges, item.ranges[k])
                        set k = k + 1
                    }
                }
                if item.condition.tag != "" {
                    set terms = append(terms, item.condition)
                }
                set j = j + 1
            }
            options = fmt_plan_options(file, d)
            set j = 0
            while j < len(options) {
                option = options[j]
                set marks = put(marks, option.position, "line")
                if fmt_plan_suffix(file, option) {
                    set marks = put(marks, option.after - 1, "attach")
                }
                if option.value.tag != "" {
                    set terms = append(terms, option.value)
                }
                set j = j + 1
            }
        }
        set i = i + 1
    }
    set i = 0
    while i < len(ranges) {
        r = ranges[i]
        if word(file, r.start) == "-" {
            set marks = put(marks, r.start + 1, "attach")
        }
        if word(file, r.after - 2) == "-" {
            set marks = put(marks, r.after - 1, "attach")
        }
        set i = i + 1
    }
    set i = 0
    while i < len(blocks) {
        lines = blocks[i]
        var j = 0
        while j < len(lines) {
            line = lines[j]
            set marks = put(marks, line.start, "line")
            if line.tag == "do" {
                set marks = put(marks, line.position + 1, "attach")
            }
            if len(line.yes) > 0 {
                set blocks = append(blocks, line.yes)
            }
            if len(line.no) > 0 {
                set blocks = append(blocks, line.no)
            }
            var k = 0
            while k < len(line.args) {
                set terms = append(terms, line.args[k])
                set k = k + 1
            }
            set j = j + 1
        }
        set i = i + 1
    }
    set i = 0
    while i < len(terms) {
        node = terms[i]
        if node.tag == "unary" and node.op == "-" or node.tag == "call" {
            set marks = put(marks, node.start + 1, "attach")
        } else if node.tag == "index" {
            set marks = put(marks, node.args[0].after, "attach")
        } else if node.tag == "list" and fmt_breaks(file, node.start + 1) > 0 and fmt_breaks(file, node.after - 1) > 0 {
            set marks = put(marks, node.start + 1, "indent")
            set marks = put(marks, node.after - 1, "dedent")
            var row = 1
            while row < len(node.args) {
                position = node.args[row].start
                if fmt_breaks(file, position) > 0 {
                    set marks = put(marks, position, "line")
                }
                set row = row + 1
            }
        }
        var j = 0
        while j < len(node.args) {
            set terms = append(terms, node.args[j])
            set j = j + 1
        }
        set i = i + 1
    }
    return fmt_render(file, marks)
}

fn fmt_source(source: Text) -> Text {
    return fmt_program(syn_parse(source))
}
