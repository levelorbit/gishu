record EvBlock {
    body: List<Statement>,
    pc: Int,
    locals: Int
}

fn ev_reject(world: World, call: Call, position: Int, reads: List<EvRead>, writes: List<EvWrite>, candidate: World, error: Issue) -> Frame {
    var end = position
    if position >= 0 {
        set end = position + 1
    }
    annotated = ev_note(error, "step " + call.name + " at tick " + text(world.tick), position, end)
    return Frame(-1, -1, call, world, reads, writes, [], candidate, annotated)
}

fn ev_step(unit: Unit, world: World, call: Call, trace: Bool) -> Frame {
    slot = gs_lookup(unit, call.name)
    var position = -1
    if slot >= 0 {
        set position = unit.decls[slot].position
    }
    if not ev_compatible(unit, world) {
        return ev_reject(world, call, position, [], [], ev_no_world(), ev_mismatch())
    }
    if not world.committed {
        error = ev_driver_error("UncommittedWorld", "a rejected candidate may be inspected but cannot accept steps")
        return ev_reject(world, call, position, [], [], ev_no_world(), error)
    }
    if slot < 0 {
        error = ev_driver_error("UnknownStep", "unknown step `" + call.name + "`")
        return ev_reject(world, call, position, [], [], ev_no_world(), error)
    }
    d = unit.decls[slot]
    if d.tag != "step" {
        message = ev_label(d.tag) + " `" + call.name + "` is not a step"
        error = Issue("Driver", "NotAStep", message, position, position + 1, [])
        return ev_reject(world, call, position, [], [], ev_no_world(), error)
    }
    bad = ev_check_args(unit, d, call.args)
    if bad.code != "" {
        return ev_reject(world, call, position, [], [], ev_no_world(), bad)
    }
    return ev_actions(unit, world, d, call, trace)
}

fn ev_actions(unit: Unit, world: World, d: Decl, call: Call, trace: Bool) -> Frame {
    var body = d.body
    var code: List<EvOp> = []
    compiled = len(unit.code) > 0
    var end = len(body)
    if compiled {
        set code = unit.code[d.position].ops
        set end = len(code)
    }
    var pc = 0
    var blocks: List<EvBlock> = []
    var level = 0
    var locals = call.args
    var count = len(locals)
    var reads: List<EvRead> = []
    var writes: List<EvWrite> = []
    var outputs: List<Val> = []
    var values = world.values
    var cache = unit.layout.empty
    blank = unit.layout.blank
    while pc < end or level > 0 {
        if pc >= end {
            set level = level - 1
            resume = blocks[level]
            set body = resume.body
            set pc = resume.pc
            set end = len(body)
            set count = resume.locals
        } else {
            var opcode = 0
            var operand = 0
            var site = blank
            if compiled {
                instruction = code[pc]
                set opcode = instruction.opcode
                set operand = instruction.operand
                set site = instruction.term
            } else {
                item = body[pc]
                set site = Term(item.tag, item.name, item.position, item.args, item.start, item.after)
                if item.tag == "if" {
                    set opcode = 23
                } else if item.tag == "next" {
                    set opcode = 21
                } else if item.tag == "capture" {
                    set opcode = 20
                    set operand = count
                    set count = count + 1
                } else {
                    set opcode = 22
                }
            }
            set pc = pc + 1
            if opcode == 24 {
                set pc = pc + operand
            } else {
                if opcode == 21 {
                    var i = 0
                    while i < len(writes) {
                        if writes[i].name == site.op {
                            issue = Issue("Execution", "DuplicateWrite", site.op + " has two writes in step " + d.name, site.number, site.number + 1, [])
                            first = writes[i].start + 1
                            error = ev_note(issue, "first proposed here", first, first + 1)
                            return ev_reject(world, call, d.position, reads, writes, ev_no_world(), error)
                        }
                        set i = i + 1
                    }
                }
                expr = site.args[0]
                evaluated = ev_cached(unit, world, expr, locals, d.name, trace, cache)
                if not trace {
                    set cache = evaluated
                }
                var k = 0
                while k < len(evaluated.result.reads) {
                    set reads = append(reads, evaluated.result.reads[k])
                    set k = k + 1
                }
                if evaluated.result.error.code != "" {
                    return ev_reject(world, call, d.position, reads, writes, ev_no_world(), evaluated.result.error)
                }
                value = evaluated.result.value
                if opcode == 20 {
                    if operand == len(locals) {
                        set locals = append(locals, value)
                    } else {
                        set locals = put(locals, operand, value)
                    }
                } else if opcode == 21 {
                    slot = unit.layout.slots[gs_lookup(unit, site.op)]
                    set writes = append(writes, EvWrite(site.op, site.start, site.after, expr.start, expr.after, world.values[slot], value))
                    set values = put(values, slot, value)
                } else if opcode == 22 {
                    set outputs = append(outputs, value)
                } else if compiled {
                    if value.num == 0 {
                        set pc = pc + operand
                    }
                } else {
                    branch = body[pc - 1]
                    resume = EvBlock(body, pc, count)
                    if level == len(blocks) {
                        set blocks = append(blocks, resume)
                    } else {
                        set blocks = put(blocks, level, resume)
                    }
                    set level = level + 1
                    if value.num == 1 {
                        set body = branch.yes
                    } else {
                        set body = branch.no
                    }
                    set end = len(body)
                    set pc = 0
                }
            }
        }
    }
    if world.tick == 9223372036854775807 {
        issue = ev_driver_error("TickLimit", "this history has exhausted its tick range")
        return ev_reject(world, call, d.position, reads, writes, ev_no_world(), issue)
    }
    proposed = World(world.tick + 1, values, false, world.origin)
    checked = ev_invariants(unit, proposed, trace)
    var i = 0
    while i < len(checked.reads) {
        set reads = append(reads, checked.reads[i])
        set i = i + 1
    }
    if checked.error.code != "" {
        return ev_reject(world, call, d.position, reads, writes, proposed, checked.error)
    }
    committed = World(proposed.tick, proposed.values, true, proposed.origin)
    return Frame(-1, -1, call, committed, reads, writes, outputs, ev_no_world(), gs_no_issue())
}
