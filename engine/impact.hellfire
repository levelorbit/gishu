record ImpactMask {
    position: Int,
    field: Int,
    helper: Text
}

fn impact_term(term: IrTerm, mask: ImpactMask, prior: List<AppEdit>) -> List<AppEdit> {
    var edits = prior
    if mask.field < 0 and term.op == "local" and term.target == mask.position {
        set edits = cache_insert(edits, AppEdit(term.start, term.start, mask.helper + "("))
        return cache_insert(edits, AppEdit(term.start + 1, term.start + 1, ")"))
    }
    if mask.field >= 0 and term.op == "record" and term.target == mask.position {
        var start = term.start + 2
        if mask.field > 0 {
            set start = term.args[mask.field - 1].after + 1
        }
        after = term.args[mask.field].after
        set edits = cache_insert(edits, AppEdit(start, start, mask.helper + "("))
        set edits = cache_insert(edits, AppEdit(after, after, ")"))
    }
    var i = 0
    while i < len(term.args) {
        set edits = impact_term(term.args[i], mask, edits)
        set i = i + 1
    }
    return edits
}

fn impact_lines(lines: List<IrStatement>, mask: ImpactMask, prior: List<AppEdit>) -> List<AppEdit> {
    var edits = prior
    var i = 0
    while i < len(lines) {
        line = lines[i]
        set edits = impact_term(line.value, mask, edits)
        set edits = impact_lines(line.yes, mask, edits)
        set edits = impact_lines(line.no, mask, edits)
        set i = i + 1
    }
    return edits
}

fn impact_seed(program: Program, kind: Text, level: Int) -> Text {
    value = cache_seed(kind)
    if value != "" {
        return value
    }
    id = native_lookup(program, kind)
    if id < 0 or level > 8 {
        fail("UnsupportedMutation  Choose a scalar, list or a field of this record.")
    }
    d = program.definitions[id]
    var parts: List<Text> = []
    var i = 0
    var size = 0
    while i < len(d.fields) {
        child = impact_seed(program, d.fields[i].kind, level + 1)
        set size = size + byte_count(child) + 2
        if size > 1024 {
            fail("UnsupportedMutation  The replacement is too large. Choose a field of this record.")
        }
        set parts = append(parts, child)
        set i = i + 1
    }
    return d.name + "(" + text_join(parts, ", ") + ")"
}

fn impact_mutation(folder: Text, name: Text, kind: Text, value: Text, count: Int) -> Bool {
    data = "{\"symbol\":" + j_quote(name) + ",\"kind\":" + j_quote(kind) + ",\"replacement\":" + j_quote(value) + ",\"sites\":" + text(count) + "}"
    return app_save(folder + "/mutation", data)
}

fn impact_trial(folder: Text, program: Program, entry: Definition, name: Text) -> Text {
    target = inf_target(program, name)
    symbol = target.symbol
    owner = program.definitions[target.owner]
    if symbol.tag == "record" {
        fail("UnsupportedMutation  Choose a field with --why " + name + ".FIELD.")
    }
    if symbol.tag == "fn" {
        var value = app_forwarded(owner)
        var kind = "forward_argument"
        if value == "" {
            set kind = "replace_body"
            set value = impact_seed(program, owner.result, 0)
        }
        trial = app_replace_body(program, entry, owner, value)
        stored = impact_mutation(folder, name, kind, value, 1)
        return trial
    }
    file = program.file
    helper = cache_prefix(file) + "mask"
    replacement = impact_seed(program, symbol.kind, 0)
    var mask = ImpactMask(symbol.position, -1, helper)
    var method = "mask_reads"
    if owner.shape {
        set mask = ImpactMask(owner.start + 1, slot_of(owner.fields, symbol.name), helper)
        set method = "mask_field"
    }
    roots = native_roots(program, entry.name)
    var edits: List<AppEdit> = []
    var i = 0
    while i < len(roots) {
        if owner.shape or roots[i] == target.owner {
            body = backend_body(program, program.definitions[roots[i]])
            set edits = impact_lines(body.lines, mask, edits)
        }
        set i = i + 1
    }
    if len(edits) == 0 {
        fail("NoMutation  Found no reachable read or constructor for " + name + ". Use --why without inputs for the static explanation.")
    }
    saved = impact_mutation(folder, name, method, replacement, len(edits) / 2)
    var first = 0
    var pieces: List<Text> = []
    set i = 0
    while i < len(edits) {
        edit = edits[i]
        boundary = token_start(file, edit.start)
        set pieces = append(pieces, slice(file.source, first, boundary))
        set pieces = append(pieces, edit.code)
        set first = boundary
        set i = i + 1
    }
    set pieces = append(pieces, slice(file.source, first, byte_count(file.source)))
    return text_join(pieces, "") + "\nfn " + helper + "(" + helper + "_input: " + symbol.kind + ") -> " + symbol.kind + " { return " + replacement + " }\n"
}

fn impact_output(folder: Text, source: Text, args: GsArgs, entry: Definition, result: GsOutput) -> GsOutput {
    original = inf_explain(source, args, entry.name)
    mutation = os_read(folder + "/mutation")
    var status = "NO_DIFFERENCE"
    var code = 0
    if result.status == 1 {
        set status = "OBSERVED"
    } else if result.status != 0 {
        set status = "INCOMPLETE"
        set code = result.status
    }
    if args.json {
        data = "{\"status\":" + j_quote(status) + ",\"kind\":\"impact\",\"analysis\":" + original.body + ",\"mutation\":" + mutation + ",\"experiment\":" + result.body + "}"
        return GsOutput(code, data)
    }
    kind = j_str(j_get(mutation, "kind"))
    value = j_str(j_get(mutation, "replacement"))
    name = gs_opt(args, "why")
    var change = "Replaced the body of " + name + " with return " + value + ". All call arguments still run."
    if kind == "mask_reads" {
        set change = "Replaced reads of " + name + " with " + value + ". Assignments still run."
    } else if kind == "mask_field" {
        set change = "Stored " + value + " in " + name + " after evaluating each original field expression."
    }
    return GsOutput(code, original.body + "\n\n" + change + "\n" + result.body)
}
