record CheckNames {
    heads: List<Int>,
    links: List<Int>
}

record CheckProgram {
    unit: Unit,
    names: CheckNames
}

record CheckEdge {
    target: Int,
    position: Int
}

record CheckWait {
    owner: Int,
    sibling: Int
}

fn check_hash(name: Text, size: Int) -> Int {
    var hash = 0
    var i = 0
    while i < byte_count(name) {
        set hash = (hash * 131 + byte_at(name, i)) % size
        set i = i + 1
    }
    return hash
}

fn check_fill(size: Int, value: Int) -> List<Int> {
    var values: List<Int> = []
    while len(values) < size {
        set values = append(values, value)
    }
    return values
}

fn check_attached(file: File, rule: Decl, subject: Decl) -> Bool {
    if rule.tag != "plan" or word(file, rule.start) != "optimize" {
        return false
    }
    if rule.plan.mode == "measure" {
        return subject.tag == "scenario" or subject.tag == "fn"
    }
    return subject.tag == "state" or subject.tag == "capture" or subject.tag == "link"
}

fn check_names(unit: Unit) -> CheckNames {
    var heads = check_fill(len(unit.decls) * 2 + 1, -1)
    var links: List<Int> = []
    var i = 0
    while i < len(unit.decls) {
        d = unit.decls[i]
        bucket = check_hash(d.name, len(heads))
        var j = heads[bucket]
        while j >= 0 {
            previous = unit.decls[j]
            if previous.name == d.name and not check_attached(unit.file, d, previous) and not check_attached(unit.file, previous, d) {
                earlier = unit.decls[j].position
                fail(syn_related(unit.file, d.position, d.position + 1, "DuplicateName", "`" + d.name + "` is declared more than once", syn_note(earlier, earlier + 1, "first declared here")))
            }
            set j = links[j]
        }
        set links = append(links, heads[bucket])
        set heads = put(heads, bucket, i)
        set i = i + 1
    }
    return CheckNames(heads, links)
}

fn check_find(program: CheckProgram, name: Text) -> Int {
    return gs_decl_at(program.unit, program.names, name, false)
}

fn check_priority(tag: Text) -> Int {
    if tag == "link" or tag == "fn" {
        return 0
    }
    if tag == "state" or tag == "capture" {
        return 1
    }
    return 2
}

fn check_local_in_fn(d: Decl, name: Text, before: Int) -> Bool {
    var i = 0
    while i < len(d.params) {
        if d.params[i].name == name {
            return true
        }
        set i = i + 1
    }
    set i = 0
    while i < len(d.body) and d.body[i].after <= before {
        if d.body[i].name == name {
            return true
        }
        set i = i + 1
    }
    return false
}

fn check_edges(program: CheckProgram, d: Decl) -> List<CheckEdge> {
    var edges: List<CheckEdge> = []
    if check_priority(d.tag) == 2 {
        return edges
    }
    file = program.unit.file
    var j = 0
    while j <= len(d.body) {
        var expr = d.value
        if j < len(d.body) {
            set expr = d.body[j].args[0]
        }
        var i = expr.start
        while i < expr.after {
            s = word(file, i)
            if syn_is_name(s) {
                target = check_find(program, s)
                if target >= 0 and not (d.tag == "fn" and check_local_in_fn(d, s, expr.start)) {
                    tag = program.unit.decls[target].tag
                    call = word(file, i + 1) == "("
                    value = tag == "capture" or d.tag != "fn" and (tag == "link" or tag == "state")
                    if call and tag == "fn" or not call and value {
                        set edges = append(edges, CheckEdge(target, i))
                    }
                }
            }
            set i = i + 1
        }
        set j = j + 1
    }
    return edges
}

fn check_cycle(unit: Unit, edges: List<List<CheckEdge>>, remaining: List<Int>) -> Text {
    var cursor = 0
    while remaining[cursor] == 0 {
        set cursor = cursor + 1
    }
    var seen = check_fill(len(remaining), -1)
    var path: List<Int> = []
    var sites: List<Int> = []
    var site = 0
    while seen[cursor] < 0 {
        set seen = put(seen, cursor, len(path))
        set path = append(path, cursor)
        next_edges = edges[cursor]
        var j = 0
        while remaining[next_edges[j].target] == 0 {
            set j = j + 1
        }
        set site = next_edges[j].position
        set sites = append(sites, site)
        set cursor = next_edges[j].target
    }
    var message = "cyclic dependency through "
    var notes: List<Issue> = []
    var k = seen[cursor]
    while k < len(path) {
        set message = message + unit.decls[path[k]].name + " -> "
        set notes = append(notes, syn_note(sites[k], sites[k] + 1, "`" + unit.decls[path[k]].name + "` depends on `" + word(unit.file, sites[k]) + "`"))
        set k = k + 1
    }
    return gs_fault(unit.file, Issue("Static", "CyclicDependency", message + unit.decls[cursor].name, site, site + 1, notes))
}

fn check_schedule(program: CheckProgram) -> List<Int> {
    decls = program.unit.decls
    count = len(decls)
    var edges: List<List<CheckEdge>> = []
    var waiting = check_fill(count, -1)
    var dependents: List<CheckWait> = []
    var remaining: List<Int> = []
    var ready: List<Int> = []
    var i = 0
    while i < count {
        required = check_edges(program, decls[i])
        set edges = append(edges, required)
        set remaining = append(remaining, len(required))
        if len(required) == 0 {
            set ready = append(ready, i)
        }
        var j = 0
        while j < len(required) {
            target = required[j].target
            set dependents = append(dependents, CheckWait(i, waiting[target]))
            set waiting = put(waiting, target, len(dependents) - 1)
            set j = j + 1
        }
        set i = i + 1
    }
    var order: List<Int> = []
    var heap = check_fill(count + 1, 0)
    var used = 0
    var cursor = 0
    while cursor < len(ready) or used > 0 {
        while cursor < len(ready) {
            node = ready[cursor]
            key = check_priority(decls[node].tag) * count + node
            set used = used + 1
            var child = used
            while child > 1 and heap[child / 2] > key {
                set heap = put(heap, child, heap[child / 2])
                set child = child / 2
            }
            set heap = put(heap, child, key)
            set cursor = cursor + 1
        }
        current = heap[1] % count
        set order = append(order, current)
        last = heap[used]
        set used = used - 1
        var root = 1
        var moving = true
        while moving and root * 2 <= used {
            var smaller = root * 2
            if smaller < used and heap[smaller + 1] < heap[smaller] {
                set smaller = smaller + 1
            }
            if heap[smaller] < last {
                set heap = put(heap, root, heap[smaller])
                set root = smaller
            } else {
                set moving = false
            }
        }
        set heap = put(heap, root, last)
        var link = waiting[current]
        while link >= 0 {
            waiter = dependents[link]
            n = remaining[waiter.owner] - 1
            set remaining = put(remaining, waiter.owner, n)
            if n == 0 {
                set ready = append(ready, waiter.owner)
            }
            set link = waiter.sibling
        }
    }
    if len(order) != count {
        fail(check_cycle(program.unit, edges, remaining))
    }
    return order
}
