record LookupTable {
    method: LookupMethod,
    source: Text,
    exact: Bool,
    name: Text,
    code: Text,
    pages: List<Text>,
    keys: List<Int>
}

record LookupGuard {
    binding: IrStatement,
    branch: IrStatement,
    query: Int
}

record LookupSite {
    call: IrTerm,
    guard: List<LookupGuard>
}

fn lookup_terms(term: IrTerm, initial: List<LookupSite>) -> List<LookupSite> {
    var sites = initial
    if term.op == "call" and term.kind == "Int" and len(term.args) == 2 {
        set sites = append(sites, LookupSite(term, []))
    }
    var i = 0
    while i < len(term.args) {
        set sites = lookup_terms(term.args[i], sites)
        set i = i + 1
    }
    return sites
}

fn lookup_sites(program: Program, lines: List<IrStatement>, initial: List<LookupSite>) -> List<LookupSite> {
    var sites = initial
    var guard = -1
    var i = 0
    while i < len(lines) {
        line = lines[i]
        uses = native_rank_use(program, lines, i)
        if len(uses) == 1 and uses[0].token != "" {
            set guard = uses[0].branch
            hit = LookupGuard(line, lines[guard], uses[0].query)
            set sites = append(sites, LookupSite(line.value.args[0], [hit]))
        } else if i != guard {
            set sites = lookup_terms(line.value, sites)
        }
        if len(line.yes) > 0 {
            set sites = lookup_sites(program, line.yes, sites)
        }
        if len(line.no) > 0 {
            set sites = lookup_sites(program, line.no, sites)
        }
        set i = i + 1
    }
    return sites
}

fn lookup_values(program: Program, method: LookupMethod, source: Text) -> List<Int> {
    data = native_lookup_bytes(source)
    if len(data) / method.width > 4095 {
        return []
    }
    return native_sorted_values(program, method, data)
}

fn lookup_header(rank: Int, bucket_id: Int) -> Text {
    return os_scalar(40 + rank / 64) + os_scalar(40 + rank % 64) + os_scalar(40 + bucket_id)
}

fn lookup_rank(base: Text, offset: Text) -> Text {
    return "(byte_at(" + base + ", " + offset + ") - 40) * 64 + byte_at(" + base + ", " + offset + " + 1) - 40"
}

fn lookup_sparse(keys: List<Int>) -> List<Text> {
    if len(keys) == 0 or keys[len(keys) - 1] - keys[0] >= 64 * 64 * 64 {
        return []
    }
    low = keys[0]
    var directory = ""
    var pages: List<Text> = []
    var cursor = 0
    var offset = 0
    while cursor < len(keys) {
        if keys[cursor] - low >= offset + 64 {
            set directory = directory + "("
        } else {
            if len(pages) >= 86 {
                return []
            }
            var page = ""
            var i = 0
            while i < 64 {
                var index = 0
                while cursor < len(keys) and keys[cursor] - low == offset + i {
                    set cursor = cursor + 1
                    set index = cursor
                }
                set page = page + os_scalar(40 + index / 64) + os_scalar(40 + index % 64)
                set i = i + 1
            }
            set pages = append(pages, page)
            set directory = directory + os_scalar(40 + len(pages))
        }
        set offset = offset + 64
    }
    return [directory, text_join(pages, "")]
}

fn lookup_inline(file: File, hit: LookupGuard, table: LookupTable) -> AppEdit {
    key = word(file, hit.query)
    slot = word(file, hit.binding.target)
    name = table.name
    low = table.keys[0]
    high = table.keys[len(table.keys) - 1]
    value = name + "_offset"
    page_id = name + "_page"
    data = name + "_data"
    entry = name + "_entry"
    var code = "var " + slot + " = -1\n"
    set code = code + "if " + key + " >= " + text(low) + " and " + key + " <= " + text(high) + " {\n"
    set code = code + value + " = " + key + " - " + text(low) + "\n"
    set code = code + page_id + " = byte_at(" + j_quote(table.pages[0]) + ", " + value + " / 64) - 41\n"
    set code = code + "if " + page_id + " >= 0 {\n"
    set code = code + data + " = " + j_quote(table.pages[1]) + "\n"
    set code = code + entry + " = " + page_id + " * 128 + " + value + " % 64 * 2\n"
    set code = code + "set " + slot + " = " + lookup_rank(data, entry) + " - 1\n}\n}\n"
    return AppEdit(hit.binding.start, hit.binding.value.after, code)
}

fn lookup_code(name: Text, keys: List<Int>, exact: Bool) -> Text {
    if len(keys) == 0 {
        return ""
    }
    low = keys[0]
    high = keys[len(keys) - 1]
    if high - low >= 64 * 64 * 64 {
        return ""
    }
    var directory = ""
    var groups: List<Text> = []
    var buckets: List<Text> = []
    var cursor = 0
    var offset = 0
    while cursor < len(keys) {
        if keys[cursor] - low >= offset + 4096 {
            set directory = directory + lookup_header(cursor, 0)
            set offset = offset + 4096
        } else {
            set directory = directory + lookup_header(cursor, len(groups) + 1)
            var group = ""
            var j = 0
            while j < 64 {
                before = cursor
                var bucket_id = 0
                if cursor < len(keys) and keys[cursor] - low < offset + 64 {
                    var bucket = ""
                    var k = 0
                    while k < 64 {
                        start = cursor
                        while cursor < len(keys) and keys[cursor] - low == offset + k {
                            set cursor = cursor + 1
                        }
                        var delta = cursor - before
                        if exact and start == cursor {
                            set delta = 0
                        }
                        if delta > 86 {
                            return ""
                        }
                        set bucket = bucket + os_scalar(40 + delta)
                        set k = k + 1
                    }
                    while bucket_id < len(buckets) and buckets[bucket_id] != bucket {
                        set bucket_id = bucket_id + 1
                    }
                    if bucket_id == len(buckets) {
                        set buckets = append(buckets, bucket)
                    }
                    set bucket_id = bucket_id + 1
                    if bucket_id > 86 {
                        return ""
                    }
                }
                set group = group + lookup_header(before, bucket_id)
                set offset = offset + 64
                set j = j + 1
            }
            set groups = append(groups, group)
        }
    }
    key = name + "_key"
    value = name + "_offset"
    top = name + "_top"
    middle = name + "_pages"
    base = name + "_base"
    entry = name + "_entry"
    page = name + "_page"
    leaf = name + "_leaf"
    delta = name + "_delta"
    rank = lookup_rank(middle, entry)
    var upper = text(len(keys))
    var empty_group = lookup_rank(top, base)
    var empty_page = rank
    if exact {
        set upper = "0"
        set empty_group = "0"
        set empty_page = "0"
    }
    var code = "fn " + name + "(" + key + ": Int) -> Int {\n"
    set code = code + "if " + key + " < " + text(low) + " { return 0 }\nif " + key + " > " + text(high) + " { return " + upper + " }\n"
    set code = code + value + " = " + key + " - " + text(low) + "\n" + top + " = " + j_quote(directory) + "\n"
    set code = code + base + " = " + value + " / 4096 * 3\n" + page + " = byte_at(" + top + ", " + base + " + 2) - 41\n"
    set code = code + "if " + page + " < 0 { return " + empty_group + " }\n" + middle + " = " + j_quote(text_join(groups, "")) + "\n"
    set code = code + entry + " = " + page + " * 192 + " + value + " % 4096 / 64 * 3\n"
    set code = code + leaf + " = byte_at(" + middle + ", " + entry + " + 2) - 41\nif " + leaf + " < 0 { return " + empty_page + " }\n"
    set code = code + delta + " = byte_at(" + j_quote(text_join(buckets, "")) + ", " + leaf + " * 64 + " + value + " % 64) - 40\n"
    if exact {
        set code = code + "if " + delta + " == 0 { return 0 }\n"
    }
    return gs_trim(fmt_native_source(code + "return " + rank + " + " + delta + "\n}"))
}

fn app_lookup(program: Program) -> Text {
    file = program.file
    var names: List<Text> = []
    var methods: List<LookupMethod> = []
    var i = 0
    while i < len(program.definitions) {
        d = program.definitions[i]
        found = native_sorted_lookup(program, d)
        if len(found) == 1 {
            set names = append(names, d.name)
            set methods = append(methods, found[0])
        }
        set i = i + 1
    }
    if len(methods) == 0 {
        return ""
    }
    prefix = cache_prefix(file) + "lookup_"
    var tables: List<LookupTable> = []
    var sections: List<Text> = []
    var changed = false
    set i = 0
    while i < len(program.definitions) {
        d = program.definitions[i]
        var start = d.body + 1
        while start < d.end and not gs_has(names, word(file, start)) {
            set start = start + 1
        }
        var sites: List<LookupSite> = []
        if not d.shape and start < d.end and ir_body_fits(file, d) {
            set sites = lookup_sites(program, backend_body(program, d).lines, [])
        }
        var edits: List<AppEdit> = []
        var j = 0
        while j < len(sites) {
            site = sites[j]
            call = site.call
            method = word(file, call.start)
            if gs_has(names, method) {
                var pos = 0
                while names[pos] != method {
                    set pos = pos + 1
                }
                var role = 0
                if call.args[0].kind != "Text" {
                    set role = 1
                }
                source = native_table_token(program, call.args[role])
                if source != "" {
                    exact = len(site.guard) == 1
                    var index = 0
                    while index < len(tables) and (not native_same_lookup(tables[index].method, methods[pos]) or tables[index].source != source or tables[index].exact != exact) {
                        set index = index + 1
                    }
                    if index == len(tables) {
                        values = lookup_values(program, methods[pos], source)
                        label = prefix + text(index)
                        var pages: List<Text> = []
                        if exact {
                            set pages = lookup_sparse(values)
                        }
                        var code = ""
                        if len(pages) == 0 {
                            set code = lookup_code(label, values, exact)
                        }
                        set tables = append(tables, LookupTable(methods[pos], source, exact, label, code, pages, values))
                    }
                    chosen = tables[index]
                    inline = len(chosen.pages) > 0 and cache_budget(file, d)
                    if inline {
                        set edits = cache_insert(edits, lookup_inline(file, site.guard[0], chosen))
                    } else if chosen.code != "" {
                        if role == 0 {
                            set edits = cache_insert(edits, AppEdit(call.start, call.args[0].after + 1, chosen.name + "("))
                        } else {
                            set edits = cache_insert(edits, AppEdit(call.start, call.start + 1, chosen.name))
                            set edits = cache_insert(edits, AppEdit(call.args[0].after, call.args[1].after, ""))
                        }
                    }
                    if exact and (inline or chosen.code != "") {
                        hit = site.guard[0]
                        test = word(file, hit.binding.target) + " >= 0"
                        set edits = cache_insert(edits, AppEdit(hit.branch.start + 1, hit.branch.value.after, test))
                    }
                }
            }
            set j = j + 1
        }
        if len(edits) > 0 {
            set changed = true
            section = cache_emit(file, d, edits)
            if section == "" {
                return ""
            }
            set sections = append(sections, section)
        } else {
            set sections = append(sections, app_declaration(file, d))
        }
        set i = i + 1
    }
    if not changed {
        return ""
    }
    set i = 0
    while i < len(tables) {
        if tables[i].code != "" {
            set sections = append(sections, tables[i].code)
        }
        set i = i + 1
    }
    return text_join(sections, "\n\n") + "\n"
}
