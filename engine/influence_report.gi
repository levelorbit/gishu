record InfReport {
    lints: Text,
    details: Text,
    blocking: Int
}

fn inf_lint_json(file: File, item: InfLint) -> Text {
    var evidence = "advisory"
    if item.proven {
        set evidence = "proven"
    } else if item.issue.code == "AllocationPossible" {
        set evidence = "unverified"
    }
    return gs_extend(gs_issue(file, item.issue), "\"evidence\":" + j_quote(evidence) + ",\"symbol\":" + j_quote(item.symbol))
}

fn inf_binding_key(file: File, fields: List<Binding>, target: Int) -> Text {
    name = word(file, target)
    slot = slot_of(fields, name)
    if slot >= 0 and fields[slot].position == target {
        return "$" + text(slot) + ":" + fields[slot].kind
    }
    return name
}

fn inf_term_context(file: File, fields: List<Binding>, term: IrTerm, site: Int) -> Text {
    if site >= term.after {
        return ""
    }
    found = site < 0 or site == term.start
    var child = site
    if found {
        set child = -1
    }
    var parts: List<Text> = []
    var i = 0
    while i < len(term.args) {
        part = inf_term_context(file, fields, term.args[i], child)
        if found {
            set parts = append(parts, part)
        } else if part != "" {
            return part
        }
        set i = i + 1
    }
    if not found {
        return ""
    }
    if term.op == "local" {
        return "local:" + inf_binding_key(file, fields, term.target)
    }
    return term.op + ":" + word(file, term.start) + "(" + text_join(parts, ",") + ")"
}

fn inf_site_context(file: File, fields: List<Binding>, lines: List<IrStatement>, issue: Issue) -> Text {
    site = issue.start
    var i = len(lines)
    while i > 0 {
        set i = i - 1
        line = lines[i]
        if line.start == site {
            key = inf_term_context(file, fields, line.value, -1)
            if issue.code == "RedundantCase" {
                return key + "|" + inf_term_context(file, fields, line.yes[0].value, -1)
            }
            return key
        }
        if line.start < site {
            if site < line.value.after {
                return inf_term_context(file, fields, line.value, site)
            }
            if len(line.no) > 0 and site >= line.no[0].start {
                return inf_site_context(file, fields, line.no, issue)
            }
            return inf_site_context(file, fields, line.yes, issue)
        }
    }
    return ""
}

fn inf_lint_key(file: File, d: Definition, item: InfLint) -> Text {
    if item.issue.code == "IneffectiveParameter" {
        return "IneffectiveParameter|" + d.name + "|" + inf_binding_key(file, d.fields, item.issue.start)
    }
    if item.issue.code == "RedundantCase" {
        return "RedundantCase|" + d.name + "|" + d.result
    }
    var token = ""
    if item.issue.start >= 0 {
        set token = word(file, item.issue.start)
    }
    return item.issue.code + "|" + item.symbol + "|" + token + "|" + item.issue.message + "|" + text(item.proven)
}

fn inf_lint_owner(program: Program, peer: Program, d: Definition) -> Text {
    if d.shape or d.body == d.end {
        return ""
    }
    other = native_lookup(peer, d.name)
    if other < 0 {
        return "@" + inf_body_key(program, d, "", []).exact
    }
    pair = peer.definitions[other]
    if pair.shape or pair.body == pair.end or d.end - d.start != pair.end - pair.start {
        return ""
    }
    if inf_body_key(program, d, "", []).exact == inf_body_key(peer, pair, "", []).exact {
        return d.name
    }
    return ""
}

fn inf_lint_keys(audit: InfAudit, peer: Program, items: List<InfLint>) -> List<Text> {
    program = audit.program
    var keys: List<Text> = []
    var lines: List<IrStatement> = []
    var previous = -1
    var owner = ""
    var i = 0
    while i < len(items) {
        item = items[i]
        id = native_lookup(program, gs_split(item.symbol, 46)[0])
        if id != previous {
            set owner = inf_lint_owner(program, peer, program.definitions[id])
            set lines = []
            set previous = id
        }
        if item.issue.code == "DuplicateFunction" {
            body = inf_body_key(program, program.definitions[id], audit.summaries[id].result, [])
            set keys = append(keys, "DuplicateFunction|" + body.exact)
        } else if owner != "" {
            relative = item.issue.start - program.definitions[id].start
            set keys = append(keys, item.issue.code + "|" + text(item.proven) + "|" + text(relative) + "|" + owner)
        } else {
            code = item.issue.code
            d = program.definitions[id]
            var key = inf_lint_key(program.file, d, item)
            if code == "IneffectiveOperand" or code == "RedundantOperation" or code == "IdenticalBranches" or code == "ConstantBranch" or code == "IneffectiveBranch" or code == "RedundantCase" {
                if len(lines) == 0 {
                    set lines = backend_body(program, d).lines
                }
                set key = key + "|" + inf_site_context(program.file, d.fields, lines, item.issue)
            }
            set keys = append(keys, key)
        }
        set i = i + 1
    }
    return keys
}

fn inf_baseline(audit: InfAudit, args: GsArgs) -> InfAudit {
    path = gs_option(args, "@baseline-file", gs_opt(args, "against"))
    if path == "" {
        return audit
    }
    if path == "-" and args.file == "-" or gs_has(gs_many(args, "with"), "-") {
        fail("Arguments  --against needs independent sources. Use a file for each shared library and at most one standard input.")
    }
    var libraries = args.values
    if gs_flag(args, "@baseline-file") {
        var index = 0
        var i = 0
        while i < len(args.flags) {
            if args.flags[i] == "with" {
                set libraries = put(libraries, i, path + ".with." + text(index))
                set index = index + 1
            }
            set i = i + 1
        }
    }
    old_args = GsArgs("check", path, [], args.flags, libraries, args.json, args.bytecode)
    current = os_current()
    source = app_source(old_args)
    file = syn_scan(source, true)
    parts = app_parts(file)
    if parts.model {
        fail("Arguments  --against requires a native source as the baseline.")
    }
    library = gs_flag(args, "library")
    program = app_validate(file, parts, analyze_file(parts.file, library)).program
    result = inf_analyze(program, gs_opt(args, "entry"), inf_cutoff(file, old_args), true, library, true)
    restored = os_context(current)
    return result
}

fn inf_regressions(audit: InfAudit, old: InfAudit, requested: List<Text>) -> List<InfLint> {
    var out: List<InfLint> = []
    scoped = audit.entry != "" and old.entry == audit.entry
    var i = 0
    while i < len(audit.program.definitions) {
        d = audit.program.definitions[i]
        if not d.shape and audit.parents[i] >= 0 and not gs_has(requested, d.name) and (not scoped or d.name == audit.entry) {
            found = native_lookup(old.program, d.name)
            if found >= 0 and not old.program.definitions[found].shape {
                current = audit.allocation[i]
                previous = old.allocation[found]
                var reason = ""
                if previous.helper == "" and current.helper != "" {
                    set reason = "The baseline was allocation-free. The current path may allocate via " + text_join(inf_alloc_path(audit, i), " -> ") + "."
                } else if scoped and audit.footprint.sites > old.footprint.sites {
                    set reason = "Possible allocation sites reachable from '" + d.name + "' grew from " + text(old.footprint.sites) + " to " + text(audit.footprint.sites) + "."
                } else if scoped and audit.footprint.repeated > old.footprint.repeated {
                    set reason = "Possible allocation sites on repeating paths from '" + d.name + "' grew from " + text(old.footprint.repeated) + " to " + text(audit.footprint.repeated) + "."
                } else if not scoped and current.sites > previous.sites {
                    set reason = "Possible allocation sites in '" + d.name + "' grew from " + text(previous.sites) + " to " + text(current.sites) + "."
                }
                if reason != "" {
                    set out = append(out, inf_issue("AllocationRegression", reason, d.name, inf_change_site(audit, i), true))
                }
            }
        }
        set i = i + 1
    }
    return out
}

fn inf_report(audit: InfAudit, args: GsArgs) -> InfReport {
    old = inf_baseline(audit, args)
    against = gs_flag(args, "against")
    strict = gs_flag(args, "strict")
    requested = gs_many(args, "no-alloc")
    program = audit.program
    file = program.file
    var items = audit.lints
    var resources: List<Text> = []
    var i = 0
    while i < len(requested) {
        id = inf_function(program, requested[i])
        d = program.definitions[id]
        if audit.allocation[id].helper != "" {
            path = text_join(inf_alloc_path(audit, id), " -> ")
            why = inf_allocation_reason(audit.allocation[id].helper)
            set items = append(items, inf_issue("AllocationPossible", "Cannot establish --no-alloc for '" + d.name + "'. An emitted call may allocate via " + path + "." + why, d.name, inf_change_site(audit, id), false))
        }
        set resources = append(resources, inf_resource(audit, id))
        set i = i + 1
    }
    var keys: List<Text> = []
    var current: List<Text> = []
    var changes = ""
    enforce = gs_flag(args, "no-new-hosts")
    if against {
        added = inf_delta(audit, old)
        removed = inf_delta(old, audit)
        set changes = inf_changes(added, removed, enforce, args.json)
        set i = 0
        while enforce and i < len(added.hosts) {
            host = added.hosts[i]
            message = "--no-new-hosts rejects " + inf_host_description(host) + ". The baseline has no reachable host with that name and signature."
            set items = append(items, inf_issue("NewHostDependency", message, host.name, inf_change_site(audit, host.id), true))
            set i = i + 1
        }
        set items = inf_concat(items, inf_regressions(audit, old, requested))
        set keys = inf_lint_keys(old, program, old.lints)
        set current = inf_lint_keys(audit, old.program, items)
    }
    var proven = 0
    var unverified = 0
    var introduced = 0
    var blocking = 0
    var rendered: List<Text> = []
    set i = 0
    while i < len(items) {
        item = items[i]
        var fresh = true
        if against {
            key = current[i]
            var k = 0
            while k < len(keys) and keys[k] != key {
                set k = k + 1
            }
            if k < len(keys) {
                set fresh = false
                set keys = put(keys, k, "")
            } else {
                set introduced = introduced + 1
            }
        }
        if item.proven {
            set proven = proven + 1
        } else if item.issue.code == "AllocationPossible" {
            set unverified = unverified + 1
        }
        reject = item.issue.code == "AllocationPossible" or item.proven and fresh and (strict or against)
        if reject {
            set blocking = blocking + 1
        }
        if args.json {
            var fields = "\"blocking\":" + text(reject)
            if against {
                set fields = fields + ",\"new\":" + text(fresh)
            }
            set rendered = append(rendered, gs_extend(inf_lint_json(file, item), fields))
        } else {
            var label = "Warning"
            if reject {
                set label = "Error"
            } else if not item.proven {
                set label = "Review"
            }
            if against and fresh {
                set label = "New " + label
            }
            set rendered = append(rendered, "\n" + label + "  " + gs_explain(args.file, file.source, gs_issue(file, item.issue)))
        }
        set i = i + 1
    }
    if args.json {
        var details = ",\"analysis\":{\"kind\":\"static\",\"entry\":" + gs_optional(audit.entry) + ",\"strict\":" + text(strict)
        set details = details + ",\"proven\":" + text(proven) + ",\"advisory\":" + text(len(items) - proven - unverified) + ",\"unverified\":" + text(unverified) + ",\"blocking\":" + text(blocking)
        if against {
            set details = details + ",\"baseline\":" + j_quote(gs_opt(args, "against")) + ",\"introduced\":" + text(introduced) + changes
        }
        return InfReport(j_join(rendered), details + ",\"resources\":" + j_join(resources) + "}", blocking)
    }
    var details = ""
    if audit.entry != "" and (len(items) > 0 or gs_flag(args, "entry")) {
        set details = details + "   entry " + audit.entry
    }
    if against {
        set details = details + "   " + gs_quantity(introduced, "new finding") + " against " + gs_opt(args, "against")
    }
    if len(requested) > 0 {
        set details = details + "   --no-alloc " + text_join(requested, ", ")
    }
    if enforce {
        set details = details + "   --no-new-hosts"
    }
    return InfReport(text_join(rendered, ""), details + changes, blocking)
}
