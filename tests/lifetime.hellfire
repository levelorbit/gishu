record LtNode {
    value: Int,
    children: List<LtNode>
}

fn lt_check(ok: Bool, label: Text) -> Bool {
    if not ok {
        fail("LifetimeFailure  " + label)
    }
    return true
}

fn lt_range(count: Int) -> List<Int> {
    var values: List<Int> = []
    while len(values) < count {
        set values = append(values, len(values))
    }
    return values
}

record LtBundle {
    id: Int,
    live: Bool,
    flags: List<Bool>,
    rows: List<List<Int>>
}

fn lt_scalars() -> Bool {
    var flags = append([], false)
    while len(flags) < 16384 {
        set flags = append(flags, len(flags) % 2 == 1)
    }
    limits = [-9223372036854775807 - 1, 0, 9223372036854775807]
    saved = LtBundle(-1, true, flags, [limits, []])
    set flags = append(flags, true)
    set flags = put(flags, 127, false)
    copy = put(saved.rows, 1, append(saved.rows[0], -1))
    fields = lt_check(saved.id == -1 and saved.live and len(saved.flags) == 16384 and saved.flags[127], "record and packed fields")
    versions = lt_check(not flags[127] and flags[16384] and saved.flags != flags and saved.flags == put(saved.flags, 0, false), "boolean snapshot across a tree boundary")
    return lt_check(copy[0] == limits and copy[1][0] == -9223372036854775807 - 1 and copy[1][2] == 9223372036854775807 and copy[1][3] == -1 and len(saved.rows[1]) == 0, "nested scalar snapshots")
}

fn lt_versions() -> Int {
    base = lt_range(65536)
    var versions: List<List<Int>> = []
    var i = 0
    while i < 1024 {
        k = i * 8191 % len(base)
        changed = put(base, k, -i - 1)
        set versions = append(versions, changed)
        set i = i + 1
    }
    while i > 0 {
        set i = i - 1
        k = i * 8191 % len(base)
        neighbor = (k + 1) % len(base)
        valid = lt_check(base[k] == k and versions[i][k] == -i - 1 and versions[i][neighbor] == neighbor, "shared sibling")
    }
    return len(versions)
}

fn lt_boundary(size: Int) -> Bool {
    left = lt_range(size)
    right = lt_range(size)
    equal = put(left, size - 1, size - 1)
    different = put(equal, size / 2, -1)
    flat = lt_check(right == equal and equal == right and right != different and different != right, "mixed representation equality")
    shared = lt_check(left == equal and left != different and equal[size / 2] == size / 2, "path copy")
    var grown = append(equal, size)
    while len(grown) < size + 260 {
        set grown = append(grown, len(grown))
    }
    return lt_check(grown == lt_range(size + 260) and left == right and len(equal) == size, "chunk and tree growth")
}

fn lt_graph(levels: Int, key: Int) -> LtNode {
    var node = LtNode(key, [])
    var i = 0
    while i < levels {
        set node = LtNode(i, [node, node])
        set i = i + 1
    }
    return node
}

fn lt_scratch(seed: Text, count: Int) -> Int {
    var rows: List<Text> = []
    var data = ""
    while len(rows) < count {
        set rows = append(rows, seed)
        if len(rows) < 1024 {
            set data = data + seed
        }
    }
    original = rows
    set rows = put(rows, 127, "edited")
    set rows = append(rows, "last")
    valid = lt_check(original[127] == seed and rows[127] == "edited" and rows[count] == "last" and len(data) > 0, "region growth and external roots")
    return len(rows)
}

fn lt_escape() -> Bool {
    token = os_arena_start()
    preserved = lt_range(512)
    clean = os_arena_stop(token)
    blocked = lt_check(token == 1 and clean == 0 and os_arena_release() == 0 and os_arena_start() == 0, "region still referenced")
    grown = append(preserved, 512)
    return lt_check(preserved[511] == 511 and grown[512] == 512, "escaped value remains usable")
}

fn lt_changed(values: List<Int>) -> Int {
    copy = put(values, 0, 7)
    return copy[0]
}

fn lt_regions(seed: Text) -> Bool {
    parent = lt_range(16385)
    temporary = os_arena_start()
    value = lt_changed(parent)
    cleared = os_arena_stop(temporary)
    outside = lt_check(cleared == 1 and value == 7 and parent[0] == 0, "wide input outlives temporary update")
    sizes = [512, 65537, 1024]
    var i = 0
    while i < len(sizes) {
        token = os_arena_start()
        nested = os_arena_start()
        ignored = os_arena_stop(nested)
        used = lt_scratch(seed, sizes[i])
        clean = os_arena_stop(token)
        valid = lt_check(token == 1 and nested == 0 and ignored == 0 and clean == 1 and used == sizes[i] + 1, "bounded region, nested start or heap fallback")
        set i = i + 1
    }
    escape_check = lt_escape()
    return lt_check(os_arena_release() == 1 and len(seed) == 4, "region released after final drop")
}

fn lt_verification(bytecode: Bool) -> Bool {
    source = "state row = [[\"猫\"], [\"ø\"]] corner:=row[0][0] step paint(i:Int){next row = put(row, i, [\"λ\"])} scenario check {choose k in 0..3 do paint(k) expect corner == \"猫\"}"
    unit = ev_engine(syn_compile(source), bytecode)
    heap = vr_verify(unit, [], Limits(-1, -1, -1, -1, 9223372036854775807, 0))
    scoped = vr_verify(unit, [], gs_unlimited())
    token = os_arena_start()
    reused = lt_scratch("other", 2048)
    retired = os_arena_stop(token)
    clean = lt_check(token == 1 and retired == 1 and os_arena_release() == 1 and reused == 2049, "no borrowed leaves escape verification")
    failures = scoped.scenarios[0].failures
    valid = lt_check(scoped.counts.failed == "3" and len(failures) == 2 and failures[1].diagnostic.notes[0].message == "step paint at tick 0", "retained nested failure evidence")
    return lt_check(vr_json(unit, heap) == vr_json(unit, scoped), "identical heap and scoped diagnostics")
}

fn lt_workload(unit: Unit) -> List<Int> {
    started = os_meter_start()
    initial = ev_init(unit, false)
    step_result = ev_step(unit, initial.world, Call("bump", []), false)
    requests = os_meter_stop()
    bytes = os_meter_bytes()
    valid = lt_check(started and requests > 0 and step_result.error.code == "" and step_result.outputs == [ev_int(4)], "fresh compact workload")
    return [requests, bytes]
}

fn lt_startup(size: Int) -> Int {
    var source = "state n0 = 0\n"
    var i = 1
    while i < size {
        set source = source + "state n" + text(i) + " = n" + text(i - 1) + " + 1\n"
        set i = i + 1
    }
    unit = syn_compile(source)
    started = os_meter_start()
    initial = ev_init(unit, false)
    requests = os_meter_stop()
    valid = lt_check(started and requests > 0 and initial.world.values[size - 1] == ev_int(size - 1), "ordered initializers")
    return os_meter_bytes()
}

fn lt_links(bytecode: Bool) -> Bool {
    var source = "state n=1 one:=n+1 three:=two+1 back:=n+2 "
    var i = 0
    while i < 80 {
        set source = source + "unused" + text(i) + ":=n/0 "
        set i = i + 1
    }
    set source = source + "two:=one+1 four:=three+1 start=four invariant limit=four<=6 step bump(){emit [one,three,back,four,two,one] next n=one emit four}"
    unit = ev_engine(syn_compile(source), bytecode)
    initial = ev_init(unit, false)
    call = Call("bump", [])
    first = ev_step(unit, initial.world, call, false)
    traced = ev_step(unit, initial.world, call, true)
    expected = [ev_list([ev_int(2), ev_int(4), ev_int(3), ev_int(5), ev_int(3), ev_int(2)]), ev_int(5)]
    values = lt_check(first.outputs == expected and traced.outputs == expected and first.world == traced.world, "links use the pre-step world across statements")
    all = ev_values(unit, first.world, true)
    lazy = lt_check(all[4].error.code == "DivideByZero" and all[gs_lookup(unit, "four")].value == ev_int(6) and all[gs_lookup(unit, "start")].value == ev_int(5), "inspection and startup do not leak cached results")
    rejected = ev_step(unit, first.world, call, false)
    return lt_check(rejected.error.code == "InvariantFailed" and rejected.world == first.world and ev_inspect(unit, rejected.candidate, "four", false).value == ev_int(7) and ev_inspect(unit, first.world, "four", false).value == ev_int(6), "fresh committed and rejected link caches")
}

fn lt_layout() -> Bool {
    source = "fn inc(n:Int)->Int{return n+1} invariant cap=value<=3 state value=1 start=value step bump(){emit twice next value=inc(value) next journal=put(journal,0,twice)} twice:=inc(value)+inc(value) fn spare()->Int{return 0} state journal=[value] scenario observe{do bump()}"
    var extras = ""
    var i = 0
    while i < 1024 {
        set extras = extras + "fn unused" + text(i) + "() -> Int {return 1}\nunread" + text(i) + " := value / 0\n"
        set i = i + 1
    }
    small = syn_compile(source)
    large = syn_compile(extras + source)
    set i = 0
    while i < 2 {
        unit = ev_engine(small, i == 1)
        expanded = ev_engine(large, i == 1)
        cost = lt_check(lt_workload(unit) == lt_workload(expanded), "unused links and functions must not allocate during simulation")
        layout = lt_check(unit.layout.owners == [2, 3, 7] and unit.layout.invariants == [1] and len(expanded.layout.initial) == 3, "declaration and cell indices")
        start = ev_init(unit, true)
        first = ev_step(unit, start.world, Call("bump", []), true)
        all = ev_values(unit, first.world, true)
        stable = lt_check(start.world.values[0] == ev_int(1) and first.world.values[0] == ev_int(2) and first.world.values[1] == ev_int(1) and first.world.values[2].items[0] == ev_int(4) and all[5].value == ev_int(6), "local lazy values and shared snapshots")
        second = ev_step(unit, first.world, Call("bump", []), true)
        rejected = ev_step(unit, second.world, Call("bump", []), true)
        rollback = lt_check(rejected.error.code == "InvariantFailed" and rejected.world == second.world and rejected.candidate.values[0] == ev_int(4) and first.outputs == [ev_int(4)], "compact candidate rollback")
        set i = i + 1
    }
    return true
}

fn gs_lifetime_tests() -> Text {
    sizes = [511, 512, 513, 639, 640, 641, 16383, 16384, 16385]
    var i = 0
    while i < len(sizes) {
        boundary = lt_boundary(sizes[i])
        set i = i + 1
    }
    scalars = lt_scalars()
    forks = lt_check(lt_versions() == 1024, "retained forks")
    root = lt_graph(10000, 1)
    graphs = lt_check(root == lt_graph(10000, 1) and root != lt_graph(10000, 2), "iterative graph comparison")
    regions = lt_regions("π" + text(123))
    linear = lt_check(lt_startup(128) < 5 * lt_startup(32), "initializers must not copy all cells per declaration")
    compact = lt_layout() and lt_links(false) and lt_links(true)
    leaves = lt_verification(false) and lt_verification(true)
    return "PASS  Compact worlds, wide list snapshots, tree growth, shared graphs and scoped allocation"
}
