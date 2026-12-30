record InfTest {
    key: Text,
    truth: Bool
}

fn inf_complement(op: Text) -> Text {
    if op == "==" {
        return "!="
    }
    if op == "!=" {
        return "=="
    }
    if op == ">" {
        return "<="
    }
    if op == "<" {
        return ">="
    }
    if op == ">=" {
        return "<"
    }
    if op == "<=" {
        return ">"
    }
    return ""
}

fn inf_assume(scope: InfScope, slots: List<InfSlot>, tests: List<InfTest>, term: IrTerm, value: InfValue, truth: Bool, level: Int) -> List<InfTest> {
    if level >= 8 or len(tests) >= 32 or value.barrier or value.fact.known or value.fact.key == "" {
        return tests
    }
    var out = append(tests, InfTest(value.fact.key, truth))
    negated = inf_key("not", "Bool", [value])
    if negated != "" {
        set out = append(out, InfTest(negated, not truth))
    }
    if term.op == "not" {
        inner = inf_value(scope, slots, term.args[0])
        return inf_assume(scope, slots, out, term.args[0], inner, not truth, level + 1)
    }
    both = term.op == "and" and truth or term.op == "or" and not truth
    opposite = inf_complement(term.op)
    if both or opposite != "" {
        left = inf_value(scope, slots, term.args[0])
        right = inf_value(scope, slots, term.args[1])
        if both {
            set out = inf_assume(scope, slots, out, term.args[0], left, truth, level + 1)
            return inf_assume(scope, slots, out, term.args[1], right, truth, level + 1)
        }
        key = inf_key(opposite, "Bool", [left, right])
        if key != "" {
            set out = append(out, InfTest(key, not truth))
        }
    }
    return out
}

fn inf_refine(value: InfValue, tests: List<InfTest>) -> InfValue {
    if value.barrier or value.fact.known or value.fact.key == "" {
        return value
    }
    var i = len(tests)
    while i > 0 {
        set i = i - 1
        if tests[i].key == value.fact.key {
            return InfValue(inf_boolean(tests[i].truth), value.need, value.checks, value.barrier, value.builds, value.erased, value.identity)
        }
    }
    return value
}

fn inf_ends(lines: List<InfLine>) -> Bool {
    if len(lines) == 0 {
        return false
    }
    last = lines[len(lines) - 1]
    return last.op == "return" or last.op == "fail" or last.op == "if" and inf_ends(last.yes) and inf_ends(last.no)
}

fn inf_held(fact: InfFact, site: Int) -> InfFact {
    if fact.key != "" {
        return fact
    }
    return InfFact("held" + text(site), false, 0)
}
