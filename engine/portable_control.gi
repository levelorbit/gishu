record PortArray {
    site: Int,
    data: NativeArray
}

record PortScope {
    program: Program,
    guarded: Bool,
    transfer: Int,
    literals: List<Int>,
    caller: Int,
    arrays: List<PortArray>
}

record PortBlock {
    code: Text,
    terminal: Bool
}

fn port_drop(locals: List<Int>, floor: Int, moved: Int) -> Text {
    var out = ""
    var i = len(locals)
    while i > floor {
        set i = i - 1
        if locals[i] >= 0 and locals[i] != moved {
            set out = out + "gi_drop(" + port_var(locals[i]) + ");\n"
        }
    }
    return out
}

fn port_return(scope: PortScope, line: IrStatement, locals: List<Int>) -> Text {
    term = line.value
    if (term.op == "list" and scope.transfer < 0) or (term.op == "record" and native_nested(scope.program, term, scope.transfer) < 0) {
        var live = locals
        var taken: List<Int> = []
        var i = 0
        while i < len(term.args) {
            arg = term.args[i]
            if arg.op == "local" and arg.target != scope.transfer {
                var j = 0
                while j < len(live) and live[j] != arg.target {
                    set j = j + 1
                }
                if j < len(live) {
                    set taken = append(taken, arg.start)
                    set live = put(live, j, -1)
                }
            }
            set i = i + 1
        }
        item = port_construct(scope, term, scope.transfer, -1, -1, taken)
        return port_finish(scope, term, live, item)
    }
    return port_finish(scope, term, locals, port_expression(scope, term, scope.transfer, locals))
}

fn port_finish(scope: PortScope, term: IrTerm, locals: List<Int>, item: PortValue) -> Text {
    var moved = -1
    var value = port_take(item, term.kind)
    if item.moved {
        set moved = scope.transfer
    } else if term.op == "local" and has_id(locals, term.target) {
        set moved = term.target
        set value = item.value
    }
    var out = item.code + "GiWord result = " + value + ";\n" + port_drop(locals, 0, moved)
    if scope.guarded {
        set out = out + "gi_leave();\n"
    }
    return out + "return result;\n"
}

fn port_loop_guard(line: IrStatement, statements: List<IrStatement>, extra: Int, guard: Text) -> Text {
    if extra == 0 {
        return guard
    }
    tests = cache_guard(statements, line, extra)
    if len(tests) == 0 {
        return ""
    }
    check = tests[0]
    return guard + " && !(" + port_var(check.args[0].target) + " " + check.op + " INT64_C(" + text(check.args[1].number) + "))"
}

fn port_range_loop(line: IrStatement, terms: List<Int>) -> Text {
    hits = port_var(terms[0])
    index = port_var(terms[1])
    var upper = port_var(terms[2])
    if terms[3] == 1 {
        set upper = "gi_byte_count(" + upper + ")"
    }
    initial = index + " == 0 && gi_byte_count(" + hits + ") == 0"
    var guard = port_loop_guard(line, line.yes, len(line.yes) - 2, initial)
    if guard == "" {
        return ""
    }
    var scan_code = ""
    tests = cache_guard(line.yes, line, len(line.yes) - 2)
    if len(tests) == 1 {
        test = tests[0]
        match = native_last_match(line, terms, test)
        if len(match) > 0 {
            set guard = initial
            check = port_var(test.args[0].target) + " " + test.op + " INT64_C(" + text(test.args[1].number) + ")"
            row = "gi_at(" + port_var(terms[2]) + ", at - 1)"
            found = "gi_at(" + row + ", " + text(match[2]) + ") == " + port_var(match[1])
            set scan_code = "if (" + check + ") {\n    for (GiWord at = " + upper + "; at; --at) {\n        if (" + found + ") { " + port_var(match[0]) + " = at - 1; break; }\n    }\n}\n"
        }
    }
    body = "GiWord range = gi_range(" + upper + ");\ngi_drop(" + hits + ");\n" + hits + " = range;\n" + index + " = gi_byte_count(range);\n"
    return "if (" + guard + ") {\n" + port_indent(scan_code + body) + "} else "
}

fn port_fast_loop(scope: PortScope, line: IrStatement) -> Text {
    program = scope.program
    if len(scope.arrays) > 0 and line.value.op == "<" and cache_builtin(program.file, line.value.args[1], "len") {
        arg = line.value.args[1].args[0]
        if arg.op == "local" and port_array(scope, arg).width > 0 {
            return ""
        }
    }
    terms = native_progression(program, line)
    if len(terms) == 4 {
        return port_range_loop(line, terms)
    }
    sparse = len(line.yes) == 3
    matches = cache_rows(program, line, sparse)
    if len(matches) != 1 {
        return ""
    }
    pattern = matches[0]
    selection = line.yes[len(line.yes) - 2].yes
    hits = port_var(pattern.hits)
    keys = port_var(pattern.keys)
    bound = port_var(pattern.bound)
    counter = port_var(pattern.counter)
    var guard = counter + " == 0 && gi_byte_count(" + hits + ") == 0"
    var rows = "0"
    if sparse {
        set rows = bound
    } else if pattern.keys != pattern.bound {
        set guard = guard + " && gi_byte_count(" + keys + ") == gi_byte_count(" + bound + ")"
    }
    set guard = port_loop_guard(line, selection, len(selection) - 1, guard)
    if guard == "" {
        return ""
    }
    var body = "GiWord filtered = gi_filter_rows(" + keys + ", " + port_var(pattern.query) + ", " + rows + ");\n"
    set body = body + "gi_drop(" + hits + ");\n" + hits + " = filtered;\n"
    set body = body + counter + " = gi_byte_count(" + bound + ");\n"
    return "if (" + guard + ") {\n" + port_indent(body) + "} else "
}

fn port_iteration(scope: PortScope, line: IrStatement, locals: List<Int>) -> Text {
    mapping = native_translation(scope.program, line)
    if len(mapping) == 0 {
        return port_block(scope, line.yes, locals).code
    }
    read = line.yes[0]
    head = port_block(scope, [read], locals)
    fallback = port_block(scope, line.yes[1].no, locals)
    output = port_var(mapping[0])
    source = port_var(mapping[1])
    var upper = "gi_byte_count(" + source + ")"
    if line.value.args[1].op == "local" {
        set upper = port_var(line.value.args[1].target)
    }
    args = [output, source, upper, "&" + port_var(mapping[2]), "&" + port_var(mapping[3]), text(mapping[4]), text(mapping[5]), text(mapping[6])]
    body = output + " = gi_translate(" + text_join(args, ", ") + ");\ncontinue;\n"
    return head.code + "if (" + port_var(read.target) + " < 128) {\n" + port_indent(body) + "}\n" + fallback.code
}

fn port_assign(scope: PortScope, line: IrStatement) -> Text {
    if cache_named(line.value, line.target) {
        return ""
    }
    item = port_value(scope, line.value, line.target)
    target = port_var(line.target)
    if scalar(line.value.kind) or item.moved {
        return item.code + target + " = " + item.value + ";\n"
    }
    replacement = "r" + text(line.start)
    code = item.code + "GiWord " + replacement + " = " + port_take(item, line.value.kind) + ";\n"
    return code + "gi_drop(" + target + ");\n" + target + " = " + replacement + ";\n"
}

fn port_block(outer: PortScope, lines: List<IrStatement>, initial: List<Int>) -> PortBlock {
    var scope = outer
    program = scope.program
    var locals = initial
    var code = ""
    var terminal = false
    var ranked = -1
    var i = 0
    while i < len(lines) {
        line = native_line(program, lines, i, i == ranked)
        if line.op == "var" and line.value.op == "fill" {
            set i = i + 1
        }
        match = native_rank_at(program, lines, i)
        var array = native_array_binding(program, scope.caller, line)
        if line.op == "bind" and line.value.op == "text" {
            set array = port_digit_table(scope, lines, i)
        }
        if array.width > 0 {
            if not native_linear_table(array) {
                set code = code + port_table(array, line.target)
            }
            arrays = append(scope.arrays, PortArray(line.target, array))
            set scope = PortScope(program, scope.guarded, scope.transfer, scope.literals, scope.caller, arrays)
        } else if len(match) > 0 {
            use = match[0].use
            set ranked = use.branch
            bind = "GiWord GI_UNUSED " + port_var(line.target) + " = "
            digits = match[0].digits
            if len(digits) > 0 {
                base = port_value(scope, use.table, -1)
                args = [base.value, port_var(use.query), text(digits[0]), text(digits[3]), text(digits[2]), "1"]
                set code = code + base.code + bind + "gi_bound_range(" + text_join(args, ", ") + ") - 1;\n"
                if base.owned {
                    set code = code + "gi_drop(" + base.value + ");\n"
                }
            } else {
                set code = code + bind + port_rank(program, match[0].index, port_var(use.query), "1") + " - 1;\n"
            }
        } else if line.op == "return" {
            set code = code + port_return(scope, line, locals)
            set terminal = true
        } else if line.op == "edits" {
            set code = code + port_block(scope, line.yes, locals).code
        } else if line.op == "set" {
            set code = code + port_assign(scope, line)
        } else {
            item = port_value(scope, line.value, -1)
            if line.op == "while" {
                iteration = item.code + "if (!" + item.value + ") break;\n" + port_iteration(scope, line, locals)
                set code = code + port_fast_loop(scope, line) + "for (;;) {\n" + port_indent(iteration) + "}\n"
            } else if line.op == "if" {
                yes = port_block(scope, line.yes, locals)
                no = port_block(scope, line.no, locals)
                set code = code + item.code + "if (" + item.value + ") {\n" + port_indent(yes.code) + "}"
                if len(line.no) > 0 {
                    set code = code + " else {\n" + port_indent(no.code) + "}"
                }
                set code = code + "\n"
                set terminal = yes.terminal and no.terminal
            } else if line.op == "fail" {
                set code = code + item.code + "gi_fail(" + item.value + ");\n"
                set terminal = true
            } else {
                var value = item.value
                if not scalar(line.value.kind) and (line.op == "var" or not item.stable) {
                    set value = port_take(item, line.value.kind)
                    set locals = append(locals, line.target)
                }
                set code = code + item.code + "GiWord GI_UNUSED " + port_var(line.target) + " = " + value + ";\n"
            }
        }
        set i = i + 1
    }
    if not terminal {
        set code = code + port_drop(locals, len(initial), -1)
    }
    return PortBlock(code, terminal)
}

fn port_signature(d: Definition, owned: Bool, visible: Bool) -> Text {
    var args: List<Text> = []
    var i = 0
    while i < len(d.fields) {
        set args = append(args, "GiWord GI_UNUSED " + port_var(d.fields[i].position))
        set i = i + 1
    }
    if len(args) == 0 {
        set args = ["void"]
    }
    var linkage = "GI_LOCAL GiWord g_"
    if d.body == d.end {
        set linkage = "extern GiWord g_"
    } else if owned {
        set linkage = "GI_LOCAL GiWord go_"
    } else if visible {
        set linkage = "GiWord g_"
    }
    return linkage + d.name + "(" + text_join(args, ", ") + ")"
}

fn port_kernel(program: Program, d: Definition) -> Text {
    dispatch = native_dispatch(program, d)
    if len(dispatch) > 0 {
        contents = "    static const unsigned char table[] = {" + native_octets(dispatch, "\n        ") + "\n    };\n"
        return contents + "    return gi_dispatch(table, " + port_var(d.fields[0].position) + ");\n"
    }
    if native_range(program, d) {
        return "    return gi_range(" + port_var(d.fields[0].position) + ");\n"
    }
    contains = native_substring(program, d)
    if len(contains) > 0 {
        inputs = port_var(d.fields[contains[0]].position) + ", " + port_var(d.fields[contains[1]].position)
        if d.result == "Int" {
            return "    return gi_text_find_from(" + inputs + ", 0);\n"
        }
        return "    return gi_contains(" + inputs + ");\n"
    }
    scan_order = native_byte_scan(program, d)
    if len(scan_order) > 0 {
        args = [port_var(d.fields[scan_order[0]].position), port_var(d.fields[scan_order[1]].position), port_var(d.fields[scan_order[2]].position)]
        return "    return gi_scan(" + text_join(args, ", ") + ");\n"
    }
    digits = native_digits(program, d)
    if len(digits) > 0 {
        kernel = digits[0]
        args = [port_var(d.fields[kernel.table].position), port_var(d.fields[1 - kernel.table].position), text(kernel.radix), text(kernel.offset), text(kernel.width)]
        var decoder = "gi_packed"
        if kernel.search {
            set decoder = "gi_upper_bound"
        }
        return "    return " + decoder + "(" + text_join(args, ", ") + ");\n"
    }
    roles = native_filter_roles(program, d)
    if len(roles) > 0 {
        var positions: List<Int> = []
        var i = 0
        while i < len(d.fields) {
            set positions = append(positions, d.fields[i].position)
            set i = i + 1
        }
        return "    return " + port_filter_expression(roles, positions, d.result == "Int") + ";\n"
    }
    return ""
}

fn port_wrapper(d: Definition, visible: Bool) -> Text {
    var args: List<Text> = ["gi_retain(" + port_var(d.fields[0].position) + ")"]
    var j = 1
    while j < len(d.fields) {
        set args = append(args, port_var(d.fields[j].position))
        set j = j + 1
    }
    return port_signature(d, false, visible) + " {\n    return go_" + d.name + "(" + text_join(args, ", ") + ");\n}\n\n"
}

record PortFunction {
    code: Text,
    borrowed: List<Int>
}

fn port_nested_loop(lines: List<IrStatement>, inside: Bool) -> Bool {
    var i = 0
    while i < len(lines) {
        item = lines[i]
        loop = item.op == "while"
        if inside and loop or port_nested_loop(item.yes, inside or loop) or port_nested_loop(item.no, inside) {
            return true
        }
        set i = i + 1
    }
    return false
}

fn port_frequency(d: Definition, rule: Frequency) -> Text {
    limit = port_var(d.fields[rule.parameter].position)
    period = "INT64_C(" + text(rule.period) + ")"
    width = "INT64_C(" + text(rule.width) + ")"
    var code = "if (" + limit + " <= 0) return 0;\nGiWord rest = " + limit + " % " + period + ";\n"
    var tail = "(rest < " + width + " ? rest : " + width + ")"
    if rule.width == 1 {
        set tail = "(rest > INT64_C(" + text(rule.first) + "))"
    }
    set code = code + "GiWord matches = " + limit + " / " + period + " * " + width + " + " + tail + ";\n"
    if rule.inverse {
        return code + "return " + limit + " - matches;\n"
    }
    return code + "return matches;\n"
}

fn port_reduction(d: Definition, sum: ReductionSum) -> Text {
    if sum.period == 1 {
        return "return 0;\n"
    }
    limit = port_var(d.fields[sum.parameter].position)
    first = "INT64_C(" + text(sum.first) + ")"
    var code = "if (" + limit + " <= " + first + ") return 0;\nGiWord n = " + limit + " - " + first + ";\n"
    var count = "n"
    if sum.period > 0 {
        period = "INT64_C(" + text(sum.period) + ")"
        set code = code + "GiWord blocks = n / " + period + ";\nn %= " + period + ";\n"
        set count = "blocks"
    } else {
        set code = code + "if (n > INT64_C(4294967296)) gi_fault(\"Overflow\");\n"
    }
    tail = "(GiWord)(((uint64_t)n * (uint64_t)(n - 1)) >> 1)"
    if sum.first == 0 and sum.period == 0 {
        return code + "return " + tail + ";\n"
    }
    base = "gi_mul(" + count + ", INT64_C(" + text(reduction_factor(sum)) + "))"
    return code + "return gi_add(" + base + ", " + tail + ");\n"
}

fn port_case_table(d: Definition, cases: NativeCases) -> Text {
    table = cases.table[0]
    array = table.array
    size = text(len(array.values))
    var fallback = text(cases.fallback)
    if cases.fallback == -9223372036854775807 - 1 {
        set fallback = "INT64_MIN"
    }
    key = "(uint64_t)" + port_var(d.fields[0].position) + " - UINT64_C(" + text(table.first) + ")"
    code = "uint64_t index = " + key + ";\nif (index >= " + size + ") return " + fallback + ";\n"
    if table.mask > 0 {
        return code + "return (UINT64_C(" + text(table.bits) + ") >> (index << " + text(table.shift) + ")) & " + text(table.mask) + ";\n"
    }
    var width = array.width
    if array.low < 0 {
        set width = -width
    }
    return code + port_table(array, d.start) + "return gi_compact_at(compact" + text(d.start) + ", " + size + ", (GiWord)index, " + text(width) + ");\n"
}

fn port_body(program: Program, d: Definition, guarded: Bool, visible: Bool, literals: List<Int>) -> PortFunction {
    var locals: List<Int> = []
    var transfer = -1
    consumes = native_takes(program, d)
    if consumes {
        set transfer = d.fields[0].position
        set locals = [transfer]
    }
    cases = native_cases(d, native_return_body(program, d))
    if cases.mask > 0 and not guarded {
        key = port_var(d.fields[0].position)
        bit = "(UINT64_C(" + text(cases.mask) + ") >> " + key + ") & 1"
        result = text(cases.fallback) + " ^ ((uint64_t)" + key + " < 63 && (" + bit + "))"
        return PortFunction(port_signature(d, false, visible) + " {\n    return " + result + ";\n}\n\n", [])
    }
    if len(cases.table) > 0 and not guarded {
        decision = port_indent(port_case_table(d, cases))
        return PortFunction(port_signature(d, false, visible) + " {\n" + decision + "}\n\n", [])
    }
    var parsed = cases.body
    if len(parsed.lines) == 7 and d.result == "Int" {
        set parsed = reduction_body(program.file, d, parsed)
    }
    if not guarded and ir_body_fits(program.file, d) {
        set parsed = scalar_records(program, d, native_columns(program, parsed))
    }
    frequencies = reduction_frequency(d, parsed)
    if len(frequencies) == 1 and not guarded {
        formula = port_indent(port_frequency(d, frequencies[0]))
        return PortFunction(port_signature(d, false, visible) + " {\n" + formula + "}\n\n", [])
    }
    sums = reduction_sum(d, parsed)
    if len(sums) == 1 and not guarded {
        formula = port_indent(port_reduction(d, sums[0]))
        return PortFunction(port_signature(d, false, visible) + " {\n" + formula + "}\n\n", [])
    }
    planned = ir_member_plan(program, d, parsed.lines)
    if len(planned) > 0 {
        set parsed = IrBody(parsed.after, planned)
    }
    body = port_block(PortScope(program, guarded, transfer, literals, d.start, []), parsed.lines, locals)
    if parsed.after != d.end or not body.terminal {
        fail(diagnostic(program.file, d.start, "PortableUnsupported  Incomplete checked body for '" + d.name + "'"))
    }
    edges = inf_edges(program, d)
    var borrowed: List<Int> = []
    var boundary = false
    var edge = 0
    while edge < len(edges) {
        callee = program.definitions[edges[edge]]
        if not callee.shape and callee.body == callee.end {
            set boundary = true
        } else if native_takes(program, callee) and native_has(body.code, "g_" + callee.name + "(") {
            set borrowed = append(borrowed, edges[edge])
        }
        set edge = edge + 1
    }
    var out = port_signature(d, consumes, visible) + " {\n"
    if boundary {
        if port_nested_loop(parsed.lines, false) {
            set out = "GI_NOINLINE " + out
        } else {
            set out = "GI_BOUNDARY " + out
        }
    }
    if guarded {
        set out = out + "    if (!gi_enter()) gi_fault(\"StackLimit\");\n"
    }
    return PortFunction(out + port_indent(body.code) + "}\n\n", borrowed)
}
