record GenAxis {
    low: Int,
    high: Int,
    values: List<Val>,
    more: Bool
}

record GenTuples {
    axes: List<GenAxis>,
    positions: List<Int>,
    expand: Int,
    done: Bool
}

fn gen_in_ranges(ranges: List<RangeSpec>, args: List<Val>) -> Bool {
    if len(ranges) == 0 {
        return true
    }
    if len(ranges) != len(args) {
        return false
    }
    var i = 0
    while i < len(ranges) {
        if args[i].tag != 1 or args[i].num < ranges[i].low or args[i].num > ranges[i].high {
            return false
        }
        set i = i + 1
    }
    return true
}

fn gen_accepts(decl: Decl, rule: PlanEvent, args: List<Val>) -> Bool {
    if len(args) != len(decl.params) or not gen_in_ranges(rule.ranges, args) {
        return false
    }
    var i = 0
    while i < len(args) {
        param = decl.params[i]
        if not ev_match(param.kind, args[i]) {
            return false
        }
        if len(param.ranges) != 0 and (args[i].num < param.ranges[0].low or args[i].num > param.ranges[0].high) {
            return false
        }
        set i = i + 1
    }
    return true
}

fn gen_open(decl: Decl, rule: PlanEvent) -> Bool {
    var i = 0
    while len(rule.ranges) == 0 and i < len(decl.params) {
        if decl.params[i].kind != "Bool" and len(decl.params[i].ranges) == 0 {
            return true
        }
        set i = i + 1
    }
    return false
}

fn gen_neighbors(initial: List<Val>, hints: List<Val>) -> List<Val> {
    var result = initial
    var i = 0
    while i < len(hints) {
        n = hints[i].num
        if n > -9223372036854775807 - 1 {
            set result = gen_distinct(result, ev_int(n - 1))
        }
        set result = gen_distinct(result, hints[i])
        if n < 9223372036854775807 {
            set result = gen_distinct(result, ev_int(n + 1))
        }
        set i = i + 1
    }
    return result
}

fn gen_integers(hints: GenHints, seed: GenWord) -> List<Val> {
    base = [ev_int(0), ev_int(1), ev_int(-1), ev_int(-9223372036854775807 - 1), ev_int(9223372036854775807)]
    ordered = gen_neighbors(gen_neighbors(base, hints.boundaries), hints.numbers)
    return gen_distinct(ordered, ev_int(gen_signed(seed)))
}

fn gen_strings(hints: GenHints, seed: GenWord, limit: Int) -> List<Val> {
    var result = [ev_text("")]
    if limit == 0 {
        return result
    }
    set result = append(result, ev_text("a"))
    if limit >= 2 {
        set result = append(result, ev_text("aa"))
    }
    set result = append(result, ev_text("λ"))
    set result = append(result, ev_text("\n"))
    var i = 0
    while i < len(hints.strings) {
        set result = gen_distinct(result, hints.strings[i])
        set i = i + 1
    }
    var repeated = ""
    set i = 1
    while i < limit {
        set repeated = repeated + "a"
        set i = i + 1
    }
    set result = gen_distinct(result, ev_text(repeated))
    set result = gen_distinct(result, ev_text(repeated + "a"))
    letters = "abcdefghijklmnopqrstuvwxyz"
    var sample = ""
    size = 1 + gen_mod(seed, limit)
    set i = 0
    while i < size {
        at = gen_pick(seed, i, 26)
        set sample = sample + slice(letters, at, at + 1)
        set i = i + 1
    }
    return gen_distinct(result, ev_text(sample))
}

fn gen_item(kind: Text, opts: Options, seed: GenWord, variant: Int) -> Val {
    if kind == "Bool" {
        return ev_bool(variant % 2 == 1)
    }
    if kind == "Int" {
        numbers = [0, 1, gen_signed(seed), -9223372036854775807 - 1, 9223372036854775807]
        return ev_int(numbers[variant])
    }
    if kind == "Text" {
        if opts.max_text == 0 {
            return ev_text("")
        }
        strings = ["", "a", "λ", "0", " "]
        return ev_text(strings[variant])
    }
    if variant == 0 or opts.max_list == 0 {
        return ev_list([])
    }
    return ev_list([gen_item(element(kind), opts, seed, variant)])
}

fn gen_lists(kind: Text, opts: Options, seed: GenWord, preview: Bool) -> List<Val> {
    var result = [ev_list([])]
    if opts.max_list == 0 {
        return result
    }
    var variants: List<Val> = []
    var i = 0
    while i < 5 {
        item = gen_item(kind, opts, seed, i)
        set variants = append(variants, item)
        set result = gen_distinct(result, ev_list([item]))
        set i = i + 1
    }
    if opts.max_list >= 2 {
        base = variants[0]
        set result = gen_distinct(result, ev_list([base, base]))
        set result = gen_distinct(result, ev_list([base, variants[1]]))
        if preview {
            return result
        }
        var repeated: List<Val> = []
        set i = 1
        while i < opts.max_list {
            set repeated = append(repeated, base)
            set i = i + 1
        }
        set result = gen_distinct(result, ev_list(repeated))
        set result = gen_distinct(result, ev_list(append(repeated, base)))
        size = 1 + gen_mod(seed, opts.max_list)
        var sample: List<Val> = []
        set i = 0
        while i < size {
            set sample = append(sample, variants[gen_pick(seed, i, len(variants))])
            set i = i + 1
        }
        set result = gen_distinct(result, ev_list(sample))
    }
    return result
}

fn gen_candidates(unit: Unit, world: World, opts: Options, decl: Decl, index: Int) -> List<Val> {
    param = decl.params[index]
    if param.kind == "Bool" {
        return [ev_bool(false), ev_bool(true)]
    }
    seed = gen_seed(opts.seed, world.tick, index, decl.name)
    if list_type(param.kind) {
        return gen_lists(element(param.kind), opts, seed, false)
    }
    hints = gen_hints(GenContext(unit, world, param.name, opts.max_text), decl.body)
    if param.kind == "Int" {
        return gen_integers(hints, seed)
    }
    return gen_strings(hints, seed, opts.max_text)
}

fn gen_axis(unit: Unit, world: World, opts: Options, spec: ExEvent, index: Int) -> GenAxis {
    decl = unit.decls[spec.decl]
    var ranges = decl.params[index].ranges
    if len(spec.rule.ranges) > 0 {
        set ranges = [spec.rule.ranges[index]]
    }
    if len(ranges) > 0 {
        return GenAxis(ranges[0].low, ranges[0].high, [], false)
    }
    kind = decl.params[index].kind
    if kind == "Text" and opts.max_text > 2 {
        return GenAxis(0, 3, [ev_text(""), ev_text("a"), ev_text("aa"), ev_text("λ")], true)
    }
    if list_type(kind) and opts.max_list > 3 {
        seed = gen_seed(opts.seed, world.tick, index, decl.name)
        first = gen_lists(element(kind), opts, seed, true)
        return GenAxis(0, len(first) - 1, first, true)
    }
    candidates = gen_candidates(unit, world, opts, decl, index)
    return GenAxis(0, len(candidates) - 1, candidates, false)
}

fn gen_tuples(unit: Unit, world: World, opts: Options, spec: ExEvent) -> GenTuples {
    var axes: List<GenAxis> = []
    var positions: List<Int> = []
    var i = 0
    while i < len(unit.decls[spec.decl].params) {
        axis = gen_axis(unit, world, opts, spec, i)
        set axes = append(axes, axis)
        set positions = append(positions, axis.low)
        set i = i + 1
    }
    return GenTuples(axes, positions, -1, false)
}

fn gen_expand(unit: Unit, world: World, opts: Options, spec: ExEvent, cursor: GenTuples) -> GenTuples {
    index = cursor.expand
    values = gen_candidates(unit, world, opts, unit.decls[spec.decl], index)
    complete = GenAxis(0, len(values) - 1, values, false)
    return GenTuples(put(cursor.axes, index, complete), cursor.positions, -1, false)
}

fn gen_row(cursor: GenTuples) -> List<Val> {
    var args: List<Val> = []
    var i = 0
    while i < len(cursor.axes) {
        axis = cursor.axes[i]
        at = cursor.positions[i]
        if len(axis.values) == 0 {
            set args = append(args, ev_int(at))
        } else {
            set args = append(args, axis.values[at])
        }
        set i = i + 1
    }
    return args
}

fn gen_advance(cursor: GenTuples) -> GenTuples {
    var positions = cursor.positions
    var i = len(positions) - 1
    while i >= 0 {
        if positions[i] < cursor.axes[i].high {
            return GenTuples(cursor.axes, put(positions, i, positions[i] + 1), -1, false)
        }
        if cursor.axes[i].more {
            return GenTuples(cursor.axes, put(positions, i, positions[i] + 1), i, false)
        }
        set positions = put(positions, i, cursor.axes[i].low)
        set i = i - 1
    }
    return GenTuples(cursor.axes, positions, -1, true)
}
