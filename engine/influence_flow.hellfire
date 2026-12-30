record InfLine {
    op: Text,
    start: Int,
    target: Int,
    value: InfValue,
    yes: List<InfLine>,
    no: List<InfLine>,
    redundant: Bool,
    placeholder: Bool,
    external: Bool
}

record InfFlow {
    live: List<Int>,
    writes: List<Int>,
    barrier: Bool,
    visible: Bool,
    lints: List<InfLint>
}

fn inf_mutated(lines: List<IrStatement>) -> List<Int> {
    var sites: List<Int> = []
    var i = 0
    while i < len(lines) {
        line = lines[i]
        if line.op == "set" {
            set sites = inf_add(sites, line.target)
        } else if line.op == "while" or line.op == "if" {
            set sites = inf_union(sites, inf_mutated(line.yes))
            set sites = inf_union(sites, inf_mutated(line.no))
        }
        set i = i + 1
    }
    return sites
}

fn inf_forget(slots: List<InfSlot>, line: IrStatement, phase: Text) -> List<InfSlot> {
    changes = inf_union(inf_mutated(line.yes), inf_mutated(line.no))
    var out = slots
    var i = 0
    while i < len(out) {
        site = out[i].site
        if has_id(changes, site) {
            key = phase + text(line.start) + "." + text(site)
            set out = put(out, i, InfSlot(site, InfFact(key, false, 0)))
        }
        set i = i + 1
    }
    return out
}

fn inf_placeholder(term: IrTerm) -> Bool {
    op = term.op
    return op == "int" or op == "bool" or op == "text" or op == "local" or op == "list" and len(term.args) == 0 or op == "neg" and term.args[0].op == "int"
}

fn inf_prepare(scope: InfScope, lines: List<IrStatement>, initial: List<InfSlot>, inherited: List<InfTest>) -> List<InfLine> {
    var slots = initial
    var tests = inherited
    var out: List<InfLine> = []
    var i = 0
    while i < len(lines) {
        line = lines[i]
        if line.op == "while" {
            set slots = inf_forget(slots, line, "loop")
        }
        var value = inf_value(scope, slots, line.value)
        var yes: List<InfLine> = []
        var no: List<InfLine> = []
        var redundant = false
        if line.op == "if" or line.op == "while" {
            set value = inf_refine(value, tests)
            positive = inf_assume(scope, slots, tests, line.value, value, true, 0)
            negative = inf_assume(scope, slots, tests, line.value, value, false, 0)
            set yes = inf_prepare(scope, line.yes, slots, positive)
            set no = inf_prepare(scope, line.no, slots, negative)
            set slots = inf_forget(slots, line, "join")
            if line.op == "while" {
                final = inf_value(scope, slots, line.value)
                set tests = inf_assume(scope, slots, tests, line.value, final, false, 0)
            } else if inf_ends(yes) {
                set tests = negative
            } else if inf_ends(no) {
                set tests = positive
            }
        } else if line.op == "set" {
            at = inf_slot(slots, line.target)
            set redundant = value.fact.key != "" and value.fact.key == slots[at].fact.key
            set slots = put(slots, at, InfSlot(line.target, inf_held(value.fact, line.start)))
        } else if line.op == "bind" or line.op == "var" {
            set slots = append(slots, InfSlot(line.target, inf_held(value.fact, line.start)))
        }
        placeholder = line.op == "var" and inf_placeholder(line.value)
        external = inf_host_call(scope.program, scope.summaries, line.value)
        set out = append(out, InfLine(line.op, line.start, line.target, value, yes, no, redundant, placeholder, external))
        set i = i + 1
    }
    return out
}

fn inf_equivalent(a: InfLine, b: InfLine) -> Bool {
    if a.op != b.op or a.target != b.target or a.op != "set" and a.op != "return" {
        return false
    }
    if a.value.barrier != b.value.barrier or a.value.barrier and (a.value.erased >= 0 or b.value.erased >= 0) {
        return false
    }
    return a.value.fact.key != "" and a.value.fact.key == b.value.fact.key
}

fn inf_identical(lines: List<InfLine>, i: Int) -> Bool {
    line = lines[i]
    if line.op != "if" or len(line.yes) != 1 {
        return false
    }
    if len(line.no) == 1 {
        return inf_equivalent(line.yes[0], line.no[0])
    }
    return len(line.no) == 0 and line.yes[0].op == "return" and i + 1 < len(lines) and inf_equivalent(line.yes[0], lines[i + 1])
}

fn inf_loop_reads(lines: List<InfLine>) -> List<Int> {
    var reads: List<Int> = []
    var i = 0
    while i < len(lines) {
        line = lines[i]
        set reads = inf_union(reads, line.value.need)
        set reads = inf_union(reads, line.value.checks)
        if line.op == "while" or line.op == "if" {
            set reads = inf_union(reads, inf_loop_reads(line.yes))
            set reads = inf_union(reads, inf_loop_reads(line.no))
        }
        set i = i + 1
    }
    return reads
}

fn inf_discarded(scope: InfScope, line: InfLine) -> InfLint {
    name = word(scope.program.file, line.target)
    symbol = scope.owner + "." + name
    var site = line.target
    if line.op == "set" {
        set site = line.start + 1
    }
    if line.value.barrier {
        return inf_issue("DiscardedResult", "The value assigned to '" + symbol + "' does not reach an output. Evaluation may still fail, diverge or have effects. Preserve those checks.", symbol, site, false)
    }
    if line.redundant {
        return inf_issue("RedundantStore", "This writes the current value of '" + symbol + "' back unchanged.", symbol, site, true)
    }
    if line.value.builds {
        return inf_issue("UnusedAllocation", "The value built for '" + symbol + "' has no observable consumer. Remove the construction if it is unintentional.", symbol, site, true)
    }
    if line.op == "set" or line.op == "var" {
        return inf_issue("DeadStore", "This write to '" + symbol + "' is overwritten or discarded before it can affect a result or check.", symbol, site, true)
    }
    return inf_issue("IneffectiveBinding", "The value of '" + symbol + "' never affects a result, control decision or check.", symbol, site, true)
}

fn inf_loop_entry(scope: InfScope, line: InfLine, after: List<Int>, precise: Bool) -> List<Int> {
    var carried = inf_union(after, inf_union(line.value.need, line.value.checks))
    var i = 0
    while precise and i < 16 {
        body = inf_backward(scope, line.yes, carried, false)
        expanded = inf_union(carried, body.live)
        if len(expanded) == len(carried) {
            return carried
        }
        set carried = expanded
        set i = i + 1
    }
    return inf_union(carried, inf_loop_reads(line.yes))
}

fn inf_backward(scope: InfScope, lines: List<InfLine>, after: List<Int>, precise: Bool) -> InfFlow {
    var live = after
    var writes: List<Int> = []
    var lints: List<InfLint> = []
    var barrier = false
    var visible = false
    var i = len(lines)
    while i > 0 {
        set i = i - 1
        line = lines[i]
        value = line.value
        var demanded = false
        if line.op == "return" or line.op == "fail" {
            set live = []
            set demanded = true
            set barrier = line.op == "fail"
        } else if line.op == "while" or line.op == "if" {
            loop = line.op == "while"
            never = value.fact.known and value.fact.number == 0
            always = value.fact.known and not never
            var yes = InfFlow(live, [], false, false, [])
            var no = yes
            if not never {
                var out = live
                if loop {
                    set out = inf_loop_entry(scope, line, live, precise)
                }
                set yes = inf_backward(scope, line.yes, out, precise)
            }
            if not always {
                set no = inf_backward(scope, line.no, live, precise)
            }
            if never {
                set live = no.live
            } else if always and not loop {
                set live = yes.live
            } else {
                set live = inf_union(yes.live, no.live)
            }
            set writes = inf_union(writes, inf_union(yes.writes, no.writes))
            set barrier = barrier or yes.barrier or no.barrier or loop and not never
            set visible = visible or yes.visible or no.visible
            set lints = inf_concat(lints, no.lints)
            set lints = inf_concat(lints, yes.lints)
            set demanded = true
            if never or always and not loop {
                set lints = append(lints, inf_issue("ConstantBranch", "This condition in '" + scope.owner + "' always yields " + text(always) + " when it completes. Preserve any checks when simplifying.", scope.owner, line.start, not value.barrier))
            } else if inf_identical(lines, i) {
                set demanded = false
                set lints = append(lints, inf_issue("IdenticalBranches", "Both paths in '" + scope.owner + "' produce the same value. Preserve evaluation of any checks in the condition.", scope.owner, line.start, not value.barrier))
            } else if not loop and not yes.visible and not no.visible {
                set demanded = false
                set lints = append(lints, inf_issue("IneffectiveBranch", "Neither branch in '" + scope.owner + "' changes a result or check. The condition itself may still need evaluation.", scope.owner, line.start, not value.barrier))
            }
        } else {
            set demanded = not line.redundant and has_id(live, line.target)
            if demanded {
                set live = inf_erase(live, line.target)
                set writes = inf_add(writes, line.target)
            } else if precise and not line.external and byte_at(word(scope.program.file, line.target), 0) != 95 {
                if line.op == "var" and not value.barrier and has_id(writes, line.target) {
                    if not line.placeholder {
                        symbol = scope.owner + "." + word(scope.program.file, line.target)
                        message = "Every observed value of '" + symbol + "' comes from a later assignment. A variable needs an initializer. Consider a cheaper initial value if available."
                        set lints = append(lints, inf_issue("OverwrittenInitializer", message, symbol, line.target, false))
                    }
                } else {
                    set lints = append(lints, inf_discarded(scope, line))
                }
            }
        }
        if demanded {
            set live = inf_union(live, value.need)
            if precise and (not value.fact.known or line.op != "if" and line.op != "while") {
                if value.erased >= 0 {
                    operator = word(scope.program.file, value.erased)
                    set lints = append(lints, inf_issue("IneffectiveOperand", "An operand of '" + operator + "' in '" + scope.owner + "' cannot change the value. Preserve any failures in its evaluation.", scope.owner, value.erased, not value.barrier))
                } else if value.identity >= 0 {
                    operator = word(scope.program.file, value.identity)
                    message = "The literal in this '" + operator + "' expression leaves the other operand unchanged. Keep evaluating that operand."
                    set lints = append(lints, inf_issue("RedundantOperation", message, scope.owner, value.identity, not value.barrier))
                }
            }
        }
        set live = inf_union(live, value.checks)
        set barrier = barrier or value.barrier
        set visible = visible or demanded or value.barrier
    }
    return InfFlow(live, writes, barrier, visible, lints)
}

fn inf_redundant_cases(d: Definition, original: IrBody, cases: NativeCases) -> List<InfLint> {
    kept = cases.body.lines
    var lints: List<InfLint> = []
    var fallback = text(cases.fallback)
    if d.result == "Bool" {
        set fallback = text(cases.fallback == 1)
    }
    var j = 0
    var i = 0
    while i + 1 < len(original.lines) {
        line = original.lines[i]
        if line.start == kept[j].start {
            set j = j + 1
        } else {
            test = d.fields[0].name + " == " + text(line.value.args[1].number)
            message = "Remove the check in '" + d.name + "' for " + test + ". It returns the fallback " + fallback + "."
            set lints = append(lints, inf_issue("RedundantCase", message, d.name, line.start, true))
        }
        set i = i + 1
    }
    return lints
}

fn inf_choice_result(lines: List<InfLine>, start: Int) -> Text {
    if start >= len(lines) or lines[start].op != "if" {
        return ""
    }
    branch = lines[start]
    if len(branch.yes) != 1 or branch.yes[0].op != "return" or branch.value.barrier or branch.value.fact.key == "" {
        return ""
    }
    var other = branch.no
    if start + 2 == len(lines) and len(other) == 0 {
        set other = [lines[start + 1]]
    } else if start + 1 != len(lines) {
        return ""
    }
    if len(other) != 1 or other[0].op != "return" {
        return ""
    }
    var yes = branch.yes[0].value
    var no = other[0].value
    if yes.barrier and yes.erased >= 0 or no.barrier and no.erased >= 0 {
        return ""
    }
    var test = branch.value
    prefix = "not:Bool|"
    while gs_starts(test.fact.key, prefix) {
        key = test.fact.key
        inner = slice(key, native_character(key, byte_count(prefix), 58) + 1, byte_count(key))
        set test = InfValue(InfFact(inner, false, 0), [], [], false, false, -1, -1)
        save = yes
        set yes = no
        set no = save
    }
    if yes.fact.key == "true" and no.fact.key == "false" {
        return test.fact.key
    }
    if yes.fact.key == "false" and no.fact.key == "true" {
        return inf_key("not", "Bool", [test])
    }
    return inf_key("if", "", [test, yes, no])
}

fn inf_direct_result(scope: InfScope, d: Definition, term: IrTerm) -> Text {
    if term.op != "call" or len(term.args) != len(d.fields) {
        return ""
    }
    var i = 0
    while i < len(term.args) {
        if not cache_named(term.args[i], d.fields[i].position) {
            return ""
        }
        set i = i + 1
    }
    id = native_lookup(scope.program, word(scope.program.file, term.start))
    return scope.summaries[id].result
}

fn inf_summary(scope: InfScope, d: Definition) -> InfSummary {
    var slots: List<InfSlot> = []
    var i = 0
    while i < len(d.fields) {
        set slots = append(slots, InfSlot(d.fields[i].position, InfFact("p" + text(i), false, 0)))
        set i = i + 1
    }
    original = backend_body(scope.program, d)
    cases = native_cases(d, original)
    body = cases.body
    lines = inf_prepare(scope, body.lines, slots, [])
    flow = inf_backward(scope, lines, [], true)
    var lints: List<InfLint> = []
    if len(body.lines) < len(original.lines) {
        set lints = inf_redundant_cases(d, original, cases)
    }
    set i = 0
    while i < len(d.fields) {
        p = d.fields[i]
        if not has_id(flow.live, p.position) and byte_at(p.name, 0) != 95 {
            symbol = d.name + "." + p.name
            set lints = append(lints, inf_issue("IneffectiveParameter", "Changing '" + symbol + "' cannot affect an observed result or check. Remove it or prefix its name with '_' for an intentional interface slot.", symbol, p.position, true))
        }
        set i = i + 1
    }
    set i = len(flow.lints)
    while i > 0 {
        set i = i - 1
        set lints = append(lints, flow.lints[i])
    }
    var result = ""
    set i = 0
    while i < len(lines) and lines[i].op == "bind" and not lines[i].value.barrier {
        set i = i + 1
    }
    if i + 1 == len(lines) and lines[i].op == "return" and (not flow.barrier or lines[i].value.erased < 0) {
        set result = lines[i].value.fact.key
    } else {
        set result = inf_choice_result(lines, i)
    }
    if len(body.lines) == 1 and body.lines[0].op == "return" {
        forwarded = inf_direct_result(scope, d, body.lines[0].value)
        if forwarded != "" {
            set result = forwarded
        }
    }
    var formula: List<IrStatement> = []
    cost = inf_body_cost(scope, body.lines, i)
    if cost <= 64 {
        set formula = body.lines
    }
    return InfSummary(true, flow.barrier, inf_reaches_host(scope, flow.live), flow.live, flow.writes, result, formula, cost, lints)
}
