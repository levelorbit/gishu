record EvSaved {
    target: Int,
    values: List<Val>,
    result: Val
}

record EvActive {
    site: Term,
    return_pc: Int,
    code: List<EvOp>,
    boundary: Int,
    base: Int,
    owner: Text,
    local_index: Int,
    memo: List<EvSaved>,
    memo_size: Int,
    args: List<Val>
}

record EvPages {
    entries: List<EvSaved>,
    count: Int
}

record EvRun {
    result: EvResult,
    group: Int,
    page: List<Val>,
    other: EvPages
}

fn ev_empty_cache(nil: Val, has_links: Bool) -> EvRun {
    var page: List<Val> = []
    while has_links and len(page) < 8 {
        set page = append(page, nil)
    }
    return EvRun(EvResult(nil, [], gs_no_issue()), -1, page, EvPages([], 0))
}

fn ev_finish_run(result: EvResult, group: Int, page: List<Val>, empty: EvPages, entries: List<EvSaved>, count: Int) -> EvRun {
    if count == 0 {
        return EvRun(result, group, page, empty)
    }
    return EvRun(result, group, page, EvPages(entries, count))
}

fn ev_bucket(memo: List<EvSaved>, target: Int) -> Int {
    if len(memo) == 0 {
        return -1
    }
    var i = target % len(memo)
    while memo[i].target >= 0 and memo[i].target != target {
        set i = (i + 1) % len(memo)
    }
    return i
}

fn ev_grow_memo(previous: List<EvSaved>, nil: Val) -> List<EvSaved> {
    var size = 2 * len(previous)
    if size == 0 {
        set size = 4
    }
    empty = EvSaved(-1, [], nil)
    var memo: List<EvSaved> = []
    while len(memo) < size {
        set memo = append(memo, empty)
    }
    var i = 0
    while i < len(previous) {
        saved = previous[i]
        if saved.target >= 0 {
            slot = ev_bucket(memo, saved.target)
            set memo = put(memo, slot, saved)
        }
        set i = i + 1
    }
    return memo
}

fn ev_same_args(args: List<Val>, stack: List<Val>, start: Int, count: Int) -> Bool {
    if len(args) != count {
        return false
    }
    var i = count
    while i > 0 {
        set i = i - 1
        if args[i] != stack[start + i] {
            return false
        }
    }
    return true
}

fn ev_take(stack: List<Val>, start: Int, end: Int) -> List<Val> {
    var values: List<Val> = []
    var i = start
    while i < end {
        set values = append(values, stack[i])
        set i = i + 1
    }
    return values
}

fn ev_context(error: Issue, frames: List<EvActive>, active: Int) -> Issue {
    var result = error
    var i = active
    while i > 0 and active - i < 6 {
        set i = i - 1
        site = frames[i].site
        var action = "calling "
        if site.tag == "name" {
            set action = "reading link "
        }
        set result = ev_note(result, action + site.op, site.start, site.start + 1)
    }
    return result
}

fn ev_exec(unit: Unit, world: World, term: Term, locals: List<Val>, owner: Text, trace: Bool) -> EvRun {
    return ev_cached(unit, world, term, locals, owner, trace, unit.layout.empty)
}

fn ev_cached(unit: Unit, world: World, term: Term, locals: List<Val>, owner: Text, trace: Bool, prior: EvRun) -> EvRun {
    nil = unit.layout.empty.result.value
    blank = unit.layout.blank
    valid = unit.layout.empty.result.error
    var error = valid
    var reads: List<EvRead> = []
    width = len(prior.page)
    var page = prior.page
    var group = prior.group
    var other = prior.other.entries
    var other_count = prior.other.count
    var memo: List<EvSaved> = []
    var memo_size = 0
    var stack: List<Val> = []
    var sp = 0
    var base = -1
    var frames: List<EvActive> = []
    var active = 0
    var label = owner
    var local_index = 0
    var trees: List<Term> = []
    var children: List<Int> = []
    var height = 0
    var boundary = 0
    var code: List<EvOp> = []
    var pc = 0
    var launch = term
    while error.code == "" {
        if launch.tag != "" {
            set pc = 0
            set code = []
            if launch.start >= 0 and launch.start < len(unit.code) and unit.code[launch.start].after == launch.after {
                set code = unit.code[launch.start].ops
            }
            if len(code) == 0 {
                if height == len(trees) {
                    set trees = append(trees, launch)
                    set children = append(children, 0)
                } else {
                    set trees = put(trees, height, launch)
                    set children = put(children, height, 0)
                }
                set height = height + 1
            }
            set launch = blank
        }
        var opcode = 0
        var node = blank
        var result = nil
        var record_read = false
        if pc < len(code) {
            instruction = code[pc]
            set pc = pc + 1
            set opcode = instruction.opcode
            set node = instruction.term
            if opcode == 1 {
                set result = instruction.literal
            } else if opcode == 8 {
                if (stack[sp - 1].num == 1) == (node.op == "or") {
                    set pc = pc + instruction.operand
                } else {
                    set sp = sp - 1
                }
            }
        } else if height > boundary {
            var descending = true
            while descending {
                set node = trees[height - 1]
                pos = children[height - 1]
                if pos == len(node.args) {
                    set height = height - 1
                    set descending = false
                    set opcode = ev_opcode(node)
                    if opcode == 1 {
                        set result = ev_literal(node)
                    }
                } else {
                    if pos == 1 and node.tag == "binary" and (node.op == "and" or node.op == "or") {
                        if (stack[sp - 1].num == 1) == (node.op == "or") {
                            set height = height - 1
                            set descending = false
                        } else {
                            set sp = sp - 1
                        }
                    }
                    if descending {
                        set children = put(children, height - 1, pos + 1)
                        child = node.args[pos]
                        if height == len(trees) {
                            set trees = append(trees, child)
                            set children = append(children, 0)
                        } else {
                            set trees = put(trees, height, child)
                            set children = put(children, height, 0)
                        }
                        set height = height + 1
                    }
                }
            }
        } else if active > 0 {
            saved = frames[active - 1]
            set node = saved.site
            d = unit.decls[node.number]
            if local_index < len(d.body) {
                set local_index = local_index + 1
                if local_index < len(d.body) {
                    set launch = d.body[local_index].args[0]
                } else {
                    set launch = d.value
                }
            } else {
                set active = active - 1
                set result = stack[sp - 1]
                set sp = base
                set base = saved.base
                set code = saved.code
                set pc = saved.return_pc
                set boundary = saved.boundary
                set label = saved.owner
                set local_index = saved.local_index
                if node.tag == "name" {
                    key = -2 - unit.layout.slots[node.number]
                    page_id = key / width
                    if group < 0 {
                        set group = page_id
                    } else if page_id != group {
                        if other_count * 2 >= len(other) {
                            set other = ev_grow_memo(other, nil)
                        }
                        slot = ev_bucket(other, group)
                        if other[slot].target < 0 {
                            set other_count = other_count + 1
                        }
                        set other = put(other, slot, EvSaved(group, page, nil))
                        set group = page_id
                        from = ev_bucket(other, page_id)
                        if other[from].target == page_id {
                            set page = other[from].values
                        } else {
                            set page = unit.layout.empty.page
                        }
                    }
                    set page = put(page, key % width, result)
                    set memo = saved.memo
                    set memo_size = saved.memo_size
                } else {
                    if memo_size * 2 >= len(memo) {
                        set memo = ev_grow_memo(memo, nil)
                    }
                    slot = ev_bucket(memo, node.number)
                    if memo[slot].target < 0 {
                        set memo_size = memo_size + 1
                    }
                    set memo = put(memo, slot, EvSaved(node.number, saved.args, result))
                }
                set record_read = trace
            }
        } else {
            return ev_finish_run(EvResult(stack[sp - 1], reads, valid), group, page, prior.other, other, other_count)
        }
        if opcode == 11 {
            set result = ev_int(world.tick)
        } else if opcode == 2 or opcode == 3 {
            target = node.number
            var enter = false
            var count = 0
            var previous: List<EvSaved> = []
            var previous_size = 0
            var supplied: List<Val> = []
            if opcode == 2 {
                if target < 0 {
                    slot = -1 - target
                    if base < 0 and slot < len(locals) {
                        set result = locals[slot]
                    } else if base >= 0 and slot < sp - base {
                        set result = stack[base + slot]
                    }
                } else if target < len(unit.layout.slots) {
                    slot = unit.layout.slots[target]
                    if slot >= 0 and slot < len(world.values) {
                        set result = world.values[slot]
                    } else if slot < -1 and world.tick >= 0 and width > 0 {
                        key = -2 - slot
                        page_id = key / width
                        if page_id == group {
                            set result = page[key % width]
                        } else if other_count > 0 {
                            index = ev_bucket(other, page_id)
                            if other[index].target == page_id {
                                set result = other[index].values[key % width]
                            }
                        }
                        if result.tag == 0 {
                            set enter = true
                            set previous = memo
                            set previous_size = memo_size
                            set memo = []
                            set memo_size = 0
                        }
                    }
                }
                if result.tag == 0 and not enter {
                    set error = Issue("Driver", "UnknownName", "cannot read `" + node.op + "` in this world", node.start, node.start + 1, [])
                }
            } else if target < 0 or target >= len(unit.decls) or unit.decls[target].tag != "fn" {
                set error = Issue("Driver", "UnknownFunction", "unknown function `" + node.op + "`", node.start, node.start + 1, [])
            } else {
                set count = len(node.args)
                slot = ev_bucket(memo, target)
                if slot >= 0 and memo[slot].target == target and ev_same_args(memo[slot].values, stack, sp - count, count) {
                    set result = memo[slot].result
                    set sp = sp - count
                } else {
                    set enter = true
                    set supplied = ev_take(stack, sp - count, sp)
                }
            }
            if enter {
                suspension = EvActive(node, pc, code, boundary, base, label, local_index, previous, previous_size, supplied)
                if active == len(frames) {
                    set frames = append(frames, suspension)
                } else {
                    set frames = put(frames, active, suspension)
                }
                set active = active + 1
                set base = sp - count
                set boundary = height
                set label = node.op
                set local_index = 0
                callee = unit.decls[target]
                if len(callee.body) == 0 {
                    set launch = callee.value
                } else {
                    set launch = callee.body[0].args[0]
                }
            } else {
                set record_read = trace
            }
        } else if opcode == 4 {
            set sp = sp - len(node.args)
            set result = ev_list(ev_take(stack, sp, sp + len(node.args)))
        } else if opcode == 5 or opcode == 10 {
            if opcode == 10 {
                set sp = sp - 1
            }
            set sp = sp - 2
            xs = stack[sp]
            offset = stack[sp + 1]
            if offset.tag != 1 or offset.num < 0 or offset.num >= len(xs.items) {
                set error = ev_bounds(node, xs, offset)
            } else if opcode == 5 {
                set result = xs.items[offset.num]
            } else {
                set result = ev_list(put(xs.items, offset.num, stack[sp + 2]))
            }
        } else if opcode == 6 {
            set sp = sp - 1
            set result = ev_unary(node.op, stack[sp])
            if result.tag == 0 {
                set error = ev_math_fault(node, stack[sp], nil)
            }
        } else if opcode == 7 {
            set sp = sp - 2
            set result = ev_binary(node.op, stack[sp], stack[sp + 1])
            if result.tag == 0 {
                set error = ev_math_fault(node, stack[sp], stack[sp + 1])
            }
        } else if opcode == 9 {
            set sp = sp - 1
            if stack[sp].tag != 4 {
                set error = ev_type_error(node, "len(List<T>)")
            } else {
                set result = ev_int(len(stack[sp].items))
            }
        }
        if result.tag != 0 {
            if record_read {
                set reads = append(reads, EvRead(world.tick, label, node.op, node.start, node.start + 1, result))
            }
            if sp == len(stack) {
                set stack = append(stack, result)
            } else {
                set stack = put(stack, sp, result)
            }
            set sp = sp + 1
        }
    }
    return ev_finish_run(EvResult(nil, reads, ev_context(error, frames, active)), group, page, prior.other, other, other_count)
}

fn ev_mismatch() -> Issue {
    return ev_driver_error("ProgramMismatch", "this world belongs to a different source version")
}

fn ev_named(unit: Unit, world: World, term: Term, locals: List<Val>, owner: Text, trace: Bool) -> EvResult {
    if not ev_compatible(unit, world) {
        return EvResult(ev_none(), [], ev_mismatch())
    }
    if term.tag == "" {
        return EvResult(ev_none(), [], ev_driver_error("MissingExpression", "expected an expression"))
    }
    return ev_exec(unit, world, term, locals, owner, trace).result
}

fn ev_eval(unit: Unit, world: World, term: Term, locals: List<Val>, trace: Bool) -> EvResult {
    return ev_named(unit, world, term, locals, "<scenario>", trace)
}

fn ev_inspect(unit: Unit, world: World, name: Text, trace: Bool) -> EvResult {
    if unit.file.source != world.origin {
        return EvResult(ev_none(), [], ev_mismatch())
    }
    slot = gs_lookup(unit, name)
    if slot < 0 {
        return EvResult(ev_none(), [], ev_driver_error("UnknownName", "unknown binding `" + name + "`"))
    }
    d = unit.decls[slot]
    if d.tag != "capture" and d.tag != "state" and d.tag != "link" {
        message = check_label(d.tag) + " `" + name + "` is not a value"
        return EvResult(ev_none(), [], Issue("Driver", "NotAValue", message, d.position, d.position + 1, []))
    }
    term = Term("name", name, slot, [], d.position, d.position + 1)
    result = ev_named(unit, world, term, [], "<inspect>", trace)
    if result.error.code != "" {
        error = ev_note(result.error, "inspecting " + name + " at tick " + text(world.tick), d.position, d.position + 1)
        return EvResult(ev_none(), result.reads, error)
    }
    return result
}
