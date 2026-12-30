record InfAllocation {
    helper: Text,
    via: Int,
    sites: Int
}

record InfSite {
    row: Int,
    id: Int
}

record InfCalls {
    allocation: InfAllocation,
    targets: List<Int>,
    sites: List<InfSite>,
    assembly: Text
}

fn inf_free_helper(name: Text) -> Bool {
    n = byte_count(name)
    if n == 11 and gs_starts(name, "_gi_digits") or n == 16 and (gs_starts(name, "_gi_digit_bound") or gs_starts(name, "_gi_digit_exact")) {
        width = byte_at(name, n - 1) - 48
        return width >= 2 and width <= 8
    }
    if gs_has(["_gi_text_key", "_gi_borrow_text_equal", "_gi_text_equal", "_gi_rank_pages", "_gi_rank_byte", "_gi_rank_bits", "_gi_dispatch", "_gi_empty"], name) {
        return true
    }
    if gs_has(["_gi_drop", "_gi_retain", "_gi_take_member", "_gi_at", "_gi_borrow_at", "_gi_probe", "_gi_tree_value", "_gi_tree_block", "_gi_borrow_len", "_gi_len", "_gi_byte_at", "_gi_byte_count"], name) {
        return true
    }
    if gs_has(["_gi_text_find", "_gi_text_find_from", "_gi_borrow_find", "_gi_borrow_matches", "_gi_text_matches_at", "_gi_borrow_contains", "_gi_borrow_scan", "_gi_borrow_filter_count"], name) {
        return true
    }
    return gs_has(["_gi_stack", "_gi_overflow", "_gi_divide_zero", "_gi_bounds", "_gi_utf8_boundary", "_gi_end_local", "_gi_text_bool"], name)
}

fn inf_flat_compare(term: IrTerm) -> Bool {
    if term.op == "call" {
        return false
    }
    if term.op == "==" or term.op == "!=" {
        kind = term.args[0].kind
        if not scalar(kind) and kind != "Text" {
            return false
        }
    }
    var i = 0
    while i < len(term.args) {
        if not inf_flat_compare(term.args[i]) {
            return false
        }
        set i = i + 1
    }
    return true
}

fn inf_flat_comparisons(lines: List<IrStatement>) -> Bool {
    var i = 0
    while i < len(lines) {
        line = lines[i]
        if not inf_flat_compare(line.value) or not inf_flat_comparisons(line.yes) or not inf_flat_comparisons(line.no) {
            return false
        }
        set i = i + 1
    }
    return true
}

fn inf_calls(program: Program, d: Definition, assembly: Text, library: Bool, scoped: Bool) -> InfCalls {
    if not d.shape and d.body == d.end {
        return InfCalls(InfAllocation("host implementation", -1, 1), [], [], "")
    }
    lines = gs_split(assembly, 10)
    var targets: List<Int> = []
    var points: List<InfSite> = []
    var reason = ""
    var sites = 0
    var compared = false
    var flat = false
    var i = 0
    while i < len(lines) {
        line = lines[i]
        var callee = ""
        if gs_starts(line, "bl ") {
            set callee = slice(line, 3, byte_count(line))
        } else if gs_starts(line, "b _") {
            set callee = slice(line, 2, byte_count(line))
        } else if gs_starts(line, "blr ") or gs_starts(line, "br ") {
            set callee = "indirect call"
        }
        if callee == "_gi_equal" or callee == "_gi_borrow_equal" {
            if not compared {
                set flat = inf_flat_comparisons(backend_body(program, d).lines)
                set compared = true
            }
            if flat {
                set callee = ""
            }
        }
        if callee != "" and (callee != "_gi_fail" or library) and not inf_free_helper(callee) {
            var id = -1
            if gs_starts(callee, "_g_") {
                set id = native_lookup(program, slice(callee, 3, byte_count(callee)))
            } else if gs_starts(callee, "_go_") or gs_starts(callee, "_gb_") {
                set id = native_lookup(program, slice(callee, 4, byte_count(callee)))
            }
            if id < 0 {
                if reason == "" {
                    set reason = callee
                }
                set sites = sites + 1
            } else {
                set targets = inf_add(targets, id)
            }
            if scoped and not (gs_starts(line, "b ") and i + 1 < len(lines) and lines[i + 1] == callee + ":") {
                set points = append(points, InfSite(i, id))
            }
        }
        set i = i + 1
    }
    var body = ""
    if len(points) > 0 {
        set body = assembly
    }
    return InfCalls(InfAllocation(reason, -1, sites), targets, points, body)
}

fn inf_allocations(calls: List<InfCalls>, incoming: List<List<Int>>) -> List<InfAllocation> {
    var out: List<InfAllocation> = []
    var todo: List<Int> = []
    var i = 0
    while i < len(calls) {
        set out = append(out, calls[i].allocation)
        if calls[i].allocation.helper != "" {
            set todo = append(todo, i)
        }
        set i = i + 1
    }
    set i = 0
    while i < len(todo) {
        child = todo[i]
        var j = 0
        while j < len(incoming[child]) {
            parent = incoming[child][j]
            if out[parent].helper == "" {
                set out = put(out, parent, InfAllocation(out[child].helper, child, 0))
                set todo = append(todo, parent)
            }
            set j = j + 1
        }
        set i = i + 1
    }
    return out
}

fn inf_alloc_path(audit: InfAudit, id: Int) -> List<Text> {
    var path: List<Text> = []
    var cursor = id
    while cursor >= 0 {
        set path = append(path, audit.program.definitions[cursor].name)
        set cursor = audit.allocation[cursor].via
    }
    if audit.allocation[id].helper != "" {
        set path = append(path, audit.allocation[id].helper)
    }
    return path
}

fn inf_resource(audit: InfAudit, id: Int) -> Text {
    item = audit.allocation[id]
    name = audit.program.definitions[id].name
    return "{\"function\":" + j_quote(name) + ",\"allocation_free\":" + text(item.helper == "") + ",\"direct_sites\":" + text(item.sites) + ",\"path\":" + gs_strings(inf_alloc_path(audit, id)) + "}"
}

fn inf_allocation_reason(helper: Text) -> Text {
    if helper == "host implementation" {
        return " Host code is external and may allocate."
    }
    if helper == "_gi_concat_local" or helper == "_gi_end_local_text" {
        return " A long string or an escaping result can outlive the stack buffer."
    }
    if gs_has(["_gi_unique_record", "_gi_update_record8", "_gi_update_member8", "_gi_set_member", "_gi_put"], helper) {
        return " Updating a shared value may require a separate copy."
    }
    if gs_has(["_gi_translate", "_gi_add_slice", "_gi_add_borrowed_slice", "_gi_add_int", "_gi_add_text", "_gi_concat"], helper) {
        return " Building text may require growing or copying its buffer."
    }
    if helper == "_gi_equal" or helper == "_gi_borrow_equal" {
        return " A nested equality check can allocate a table of visited pairs."
    }
    if helper == "_gi_append" or helper == "_gi_reserve" {
        return " The backing list may need to grow or be copied."
    }
    return ""
}

record InfFootprint {
    sites: Int,
    repeated: Int
}

fn inf_reverse(graph: List<List<Int>>) -> List<List<Int>> {
    var incoming: List<List<Int>> = []
    var i = 0
    while i < len(graph) {
        set incoming = append(incoming, [])
        set i = i + 1
    }
    set i = 0
    while i < len(graph) {
        var j = 0
        while j < len(graph[i]) {
            id = graph[i][j]
            set incoming = put(incoming, id, append(incoming[id], i))
            set j = j + 1
        }
        set i = i + 1
    }
    return incoming
}

fn inf_components(graph: List<List<Int>>, incoming: List<List<Int>>) -> List<Int> {
    order = native_order(graph)
    var group = check_fill(len(graph), -1)
    var i = len(order)
    while i > 0 {
        set i = i - 1
        head = order[i]
        if group[head] < 0 {
            var members = [head]
            set group = put(group, head, head)
            var k = 0
            while k < len(members) {
                at = members[k]
                var j = 0
                while j < len(incoming[at]) {
                    source = incoming[at][j]
                    if group[source] < 0 {
                        set members = append(members, source)
                        set group = put(group, source, head)
                    }
                    set j = j + 1
                }
                set k = k + 1
            }
        }
    }
    return group
}

fn inf_repeated(program: Program, calls: InfCalls, groups: List<Int>, owner: Int) -> List<Int> {
    var recur: List<Int> = []
    var i = 0
    while i < len(calls.sites) {
        site = calls.sites[i]
        if site.id >= 0 and groups[site.id] == groups[owner] {
            set recur = append(recur, site.row)
        }
        set i = i + 1
    }
    if len(recur) == 0 and (len(calls.sites) == 0 or not native_has(calls.assembly, "\nb L")) {
        return []
    }
    lines = gs_split(calls.assembly, 10)
    code = arm_read_lines(lines, true)
    var graph: List<List<Int>> = []
    var cursor = 0
    set i = 0
    while i < len(code.lines) {
        if cursor < len(recur) and code.lines[i].row - 1 == recur[cursor] {
            set recur = put(recur, cursor, i)
            set cursor = cursor + 1
        }
        line = code.lines[i].source
        jump = gs_starts(line, "b ")
        var edges: List<Int> = []
        if not jump and line != "ret" and line != "bl _gi_fail" and not gs_starts(line, "br") and i + 1 < len(code.lines) {
            set edges = append(edges, i + 1)
        }
        if jump or gs_starts(line, "b.") or gs_starts(line, "cb") or gs_starts(line, "tb") {
            args = arm_operands(code.lines[i])
            label = args[len(args) - 1]
            if not gs_starts(label, "_") {
                target = arm_target(code, i, label)
                if target < len(code.lines) {
                    set edges = append(edges, target)
                }
            }
        }
        set graph = append(graph, edges)
        set i = i + 1
    }
    incoming = inf_reverse(graph)
    local = inf_components(graph, incoming)
    before = inf_reach(program, recur, incoming, [])
    after = inf_reach(program, recur, graph, [])
    var repeated = check_fill(len(lines), 0)
    set i = 0
    while i < len(graph) {
        line = code.lines[i].row - 1
        if before[i] >= 0 or after[i] >= 0 {
            set repeated = put(repeated, line, 1)
        }
        var j = 0
        while j < len(graph[i]) {
            child = graph[i][j]
            if local[i] == local[child] or before[child] >= 0 {
                set repeated = put(repeated, line, 2)
            }
            set j = j + 1
        }
        set i = i + 1
    }
    return repeated
}

fn inf_footprint(program: Program, roots: List<Int>, calls: List<InfCalls>, graph: List<List<Int>>, incoming: List<List<Int>>) -> InfFootprint {
    groups = inf_components(graph, incoming)
    reachable = inf_reach(program, roots, graph, [])
    var loops: List<Int> = []
    var nested = check_fill(len(calls), 0)
    var sites = 0
    var i = 0
    while i < len(calls) {
        if reachable[i] >= 0 and program.definitions[i].body != program.definitions[i].end {
            set sites = sites + calls[i].allocation.sites
            repeated = inf_repeated(program, calls[i], groups, i)
            var j = 0
            while len(repeated) > 0 and j < len(calls[i].sites) {
                site = calls[i].sites[j]
                if repeated[site.row] > 0 {
                    if site.id < 0 {
                        set nested = put(nested, i, nested[i] + 1)
                    } else if repeated[site.row] == 2 or groups[site.id] != groups[i] {
                        set loops = inf_add(loops, site.id)
                    }
                }
                set j = j + 1
            }
        }
        set i = i + 1
    }
    through = inf_reach(program, loops, graph, [])
    var count = 0
    set i = 0
    while i < len(calls) {
        if through[i] >= 0 and program.definitions[i].body != program.definitions[i].end {
            set count = count + calls[i].allocation.sites
        } else {
            set count = count + nested[i]
        }
        set i = i + 1
    }
    return InfFootprint(sites, count)
}
