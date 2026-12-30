fn et_ok(condition: Bool, label: Text) -> Bool {
    if not condition {
        fail("EditorFailed  " + label)
    }
    return true
}

fn et_sample() -> Text {
    header = "label = \"🌱//a/*\" state charge = 4\r\nreserve = 1\nraw := charge - reserve\nready := raw >= 0\n"
    links = "danger := 1 / (charge - 4)\nshortcut := true or danger > 0\ninvariant safe = ready and shortcut\n"
    moves = "step change(delta: Move) {\n  if delta != 0 {\n    next charge = charge + delta\n    emit raw\n  }\n}\n"
    trial = "scenario trial {\n  choose n in -4..0\n  do change(n)\n  expect ready\n}\n"
    search = "simulate search {\n  event change when ready\n  goal = charge == 1\n  minimize = steps\n  heuristic = raw\n}\n"
    return header + links + moves + trial + search + "type Move = -4..1\n"
}

fn et_request(source: Text, method: Text, params: Text) -> Text {
    return index_lsp(source, "untitled:hellfire", "textDocument/" + method, params, gs_native(source))
}

fn et_at(source: Text, method: Text, row: Int, column: Int) -> Text {
    point = "{\"line\":" + text(row) + ",\"character\":" + text(column) + "}"
    return et_request(source, method, "{\"position\":" + point + ",\"context\":{\"includeDeclaration\":true}}")
}

fn et_hover(source: Text, row: Int, column: Int) -> Text {
    reply = et_at(source, "hover", row, column)
    return j_str(j_get(j_get(reply, "contents"), "value"))
}

fn et_format() -> Bool {
    raw = "url=\"https://example.org/*🌱*/\"   x:=1/0  step go(i:Int){if i<0{emit - - i}else{emit [1,2][0]}}"
    expected = "url = \"https://example.org/*🌱*/\"\nx := 1 / 0\n\nstep go(i: Int) {\n    if i < 0 {\n        emit --i\n    } else {\n        emit [1, 2][0]\n    }\n}\n"
    formatted = fmt_source(raw)
    canonical = et_ok(formatted == expected and fmt_source(formatted) == formatted, "canonical formatting with division, escapes and adjacent operators")
    edits = j_array(et_request(raw, "formatting", "{}"))
    complete = et_ok(len(edits) == 1 and j_str(j_get(edits[0], "newText")) == formatted and et_request(formatted, "formatting", "{}") == "[]", "single formatting edit and no redundant changes")
    untyped = et_ok(fmt_source("x=unknown+1") == "x = unknown + 1\n", "formatting precedes name resolution")
    source = et_sample()
    stable = fmt_source(source)
    checked = syn_compile(stable)
    query = et_ok(fmt_source(stable) == stable and checked.decls[10].plan.mode == "shortest" and gs_find(stable, "    event change when ready\n    goal = charge == 1\n    minimize = steps\n    heuristic = raw") >= 0, "plan round trip")
    nested = "type Move=-4..1 fn pair(xs:List<List<Int>>)->Int { return xs[0][1] } step add(by:Move){} simulate p{event add(-4..-1)}"
    explicit = fmt_source(nested)
    return et_ok(fmt_source(explicit) == explicit and gs_find(explicit, "event add(-4..-1)") >= 0 and gs_find(explicit, "fn pair(xs: List<List<Int>>) -> Int") >= 0, "nested types and negative range bounds")
}

fn et_diagnostics() -> Bool {
    recovered = syn_tokens("x = 1 // disallowed\ny = 2 /* disallowed */\nz = \"https://example.org\"", false, true)
    comments = et_ok(len(recovered.tokens) == 10 and word(recovered, 3) == "y" and word(recovered, 6) == "z" and word(recovered, 8) == "\"https://example.org\"", "recover at the next line without treating comment text as code")
    source = "answer = compute()\nfn compute() -> Int { return answer }"
    unit = syn_parse(source)
    graph = CheckProgram(unit, check_names(unit))
    edges = [check_edges(graph, unit.decls[0]), check_edges(graph, unit.decls[1])]
    message = check_cycle(unit, edges, [1, 1])
    issue = index_problem(source, message)
    cycle = et_ok(j_str(j_get(issue, "category")) == "Static" and j_str(j_get(issue, "code")) == "CyclicDependency" and gs_find(message, "answer -> compute -> answer") >= 0, "function-mediated initialization cycle")
    related = j_array(j_get(index_diagnostic("untitled:hellfire", index_lines(source), issue, 1), "relatedInformation"))
    chain = et_ok(len(related) == 2 and gs_find(related[0], "compute") >= 0 and gs_find(related[1], "answer") >= 0, "jump to both dependency sites")
    unused = index_lsp("step idle(unused: Int, _silent: Int) {}", "untitled:hellfire", "diagnostics", "{}", false)
    warnings = j_array(unused)
    return et_ok(len(warnings) == 1 and j_get(warnings[0], "severity") == "2" and j_str(j_get(warnings[0], "code")) == "UnusedLocal", "unused local lint and underscore opt-out")
}

fn et_navigation() -> Bool {
    source = et_sample()
    declaration = et_at(source, "definition", 9, 10)
    expected = "{\"start\":{\"line\":0,\"character\":24},\"end\":{\"line\":0,\"character\":30}}"
    utf16 = et_ok(j_equal(j_get(declaration, "range"), expected) and index_offset(index_lines(source), IndexPosition(0, 10)) == -1, "UTF-16 definition after an astral scalar and CRLF")
    refs = j_array(et_at(source, "references", 0, 24))
    occurrences = et_ok(len(refs) == 6 and refs[0] == declaration, "read and write references in source order")
    alias = et_at(source, "definition", 7, 20)
    forward = et_ok(index_point(j_get(j_get(alias, "range"), "start")) == IndexPosition(24, 5), "forward range name")
    linked = et_hover(source, 3, 0)
    writers = et_ok(gs_find(linked, "Depends on raw") >= 0 and gs_find(linked, "change writes charge on line 10") >= 0, "transitive possible writer on a link")
    step_info = et_hover(source, 19, 9)
    effects = et_ok(gs_find(step_info, "May write charge on line 10") >= 0 and gs_find(step_info, "May emit raw on line 11") >= 0, "nested step effects")
    rules = et_ok(gs_find(et_hover(source, 6, 11), "Requires ready and shortcut") >= 0 and gs_find(et_hover(source, 18, 10), "minimize = steps") >= 0 and gs_find(et_hover(source, 8, 6), "Move (-4..1)") >= 0, "invariant, plan and finite parameter hovers")
    outline = j_array(et_request(source, "documentSymbol", "{}"))
    folds = j_array(et_request(source, "foldingRange", "{}"))
    sections = et_ok(len(outline) == 12 and j_str(j_get(outline[10], "name")) == "search" and len(folds) == 3 and j_get(folds[0], "startLine") == "7" and j_get(folds[0], "endLine") == "12", "declaration outline and folds")
    range = "{\"range\":{\"start\":{\"line\":0,\"character\":8},\"end\":{\"line\":0,\"character\":17}}}"
    tokens = et_request(source, "semanticTokens/range", range)
    styles = et_ok(j_get(tokens, "data") == "[0,8,9,9,0]", "semantic token length in UTF-16")
    return et_ok(et_at(source, "definition", 0, 10) == "null" and et_at(source, "references", 900, 0) == "[]", "invalid positions do not bind unrelated names")
}

fn et_trace(bytecode: Bool) -> Bool {
    unit = ev_engine(syn_compile(et_sample()), bytecode)
    view = tr_static(unit, "ready")
    graph = et_ok(len(view.dependencies) == 1 and len(view.dependents) == 3 and len(view.writers) == 1 and tr_dep_name(unit, view.writers[0]) == "charge", "dependency graph, reverse edges and indirect writers")
    statics = tr_run(unit, "search", false, GsRun("", [], []), true)
    plan = j_get(statics, "plan")
    definition = et_ok(j_get(statics, "timeline") == "[]" and j_str(j_get(j_get(plan, "query"), "objective")) == "minimize_steps" and len(j_array(j_get(statics, "outline"))) == 12, "static query has no execution")
    path = ev_run(unit, "trial", [-4], true)
    run = GsRun("trial", [-4], [path])
    points = tr_timeline(unit, view, run)
    rejected = et_ok(len(points) == 2 and points[0].value == ev_bool(true) and points[1].value == ev_bool(false) and points[1].phase == "rejected" and points[1].tick == 1 and points[1].committed_tick == 0, "rejected candidate and retained committed value")
    last = points[1]
    proposal = et_ok(last.call.name == "change" and gs_span(unit.file, last.start, last.after) == "do change(n)" and len(last.writes) == 1 and last.writes[0].value == ev_int(0) and last.error.code == "InvariantFailed", "jump from an observed value to its step and failing proposal")
    report = tr_json(unit, view, points, -1)
    timeline = j_array(j_get(report, "timeline"))
    actual = j_get(timeline[1], "reads")
    evidence = et_ok(gs_find(actual, "\"raw\"") >= 0 and gs_find(actual, "\"danger\"") < 0 and gs_find(actual, "\"shortcut\"") < 0, "short-circuited reads are absent from actual dependencies")
    lazy = tr_timeline(unit, tr_static(unit, "danger"), run)
    isolated = et_ok(lazy[0].inspection.code == "DivideByZero" and lazy[1].inspection.code == "" and ev_inspect(unit, path.world, "charge", false).value == ev_int(4), "inspection failure leaves execution unchanged")
    local = tr_timeline(unit, tr_static(unit, "change.delta"), run)
    scoped = et_ok(len(local) == 1 and local[0].value == ev_int(-4), "step parameter values")
    branch = ev_driver(unit, path.start, [Call("change", [ev_int(-3)])], true)
    fork = tr_run(unit, "charge", false, GsRun("trial", [-4], [path, branch]), true)
    active = j_array(j_get(fork, "timeline"))
    return et_ok(j_get(fork, "fork_tick") == "0" and len(active) == 2 and j_get(active[1], "value") == "1" and j_get(active[1], "phase") == "\"committed\"", "fork timeline excludes abandoned proposals")
}

fn et_large_file() -> Bool {
    var source = ""
    var i = 0
    while i < 1024 {
        set source = source + "v" + text(i) + " := v" + text(i + 1) + "\n"
        set i = i + 1
    }
    unit = syn_compile(source + "v1024 := count\nstate count = 0\nstep bump() { next count = count + 1 }")
    view = tr_static(unit, "v0")
    return et_ok(len(unit.decls) == 1027 and unit.order == [1025] and len(view.writers) == 1 and unit.decls[view.writers[0].owner].name == "bump", "iterative navigation through a thousand forward declarations")
}

fn et_native_fields() -> Bool {
    fragment = "record Packet{payload:External}"
    shape = et_ok(fmt_native_source(fragment) == "record Packet {\n    payload: External\n}\n" and len(j_array(et_request(fragment, "documentSymbol", "{}"))) == 1, "formatting and outline do not resolve external types")
    definitions = "record Point { x: Int }\nfn project(p: Point, items: List<Point>) -> Int {\n"
    values = "    a = (p).x\n    b = [[p]][0][0].x\n    c = put(items, 0, p)[0].x\n    d = append(items, p)[0].x\n"
    source = definitions + values + "    return a + b + c + d\n}"
    refs = j_array(et_at(source, "references", 0, 15))
    count = et_ok(len(refs) == 5, "record field references through grouped, nested, replaced and appended lists")
    var i = 1
    while i < len(refs) {
        start = index_point(j_get(j_get(refs[i], "range"), "start"))
        target = et_at(source, "definition", start.line, start.column)
        resolved = et_ok(start.line == i + 1 and target == refs[0], "record field resolves to its exact declaration")
        set i = i + 1
    }
    return true
}

fn et_native_application() -> Text {
    header = "optimize low{minimize memory preserve behavior}\r\nrecord Cell{value:Int}\n"
    update = "fn update(c:Cell)->Int{\n    var t=c.value\n    while t<4{\n        set t=t+1\n    }\n    return twice(t)\n}\n"
    rule = "optimize fast{\n    require latency<2 ms\n    maximize throughput\n    preserve behavior\n}\n"
    functions = "fn twice(n:Int)->Int{return n*2}\nfn main(v:Int)->Int{return update(Cell(v))}\n"
    return header + update + rule + functions + "optimize tiny{minimize binary_size preserve behavior}\n"
}

fn et_native_plans() -> Bool {
    source = et_native_application()
    diagnostics = index_lsp(source, "untitled:hellfire", "diagnostics", "{}", gs_native(source))
    clean = et_ok(diagnostics == "[]", "mixed native functions and measurement plans")
    outline = j_array(et_request(source, "documentSymbol", "{}"))
    folds = j_array(et_request(source, "foldingRange", "{}"))
    sections = et_ok(len(outline) == 7 and len(folds) == 2 and j_get(folds[1], "startLine") == "9" and j_get(folds[1], "endLine") == "13", "native and plan folding")
    names = ["low", "Cell", "update", "fast", "twice", "main", "tiny"]
    var i = 0
    while i < len(names) {
        ordered = et_ok(j_str(j_get(outline[i], "name")) == names[i], "mixed declaration order")
        set i = i + 1
    }
    edits = j_array(et_request(source, "formatting", "{}"))
    formatted = j_str(j_get(edits[0], "newText"))
    stable = et_ok(fmt_native_source(formatted) == formatted and et_request(formatted, "formatting", "{}") == "[]" and gs_find(formatted, "require latency < 2ms") >= 0 and gs_find(formatted, "while t < 4 {\n        set t = t + 1") >= 0, "native and measurement format round trip")
    field = et_at(source, "definition", 3, 12)
    caller = et_at(source, "definition", 7, 12)
    sites = et_ok(index_point(j_get(j_get(field, "range"), "start")) == IndexPosition(1, 12) and index_point(j_get(j_get(caller, "range"), "start")) == IndexPosition(14, 3), "field and forward function across optimization declarations")
    refs = j_array(et_at(source, "references", 3, 8))
    bindings = et_ok(len(refs) == 5 and index_point(j_get(j_get(refs[2], "range"), "start")) == IndexPosition(5, 12) and et_hover(source, 5, 12) == "var update.t  Int", "mutable binding in native loop")
    plans = et_ok(gs_find(et_hover(source, 9, 10), "maximize throughput") >= 0 and gs_find(et_hover(source, 10, 13), "nanoseconds") >= 0 and len(j_array(et_at(source, "references", 16, 10))) == 1, "plan and metric hover and trailing plan reference")
    range = "{\"range\":{\"start\":{\"line\":10,\"character\":12},\"end\":{\"line\":10,\"character\":19}}}"
    tokens = et_ok(j_get(et_request(source, "semanticTokens/range", range), "data") == "[10,12,7,4,10]", "measurement tokens after a native function")
    fragment = "record Packet { payload: External }\noptimize tiny{minimize memory preserve behavior}"
    return et_ok(len(j_array(et_request(fragment, "documentSymbol", "{}"))) == 2 and gs_find(fmt_native_source(fragment), "payload: External") >= 0, "incomplete native types retain formatting and outline")
}

fn et_native_plan_trace() -> Bool {
    source = et_native_application()
    outline = gs_native_trace(source, gs_arguments(["trace", "mixed.gi", "--outline", "--json"])).body
    plan = gs_native_trace(source, gs_arguments(["trace", "mixed.gi", "fast", "--json"])).body
    local = gs_native_trace(source, gs_arguments(["trace", "mixed.gi", "update.t", "--json"])).body
    items = j_get(outline, "outline")
    ordered = et_ok(len(j_array(items)) == 7 and j_get(local, "outline") == items and j_get(plan, "outline") == items, "one outline for functions, locals and plans")
    clauses = j_array(j_get(j_get(j_get(plan, "plan"), "optimization"), "clauses"))
    measurement = et_ok(len(clauses) == 2 and j_str(j_get(clauses[0], "expression")) == "latency<2 ms" and j_get(plan, "timeline") == "[]", "static measurement trace")
    deps = j_array(j_get(local, "dependencies"))
    writes = j_array(j_get(local, "writers"))
    refs = et_ok(len(writes) == 1 and len(deps) == 3 and j_str(j_get(deps[1], "name")) == "Cell.value", "mixed native trace retains assignment dependencies")
    site = j_get(writes[0], "span")
    return et_ok(j_num(j_get(site, "start")) == gs_find(source, "set t=") + 4, "write location in the original buffer")
}

fn et_unicode() -> Bool {
    var row = ""
    var i = 0
    while i < 64 {
        set row = row + "é€🌱a"
        set i = i + 1
    }
    source = row + "\r\n" + row + "\r" + row
    editor = index_lines(source)
    trace_lines = tr_lines(source)
    var line = 0
    while line < 3 {
        set i = 0
        while i <= 64 {
            offset = editor.offsets[line] + 10 * i
            width = et_ok(index_column(editor, line, offset) == 5 * i and index_offset(editor, IndexPosition(line, 5 * i)) == offset, "UTF-16 round trip across multibyte characters")
            scalars = et_ok(index_column(trace_lines, line, offset) == 4 * i, "trace columns count Unicode scalars")
            set i = i + 1
        }
        set line = line + 1
    }
    return true
}

fn et_optimization() -> Bool {
    raw = "optimize fast{target=10000 x require latency<10 ms minimize memory preserve=behavior require binary_size<=4 MiB}"
    expected = "optimize fast {\n    target = 10000x\n    require latency < 10ms\n    minimize memory\n    preserve = behavior\n    require binary_size <= 4MiB\n}\n"
    formatted = fmt_source(raw)
    units = et_ok(formatted == expected and fmt_source(formatted) == expected, "hardware units and optimization clause order")
    hardware = syn_compile(formatted)
    plan = hardware.decls[0]
    options = fmt_plan_options(hardware.file, plan)
    styles = index_styles(hardware, SynIndex([], []), false)
    keywords = et_ok(len(options) == 5 and styles[plan.start].class == 8 and styles[options[0].after - 1].class == 10 and styles[options[1].value.start] == IndexStyle(4, 10) and styles[options[3].after - 1].class == 8, "contextual keywords, metrics and unit suffixes")
    description = index_plan_text(hardware, plan, true)
    profile = et_ok(gs_find(description, "require latency < 10ms") >= 0 and gs_find(description, "All steps") < 0 and gs_find(description, "goal =") < 0, "hardware plan has no inferred model settings")
    metric = et_ok(gs_find(et_hover(formatted, 2, 13), "nanoseconds") >= 0 and gs_find(et_hover(formatted, 1, 5), "10000x") >= 0, "measurement and target hover")
    metadata = tr_json_plan(hardware, plan)
    opt = j_get(metadata, "optimization")
    clauses = j_array(j_get(opt, "clauses"))
    evidence = et_ok(j_get(opt, "target") == "10000" and j_get(opt, "preserve") == "true" and len(clauses) == 3 and j_str(j_get(clauses[2], "expression")) == "binary_size <= 4MiB" and j_get(metadata, "inferred") == "false", "trace includes all measurement requirements")
    model = "state score=0 state cost=2 step increment(){next score=score+1 next cost=cost+1} optimize best{depth=4 futures=10 event increment when score<3 maximize score minimize=cost require score>=0}"
    normal = fmt_source(model)
    objectives = et_ok(fmt_source(normal) == normal and gs_find(normal, "    maximize score\n    minimize = cost\n    require score >= 0") >= 0, "model objectives retain order and optional assignment")
    score = et_at(normal, "definition", 12, 14)
    cost = et_at(normal, "definition", 13, 16)
    references = et_ok(index_point(j_get(j_get(score, "range"), "start")) == IndexPosition(0, 6) and index_point(j_get(j_get(cost, "range"), "start")) == IndexPosition(1, 6), "objectives resolve in source order")
    model_view = tr_static(syn_compile(normal), "best")
    readers = et_ok(len(model_view.dependencies) == 5 and len(model_view.writers) == 2, "plan filter, objectives and constraint dependencies")
    goal = "state score=0 step increment(){next score=score+1} optimize best{event increment goal=score==3 minimize moves heuristic=3-score}"
    shortest = fmt_source(goal)
    counter = et_ok(gs_find(et_hover(shortest, 9, 14), "candidate history") >= 0, "implicit move count hover")
    explicit = "state moves = 0\nstep idle() {}\noptimize fast { minimize moves }"
    contextual = et_ok(gs_find(et_hover(explicit, 2, 26), "state moves") >= 0, "explicit state takes precedence over move shorthand")
    return et_ok(gs_find(shortest, "    goal = score == 3\n    minimize moves\n    heuristic = 3 - score") >= 0, "optimization goal with move shorthand and heuristic")
}

fn et_definition_lookup() -> Bool {
    var source = ""
    var names: List<Text> = []
    var i = 0
    while len(names) < 36 {
        name = "method_" + text(i)
        if check_hash(name, 73) == 72 {
            set source = source + "fn " + name + "() -> Int { return " + text(len(names)) + " }\n"
            set names = append(names, name)
        }
        set i = i + 1
    }
    small = analyze(scan("fn add(a: Int, b: Int) -> Int { return a + b }"))
    skipped = et_ok(len(small.slots) == 0 and native_lookup(small, "add") == 0, "a single declaration needs no index")
    cluster = analyze(scan(source))
    wrapped = et_ok(len(cluster.slots) == 73 and cluster.slots[72] == 0 and cluster.slots[0] == 1, "collisions wrap around the end of the table")
    set i = 0
    while i < 600 {
        set source = source + "fn helper_" + text(i) + "() -> Int { return " + text(i) + " }\n"
        set i = i + 1
    }
    program = analyze(scan(source))
    set i = 0
    while i < len(program.definitions) {
        name = program.definitions[i].name
        found = et_ok(native_lookup(program, name) == i and lookup(program.definitions, name) == i, "declaration order survives growth")
        set i = i + 1
    }
    original = native_unit(program.file, program.definitions, [])
    return et_ok(native_lookup(program, "unknown") == -1 and compile_native(program, names[35]) == compile_native(original, names[35]), "identical entry and assembly with indexed and linear lookup")
}

fn gs_editor_tests() -> Text {
    declarations = et_definition_lookup()
    formatting = et_format()
    diagnostics = et_diagnostics()
    navigation = et_navigation()
    fields = et_native_fields()
    native_plans = et_native_plans()
    native_trace = et_native_plan_trace()
    encoding = et_unicode()
    optimization = et_optimization()
    interpreter = et_trace(false)
    bytecode = et_trace(true)
    large = et_large_file()
    return "PASS  Formatting, diagnostics, UTF-16 navigation, dependencies and trace evidence"
}
