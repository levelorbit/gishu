record PortOrder {
    ids: List<Int>,
    guards: List<Int>
}

fn port_guards(program: Program) -> PortOrder {
    var graph: List<List<Int>> = []
    var i = 0
    while i < len(program.definitions) {
        set graph = append(graph, inf_edges(program, program.definitions[i]))
        set i = i + 1
    }
    order = native_order(graph)
    var rank = check_fill(len(order), 0)
    set i = 0
    while i < len(order) {
        set rank = put(rank, order[i], i)
        set i = i + 1
    }
    var guards = check_fill(len(order), 0)
    var distance = check_fill(len(order), 0)
    var cycle_end = -1
    set i = 0
    while i < len(order) {
        id = order[i]
        var j = 0
        var frames = 1
        while j < len(graph[id]) {
            child = graph[id][j]
            if not program.definitions[child].shape {
                if rank[child] >= i {
                    if rank[child] > cycle_end {
                        set cycle_end = rank[child]
                    }
                } else if distance[child] + 1 > frames {
                    set frames = distance[child] + 1
                }
            }
            set j = j + 1
        }
        if i <= cycle_end or frames >= 16 {
            set guards = put(guards, id, 1)
        } else {
            set distance = put(distance, id, frames)
        }
        set i = i + 1
    }
    return PortOrder(order, guards)
}

fn port_driver(program: Program, entry: Text) -> Text {
    d = program.definitions[inf_function(program, entry)]
    if d.body == d.end {
        fail("MissingEntry  Choose an entry with a Hellfire body.")
    }
    var args: List<Text> = []
    var body = "GiArgs cmd = gi_cli(argc, argv);\nif (cmd.count != " + text(len(d.fields) + 1) + ") gi_fault(\"Arity: wrong number of arguments\");\n"
    var releases = ""
    var i = 0
    while i < len(d.fields) {
        p = d.fields[i]
        name = port_var(p.position)
        reader = wire_type(program.file, p.position, p.kind)
        set body = body + "GiWord " + name + " = gi_arg_" + reader + "(cmd.values[" + text(i + 1) + "]);\n"
        set args = append(args, name)
        if p.kind == "Text" {
            set releases = releases + "gi_drop(" + name + ");\n"
        }
        set i = i + 1
    }
    printer = wire_type(program.file, d.start + 1, d.result)
    set body = body + "gi_cli_done(cmd);\nGiWord result = g_" + d.name + "(" + text_join(args, ", ") + ");\n"
    set body = body + releases + "return gi_print_" + printer + "(result);\n"
    return "int main(int argc, char **argv) {\n" + port_indent(body) + "}\n"
}

fn port_source(program: Program, entry: Text, library: Bool, runtime: Text) -> Text {
    verified = native_validate(program)
    roots = native_roots(program, entry)
    traversal = port_guards(program)
    guards = traversal.guards
    aliases = port_aliases(program, roots, traversal)
    var kernels: List<Text> = []
    var i = 0
    while i < len(roots) {
        d = program.definitions[roots[i]]
        var kernel = ""
        if aliases[roots[i]] == roots[i] and d.body != d.end {
            set kernel = port_kernel(program, d)
        }
        set kernels = append(kernels, kernel)
        set i = i + 1
    }
    var active: List<Int> = []
    if entry != "" {
        set active = native_mark(program, roots)
    }
    unit = native_literal_layout(program, active, true)
    pool = port_pool(unit, roots, aliases, kernels)
    var prefix = "/* Hellfire " + gs_version() + " | windows-x64 | C11 */\n"
    if library {
        set prefix = prefix + "#define GI_LIBRARY 1\n"
    } else {
        set prefix = prefix + "#define GI_CLI 1\n"
    }
    var signatures = ""
    var forwards = ""
    var bodies = ""
    var borrowed = check_fill(len(program.definitions), 0)
    var unicode = false
    var normalize = false
    var recursive = false
    var external = library
    set i = 0
    while i < len(roots) {
        id = roots[i]
        d = program.definitions[id]
        visible = library and (entry == "" or d.name == entry)
        if aliases[id] == id {
            if kernels[i] != "" {
                set bodies = bodies + port_signature(d, false, visible) + " {\n" + kernels[i] + "}\n\n"
            } else if d.body != d.end {
                body = port_body(unit, d, guards[id] == 1, visible, pool.sites)
                set bodies = bodies + body.code
                var j = 0
                while j < len(body.borrowed) {
                    set borrowed = put(borrowed, aliases[body.borrowed[j]], 1)
                    set j = j + 1
                }
                set recursive = recursive or guards[id] == 1
                set unicode = unicode or native_has(body.code, "gi_text_lower(") or native_has(body.code, "gi_text_upper(") or native_has(body.code, "gi_text_fold(")
                set normalize = normalize or native_has(body.code, "gi_text_nf")
            } else if d.name == entry {
                fail("MissingEntry  Choose an entry with a Hellfire body.")
            } else {
                set external = true
            }
        }
        set i = i + 1
    }
    set i = 0
    while i < len(roots) {
        id = roots[i]
        d = program.definitions[id]
        visible = library and (entry == "" or d.name == entry)
        if aliases[id] != id {
            set forwards = forwards + port_alias(program, d, program.definitions[aliases[id]], visible)
        } else {
            consumes = native_takes(program, d)
            set signatures = signatures + port_signature(d, consumes, visible) + ";\n"
            if consumes and (visible or borrowed[id] == 1) {
                set signatures = signatures + port_wrapper(d, visible)
            }
        }
        set i = i + 1
    }
    if recursive {
        set prefix = prefix + "#define GI_RECURSION 1\n"
    }
    if external or text_find(bodies, "gi_put(") >= 0 {
        set prefix = prefix + "#define GI_PAIRS 1\n"
    }
    if external or text_find(bodies, " gi_put_scalar(") >= 0 {
        set prefix = prefix + "#define GI_PATCHES 1\n"
    }
    if text_find(bodies, "GI_PACKED(") >= 0 {
        set prefix = prefix + "#define GI_PACKED_RECORDS 1\n"
    }
    if text_find(bodies, "GI_TAGGED(") >= 0 {
        set prefix = prefix + "#define GI_TAGGED_GROUPS 1\n"
    } else if not external and text_find(bodies, "GI_RECORD") < 0 {
        set prefix = prefix + "#define GI_WORD_AGGREGATES 1\n"
    }
    if external or text_find(bodies, " gi_group(") >= 0 {
        set prefix = prefix + "#define GI_GROUPS 1\n"
    }
    if unicode {
        set prefix = prefix + "#define GI_CASEMAP 1\n"
    }
    if normalize {
        set prefix = prefix + "#define GI_NORMALIZE 1\n"
    }
    if not library {
        set bodies = bodies + port_driver(program, entry)
    }
    return prefix + runtime + "\n" + pool.code + "\n" + signatures + forwards + "\n" + bodies
}

fn gs_portable(raw: List<Text>) -> Int {
    if len(raw) != 5 and (len(raw) != 6 or raw[5] != "library") {
        fail("Arguments  Expected a source, display path, entry and portable runtime.")
    }
    reading = gs_filename(raw[2], "")
    source = os_read(raw[1])
    context = gs_filename(raw[2], source)
    file = syn_scan(source, true)
    parts = app_parts(file)
    if parts.model {
        fail("UnsupportedTarget  windows-x64 requires native functions.")
    }
    var program = analyze_file(parts.file, true)
    if len(parts.rules) > 0 {
        set program = app_validate(file, parts, program).program
    }
    library = raw[3] == "" or len(raw) == 6
    if library {
        set program = native_exposed_layouts(program, raw[3])
    }
    return os_print(1, port_source(program, raw[3], library, os_read(raw[4])))
}
