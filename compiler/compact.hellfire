record NativeLiteral {
    name: Text,
    data: Text,
    prior: Int
}

fn native_character(s: Text, start: Int, value: Int) -> Int {
    var i = start
    while i < byte_count(s) and byte_at(s, i) != value {
        set i = i + 1
    }
    return i
}

fn native_prefix_at(s: Text, pos: Int, part: Text) -> Bool {
    if pos < 0 or pos > byte_count(s) - byte_count(part) {
        return false
    }
    var i = 0
    while i < byte_count(part) {
        if byte_at(s, pos + i) != byte_at(part, i) {
            return false
        }
        set i = i + 1
    }
    return true
}

fn native_literal_load(name: Text, reg: Text) -> Text {
    return "adrp " + reg + ", " + name + "@PAGE\nadd " + reg + ", " + reg + ", " + name + "@PAGEOFF\n"
}

fn native_address(data: Text, destination: Int) -> Text {
    site = ir_value_reg(destination, 15)
    name = slice(data, 0, native_character(data, 0, 58))
    code = ".section __TEXT,__const\n.p2align 3\n" + data + "\n.text\n"
    return code + native_literal_load(name, "x" + text(site)) + ir_move(destination, site)
}

fn native_intern(assembly: Text) -> Text {
    prefix = ".section __TEXT,__const\n.p2align 3\n"
    var buckets: List<Int> = []
    var literals: List<NativeLiteral> = []
    var code = ""
    var kept = 0
    var i = native_character(assembly, 0, 46)
    while i < byte_count(assembly) {
        if native_prefix_at(assembly, i, prefix) {
            first = i + byte_count(prefix)
            end = native_character(assembly, first, 58)
            name = slice(assembly, first, end)
            var next_line = end + 2
            while next_line < byte_count(assembly) and not native_prefix_at(assembly, next_line, ".text\n") {
                set next_line = native_character(assembly, next_line, 10) + 1
            }
            reg = slice(assembly, next_line + 11, native_character(assembly, next_line + 11, 44))
            load = native_literal_load(name, reg)
            if not native_prefix_at(assembly, next_line + 6, load) {
                fail("InternalError  Unexpected literal reference")
            }
            data = slice(assembly, end + 2, next_line)
            if len(buckets) == 0 {
                set buckets = check_fill(257 + byte_count(assembly) / 1024, -1)
            }
            bucket = check_hash(data, len(buckets))
            var prior = buckets[bucket]
            while prior >= 0 and literals[prior].data != data {
                set prior = literals[prior].prior
            }
            after = next_line + 6 + byte_count(load)
            if prior < 0 {
                set literals = append(literals, NativeLiteral(name, data, buckets[bucket]))
                set buckets = put(buckets, bucket, len(literals) - 1)
            } else {
                set code = code + slice(assembly, kept, i)
                set code = code + native_literal_load(literals[prior].name, reg)
                set kept = after
            }
            set i = after
        } else {
            set i = i + 1
        }
        set i = native_character(assembly, i, 46)
    }
    if kept == 0 {
        return assembly
    }
    return code + slice(assembly, kept, byte_count(assembly))
}

fn native_header(name: Text) -> Text {
    symbol = "_g_" + name
    return ".p2align 2\n.globl " + symbol + "\n" + symbol + ":\n"
}

fn native_order(graph: List<List<Int>>) -> List<Int> {
    var cursor = check_fill(len(graph), -1)
    var stack = check_fill(len(graph), 0)
    var order: List<Int> = []
    var i = 0
    while i < len(graph) {
        if cursor[i] == -1 {
            set stack = put(stack, 0, i)
            set cursor = put(cursor, i, 0)
            var top = 0
            while top >= 0 {
                id = stack[top]
                if cursor[id] == len(graph[id]) {
                    set order = append(order, id)
                    set top = top - 1
                } else {
                    child = graph[id][cursor[id]]
                    set cursor = put(cursor, id, cursor[id] + 1)
                    if cursor[child] == -1 {
                        set top = top + 1
                        set stack = put(stack, top, child)
                        set cursor = put(cursor, child, 0)
                    }
                }
            }
        }
        set i = i + 1
    }
    return order
}

fn native_symbol(code: Text, site: Int) -> Int {
    if native_prefix_at(code, site, "_g_") {
        return site + 3
    }
    if native_prefix_at(code, site, "_go_") or native_prefix_at(code, site, "_gb_") {
        return site + 4
    }
    return -1
}

record NativeKey {
    data: Text,
    calls: List<Int>
}

fn native_body_key(program: Program, body: Text, skip: Int) -> NativeKey {
    var calls: List<Int> = []
    var labels: List<NativeLiteral> = []
    var buckets: List<Int> = []
    var key = ""
    var kept = skip
    var i = skip
    while i < byte_count(body) {
        c = byte_at(body, i)
        if (c == 76 or c == 108 and native_prefix_at(body, i, "literal_") or c == 95 and native_symbol(body, i) >= 0) and (i == skip or byte_at(body, i - 1) == 10 or byte_at(body, i - 1) == 32) {
            var end = i + 1
            while end < byte_count(body) and (letter(byte_at(body, end)) or digit(byte_at(body, end))) {
                set end = end + 1
            }
            if c == 95 {
                first = native_symbol(body, i)
                id = native_lookup(program, slice(body, first, end))
                if id >= 0 {
                    set calls = append(calls, id)
                    set key = key + slice(body, kept, first)
                    set key = key + "$"
                    set kept = end
                }
            } else {
                name = slice(body, i, end)
                if len(buckets) == 0 {
                    set buckets = check_fill(23 + byte_count(body) / 128, -1)
                }
                bucket = check_hash(name, len(buckets))
                var index = buckets[bucket]
                while index >= 0 and labels[index].name != name {
                    set index = labels[index].prior
                }
                if index < 0 {
                    set index = len(labels)
                    set labels = append(labels, NativeLiteral(name, "$" + text(index), buckets[bucket]))
                    set buckets = put(buckets, bucket, index)
                }
                set key = key + slice(body, kept, i)
                set key = key + labels[index].data
                set kept = end
            }
            set i = end
        } else {
            set i = i + 1
        }
    }
    return NativeKey(key + slice(body, kept, byte_count(body)), calls)
}

fn native_signature(d: Definition) -> Text {
    var key = d.result + "("
    var i = 0
    while i < len(d.fields) {
        set key = key + d.fields[i].kind + ","
        set i = i + 1
    }
    return key + ")"
}

fn native_shape(d: Definition, body: Text, exposed: Bool) -> Text {
    var lines = 0
    var i = 0
    while i < byte_count(body) {
        if byte_at(body, i) == 10 {
            set lines = lines + 1
        }
        set i = i + 1
    }
    if exposed and lines <= 6 {
        return ""
    }
    shape = native_signature(d) + text(lines) + ":"
    if exposed {
        first = native_character(body, 0, 35)
        var end = first
        if first < byte_count(body) {
            set end = first + 1
            while end < byte_count(body) and digit(byte_at(body, end)) {
                set end = end + 1
            }
        }
        return "export " + slice(body, first, end) + shape
    }
    return shape
}

fn native_aliases(program: Program, bodies: List<Text>, exports: List<Int>) -> List<Int> {
    var hints: List<Text> = []
    var counts = check_fill(len(bodies) * 8 + 1, 0)
    var candidates = false
    var canonical: List<Int> = []
    var i = 0
    while i < len(bodies) {
        var hint = ""
        if bodies[i] != "" {
            set hint = native_shape(program.definitions[i], bodies[i], exports[i] != 0)
        }
        if hint != "" {
            at = check_hash(hint, len(counts))
            set candidates = candidates or counts[at] > 0
            set counts = put(counts, at, counts[at] + 1)
        }
        set hints = append(hints, hint)
        set canonical = append(canonical, i)
        set i = i + 1
    }
    if not candidates {
        return canonical
    }
    var graph: List<List<Int>> = []
    var keys: List<Text> = []
    set i = 0
    while i < len(bodies) {
        hint = hints[i]
        var key = ""
        var edges: List<Int> = []
        if hint != "" and counts[check_hash(hint, len(counts))] > 1 {
            header = native_header(program.definitions[i].name)
            if native_prefix_at(bodies[i], 0, header) {
                normalized = native_body_key(program, bodies[i], byte_count(header))
                set edges = normalized.calls
                set key = hint + normalized.data
            }
        }
        set graph = append(graph, edges)
        set keys = append(keys, key)
        set i = i + 1
    }
    order = native_order(graph)
    var slots = check_fill(len(bodies) * 2 + 1, -1)
    set i = 0
    while i < len(order) {
        id = order[i]
        var key = keys[id]
        if key != "" {
            var j = 0
            while j < len(graph[id]) {
                target = graph[id][j]
                if target == id {
                    set key = key + "$"
                } else {
                    set key = key + "," + text(canonical[target])
                }
                set j = j + 1
            }
            var at = check_hash(key, len(slots))
            while slots[at] >= 0 and keys[slots[at]] != key {
                set at = (at + 1) % len(slots)
            }
            if slots[at] < 0 {
                set keys = put(keys, id, key)
                set slots = put(slots, at, id)
            } else {
                set canonical = put(canonical, id, slots[at])
            }
        }
        set i = i + 1
    }
    return canonical
}

fn native_exports(program: Program, exports: Text, required: Bool) -> List<Int> {
    var ids: List<Int> = []
    var seen = check_fill(len(program.definitions), 0)
    var pos = 0
    while pos <= byte_count(exports) {
        cut = native_character(exports, pos, 44)
        name = slice(exports, pos, cut)
        index = native_lookup(program, name)
        if index < 0 or program.definitions[index].shape or program.definitions[index].body == program.definitions[index].end {
            if required {
                fail("MissingEntry  No body for '" + name + "'")
            }
            return []
        }
        if seen[index] == 0 {
            set seen = put(seen, index, 1)
            set ids = append(ids, index)
        }
        set pos = cut + 1
    }
    return ids
}

fn native_mark(program: Program, roots: List<Int>) -> List<Int> {
    var seen = check_fill(len(program.definitions), 0)
    var i = 0
    while i < len(roots) {
        set seen = put(seen, roots[i], 1)
        set i = i + 1
    }
    return seen
}

fn native_closed(program: Program, bodies: List<Text>, exports: Text) -> Text {
    var todo: List<Int> = []
    if exports == "" {
        while len(todo) < len(bodies) {
            set todo = append(todo, len(todo))
        }
    } else {
        set todo = native_exports(program, exports, true)
    }
    var seen = native_mark(program, todo)
    count = len(todo)
    canonical = native_aliases(program, bodies, seen)
    var code = ""
    var i = 0
    scan_calls = count != len(bodies) or canonical != todo
    while i < len(todo) {
        original = todo[i]
        var body = bodies[original]
        if canonical[original] != original {
            name = program.definitions[canonical[original]].name
            set body = native_header(program.definitions[original].name) + "b _g_" + name + "\n"
        }
        var line = 0
        var kept = 0
        while scan_calls and line < byte_count(body) {
            end = native_character(body, line, 10)
            op = byte_at(body, line)
            if i >= count and op == 46 and native_prefix_at(body, line, ".globl ") {
                set code = code + slice(body, kept, line)
                set kept = end + 1
            } else if op == 98 and line + 2 < end and byte_at(body, line + 1) != 46 {
                var target = line + 2
                if byte_at(body, line + 1) == 108 {
                    set target = line + 3
                }
                first = native_symbol(body, target)
                if first >= 0 {
                    callee = native_lookup(program, slice(body, first, end))
                    if callee >= 0 {
                        id = canonical[callee]
                        if seen[id] == 0 {
                            set seen = put(seen, id, 1)
                            set todo = append(todo, id)
                        }
                        if id != callee {
                            set code = code + slice(body, kept, first)
                            set code = code + program.definitions[id].name
                            set kept = end
                        }
                    }
                }
            }
            set line = end + 1
        }
        set code = code + slice(body, kept, byte_count(body))
        set i = i + 1
    }
    return code
}

fn native_library(program: Program, entry: Text) -> Text {
    unit = native_exposed_layouts(program, entry)
    if entry == "" {
        return compile_native(unit, "")
    }
    at = native_lookup(unit, entry)
    if at < 0 or unit.definitions[at].shape or unit.definitions[at].body == unit.definitions[at].end {
        fail("MissingEntry  Choose an export with a Hellfire body.")
    }
    bodies = native_selected(unit, entry, false)
    return native_intern(".subsections_via_symbols\n.text\n" + native_closed(unit, bodies, entry))
}

fn native_assemble(program: Program, entry: Text, bodies: List<Text>) -> Text {
    var code = ".subsections_via_symbols\n.text\n"
    if byte_count(entry) > 1 and byte_at(entry, 0) == 33 {
        set code = code + native_closed(program, bodies, slice(entry, 1, byte_count(entry)))
    } else if entry != "" and entry != "!" {
        driver = entry_code(program, entry)
        set code = code + native_closed(program, bodies, entry) + driver
    } else {
        set code = code + native_closed(program, bodies, "")
    }
    return native_intern(code)
}

fn native_same_result(program: Program, left: IrTerm, right: IrTerm, first: Int, second: Int) -> Bool {
    if left.op != right.op or left.kind != right.kind or left.number != right.number or len(left.args) != len(right.args) {
        return false
    }
    file = program.file
    if left.op == "local" {
        if first < 0 {
            return left.target == right.target
        }
        a = slot_of(program.definitions[first].fields, word(file, left.target))
        b = slot_of(program.definitions[second].fields, word(file, right.target))
        return a >= 0 and a == b
    }
    if (left.op == "builtin" or left.op == "text") and word(file, left.start) != word(file, right.start) {
        return false
    }
    var i = 0
    while i < len(left.args) {
        if not native_same_result(program, left.args[i], right.args[i], first, second) {
            return false
        }
        set i = i + 1
    }
    if left.op != "call" or left.target == right.target {
        return true
    }
    if first >= 0 {
        return false
    }
    a = native_lookup(program, word(file, left.start))
    b = native_lookup(program, word(file, right.start))
    x = program.definitions[a]
    y = program.definitions[b]
    if x.body == x.end or y.body == y.end or word(file, x.body + 1) != "return" or word(file, y.body + 1) != "return" {
        return false
    }
    if not ir_body_fits(file, x) or not ir_body_fits(file, y) or native_signature(x) != native_signature(y) {
        return false
    }
    return native_same_result(program, backend_body(program, x).lines[0].value, backend_body(program, y).lines[0].value, a, b)
}

fn native_return_body(program: Program, d: Definition) -> IrBody {
    body = backend_body(program, d)
    lines = body.lines
    i = len(lines) - 1
    if i < 0 or lines[i].op != "if" and (i == 0 or lines[i].op != "return" or lines[i - 1].op != "if") or not ir_body_fits(program.file, d) {
        return body
    }
    var last = lines[i]
    var kept = i
    if last.op == "if" {
        if len(last.no) != 1 or last.no[0].op != "return" {
            return body
        }
        set last = last.no[0]
        set kept = i + 1
    }
    local = ReductionSource(d.end, -1, -1, -1)
    var more = true
    while kept > 0 and more {
        branch = lines[kept - 1]
        set more = branch.op == "if" and (kept == i + 1 or len(branch.no) == 0) and len(branch.yes) == 1 and branch.yes[0].op == "return"
        if more {
            set more = native_same_result(program, branch.yes[0].value, last.value, -1, -1) and reduction_total(program.file, local, branch.value)
        }
        if more {
            set kept = kept - 1
        }
    }
    if kept > i or kept == i and lines[i].op == "return" {
        return body
    }
    var result: List<IrStatement> = []
    while len(result) < kept {
        set result = append(result, lines[len(result)])
    }
    return IrBody(body.after, append(result, last))
}
