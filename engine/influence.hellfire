record InfLint {
    issue: Issue,
    symbol: Text,
    proven: Bool
}

record InfSummary {
    ready: Bool,
    barrier: Bool,
    external: Bool,
    live: List<Int>,
    writes: List<Int>,
    result: Text,
    formula: List<IrStatement>,
    cost: Int,
    lints: List<InfLint>
}

fn inf_host_call(program: Program, summaries: List<InfSummary>, term: IrTerm) -> Bool {
    if term.op != "call" {
        return false
    }
    id = native_lookup(program, word(program.file, term.start))
    return summaries[id].external
}

fn inf_reaches_host(scope: InfScope, live: List<Int>) -> Bool {
    var i = 0
    while i < len(live) {
        site = live[i]
        if site > 0 and word(scope.program.file, site - 1) == "fn" {
            id = native_lookup(scope.program, word(scope.program.file, site))
            if id >= 0 and scope.summaries[id].external {
                return true
            }
        }
        set i = i + 1
    }
    return false
}

record InfScope {
    program: Program,
    owner: Text,
    summaries: List<InfSummary>,
    observed: List<Int>
}

record InfAudit {
    program: Program,
    entry: Text,
    cutoff: Int,
    roots: List<Int>,
    parents: List<Int>,
    effective: List<Int>,
    summaries: List<InfSummary>,
    observed: List<Int>,
    allocation: List<InfAllocation>,
    footprint: InfFootprint,
    lints: List<InfLint>
}

fn inf_is_native(source: Text) -> Bool {
    return not app_parts(syn_scan(source, true)).model
}

fn inf_issue(code: Text, message: Text, symbol: Text, site: Int, proven: Bool) -> InfLint {
    return InfLint(Issue("Static", code, message, site, site + 1, []), symbol, proven)
}

fn inf_concat(first: List<InfLint>, second: List<InfLint>) -> List<InfLint> {
    var out = first
    var i = 0
    while i < len(second) {
        set out = append(out, second[i])
        set i = i + 1
    }
    return out
}

fn inf_add(items: List<Int>, item: Int) -> List<Int> {
    if has_id(items, item) {
        return items
    }
    return append(items, item)
}

fn inf_union(first: List<Int>, second: List<Int>) -> List<Int> {
    if len(first) == 0 {
        return second
    }
    var out = first
    var i = 0
    while i < len(second) {
        if not has_id(out, second[i]) {
            set out = append(out, second[i])
        }
        set i = i + 1
    }
    return out
}

fn inf_erase(items: List<Int>, item: Int) -> List<Int> {
    var out: List<Int> = []
    var i = 0
    while i < len(items) {
        if items[i] != item {
            set out = append(out, items[i])
        }
        set i = i + 1
    }
    return out
}

fn inf_function(program: Program, name: Text) -> Int {
    id = native_lookup(program, name)
    if id < 0 or program.definitions[id].shape {
        fail("MissingEntry  No function named '" + name + "'.")
    }
    return id
}

fn inf_type(program: Program, kind: Text) -> Int {
    var item = kind
    while list_type(item) {
        set item = element(item)
    }
    return native_lookup(program, item)
}

fn inf_edges(program: Program, d: Definition) -> List<Int> {
    var edges: List<Int> = []
    var i = d.start + 2
    while i < d.end {
        token = word(program.file, i)
        if word(program.file, i + 1) == "(" or word(program.file, i - 1) == ":" or word(program.file, i - 1) == "->" or word(program.file, i - 1) == "<" {
            id = native_lookup(program, token)
            if id >= 0 and (program.definitions[id].shape or word(program.file, i + 1) == "(") {
                set edges = inf_add(edges, id)
            }
        }
        set i = i + 1
    }
    return edges
}

fn inf_reach(program: Program, roots: List<Int>, graph: List<List<Int>>, summaries: List<InfSummary>) -> List<Int> {
    var parents = check_fill(len(graph), -1)
    var todo = roots
    var i = 0
    while i < len(roots) {
        set parents = put(parents, roots[i], roots[i])
        set i = i + 1
    }
    set i = 0
    while i < len(todo) {
        id = todo[i]
        var j = 0
        while j < len(graph[id]) {
            child = graph[id][j]
            if parents[child] < 0 and (len(summaries) == 0 or program.definitions[child].shape or has_id(summaries[id].live, program.definitions[child].start + 1)) {
                set parents = put(parents, child, id)
                set todo = append(todo, child)
            }
            set j = j + 1
        }
        set i = i + 1
    }
    return parents
}

fn inf_path(program: Program, parents: List<Int>, id: Int) -> List<Text> {
    var out: List<Text> = []
    if parents[id] < 0 {
        return out
    }
    var at = id
    var reverse: List<Int> = [at]
    while parents[at] != at {
        set at = parents[at]
        set reverse = append(reverse, at)
    }
    var i = len(reverse)
    while i > 0 {
        set i = i - 1
        set out = append(out, program.definitions[reverse[i]].name)
    }
    return out
}

fn inf_cutoff(file: File, args: GsArgs) -> Int {
    parts = gs_source_parts(args.file, file.source)
    if len(parts) > 0 {
        return j_num(j_array(parts[0])[2])
    }
    return byte_count(file.source)
}
