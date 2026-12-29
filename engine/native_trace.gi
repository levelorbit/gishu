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
        return gs_problem(args.file, source, gs_issue(File(source, []), problem), args.json)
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
