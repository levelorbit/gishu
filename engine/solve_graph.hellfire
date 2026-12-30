record SolEmission {
    tick: Int,
    items: List<Val>,
    prior: List<SolEmission>,
    digest: Int
}

record SolNode {
    prefix: ExPrefix,
    log: List<SolEmission>,
    rank: Int
}

record SolKey {
    digest: Int,
    world: World,
    positions: List<Text>,
    log: List<SolEmission>,
    previous: Int
}

record SolFrame {
    node: SolNode,
    work: ExExpansion,
    cursor: ExCursor
}

fn sol_empty_node() -> SolNode {
    return SolNode(ExPrefix(-1, ev_no_world(), [], []), [], 0)
}

fn sol_hash_int(h: Int, n: Int) -> Int {
    return (h * 1000003 + 2147483647 + n % 2147483647) % 2147483647
}

fn sol_hash_text(h: Int, s: Text) -> Int {
    var hash = sol_hash_int(h, byte_count(s))
    var i = 0
    while i < byte_count(s) and i < 96 {
        set hash = sol_hash_int(hash, byte_at(s, i))
        set i = i + 1
    }
    return hash
}

fn sol_hash_val(h: Int, v: Val, fuel: Int) -> Int {
    tagged = sol_hash_int(h, v.tag)
    if v.tag == 3 {
        return sol_hash_text(tagged, v.str)
    }
    if v.tag != 4 {
        return sol_hash_int(tagged, v.num)
    }
    size = len(v.items)
    var hash = sol_hash_int(tagged, size)
    if fuel > 0 and size > 0 {
        budget = (fuel - 1) / size
        var i = 0
        while i < size and i < fuel {
            set hash = sol_hash_val(hash, v.items[i], budget)
            set i = i + 1
        }
    }
    return hash
}

fn sol_emissions(prior: List<SolEmission>, tick: Int, outputs: List<Val>) -> List<SolEmission> {
    if len(outputs) == 0 {
        return prior
    }
    var digest = 0
    if len(prior) != 0 {
        set digest = prior[0].digest
    }
    set digest = sol_hash_int(digest, tick)
    var i = 0
    while i < len(outputs) {
        set digest = sol_hash_val(digest, outputs[i], 128)
        set i = i + 1
    }
    return [SolEmission(tick, outputs, prior, digest)]
}

fn sol_outputs(log: List<SolEmission>) -> List<Val> {
    var cursor = log
    var reversed: List<SolEmission> = []
    while len(cursor) > 0 {
        set reversed = append(reversed, cursor[0])
        set cursor = cursor[0].prior
    }
    var items: List<Val> = []
    var i = len(reversed)
    while i > 0 {
        set i = i - 1
        var j = 0
        while j < len(reversed[i].items) {
            set items = append(items, reversed[i].items[j])
            set j = j + 1
        }
    }
    return items
}

fn sol_cells(unit: Unit) -> List<Int> {
    return unit.layout.states
}

fn sol_digest(cells: List<Int>, world: World, positions: List<Text>, log: List<SolEmission>) -> Int {
    var hash = world.tick % 2147483647
    var i = 0
    while i < len(cells) {
        set hash = sol_hash_val(hash, world.values[cells[i]], 128)
        set i = i + 1
    }
    set i = 0
    while i < len(positions) {
        set hash = sol_hash_text(hash, positions[i])
        set i = i + 1
    }
    if len(log) > 0 {
        set hash = sol_hash_int(hash, log[0].digest)
    }
    return hash
}

fn sol_bucket_count(limit: Int) -> Int {
    if limit < 32768 {
        return limit * 2 + 1
    }
    return 65537
}

fn sol_seen(keys: List<SolKey>, epoch: Int, key: SolKey) -> Bool {
    var i = key.previous
    while i >= epoch {
        old = keys[i - epoch]
        if old.digest == key.digest and old.world == key.world and old.positions == key.positions and old.log == key.log {
            return true
        }
        set i = old.previous
    }
    return false
}

fn sol_rank(tick: Int, estimate: Int) -> Int {
    return -9223372036854775807 - 1 + tick + estimate
}

fn sol_precedes(a: SolNode, b: SolNode) -> Bool {
    return a.rank < b.rank or a.rank == b.rank and a.prefix.id < b.prefix.id
}

fn sol_witness(node: SolNode, score: Val) -> SolWitness {
    world = node.prefix.world
    return SolWitness(ex_history(node.prefix.trail, ex_no_input()), world.tick, score, world, sol_outputs(node.log))
}
