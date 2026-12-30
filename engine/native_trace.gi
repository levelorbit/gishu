fn nt_field_name(unit: Unit, target: Int) -> Text {
    var lo = 0
    var hi = len(unit.decls)
    while lo < hi {
        mid = (lo + hi) / 2
        if unit.decls[mid].after <= target {
            set lo = mid + 1
        } else {
            set hi = mid
        }
    }
    return unit.decls[lo].name + "." + word(unit.file, target)
}

fn nt_write_end(file: File, target: Int) -> Int {
    var i = target + 2
    while i < len(file.tokens) {
        s = word(file, i)
        if s == "}" or s == "if" or s == "while" or s == "return" or s == "var" or s == "set" or s == "fail" {
            return i
        }
        if syn_is_name(s) and (word(file, i + 1) == "=" or word(file, i + 1) == ":") {
            return i
        }
        set i = i + 1
    }
    return i
}

fn nt_view(unit: Unit, symbols: SynIndex, name: Text) -> TrView {
    sym = tr_symbol(unit, symbols, name)
    owner = unit.decls[sym.owner]
    local = owner.position != sym.position
    sites = index_global_sites(unit)
    var kind = check_label(sym.tag)
    var slot = -1
    if local {
        set kind = index_capture_tag(sym.tag)
        set slot = tr_local_slot(owner, sym)
    }
    var dependencies: List<SynUse> = []
    var dependents: List<SynUse> = []
    var writers: List<SynUse> = []
    var targets: List<SynUse> = []
    var after = sym.after
    var i = 0
    while i < len(symbols.uses) {
        ref = symbols.uses[i]
        if ref.kind == "write" {
            if ref.target == sym.position {
                set writers = append(writers, ref)
                set after = nt_write_end(unit.file, ref.position)
            }
            if not local and ref.owner == sym.owner {
                set targets = append(targets, ref)
            }
        } else if ref.target == sym.position or ref.owner == sym.owner {
            field = ref.position > 0 and word(unit.file, ref.position - 1) == "."
            var usage = ref
            if field {
                set usage = SynUse(ref.owner, ref.position, ref.target, "field")
            }
            if ref.target == sym.position {
                set dependents = append(dependents, usage)
            }
            if ref.owner == sym.owner and sym.start <= ref.position and ref.position < after {
                if field or sites[ref.target] >= 0 {
                    set dependencies = append(dependencies, usage)
                } else if local {
                    set dependencies = append(dependencies, SynUse(ref.owner, ref.position, ref.target, "local"))
                }
            }
        }
        set i = i + 1
    }
    return TrView(name, kind, sym, local, slot, [], dependencies, dependents, writers, targets)
}

fn gs_native_trace(source: Text, args: GsArgs) -> GsOutput {
    outline = gs_flag(args, "outline")
    if gs_supplied(args) {
        var problem = ex_problem("StaticTraceOnly", "Native source tracing shows static references. Remove runtime inputs to inspect a declaration.")
        if outline {
            set problem = ex_problem("ConflictingInputs", "An outline does not take runtime inputs.")
        }
        return gs_problem(args.file, source, gs_issue(File(source, [], []), problem), args.json)
    }
    document = index_native_document(syn_scan(source, true), true)
    unit = document.unit
    if outline {
        if args.json {
            return GsOutput(0, "{\"status\":\"PASS\",\"outline\":" + tr_json_outline(unit) + "}")
        }
        return GsOutput(0, tr_outline(unit, args.file, tr_lines(source)))
    }
    view = nt_view(unit, index_native_symbols(document), args.extra[0])
    if args.json {
        return GsOutput(0, tr_json(unit, view, [], -1))
    }
    return GsOutput(0, tr_text(unit, args.file, view, [], -1))
}

record InfReason {
    influence: Text,
    path: List<Text>,
    message: Text
}

fn inf_host_binding(audit: InfAudit, lines: List<IrStatement>, site: Int) -> Bool {
    var i = 0
    while i < len(lines) {
        line = lines[i]
        if line.target == site and (line.op == "bind" or line.op == "var") {
            return inf_host_call(audit.program, audit.summaries, line.value)
        }
        if inf_host_binding(audit, line.yes, site) or inf_host_binding(audit, line.no, site) {
            return true
        }
        set i = i + 1
    }
    return false
}

fn inf_reason(audit: InfAudit, id: Int, symbol: SynSymbol) -> InfReason {
    program = audit.program
    d = program.definitions[id]
    if audit.parents[id] < 0 {
        if d.shape and audit.entry == "" {
            return InfReason("unknown", [], "This record may be part of a library interface. Select an entry to restrict the analysis.")
        }
        if audit.entry == "" {
            if len(audit.roots) == 0 {
                return InfReason("unknown", [], "There are no Hellfire bodies to analyze in this interface.")
            }
            return InfReason("unreachable", [], "No exported Hellfire function refers to '" + d.name + "'.")
        }
        return InfReason("unreachable", [], "No declaration path leads from '" + audit.entry + "' to '" + d.name + "'.")
    }
    if audit.effective[id] < 0 {
        return InfReason("ineffective", inf_path(program, audit.parents, id), "This function is referenced, but its result and checks do not affect the entry. Argument evaluation may still matter.")
    }
    path = inf_path(program, audit.effective, id)
    if not d.shape and d.body == d.end {
        return InfReason("unknown", path, "The host supplies this implementation. It may inspect all arguments, allocate, fail or perform external effects.")
    }
    if symbol.position == d.start + 1 {
        if d.shape {
            return InfReason("possible", path, "The record occurs in a reachable type or constructor. Inspect individual fields with --why " + d.name + ".FIELD.")
        }
        if audit.parents[id] == id {
            return InfReason("entry", path, "An entry exposes its result and any failures to the caller.")
        }
        if audit.summaries[id].barrier {
            return InfReason("possible", path, "A call can affect a result, a checked failure or termination. Keep the call unless these effects are preserved.")
        }
        return InfReason("possible", path, "A caller uses the returned value on a path to the entry result or a check.")
    }
    if d.shape {
        reader = audit.observed[symbol.position]
        if reader >= 0 {
            return InfReason("possible", inf_path(program, audit.effective, reader), "This field may reach a projection, a structural comparison, the returned record or a host function.")
        }
        if audit.entry == "" {
            return InfReason("unknown", path, "Select an entry before ruling out external readers of this field.")
        }
        return InfReason("ineffective", path, "No observed projection, structural comparison or entry result uses the field.")
    }
    info = audit.summaries[id]
    if has_id(info.live, symbol.position) or has_id(info.writes, symbol.position) {
        return InfReason("possible", path, "A value at this binding may influence a result, branch, runtime check or termination.")
    }
    if info.external and symbol.position > d.body and inf_host_binding(audit, backend_body(program, d).lines, symbol.position) {
        return InfReason("ineffective", path, "The return value is unused. The call can reach host code, so preserve it for external effects and failures.")
    }
    return InfReason("ineffective", path, "No value from this binding reaches a result or check. The expression that computes it may still need evaluation.")
}

record InfTarget {
    owner: Int,
    symbol: SynSymbol
}

fn inf_target(program: Program, name: Text) -> InfTarget {
    document = index_native_document(program.file, false)
    symbol = tr_symbol(document.unit, index_native_symbols(document), name)
    id = native_lookup(program, document.unit.decls[symbol.owner].name)
    if id < 0 or symbol.tag == "plan" {
        fail("UnknownName  Select a native function, binding or field with --why.")
    }
    return InfTarget(id, symbol)
}

fn inf_explain(source: Text, args: GsArgs, entry: Text) -> GsOutput {
    file = syn_scan(source, true)
    parts = app_parts(file)
    if parts.model {
        fail("Arguments  --why requires native functions. Use trace to inspect model dependencies.")
    }
    library = gs_flag(args, "library")
    program = app_validate(file, parts, analyze_file(parts.file, library)).program
    audit = inf_analyze(program, entry, inf_cutoff(file, args), true, library, false)
    name = gs_opt(args, "why")
    target = inf_target(program, name)
    id = target.owner
    symbol = target.symbol
    owner = program.definitions[id]
    why = inf_reason(audit, id, symbol)
    var related: List<Text> = []
    var i = 0
    while i < len(audit.lints) {
        item = audit.lints[i]
        if item.symbol == name or name == owner.name and gs_starts(item.symbol, name + ".") {
            set related = append(related, inf_lint_json(program.file, item))
        }
        set i = i + 1
    }
    if args.json {
        var data = "{\"status\":\"PASS\",\"kind\":\"static\",\"symbol\":" + j_quote(name) + ",\"entry\":" + gs_optional(audit.entry)
        set data = data + ",\"influence\":" + j_quote(why.influence) + ",\"path\":" + gs_strings(why.path) + ",\"explanation\":" + j_quote(why.message)
        set data = data + ",\"span\":" + gs_span_json(program.file, symbol.position, symbol.position + 1) + ",\"lints\":" + j_join(related)
        if not owner.shape {
            set data = data + ",\"resources\":" + inf_resource(audit, id)
        }
        return GsOutput(0, data + "}")
    }
    var out = name + "   " + why.influence + "   " + gs_location(args.file, source, token_start(program.file, symbol.position))
    if len(why.path) > 0 {
        set out = out + "\n  " + text_join(why.path, " -> ")
    }
    set out = out + "\n  " + why.message
    if not owner.shape {
        if audit.allocation[id].helper == "" {
            set out = out + "\n  No allocation in the emitted body of '" + owner.name + "' or its callees."
        } else {
            set out = out + "\n  Possible allocation via " + text_join(inf_alloc_path(audit, id), " -> ")
        }
    }
    set i = 0
    while i < len(related) {
        set out = out + "\n" + gs_explain(args.file, source, related[i])
        set i = i + 1
    }
    return GsOutput(0, out)
}
