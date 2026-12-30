fn syn_term_dependencies(expr: Term) -> List<Int> {
    var result: List<Int> = []
    if (expr.tag == "name" or expr.tag == "call") and expr.number >= 0 {
        set result = append(result, expr.number)
    }
    var i = 0
    while i < len(expr.args) {
        refs = syn_term_dependencies(expr.args[i])
        var j = 0
        while j < len(refs) {
            set result = append(result, refs[j])
            set j = j + 1
        }
        set i = i + 1
    }
    return result
}

fn syn_line_dependencies(unit: Unit, lines: List<Statement>) -> List<Int> {
    var result: List<Int> = []
    var i = 0
    while i < len(lines) {
        line = lines[i]
        if line.tag == "do" {
            set result = append(result, gs_lookup(unit, line.name))
        }
        var k = 0
        while k < len(line.args) {
            refs = syn_term_dependencies(line.args[k])
            var j = 0
            while j < len(refs) {
                set result = append(result, refs[j])
                set j = j + 1
            }
            set k = k + 1
        }
        if line.tag == "if" {
            branches = [line.yes, line.no]
            var b = 0
            while b < 2 {
                refs = syn_line_dependencies(unit, branches[b])
                var j = 0
                while j < len(refs) {
                    set result = append(result, refs[j])
                    set j = j + 1
                }
                set b = b + 1
            }
        }
        set i = i + 1
    }
    return result
}

fn syn_dependencies(unit: Unit, origin: Int) -> List<Int> {
    d = unit.decls[origin]
    if d.tag != "fn" and d.tag != "step" and d.tag != "plan" and d.tag != "scenario" {
        return syn_term_dependencies(d.value)
    }
    var refs: List<Int> = []
    var i = 0
    while i < len(d.params) {
        param = d.params[i]
        if param.domain != "" {
            set refs = append(refs, gs_lookup(unit, param.domain))
        }
        set i = i + 1
    }
    body = syn_line_dependencies(unit, d.body)
    set i = 0
    while i < len(body) {
        set refs = append(refs, body[i])
        set i = i + 1
    }
    set i = 0
    while i < len(d.plan.events) {
        item = d.plan.events[i]
        set refs = append(refs, gs_lookup(unit, item.name))
        condition = syn_term_dependencies(item.condition)
        var j = 0
        while j < len(condition) {
            set refs = append(refs, condition[j])
            set j = j + 1
        }
        set i = i + 1
    }
    terms = syn_plan_terms(unit.file, d)
    set i = 0
    while i < len(terms) {
        targets = syn_term_dependencies(terms[i])
        var j = 0
        while j < len(targets) {
            set refs = append(refs, targets[j])
            set j = j + 1
        }
        set i = i + 1
    }
    return refs
}
