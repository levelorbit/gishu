record IrTerm {
    kind: Text,
    op: Text,
    start: Int,
    after: Int,
    target: Int,
    number: Int,
    args: List<IrTerm>
}

record IrStatement {
    op: Text,
    start: Int,
    target: Int,
    value: IrTerm,
    yes: List<IrStatement>,
    no: List<IrStatement>
}

record IrBody {
    after: Int,
    lines: List<IrStatement>
}

record IrScope {
    program: Program,
    result: Text,
    locals: List<Binding>,
    literals: List<Int>
}

fn ir_arguments(scope: IrScope, start: Int, expected: Text) -> IrTerm {
    program = scope.program
    file = program.file
    name = word(file, start)
    index = native_lookup(program, name)
    var close = ")"
    var i = start + 2
    var kind = "?"
    if name == "[" {
        set i = start + 1
        set close = "]"
        if list_type(expected) {
            set kind = element(expected)
        }
    }
    var args: List<IrTerm> = []
    while word(file, i) != close {
        var context = ""
        if index >= 0 {
            set context = program.definitions[index].fields[len(args)].kind
        } else if name == "[" {
            set context = kind
        } else if (name == "text_filter" or name == "text_join") and len(args) == 0 {
            set context = "List<Text>"
        } else if name == "append" or name == "put" or name == "reserve" {
            if len(args) == 0 {
                set context = expected
            } else if name == "append" or len(args) == 2 {
                set context = element(args[0].kind)
            }
        }
        item = ir_expression(scope, i, 1, context)
        if name == "[" {
            if len(args) == 0 {
                set kind = item.kind
            }
            set kind = match_type(file, i, kind, item.kind)
        }
        set args = append(args, item)
        set i = item.after
        if word(file, i) == "," {
            set i = i + 1
        }
    }
    if index >= 0 {
        d = program.definitions[index]
        var op = "call"
        if d.shape {
            set op = "record"
        }
        return IrTerm(d.result, op, start, i + 1, d.start + 1, 0, args)
    }
    if name == "[" {
        return IrTerm("List<" + kind + ">", "list", start, i + 1, -1, 0, args)
    }
    set kind = "Int"
    if native_text_result(name) {
        set kind = "Text"
    } else if name == "text_matches_at" {
        set kind = "Bool"
    } else if name == "text_filter" {
        set kind = "List<Int>"
    } else if name == "reserve" {
        set kind = args[0].kind
    } else if name == "append" or name == "put" {
        inner = match_type(file, start, element(args[0].kind), args[len(args) - 1].kind)
        set kind = "List<" + inner + ">"
    }
    return IrTerm(kind, "builtin", start, i + 1, -1, 0, args)
}

fn ir_primary(scope: IrScope, start: Int, expected: Text) -> IrTerm {
    file = scope.program.file
    token = word(file, start)
    if token == "(" {
        term = ir_expression(scope, start + 1, 1, expected)
        return IrTerm(term.kind, term.op, term.start, term.after + 1, term.target, term.number, term.args)
    }
    if token == "-" or token == "not" {
        value = ir_expression(scope, start + 1, 7, "")
        if token == "-" {
            return IrTerm("Int", "neg", start, value.after, -1, 0, [value])
        }
        return IrTerm("Bool", "not", start, value.after, -1, 0, [value])
    }
    if token == "true" {
        return IrTerm("Bool", "bool", start, start + 1, -1, 1, [])
    }
    if token == "false" {
        return IrTerm("Bool", "bool", start, start + 1, -1, 0, [])
    }
    head = byte_at(token, 0)
    if head == 34 {
        return IrTerm("Text", "text", start, start + 1, -1, 0, [])
    }
    if digit(head) {
        return IrTerm("Int", "int", start, start + 1, -1, int_literal(file, start), [])
    }
    if token == "[" or word(file, start + 1) == "(" {
        return ir_arguments(scope, start, expected)
    }
    slot = slot_of(scope.locals, token)
    local = scope.locals[slot]
    var site = 0
    if local.kind == "Text" and slot < len(scope.literals) {
        set site = scope.literals[slot]
    }
    return IrTerm(local.kind, "local", start, start + 1, local.position, site, [])
}

fn ir_expression(scope: IrScope, start: Int, minimum: Int, expected: Text) -> IrTerm {
    program = scope.program
    file = program.file
    var left = ir_primary(scope, start, expected)
    var op = word(file, left.after)
    while op == "." or op == "[" {
        if op == "[" {
            subscript = ir_expression(scope, left.after + 1, 1, "Int")
            set left = IrTerm(element(left.kind), "index", left.after, subscript.after + 1, -1, 0, [left, subscript])
        } else {
            fields = program.definitions[native_lookup(program, left.kind)].fields
            at = slot_of(fields, word(file, left.after + 1))
            field = fields[at]
            set left = IrTerm(field.kind, "field", left.after + 1, left.after + 2, field.position, at, [left])
        }
        set op = word(file, left.after)
    }
    var rank = precedence(op)
    while rank >= minimum {
        var context = ""
        if rank == 3 {
            set context = left.kind
        }
        right = ir_expression(scope, left.after + 1, rank + 1, context)
        var kind = left.kind
        if rank <= 4 {
            set kind = "Bool"
        }
        set left = IrTerm(kind, op, left.after, right.after, -1, 0, [left, right])
        set op = word(file, left.after)
        set rank = precedence(op)
    }
    if expected != "" and list_type(expected) and needs_element(left.kind) {
        resolved = match_type(file, start, expected, left.kind)
        return IrTerm(resolved, left.op, left.start, left.after, left.target, left.number, left.args)
    }
    return left
}

fn ir_control(scope: IrScope, start: Int) -> IrBody {
    file = scope.program.file
    op = word(file, start)
    test = ir_expression(scope, start + 1, 1, "Bool")
    yes = ir_block(scope, test.after)
    var no = IrBody(yes.after, [])
    if op == "if" and word(file, yes.after) == "else" {
        if word(file, yes.after + 1) == "if" {
            set no = ir_control(scope, yes.after + 1)
        } else {
            set no = ir_block(scope, yes.after + 1)
        }
    }
    return IrBody(no.after, [IrStatement(op, start, -1, test, yes.lines, no.lines)])
}

fn ir_block(scope: IrScope, start: Int) -> IrBody {
    file = scope.program.file
    var locals = scope.locals
    var literals = scope.literals
    var lines: List<IrStatement> = []
    var i = start + 1
    while word(file, i) != "}" {
        current = IrScope(scope.program, scope.result, locals, literals)
        token = word(file, i)
        if token == "if" or token == "while" {
            branch = ir_control(current, i)
            set lines = append(lines, branch.lines[0])
            set i = branch.after
        } else {
            var op = token
            var expected = ""
            var target = -1
            var expression_start = i + 1
            if token == "return" {
                set expected = scope.result
            } else if token == "fail" {
                set expected = "Text"
                set expression_start = i + 2
            } else if token == "set" {
                binding = locals[slot_of(locals, word(file, i + 1))]
                set expected = binding.kind
                set target = binding.position
                set expression_start = i + 3
            } else {
                set target = i
                if token == "var" {
                    set target = i + 1
                } else {
                    set op = "bind"
                }
                set expression_start = target + 2
                if word(file, target + 1) == ":" {
                    annotation = type_at(file, expression_start)
                    set expected = annotation.kind
                    set expression_start = annotation.after + 1
                }
            }
            value = ir_expression(current, expression_start, 1, expected)
            if op == "bind" and value.kind == "Text" {
                site = native_table_site(scope.program, value)
                if site > 0 {
                    while len(literals) < len(locals) {
                        set literals = append(literals, 0)
                    }
                    set literals = append(literals, site)
                }
            }
            if op == "bind" or op == "var" {
                set locals = append(locals, native_binding(word(file, target), value.kind, op == "var", target))
            }
            set lines = append(lines, IrStatement(op, i, target, value, [], []))
            set i = value.after
            if op == "fail" {
                set i = i + 1
            }
        }
    }
    return IrBody(i + 1, lines)
}

fn backend_body(program: Program, d: Definition) -> IrBody {
    return ir_block(IrScope(program, d.result, d.fields, []), d.body)
}

record IrAction {
    op: Text,
    args: List<Int>,
    number: Int,
    mark: Text,
    low: Int,
    high: Int,
    pure: Bool
}

record IrResult {
    code: List<IrAction>,
    slot: Int
}

record IrLocal {
    target: Int,
    slot: Int,
    owned: Bool
}

record IrContext {
    program: Program,
    locals: List<IrLocal>,
    prefix: Text,
    caller: Int,
    fuel: Int,
    builder: Int
}

fn ir_unknown(op: Text, args: List<Int>, number: Int, mark: Text, pure: Bool) -> IrAction {
    return IrAction(op, args, number, mark, -9223372036854775807 - 1, 9223372036854775807, pure)
}

fn ir_stop() -> IrResult {
    return IrResult([], -1)
}

fn ir_add(code: List<IrAction>, item: IrAction) -> IrResult {
    return IrResult(append(code, item), len(code))
}

fn ir_constant(code: List<IrAction>, item: IrAction) -> IrResult {
    var i = len(code)
    while i > 0 and len(code) - i < 10 {
        set i = i - 1
        previous = code[i]
        if previous.op == item.op and previous.mark == item.mark and (item.op == "literal" or previous.number == item.number) {
            return IrResult(code, i)
        }
        if not previous.pure {
            set i = 0
        }
    }
    return ir_add(code, item)
}

fn ir_const(code: List<IrAction>, value: Int) -> IrResult {
    return ir_constant(code, IrAction("const", [], value, "", value, value, true))
}

fn ir_bool(code: List<IrAction>, value: Bool) -> IrResult {
    if value {
        return ir_const(code, 1)
    }
    return ir_const(code, 0)
}

fn ir_slot(scope: IrContext, target: Int) -> Int {
    var i = len(scope.locals)
    while i > 0 {
        set i = i - 1
        if scope.locals[i].target == target {
            return scope.locals[i].slot
        }
    }
    return -1
}

fn ir_inverse(op: Text) -> Text {
    if op == "==" {
        return "!="
    }
    if op == "!=" {
        return "=="
    }
    if op == "<" {
        return ">="
    }
    if op == "<=" {
        return ">"
    }
    if op == ">" {
        return "<="
    }
    return "<"
}

fn ir_min(a: Int, b: Int) -> Int {
    if a < b {
        return a
    }
    return b
}

fn ir_max(a: Int, b: Int) -> Int {
    if a > b {
        return a
    }
    return b
}

fn ir_power(value: Int) -> Int {
    var n = value
    var shift = 0
    while n > 1 and n % 2 == 0 {
        set shift = shift + 1
        set n = n / 2
    }
    if n == 1 {
        return shift
    }
    return 0
}

fn ir_checked(op: Text, a: Int, b: Int, left: IrAction, right: IrAction) -> IrAction {
    var args = [a, b]
    var value = 0
    if right.op == "const" {
        set value = right.number
        if (op == "+" or op == "-") and value >= 0 and value <= 4095 {
            set args = [a]
        }
    }
    if op == "/" or op == "%" {
        if right.low > 0 or right.high < -1 {
            if left.low >= 0 and ir_power(value) > 0 {
                if op == "%" {
                    return IrAction("mask", [a], value - 1, "", 0, ir_min(value - 1, left.high), true)
                }
                return IrAction("lsr", [a], ir_power(value), "", left.low / value, left.high / value, true)
            }
            if op == "%" {
                var limit = 0
                if right.low > 0 {
                    set limit = right.high - 1
                } else {
                    set limit = -(right.low + 1)
                }
                return IrAction(op, args, value, "", ir_max(-limit, ir_min(0, left.low)), ir_min(limit, ir_max(0, left.high)), true)
            }
            if right.high < 0 {
                return IrAction(op, args, value, "", ir_min(0, left.high / right.high), ir_max(0, left.low / right.high), true)
            }
            return IrAction(op, args, value, "", ir_min(0, left.low / right.low), ir_max(0, left.high / right.low), true)
        }
    } else if integer_defined(op, left.low, right.low) and integer_defined(op, left.high, right.high) and integer_defined(op, left.low, right.high) and integer_defined(op, left.high, right.low) {
        aa = integer_result(op, left.low, right.low)
        ab = integer_result(op, left.low, right.high)
        ba = integer_result(op, left.high, right.low)
        bb = integer_result(op, left.high, right.high)
        lo = ir_min(ir_min(aa, ab), ir_min(ba, bb))
        hi = ir_max(ir_max(aa, ab), ir_max(ba, bb))
        if op == "*" and ir_power(value) > 0 {
            return IrAction("lsl", [a], ir_power(value), "", lo, hi, true)
        }
        return IrAction(op, args, value, "", lo, hi, true)
    }
    if op == "*" and a == b {
        largest_root = 3037000499
        return IrAction(op, args, value, "", 0, largest_root * largest_root, false)
    }
    return ir_unknown(op, args, value, "", false)
}

fn ir_negate(code: List<IrAction>, a: Int) -> IrResult {
    source = code[a]
    maximum = 9223372036854775807
    if source.op == "const" and source.number >= -maximum {
        return ir_const(code, -source.number)
    }
    if source.op == "neg" and code[source.args[0]].op != "var" {
        return IrResult(code, source.args[0])
    }
    return ir_add(code, IrAction("neg", [a], 0, "", -ir_max(-maximum, source.high), -ir_max(-maximum, source.low), source.low >= -maximum))
}

fn ir_binary(code: List<IrAction>, op: Text, a: Int, b: Int) -> IrResult {
    left = code[a]
    right = code[b]
    if precedence(op) <= 4 {
        if left.op == "const" and right.op == "const" or a == b {
            return ir_bool(code, fold_compare(op, left.number, right.number))
        }
        if left.op == "const" and left.number >= 0 and left.number <= 4095 {
            return ir_add(code, IrAction("cmp", [b], left.number, reverse_comparison(op), 0, 1, true))
        }
        if right.op == "const" and right.number >= 0 and right.number <= 4095 {
            return ir_add(code, IrAction("cmp", [a], right.number, op, 0, 1, true))
        }
        return ir_add(code, IrAction("cmp", [a, b], 0, op, 0, 1, true))
    }
    if left.op == "const" and right.op == "const" and integer_defined(op, left.number, right.number) {
        return ir_const(code, integer_result(op, left.number, right.number))
    }
    if left.op == "const" and (op == "+" or op == "*") and right.op != "const" {
        return ir_binary(code, op, b, a)
    }
    if (op == "/" or op == "%") and right.low > 0 and left.low > -right.low and left.high < right.low {
        if op == "%" {
            return IrResult(code, a)
        }
        return ir_const(code, 0)
    }
    if right.op == "const" {
        if (op == "+" or op == "-") and right.number == 0 or (op == "*" or op == "/") and right.number == 1 {
            return IrResult(code, a)
        }
        if (op == "+" or op == "-") and right.number < 0 and right.number >= -4095 {
            positive = ir_const(code, -right.number)
            if op == "+" {
                return ir_binary(positive.code, "-", a, positive.slot)
            }
            return ir_binary(positive.code, "+", a, positive.slot)
        }
        if right.number == -1 and (op == "*" or op == "/" or op == "%") {
            negated = ir_negate(code, a)
            if op == "%" {
                return ir_const(negated.code, 0)
            }
            return negated
        }
        if op == "*" and right.number == 0 or op == "%" and right.number == 1 {
            return ir_const(code, 0)
        }
        if right.number != 0 and left.number == right.number and len(left.args) > 0 and code[left.args[0]].op != "var" {
            if op == "+" and left.op == "-" or op == "-" and left.op == "+" or op == "/" and left.op == "*" {
                return IrResult(code, left.args[0])
            }
            if op == "%" and left.op == "*" {
                return ir_const(code, 0)
            }
        }
    }
    if op == "-" and left.op == "const" and left.number == 0 {
        return ir_negate(code, b)
    }
    if a == b and op == "-" {
        return ir_const(code, 0)
    }
    var cursor = len(code)
    while cursor > a + 1 and len(code) - cursor < 8 {
        set cursor = cursor - 1
        prior = code[cursor]
        if prior.op == op and len(prior.args) > 0 and prior.args[0] == a {
            if len(prior.args) == 2 and ir_same(code, prior.args[1], b) or len(prior.args) == 1 and right.op == "const" and prior.number == right.number {
                return IrResult(code, cursor)
            }
        }
        if not prior.pure {
            set cursor = 0
        }
    }
    return ir_add(code, ir_checked(op, a, b, left, right))
}

fn ir_last_read(code: List<IrAction>, base: Int, offset: Int, key: Bool) -> Int {
    var i = len(code)
    while i > base + 1 and len(code) - i < 48 {
        set i = i - 1
        item = code[i]
        if key and item.op == "call" and item.mark == "_gi_text_key" and item.args[0] == base {
            return i
        }
        if not key and item.op == "load" and item.args[0] == base and item.number == offset {
            return i
        }
        if item.op == "label" and code[base].op != "var" {
            var entry = item.number
            if len(code) - entry > 48 {
                return -1
            }
            while entry < i and code[entry].pure {
                set entry = entry + 1
            }
            set i = entry
        } else if item.op == "label" or item.op == "loop" or item.op == "set" and item.args[0] == base {
            return -1
        }
    }
    return -1
}

fn ir_load(code: List<IrAction>, base: Int, offset: Int) -> IrResult {
    if offset == 16 and code[base].op == "arg" {
        var k = base + 1
        while k < len(code) and (code[k].op == "arg" or code[k].mark == "header") {
            if code[k].mark == "header" and code[k].args[0] == base {
                return IrResult(code, k)
            }
            set k = k + 1
        }
    }
    previous = ir_last_read(code, base, offset, false)
    if previous >= 0 {
        return IrResult(code, previous)
    }
    if offset == 16 {
        return ir_add(code, IrAction("load", [base], offset, "", 0, 9223372036854775807, true))
    }
    return ir_add(code, ir_unknown("load", [base], offset, "", true))
}

fn ir_call(code: List<IrAction>, target: Text, args: List<Int>) -> IrResult {
    return ir_add(code, ir_unknown("call", args, 0, target, false))
}

fn ir_drop(slot: Int) -> IrAction {
    return ir_unknown("call", [slot], 0, "_gi_drop", false)
}

fn ir_element(code: List<IrAction>, base: Int, index: Int, op: Text, site: Int, shape: Text) -> IrResult {
    var i = len(code)
    while i > base + 1 and len(code) - i < 16 {
        set i = i - 1
        item = code[i]
        if item.op == "label" or item.op == "loop" or item.op == "set" and (item.args[0] == index or item.args[0] == base) {
            set i = 0
        } else if item.op == op and item.args[0] == base and ir_same(code, index, item.args[1]) {
            return IrResult(code, i)
        }
    }
    size = ir_load(code, base, 16)
    args = [base, index, size.slot]
    if op == "byte" {
        return ir_add(size.code, IrAction(op, args, 0, "", 0, 255, false))
    }
    return ir_add(size.code, ir_unknown(op, args, site, shape, false))
}

fn ir_simple(term: IrTerm) -> Bool {
    return scalar(term.kind) and (term.op == "local" or term.op == "int" or term.op == "bool" or term.op == "neg" and term.args[0].op == "int")
}

fn ir_select(scope: IrContext, code: List<IrAction>, source: List<IrStatement>) -> IrResult {
    var lines = source
    if len(lines) == 1 and lines[0].op == "if" and len(lines[0].no) == 1 {
        branch = lines[0]
        set lines = [IrStatement("if", branch.start, -1, branch.value, branch.yes, []), branch.no[0]]
    }
    n = len(lines)
    if n == 1 and lines[0].op == "return" and scalar(lines[0].value.kind) {
        return ir_lower(scope, code, lines[0].value)
    }
    if n < 2 or n > 4 or lines[0].op != "if" or lines[n - 1].op != "return" or not ir_simple(lines[n - 1].value) {
        return ir_stop()
    }
    var result = ir_lower(scope, code, lines[n - 1].value)
    var i = n - 1
    while i > 0 {
        set i = i - 1
        line = lines[i]
        if line.op != "if" or len(line.yes) != 1 or len(line.no) != 0 or line.yes[0].op != "return" or not ir_simple(line.yes[0].value) {
            return ir_stop()
        }
        test = line.value
        if test.op != "local" and (not comparison_operator(test.op) or not ir_simple(test.args[0]) or not ir_simple(test.args[1])) {
            return ir_stop()
        }
        yes = ir_lower(scope, result.code, line.yes[0].value)
        if result.slot < 0 or yes.slot < 0 {
            return ir_stop()
        }
        condition = ir_lower(scope, yes.code, test)
        if condition.slot < 0 {
            return ir_stop()
        }
        item = condition.code[condition.slot]
        a = yes.slot
        b = result.slot
        lo = ir_min(condition.code[a].low, condition.code[b].low)
        hi = ir_max(condition.code[a].high, condition.code[b].high)
        bit = lo == 0 and hi == 1 and condition.code[a].op == "const" and condition.code[b].op == "const"
        if item.op == "const" {
            if item.number == 0 {
                set result = IrResult(condition.code, b)
            } else {
                set result = IrResult(condition.code, a)
            }
        } else if bit and condition.code[a].number == 1 {
            if item.low >= 0 and item.high <= 1 {
                set result = condition
            } else {
                set result = ir_binary(condition.code, "!=", condition.slot, b)
            }
        } else if item.op == "cmp" and condition.slot >= len(yes.code) and condition.slot == len(condition.code) - 1 {
            var args = item.args
            var op = item.mark
            if len(args) == 2 and args[0] > args[1] {
                set args = [args[1], args[0]]
                set op = reverse_comparison(op)
            }
            var select_value = item
            if bit {
                set select_value = IrAction("cmp", args, item.number, ir_inverse(op), 0, 1, true)
            } else if op == ">=" or op == "<=" or op == "!=" {
                set select_value = IrAction("select", append(append(args, b), a), item.number, ir_inverse(op), lo, hi, true)
            } else {
                set select_value = IrAction("select", append(append(args, a), b), item.number, op, lo, hi, true)
            }
            set result = IrResult(put(condition.code, condition.slot, select_value), condition.slot)
        } else if bit {
            set result = ir_binary(condition.code, "==", condition.slot, a)
        } else {
            set result = ir_add(condition.code, IrAction("select", [condition.slot, a, b], 0, "!=", lo, hi, true))
        }
    }
    return result
}

fn ir_guarded(scope: IrContext, code: List<IrAction>, lines: List<IrStatement>) -> IrResult {
    n = len(lines)
    if n < 2 or n > 4 or lines[n - 1].op != "return" {
        return ir_stop()
    }
    guard = lines[0]
    if guard.op != "if" or len(guard.yes) != 1 or len(guard.no) != 0 or guard.yes[0].op != "return" or not ir_simple(guard.yes[0].value) {
        return ir_stop()
    }
    first = ir_lower(scope, code, guard.yes[0].value)
    if first.slot < 0 {
        return ir_stop()
    }
    result = ir_add(first.code, ir_unknown("var", [first.slot], 0, "", true))
    done = scope.prefix + "result"
    test = ir_jump(scope, result.code, guard.value, true, done)
    if test.slot < 0 {
        return ir_stop()
    }
    var child = scope
    var ops = test.code
    var i = 1
    while i + 1 < n {
        line = lines[i]
        if line.op == "var" and scalar(line.value.kind) {
            value = ir_lower(child, ops, line.value)
            if value.slot < 0 {
                return ir_stop()
            }
            local = IrLocal(line.target, len(value.code), false)
            set child = IrContext(scope.program, append(child.locals, local), scope.prefix, scope.caller, scope.fuel, -1)
            set ops = append(value.code, ir_unknown("var", [value.slot], 0, "", true))
        } else if line.op == "if" and len(line.no) == 0 and len(line.yes) == 1 and line.yes[0].op == "set" and scalar(line.yes[0].value.kind) {
            branch = ir_branch(child, ops, line)
            if branch.slot < 0 {
                return ir_stop()
            }
            set ops = branch.code
        } else {
            return ir_stop()
        }
        set i = i + 1
    }
    value = ir_lower(child, ops, lines[n - 1].value)
    if value.slot < 0 {
        return ir_stop()
    }
    var before = len(result.code)
    while before < len(test.code) and test.code[before].mark != done {
        set before = before + 1
    }
    if before == len(test.code) {
        return value
    }
    if guard.value.op == "and" or guard.value.op == "or" or guard.value.op == "not" {
        set before = len(result.code)
    }
    store = append(value.code, ir_unknown("set", [result.slot, value.slot], 0, "", false))
    return IrResult(append(store, ir_marker("label", done, before)), result.slot)
}

fn ir_inline_result(scope: IrContext, code: List<IrAction>, lines: List<IrStatement>, scalar_result: Bool) -> IrResult {
    if len(lines) == 0 {
        return ir_stop()
    }
    if scalar_result {
        expanded = ir_select(scope, code, lines)
        if expanded.slot < 0 and lines[0].op == "if" {
            return ir_guarded(scope, code, lines)
        }
        return expanded
    }
    if len(lines) > 4 or lines[len(lines) - 1].op != "return" {
        return ir_stop()
    }
    var child = scope
    var ops = code
    var i = 0
    while i + 1 < len(lines) {
        line = lines[i]
        if line.op != "bind" {
            return ir_stop()
        }
        item = ir_project(child, ops, line.value)
        if item.slot < 0 {
            return ir_stop()
        }
        local = IrLocal(line.target, item.slot, false)
        set child = IrContext(scope.program, append(child.locals, local), scope.prefix, scope.caller, scope.fuel, -1)
        set ops = item.code
        set i = i + 1
    }
    return ir_project(child, ops, lines[i].value)
}

fn ir_out_of_line(scope: IrContext, code: List<IrAction>, d: Definition) -> Bool {
    return scope.fuel == 0 or d.start == scope.caller or d.end == d.body or d.end - d.body > 72 or len(code) > 160
}

fn ir_inline_body(child: IrContext, code: List<IrAction>, d: Definition, parsed: IrBody, edit: Bool, args: List<Int>) -> IrResult {
    if not edit {
        return ir_inline_result(child, code, parsed.lines, scalar(d.result))
    }
    changes = ir_list_edits(child.program.file, parsed.lines, 0, d.fields[0].position)
    if parsed.after != d.end or changes.after <= 0 {
        return ir_stop()
    }
    if len(parsed.lines) == 1 and parsed.lines[0].op == "return" {
        return ir_edit_list(child, code, parsed.lines[0].value, args[0])
    }
    result = ir_statements(child, code, changes.lines)
    if result.slot < 0 {
        return ir_stop()
    }
    return IrResult(result.code, args[0])
}

fn ir_inline(scope: IrContext, code: List<IrAction>, d: Definition, args: List<Int>, site: Int, edit: Bool) -> IrResult {
    if ir_out_of_line(scope, code, d) {
        return ir_stop()
    }
    file = scope.program.file
    first = word(file, d.body + 1)
    if scalar(d.result) and first != "return" and first != "if" {
        return ir_stop()
    }
    var i = d.body + 1
    while i < d.end - 1 {
        token = word(file, i)
        if byte_at(token, 0) == 34 {
            return ir_stop()
        }
        set i = i + 1
    }
    var locals: List<IrLocal> = []
    set i = 0
    while i < len(args) {
        set locals = append(locals, IrLocal(d.fields[i].position, args[i], false))
        set i = i + 1
    }
    child = IrContext(scope.program, locals, scope.prefix + "call" + text(site) + "_", d.start, scope.fuel - 1, -1)
    parsed = backend_body(scope.program, d)
    expanded = ir_inline_body(child, code, d, parsed, edit, args)
    if len(expanded.code) - len(code) > 36 {
        return ir_stop()
    }
    set i = len(code)
    while i < len(expanded.code) {
        item = expanded.code[i]
        if item.op == "literal" or item.op == "directory" {
            return ir_stop()
        }
        if not edit and item.op == "call" and (i != expanded.slot or i + 1 != len(expanded.code) or i - len(code) > 8 or not native_prefix_at(item.mark, 0, "_g_")) {
            return ir_stop()
        }
        set i = i + 1
    }
    return expanded
}

fn ir_summary_candidate(scope: IrContext, d: Definition) -> Bool {
    if scope.fuel == 0 or d.start == scope.caller or d.result != "Int" or d.end - d.body > 160 {
        return false
    }
    var narrowed = false
    var i = d.body + 1
    while i < d.end {
        token = word(scope.program.file, i)
        if token == "while" or token == "var" {
            return false
        }
        if token == "byte_at" or token == "byte_count" or token == "len" or token == "%" {
            set narrowed = true
        }
        set i = i + 1
    }
    return narrowed
}

fn ir_scalar_call(scope: IrContext, code: List<IrAction>, d: Definition, args: List<Int>) -> IrResult {
    target = "_g_" + d.name
    if not ir_summary_candidate(scope, d) {
        return ir_call(code, target, args)
    }
    body = ir_function(scope.program, d, 0, "", backend_body(scope.program, d))
    var low = 9223372036854775807
    var high = -9223372036854775807 - 1
    var i = 0
    while i < len(body.code) {
        if body.code[i].op == "ret" {
            value = body.code[body.code[i].args[0]]
            set low = ir_min(low, value.low)
            set high = ir_max(high, value.high)
        }
        set i = i + 1
    }
    if low > high {
        return ir_call(code, target, args)
    }
    return ir_add(code, IrAction("call", args, 0, target, low, high, false))
}

fn ir_short_text(value: IrAction) -> Int {
    if value.op != "literal" or byte_count(value.mark) > 9 {
        return -1
    }
    var key = 0
    var i = byte_count(value.mark) - 2
    while i > 0 {
        c = byte_at(value.mark, i)
        if c == 92 {
            return -1
        }
        set key = key * 256 + c
        set i = i - 1
    }
    return key * 8 + byte_count(value.mark) - 2
}

fn ir_text_key(code: List<IrAction>, base: Int) -> IrResult {
    previous = ir_last_read(code, base, 0, true)
    if previous >= 0 {
        return IrResult(code, previous)
    }
    return ir_add(code, ir_unknown("call", [base], 0, "_gi_text_key", true))
}

fn ir_primitive(scope: IrContext, code: List<IrAction>, term: IrTerm, args: List<Int>) -> IrResult {
    name = word(scope.program.file, term.start)
    if term.op == "probe" {
        return ir_call(code, "_gi_probe", args)
    }
    if term.op == "call" {
        d = scope.program.definitions[native_lookup(scope.program, name)]
        if d.start != scope.caller {
            indexed = ir_indexed_lookup(scope.program, d, term, code, args)
            if indexed.slot >= 0 {
                return indexed
            }
        }
        if d.result == "Text" and len(args) == 0 and d.end == d.body + 4 and word(scope.program.file, d.body + 1) == "return" {
            token = word(scope.program.file, d.body + 2)
            if byte_at(token, 0) == 34 {
                return ir_constant(code, ir_unknown("literal", [], term.start, token, true))
            }
        }
        if d.end == d.body or not scalar(d.result) {
            return ir_stop()
        }
        expanded = ir_inline(scope, code, d, args, term.start, false)
        if expanded.slot >= 0 {
            return expanded
        }
        return ir_scalar_call(scope, code, d, args)
    }
    first = args[0]
    kind = term.args[0].kind
    if term.op == "index" {
        if code[first].op == "directory" {
            return ir_array_read(code, first, args[1])
        }
        var shape = "ref"
        if scalar(term.kind) {
            set shape = "scalar"
        }
        return ir_element(code, first, args[1], "index", term.start, shape)
    }
    if term.op == "builtin" {
        if name == "text_find" {
            start = ir_const(code, 0)
            return ir_call(start.code, "_gi_borrow_find", [first, args[1], start.slot])
        }
        if name == "text_find_from" {
            return ir_call(code, "_gi_borrow_find", args)
        }
        if name == "text_matches_at" {
            return ir_call(code, "_gi_borrow_matches", args)
        }
        if name == "byte_count" or name == "len" and list_type(kind) {
            if code[first].op == "literal" {
                return ir_const(code, native_static_byte(code[first].mark, -1))
            }
            if code[first].op == "directory" {
                return ir_const(code, code[first].number)
            }
            return ir_load(code, first, 16)
        }
        if name == "len" {
            return ir_add(code, IrAction("call", args, 0, "_gi_borrow_len", 0, 9223372036854775807, false))
        }
        if name == "byte_at" {
            if code[first].op == "literal" {
                at = code[args[1]]
                if at.op == "const" and at.number >= 0 {
                    value = native_static_byte(code[first].mark, at.number)
                    if value >= 0 {
                        return ir_const(code, value)
                    }
                }
                index = native_search_index(scope.program, -1, code[first].mark)
                if index >= 0 {
                    data = scope.program.tables[index].data
                    base = ir_add(code, ir_unknown("directory", [], term.start, native_table_bytes(data, term.start), true))
                    return ir_add(base.code, IrAction("call", [base.slot, args[1]], 0, "_gi_rank_byte", 0, 255, false))
                }
            }
            return ir_element(code, first, args[1], "byte", 0, "")
        }
        return ir_stop()
    }
    if term.op == "neg" or term.op == "not" {
        source = code[first]
        if term.op == "not" {
            if source.op == "const" {
                return ir_bool(code, source.number == 0)
            }
            return ir_add(code, IrAction("not", args, 0, "", 0, 1, true))
        }
        return ir_negate(code, first)
    }
    if not scalar(kind) {
        if term.op == "==" or term.op == "!=" {
            var helper = "_gi_borrow_equal"
            if kind == "Text" {
                set helper = "_gi_borrow_text_equal"
                var key = ir_short_text(code[args[1]])
                var other = first
                if key < 0 {
                    set key = ir_short_text(code[first])
                    set other = args[1]
                }
                if key == 0 {
                    size = ir_load(code, other, 16)
                    zero = ir_const(size.code, 0)
                    return ir_binary(zero.code, term.op, size.slot, zero.slot)
                }
                if key > 0 {
                    packed = ir_text_key(code, other)
                    constant = ir_const(packed.code, key)
                    return ir_binary(constant.code, term.op, packed.slot, constant.slot)
                }
            }
            result = ir_call(code, helper, args)
            if term.op == "!=" {
                return ir_add(result.code, IrAction("not", [result.slot], 0, "", 0, 1, true))
            }
            return result
        }
        return ir_stop()
    }
    return ir_binary(code, term.op, first, args[1])
}

fn ir_marker(op: Text, mark: Text, pos: Int) -> IrAction {
    return ir_unknown(op, [], pos, mark, false)
}

fn ir_interval(scope: IrContext, code: List<IrAction>, term: IrTerm, positive: Bool, mark: Text) -> IrResult {
    interval = native_interval(term)
    if len(interval) == 0 {
        return ir_stop()
    }
    var match = 0
    if positive {
        set match = 1
    }
    slot = ir_slot(scope, interval[0])
    if slot < 0 {
        return ir_stop()
    }
    return ir_add(code, IrAction("range", [slot], match, mark, interval[1], interval[2], false))
}

fn ir_jump(scope: IrContext, code: List<IrAction>, term: IrTerm, positive: Bool, mark: Text) -> IrResult {
    if term.op == "not" {
        return ir_jump(scope, code, term.args[0], not positive, mark)
    }
    if term.op == "and" or term.op == "or" {
        if term.op == "or" and term.args[0].op == "or" {
            packed = ir_membership(scope, code, term, 11)
            if packed.slot >= 0 {
                if positive {
                    return ir_add(packed.code, ir_unknown("cbnz", [packed.slot], 0, mark, false))
                }
                return ir_add(packed.code, ir_unknown("cbz", [packed.slot], 0, mark, false))
            }
        }
        interval = ir_interval(scope, code, term, positive, mark)
        if interval.slot >= 0 {
            return interval
        }
        short = term.op == "or"
        var target = mark
        if positive != short {
            set target = scope.prefix + "skip" + text(term.start)
        }
        left = ir_jump(scope, code, term.args[0], short, target)
        if left.slot < 0 {
            return ir_stop()
        }
        right = ir_jump(scope, left.code, term.args[1], positive, mark)
        if right.slot < 0 {
            return ir_stop()
        }
        if positive != short {
            return ir_add(right.code, ir_marker("label", target, len(code)))
        }
        return right
    }
    result = ir_lower(scope, code, term)
    if result.slot < 0 {
        return ir_stop()
    }
    item = result.code[result.slot]
    if item.op == "const" {
        if (item.number != 0) == positive {
            return ir_add(result.code, ir_marker("jump", mark, 0))
        }
        return result
    }
    if item.op == "cmp" and result.slot >= len(code) and result.slot == len(result.code) - 1 {
        var op = item.mark
        if not positive {
            set op = ir_inverse(op)
        }
        jump = ir_unknown(op, item.args, item.number, mark, false)
        return IrResult(put(result.code, result.slot, jump), result.slot)
    }
    if positive {
        return ir_add(result.code, ir_unknown("cbnz", [result.slot], 0, mark, false))
    }
    return ir_add(result.code, ir_unknown("cbz", [result.slot], 0, mark, false))
}

fn ir_record_kind(kind: Text) -> Bool {
    return not scalar(kind) and kind != "Text" and not list_type(kind)
}

fn ir_construct(scope: IrContext, code: List<IrAction>, term: IrTerm, prefix: List<Int>) -> IrResult {
    if len(term.args) > 32 or scope.fuel == 0 and term.op == "call" {
        return ir_stop()
    }
    var ops = code
    var args: List<Int> = []
    var i = 0
    while i < len(term.args) {
        part = term.args[i]
        if not scalar(part.kind) and ir_snapshot(scope, ops, part) {
            return ir_stop()
        }
        var slot = -1
        if i < len(prefix) {
            set slot = prefix[i]
        } else {
            item = ir_project(scope, ops, part)
            if item.slot < 0 {
                return ir_stop()
            }
            set slot = item.slot
            set ops = item.code
        }
        if ops[slot].op == "var" {
            set ops = append(ops, ir_unknown("copy", [slot], 0, "", true))
            set slot = len(ops) - 1
        }
        set args = append(args, slot)
        set i = i + 1
    }
    if term.op == "record" {
        return ir_add(ops, ir_unknown("tuple", args, 0, "", true))
    }
    name = word(scope.program.file, term.start)
    id = native_lookup(scope.program, name)
    if len(scope.program.entries) > 0 and scope.program.entries[id] != "" and not ir_record_kind(term.kind) {
        set i = 0
        while i < len(args) {
            if ops[args[i]].op == "tuple" or ops[args[i]].op == "directory" {
                return ir_stop()
            }
            set i = i + 1
        }
        return ir_call(ops, "_gb_" + name, args)
    }
    return ir_inline(scope, ops, scope.program.definitions[id], args, term.start, false)
}

fn ir_field(program: Program, code: List<IrAction>, base: Int, kind: Text, field: Int) -> IrResult {
    if base < 0 {
        return ir_stop()
    }
    owner = code[base]
    if owner.op == "tuple" {
        return IrResult(code, owner.args[field])
    }
    layout = program.definitions[native_lookup(program, kind)]
    if len(layout.fields) > 255 {
        idx = ir_const(code, field)
        return ir_call(idx.code, "_gi_borrow_at", [base, idx.slot])
    }
    return ir_load(code, base, native_field_offset(layout, field))
}

fn ir_project(scope: IrContext, code: List<IrAction>, term: IrTerm) -> IrResult {
    if term.op == "local" {
        return IrResult(code, ir_slot(scope, term.target))
    }
    if term.op == "record" or term.op == "call" and ir_record_kind(term.kind) {
        return ir_construct(scope, code, term, [])
    }
    if term.op == "field" {
        root = term.args[0]
        if root.op == "local" {
            return ir_field(scope.program, code, ir_slot(scope, root.target), root.kind, term.number)
        }
        if root.op == "call" and scalar(term.kind) {
            id = native_lookup(scope.program, word(scope.program.file, root.start))
            if ir_out_of_line(scope, code, scope.program.definitions[id]) {
                held = ir_owned(scope, code, root)
                value = ir_field(scope.program, held.code, held.slot, root.kind, term.number)
                return ir_finish_owned(value, [held.slot])
            }
        }
        base = ir_project(scope, code, root)
        return ir_field(scope.program, base.code, base.slot, root.kind, term.number)
    }
    return ir_lower(scope, code, term)
}

fn ir_input(scope: IrContext, code: List<IrAction>, term: IrTerm, index: Int) -> IrResult {
    if index == 0 and (term.op == "index" or term.op == "builtin" and word(scope.program.file, term.start) == "len") {
        return ir_array_source(scope, code, term.args[0])
    }
    return ir_lower(scope, code, term.args[index])
}

fn ir_fresh_reference(term: IrTerm) -> Bool {
    return not scalar(term.kind) and term.op != "local" and term.op != "field" and term.op != "index" and term.op != "text"
}

fn ir_lower(scope: IrContext, code: List<IrAction>, term: IrTerm) -> IrResult {
    if term.op == "tally" {
        count = ir_slot(scope, term.target)
        result = ir_lower(scope, code, term.args[0])
        if count < 0 or result.slot < 0 {
            return ir_stop()
        }
        test = result.code[result.slot]
        if test.op == "cmp" and result.slot >= len(code) and result.slot == len(result.code) - 1 {
            inc = IrAction("cinc", append(test.args, count), test.number, test.mark, 0, 9223372036854775807, true)
            return IrResult(put(result.code, result.slot, inc), result.slot)
        }
        return ir_add(result.code, IrAction("+", [count, result.slot], 0, "", 0, 9223372036854775807, true))
    }
    if term.op == "local" or term.op == "field" {
        value = ir_project(scope, code, term)
        if value.slot >= 0 and (value.code[value.slot].op == "tuple" or value.code[value.slot].op == "directory") {
            return ir_stop()
        }
        return value
    }
    if term.op == "int" or term.op == "bool" {
        return ir_const(code, term.number)
    }
    if term.op == "text" {
        return ir_constant(code, ir_unknown("literal", [], term.start, word(scope.program.file, term.start), true))
    }
    if cache_builtin(scope.program.file, term, "len") and term.args[0].kind == "List<Int>" {
        producer = term.args[0]
        roles = native_filter_call(scope.program, producer)
        if len(roles) > 0 {
            return ir_filter_call(scope, code, producer, roles, true)
        }
    }
    if ir_fresh_reference(term) and not (term.op == "call" and term.kind == "Text" and len(term.args) == 0) {
        if term.op == "call" and (term.kind == "Text" or list_type(term.kind)) {
            program = scope.program
            name = word(program.file, term.start)
            id = native_lookup(program, name)
            d = program.definitions[id]
            if len(program.entries) > 0 and program.entries[id] != "" or d.end > d.body and d.end - d.body <= 48 and word(program.file, d.body + 1) == "return" {
                projected = ir_construct(scope, code, term, [])
                if projected.slot >= 0 and projected.code[projected.slot].op != "tuple" and projected.code[projected.slot].op != "directory" {
                    return projected
                }
            }
        }
        return ir_stop()
    }
    if term.op == "index" and term.args[1].op == "int" and term.args[0].op != "local" {
        array = native_array(scope.program, scope.caller, term.args[0])
        index = term.args[1].number
        if index < len(array.values) {
            return ir_const(code, array.values[index])
        }
    }
    if term.op == "call" and scalar(term.kind) {
        d = scope.program.definitions[native_lookup(scope.program, word(scope.program.file, term.start))]
        if d.end == d.body {
            return ir_record_call(scope, code, term, false, [])
        }
    }
    if term.op == "and" or term.op == "or" {
        if term.op == "or" and term.args[0].op == "or" {
            packed = ir_membership(scope, code, term, 8)
            if packed.slot >= 0 {
                return packed
            }
        }
        mark = scope.prefix + "done" + text(term.start)
        short = term.op == "or"
        initial = ir_bool(code, short)
        result = ir_add(initial.code, IrAction("var", [initial.slot], 0, "", 0, 1, true))
        lhs = ir_jump(scope, result.code, term.args[0], short, mark)
        if lhs.slot < 0 {
            return ir_stop()
        }
        rhs = ir_lower(scope, lhs.code, term.args[1])
        if rhs.slot < 0 {
            return ir_stop()
        }
        store = append(rhs.code, ir_unknown("set", [result.slot, rhs.slot], 0, "", false))
        return IrResult(append(store, ir_marker("label", mark, len(code))), result.slot)
    }
    var ops = code
    var args: List<Int> = []
    var temporaries: List<Int> = []
    var i = 0
    while i < len(term.args) {
        var item = ir_input(scope, ops, term, i)
        if item.slot < 0 {
            actual = term.args[i]
            if not scalar(term.kind) or scalar(actual.kind) {
                return ir_stop()
            }
            if term.op == "call" {
                var child = scope
                if scope.fuel > 1 and ir_record_kind(actual.kind) {
                    set child = IrContext(scope.program, scope.locals, scope.prefix, scope.caller, scope.fuel - 1, scope.builder)
                    expanded = ir_construct(child, ops, term, args)
                    if expanded.slot >= 0 {
                        return expanded
                    }
                }
                if not ir_fresh_reference(actual) {
                    return ir_stop()
                }
                return ir_record_call(child, ops, term, false, args)
            }
            if actual.op != "call" {
                return ir_stop()
            }
            set item = ir_owned(scope, ops, actual)
            if item.slot < 0 {
                return ir_stop()
            }
            set temporaries = append(temporaries, item.slot)
        }
        set ops = item.code
        set args = append(args, item.slot)
        set i = i + 1
    }
    result = ir_primitive(scope, ops, term, args)
    return ir_finish_owned(result, temporaries)
}

fn ir_self(scope: IrContext, term: IrTerm, owner: Int) -> Bool {
    return term.op == "local" and ir_slot(scope, term.target) == owner
}

fn ir_parts(scope: IrContext, code: List<IrAction>, term: IrTerm, symbol: Text, value: Int, owner: Int) -> IrResult {
    var ops = code
    var fields: List<Int> = []
    if owner >= 0 {
        set fields = append(fields, owner)
    }
    var direct = symbol == "_gi_update_member8" and len(term.args) <= 6
    var i = 0
    while i < len(term.args) {
        if not scalar(term.args[i].kind) {
            set direct = false
        }
        member = ir_owned(scope, ops, term.args[i])
        if member.slot < 0 {
            return ir_stop()
        }
        set fields = append(fields, member.slot)
        set ops = member.code
        set i = i + 1
    }
    if direct {
        return ir_add(ops, ir_unknown("words", fields, value, symbol, false))
    }
    return ir_add(ops, ir_unknown("parts", fields, value, symbol, false))
}

fn ir_value(scope: IrContext, code: List<IrAction>, term: IrTerm, owned: Bool) -> IrResult {
    if owned {
        return ir_owned(scope, code, term)
    }
    return ir_lower(scope, code, term)
}

fn ir_record_call(scope: IrContext, code: List<IrAction>, term: IrTerm, take: Bool, prefix: List<Int>) -> IrResult {
    name = word(scope.program.file, term.start)
    d = scope.program.definitions[native_lookup(scope.program, name)]
    foreign = d.end == d.body
    if not take and not foreign and len(term.args) == 1 and term.args[0].op == "+" and term.args[0].kind == "Text" and native_local_text(scope.program, d, scope.caller) {
        var transform = "read:" + name
        if d.result == "Text" {
            set transform = "text:" + name
        }
        return ir_concat(scope, code, term.args[0], transform)
    }
    var target = "_g_" + name
    if take {
        set target = "_go_" + name
    }
    var args = prefix
    var temporaries: List<Int> = []
    var local_record = 0
    var ops = code
    var i = len(prefix)
    while i < len(term.args) {
        actual = term.args[i]
        if actual.op == "record" and local_record == 0 and len(term.args) <= 8 and native_local_record(scope.program, d, i, actual) {
            set local_record = len(actual.args) * 8 + i
            var j = 0
            while j < len(actual.args) {
                field = ir_lower(scope, ops, actual.args[j])
                if field.slot < 0 {
                    return ir_stop()
                }
                set ops = field.code
                set args = append(args, field.slot)
                set j = j + 1
            }
        } else {
            var item = ir_value(scope, ops, actual, foreign)
            if not foreign and item.slot < 0 and ir_fresh_reference(actual) {
                set item = ir_owned(scope, ops, actual)
                if i == 0 and native_consumes(scope.program, d) {
                    set target = "_go_" + name
                } else {
                    set temporaries = append(temporaries, item.slot)
                }
            }
            if item.slot < 0 {
                return ir_stop()
            }
            set ops = item.code
            set args = append(args, item.slot)
        }
        set i = i + 1
    }
    if take and list_type(term.kind) and local_record == 0 and (len(prefix) == 0 or word(scope.program.file, d.body + 1) == "return") {
        inline = ir_inline(scope, ops, d, args, term.start, true)
        if inline.slot >= 0 {
            return ir_finish_owned(inline, temporaries)
        }
    }
    if take and list_type(term.kind) and len(prefix) == 0 {
        return ir_stop()
    }
    return ir_call_with_cleanup(ops, target, args, local_record, temporaries)
}

fn ir_call_with_cleanup(code: List<IrAction>, target: Text, args: List<Int>, local_record: Int, temporaries: List<Int>) -> IrResult {
    result = ir_add(code, ir_unknown("call", args, local_record, target, false))
    return ir_finish_owned(result, temporaries)
}

fn ir_finish_owned(result: IrResult, temporaries: List<Int>) -> IrResult {
    if result.slot < 0 or len(temporaries) == 0 {
        return result
    }
    var ops = result.code
    var i = len(temporaries)
    while i > 0 {
        set i = i - 1
        set ops = ir_release_slot(ops, temporaries[i], result.slot, len(result.code))
    }
    return IrResult(ops, result.slot)
}

fn ir_edit_list(scope: IrContext, code: List<IrAction>, term: IrTerm, builder: Int) -> IrResult {
    var name = term.op
    if name == "builtin" {
        set name = word(scope.program.file, term.start)
    }
    if name != "append" and name != "put" and name != "reserve" {
        return ir_stop()
    }
    var index = IrResult(code, -1)
    if name != "append" {
        set index = ir_lower(scope, code, term.args[1])
        if index.slot < 0 {
            return ir_stop()
        }
    }
    var tag = 1
    if scalar(element(term.kind)) {
        set tag = 2
    }
    if name == "reserve" {
        flag = ir_const(index.code, tag)
        return ir_call(flag.code, "_gi_reserve", [builder, index.slot, flag.slot])
    }
    value = term.args[len(term.args) - 1]
    if name == "append" and value.op == "record" {
        layout = scope.program.definitions[native_lookup(scope.program, value.kind)]
        if layout.compact {
            return ir_parts(scope, index.code, value, "_gi_append_record8", native_record_mask(layout.fields), builder)
        }
    }
    item = ir_owned(scope, index.code, value)
    if item.slot < 0 {
        return ir_stop()
    }
    flag = ir_const(item.code, tag)
    if name == "put" {
        return ir_call(flag.code, "_gi_put", [builder, index.slot, item.slot, flag.slot])
    }
    return ir_call(flag.code, "_gi_append", [builder, item.slot, flag.slot])
}

fn ir_segments(file: File, parts: List<IrTerm>, term: IrTerm) -> List<IrTerm> {
    if term.op == "+" {
        return ir_segments(file, ir_segments(file, parts, term.args[0]), term.args[1])
    }
    if term.op == "builtin" and word(file, term.start) == "text" and term.args[0].kind == "Int" {
        return append(parts, term.args[0])
    }
    return append(parts, term)
}

fn ir_concat(scope: IrContext, code: List<IrAction>, term: IrTerm, transform: Text) -> IrResult {
    parts = ir_segments(scope.program.file, [], term)
    if len(parts) > 63 {
        return ir_stop()
    }
    if transform == "_gi_concat" and len(parts) == 2 and parts[0].kind == "Text" and parts[1].kind == "Text" {
        left = ir_owned(scope, code, parts[0])
        if left.slot < 0 {
            return ir_stop()
        }
        return ir_suffix(scope, left.code, parts[1], left.slot)
    }
    var ops = code
    var args = [-1]
    var owned = 0
    var decimal = 0
    var bit = 1
    var i = 0
    while i < len(parts) {
        part = parts[i]
        var value = ir_lower(scope, ops, part)
        if part.kind == "Int" {
            set decimal = decimal + bit
        } else if value.slot < 0 and ir_fresh_reference(part) {
            set value = ir_owned(scope, ops, part)
            set owned = owned + bit
        }
        if value.slot < 0 {
            return ir_stop()
        }
        set ops = value.code
        set args = append(args, value.slot)
        set i = i + 1
        if i < len(parts) {
            set bit = bit * 2
        }
    }
    numbers = ir_const(ops, decimal)
    return ir_add(numbers.code, ir_unknown("parts", put(args, 0, numbers.slot), owned, transform, false))
}

fn ir_owned(scope: IrContext, code: List<IrAction>, term: IrTerm) -> IrResult {
    if term.op == "move" {
        return ir_move_member(scope, code, term)
    }
    if scalar(term.kind) or term.op == "text" {
        return ir_lower(scope, code, term)
    }
    if term.op == "+" and term.kind == "Text" {
        return ir_concat(scope, code, term, "_gi_concat")
    }
    if term.op == "record" {
        layout = scope.program.definitions[native_lookup(scope.program, term.kind)]
        if not layout.compact {
            return ir_stop()
        }
        return ir_parts(scope, code, term, "_gi_pack_record8", native_record_mask(layout.fields), -1)
    }
    if term.op == "fill" {
        size = ir_lower(scope, code, term.args[0])
        if size.slot < 0 {
            return ir_stop()
        }
        value = ir_lower(scope, size.code, term.args[1])
        if value.slot < 0 {
            return ir_stop()
        }
        return ir_call(value.code, "_gi_fill", [size.slot, value.slot])
    }
    if term.op == "list" {
        if len(term.args) == 0 {
            return ir_call(code, "_gi_empty", [])
        }
        if len(term.args) > 32 {
            return ir_stop()
        }
        var helper = "_gi_pack_refs8"
        if scalar(element(term.kind)) {
            set helper = "_gi_pack_scalars8"
        }
        return ir_parts(scope, code, term, helper, 0, -1)
    }
    if term.op == "reserve" or term.op == "builtin" and list_type(term.kind) {
        if cache_builtin(scope.program.file, term, "text_filter") {
            return ir_filter_call(scope, code, term, [0, 1], false)
        }
        first = ir_owned(scope, code, term.args[0])
        if first.slot < 0 {
            return ir_stop()
        }
        return ir_edit_list(scope, first.code, term, first.slot)
    }
    if term.op == "call" {
        return ir_record_call(scope, code, term, false, [])
    }
    if term.op == "builtin" and term.kind == "Text" {
        return ir_text(scope, code, term, -1)
    }
    borrowed = ir_lower(scope, code, term)
    if borrowed.slot < 0 {
        return ir_stop()
    }
    return ir_call(borrowed.code, "_gi_retain", [borrowed.slot])
}

fn ir_text(scope: IrContext, code: List<IrAction>, term: IrTerm, builder: Int) -> IrResult {
    name = word(scope.program.file, term.start)
    var helper = "_gi_" + name
    if name == "text" {
        set helper = "_gi_text_bool"
        if term.args[0].kind == "Int" {
            set helper = "_gi_text_int"
        }
    } else if not native_text_result(name) {
        return ir_stop()
    }
    var ops = code
    var args: List<Int> = []
    var i = 0
    if builder < 0 and name == "slice" {
        table = ir_pair_source(scope, code, term.args[0], term.start)
        if table.slot >= 0 {
            set helper = "_gi_pair_slice"
            set args = [table.slot]
            set ops = table.code
            set i = 1
        }
    }
    while i < len(term.args) {
        borrow = builder >= 0 and name == "slice" and i == 0
        var value = ir_value(scope, ops, term.args[i], not borrow)
        if borrow {
            if value.slot < 0 or value.slot == builder {
                set value = ir_owned(scope, ops, term.args[i])
                set helper = "_gi_add_slice"
            } else {
                set helper = "_gi_add_borrowed_slice"
            }
        }
        if value.slot < 0 {
            return ir_stop()
        }
        set args = append(args, value.slot)
        set ops = value.code
        set i = i + 1
    }
    if builder >= 0 {
        if name == "slice" {
            return ir_call(ops, helper, [builder, args[1], args[2], args[0]])
        }
        if helper == "_gi_text_int" {
            return ir_call(ops, "_gi_add_int", [builder, args[0]])
        }
        return ir_stop()
    }
    return ir_call(ops, helper, args)
}

fn ir_suffix(scope: IrContext, code: List<IrAction>, suffix: IrTerm, builder: Int) -> IrResult {
    if suffix.op == "builtin" {
        name = word(scope.program.file, suffix.start)
        if name == "slice" or name == "text" and suffix.args[0].kind == "Int" {
            return ir_text(scope, code, suffix, builder)
        }
    }
    part = ir_owned(scope, code, suffix)
    if part.slot < 0 {
        return ir_stop()
    }
    return ir_call(part.code, "_gi_add_text", [builder, part.slot])
}

fn ir_assign(scope: IrContext, code: List<IrAction>, term: IrTerm, owner: Int) -> IrResult {
    if ir_self(scope, term, owner) {
        return IrResult(code, owner)
    }
    if term.op == "builtin" and list_type(term.kind) and ir_self(scope, term.args[0], owner) {
        return ir_edit_list(scope, code, term, owner)
    }
    if term.op == "+" and ir_self(scope, term.args[0], owner) {
        return ir_suffix(scope, code, term.args[1], owner)
    }
    if term.op == "record" {
        layout = scope.program.definitions[native_lookup(scope.program, term.kind)]
        if not layout.compact {
            return ir_stop()
        }
        return ir_rebuild(scope, code, term, layout, owner)
    }
    if term.op == "call" and len(term.args) > 0 and ir_self(scope, ir_receiver(scope.program, term), owner) {
        if term.args[0].op == "call" {
            prior = ir_assign(scope, code, term.args[0], owner)
            if prior.slot < 0 {
                return ir_stop()
            }
            return ir_record_call(scope, prior.code, term, true, [prior.slot])
        }
        name = word(scope.program.file, term.start)
        d = scope.program.definitions[native_lookup(scope.program, name)]
        if list_type(term.kind) and code[owner].op == "var" and scope.fuel > 0 and d.end > d.body {
            edited = ir_record_call(scope, code, term, true, [])
            if edited.slot >= 0 {
                return edited
            }
        }
        if native_consumes(scope.program, d) {
            layout = scope.program.definitions[native_lookup(scope.program, term.kind)]
            field = native_setter(scope.program, d, layout)
            if field >= 0 {
                return ir_replace(scope, code, layout, field, term.args[1], owner)
            }
            return ir_record_call(scope, code, term, true, [])
        }
    }
    value = ir_owned(scope, code, term)
    if value.slot < 0 {
        return ir_stop()
    }
    if term.op == "call" and ir_record_kind(term.kind) and len(scope.program.entries) > 0 {
        name = word(scope.program.file, term.start)
        item = value.code[value.slot]
        if item.op == "call" and item.mark == "_g_" + name and scope.program.entries[native_lookup(scope.program, name)] != "" {
            taken = ir_unknown("call", append(item.args, owner), item.number, "_go_" + name, false)
            return IrResult(put(value.code, value.slot, taken), value.slot)
        }
    }
    return IrResult(append(value.code, ir_drop(owner)), value.slot)
}

fn ir_replace(scope: IrContext, code: List<IrAction>, layout: Definition, field: Int, term: IrTerm, owner: Int) -> IrResult {
    offset = native_field_offset(layout, field)
    if term.op == "call" {
        changed = ir_edit_member(scope, code, term, owner, field, offset)
        if changed.slot >= 0 {
            return changed
        }
    }
    if term.op == "record" and scope.program.definitions[native_lookup(scope.program, term.kind)].compact {
        return ir_parts(scope, code, term, "_gi_update_member8", offset, owner)
    }
    item = ir_owned(scope, code, term)
    if item.slot < 0 {
        return ir_stop()
    }
    at = ir_const(item.code, offset)
    pointer = ir_bool(at.code, not scalar(term.kind))
    return ir_call(pointer.code, "_gi_set_member", [owner, at.slot, item.slot, pointer.slot])
}

fn ir_rebuild(scope: IrContext, code: List<IrAction>, term: IrTerm, layout: Definition, owner: Int) -> IrResult {
    var changed = -1
    var mask = 0
    var words = true
    var i = len(term.args)
    while i > 0 {
        set i = i - 1
        part = term.args[i]
        set mask = mask * 2
        if part.op != "field" or part.number != i or not ir_self(scope, part.args[0], owner) {
            set words = words and scalar(part.kind)
            if changed >= 0 and not words {
                return ir_parts(scope, code, term, "_gi_update_record8", 0, owner)
            }
            set changed = i
            set mask = mask + 1
        }
    }
    if changed < 0 {
        return IrResult(code, owner)
    }
    if not words {
        return ir_replace(scope, code, layout, changed, term.args[changed], owner)
    }
    var fields = [owner]
    var ops = code
    var bits = mask
    set i = 0
    while bits > 0 {
        if bits % 2 == 1 {
            value = ir_lower(scope, ops, term.args[i])
            if value.slot < 0 {
                return ir_stop()
            }
            set ops = value.code
            set fields = append(fields, value.slot)
        }
        set bits = bits / 2
        set i = i + 1
    }
    return ir_add(ops, ir_unknown("patch", fields, mask, "", false))
}

fn ir_outgoing(scope: IrContext, term: IrTerm) -> Int {
    if scalar(term.kind) {
        return -1
    }
    var root = term
    if term.op == "call" and len(term.args) > 0 {
        set root = ir_receiver(scope.program, term)
    } else if term.op == "+" or term.op == "builtin" and list_type(term.kind) {
        set root = term.args[0]
    }
    if root.op != "local" or root.kind != term.kind {
        return -1
    }
    var i = len(scope.locals)
    while i > 0 {
        set i = i - 1
        local = scope.locals[i]
        if local.owned and local.target == root.target {
            return local.slot
        }
    }
    return -1
}

fn ir_return(scope: IrContext, code: List<IrAction>, term: IrTerm, moved: Int) -> IrResult {
    consumes = len(code) > 0 and code[0].mark == "owned"
    if moved >= 0 {
        result = ir_assign(scope, code, term, moved)
        if result.slot < 0 or not consumes {
            return result
        }
        return IrResult(append(result.code, ir_drop(0)), result.slot)
    }
    if consumes {
        return ir_assign(scope, code, term, 0)
    }
    return ir_owned(scope, code, term)
}

fn ir_branch(scope: IrContext, code: List<IrAction>, line: IrStatement) -> IrResult {
    tag = scope.prefix + "at" + text(line.start)
    done = tag + "end"
    var no = done
    var ops = code
    var loop = len(code)
    if line.op == "while" {
        set ops = ir_bulk_path(scope, code, line, tag, done)
        if len(ops) > len(code) and ops[len(ops) - 1].op == "set" {
            return IrResult(ops, 0)
        }
        set loop = len(ops)
        set ops = append(ops, ir_marker("loop", tag, loop))
    } else if len(line.no) > 0 {
        set no = tag + "else"
    }
    test = ir_jump(scope, ops, line.value, false, no)
    if test.slot < 0 {
        return ir_stop()
    }
    if line.op == "while" and loop == len(code) and scope.builder >= 0 {
        mapped = ir_translation(scope, test.code, line, tag, done, len(code))
        if mapped.slot >= 0 {
            return mapped
        }
    }
    yes = ir_statements(scope, test.code, line.yes)
    if yes.slot < 0 {
        return ir_stop()
    }
    set ops = yes.code
    if line.op == "while" {
        set ops = append(ops, ir_marker("back", tag, loop))
    } else if len(line.no) > 0 {
        if ops[len(ops) - 1].op != "ret" and ops[len(ops) - 1].op != "fail" {
            set ops = append(ops, ir_marker("jump", done, 0))
        }
        set ops = append(ops, ir_marker("label", no, len(code)))
        other = ir_statements(scope, ops, line.no)
        if other.slot < 0 {
            return ir_stop()
        }
        set ops = other.code
    }
    return ir_add(ops, ir_marker("label", done, len(code)))
}

fn ir_transferred(code: List<IrAction>, slot: Int, result: Int, first: Int) -> Int {
    if result >= first and code[result].op == "parts" {
        item = code[result]
        if item.mark == "_gi_pack_record8" or item.mark == "_gi_pack_refs8" or item.mark == "_gi_update_record8" {
            var j = 0
            while j < len(item.args) {
                at = item.args[j]
                if at >= first and code[at].op == "call" and code[at].mark == "_gi_retain" and code[at].args[0] == slot {
                    return at
                }
                set j = j + 1
            }
        }
    }
    if code[slot].op == "var" {
        return -1
    }
    var candidate = -1
    var i = slot + 1
    while i < len(code) {
        item = code[i]
        op = item.op
        if op == "loop" or op == "back" {
            return -1
        }
        if op == "jump" or op == "label" or op == "cbz" or op == "cbnz" or op == "range" or comparison_operator(op) {
            set candidate = -1
        }
        var j = 0
        while j < len(item.args) {
            if item.args[j] == slot {
                if op == "call" and item.mark == "_gi_retain" {
                    set candidate = i
                } else if op == "call" and (item.mark == "_gi_borrow_at" or native_prefix_at(item.mark, 0, "_gb_")) {
                    return -1
                } else if op == "load" and item.number == 16 and candidate >= 0 and code[candidate].op == "call" {
                    set candidate = i
                } else if op == "call" or op == "load" and item.number == 16 or op == "byte" {
                    set candidate = -1
                } else {
                    return -1
                }
            }
            set j = j + 1
        }
        set i = i + 1
    }
    return candidate
}

fn ir_move_length(code: List<IrAction>, owner: Int, length: Int) -> List<IrAction> {
    var at = length - 1
    while at > owner and code[at].pure {
        set at = at - 1
    }
    edit = code[at]
    if edit.op == "call" and (edit.mark == "_gi_put" or native_prefix_at(edit.mark, 0, "_gi_add_")) {
        source = edit.args[0]
        if source > owner and code[source].op == "call" and code[source].mark == "_gi_retain" and code[source].args[0] == owner {
            var ops = put(code, source, code[length])
            set ops = put(ops, at, ir_unknown("call", put(edit.args, 0, owner), edit.number, edit.mark, false))
            return put(ops, length, ir_unknown("copy", [source], 0, "", true))
        }
    }
    return append(code, ir_drop(owner))
}

fn ir_release_slot(ops: List<IrAction>, slot: Int, result: Int, first: Int) -> List<IrAction> {
    transfer = ir_transferred(ops, slot, result, first)
    if transfer >= 0 and ops[transfer].op == "load" {
        return ir_move_length(ops, slot, transfer)
    } else if transfer >= 0 {
        return put(ops, transfer, ir_unknown("copy", [slot], 0, "", true))
    } else {
        return append(ops, ir_drop(slot))
    }
}

fn ir_release(code: List<IrAction>, locals: List<IrLocal>, start: Int, moved: Int, result: Int, first: Int) -> List<IrAction> {
    var ops = code
    var i = len(locals)
    while i > start {
        set i = i - 1
        local = locals[i]
        if local.owned and local.slot != moved {
            set ops = ir_release_slot(ops, local.slot, result, first)
        }
    }
    return ops
}

fn ir_snapshot(scope: IrContext, code: List<IrAction>, value: IrTerm) -> Bool {
    var root = value
    while root.op == "field" or root.op == "index" {
        set root = root.args[0]
    }
    return root.op == "local" and code[ir_slot(scope, root.target)].op == "var"
}

fn ir_statement_value(scope: IrContext, code: List<IrAction>, line: IrStatement, moved: Int, owned: Bool, match: List<RankMatch>) -> IrResult {
    if len(match) > 0 {
        return ir_rank_member(scope, code, match[0], line.start)
    }
    if line.op == "return" {
        return ir_return(scope, code, line.value, moved)
    }
    if line.op == "set" and not scalar(line.value.kind) {
        return ir_assign(scope, code, line.value, ir_slot(scope, line.target))
    }
    if line.op == "bind" and list_type(line.value.kind) {
        array = native_array_binding(scope.program, scope.caller, line)
        if array.width > 0 {
            return ir_array(code, array, line.value.start)
        }
    }
    if line.op == "bind" and not owned and ir_record_kind(line.value.kind) {
        value = line.value
        file = scope.program.file
        if (value.op == "record" or value.op == "call" or value.op == "field") and native_projections(file, word(file, line.target), value.after, false, 0) {
            return ir_project(scope, code, value)
        }
    }
    return ir_value(scope, code, line.value, owned)
}

fn ir_reads_element(file: File, value: IrTerm) -> Bool {
    var term = value
    while term.op == "field" {
        set term = term.args[0]
    }
    return term.op == "index" or cache_builtin(file, term, "byte_at")
}

fn ir_counted_loop(file: File, lines: List<IrStatement>, at: Int, line: IrStatement) -> IrStatement {
    counter = reduction_counter(lines, at)
    if counter < 0 {
        return line
    }
    slot = len(line.yes) - 2
    guard = line.yes[slot]
    test = guard.value
    if not comparison_operator(test.op) or test.args[0].kind != "Int" or not ir_reads_element(file, test.args[0]) and not ir_reads_element(file, test.args[1]) {
        return line
    }
    value = IrTerm("Int", "tally", test.start, test.after, counter, 0, [test])
    count = IrStatement("set", guard.start, counter, value, [], [])
    return IrStatement("while", line.start, -1, line.value, put(line.yes, slot, count), [])
}

fn ir_statements(scope: IrContext, code: List<IrAction>, lines: List<IrStatement>) -> IrResult {
    var ops = code
    var locals = scope.locals
    var ranked = -1
    var i = 0
    while i < len(lines) {
        line = native_line(scope.program, lines, i, i == ranked)
        if line.op == "var" and line.value.op == "fill" {
            set i = i + 1
        }
        current = IrContext(scope.program, locals, scope.prefix, scope.caller, scope.fuel, scope.builder)
        if line.op == "edits" {
            changed = ir_statements(current, ops, line.yes)
            if changed.slot < 0 {
                return ir_stop()
            }
            set ops = changed.code
        } else if line.op == "if" or line.op == "while" {
            var choice = line
            if line.op == "while" {
                set choice = ir_counted_loop(scope.program.file, lines, i, line)
            }
            branch = ir_branch(current, ops, choice)
            if branch.slot < 0 {
                return ir_stop()
            }
            set ops = branch.code
        } else {
            pointer = not scalar(line.value.kind)
            var owned = pointer and (line.op == "var" or line.op == "fail" or line.op == "bind" and (line.value.op == "move" or ir_snapshot(current, ops, line.value)))
            var moved = -1
            if line.op == "return" {
                set moved = ir_outgoing(current, line.value)
            }
            match = native_rank_at(scope.program, lines, i)
            if len(match) > 0 {
                set ranked = match[0].use.branch
            }
            before = len(ops)
            var result = ir_statement_value(current, ops, line, moved, owned, match)
            if result.slot < 0 and line.op == "bind" and pointer and not owned {
                file = scope.program.file
                literal = line.value.op == "record" or line.value.op == "list"
                if literal and native_projections(file, word(file, line.target), line.value.after, list_type(line.value.kind), len(line.value.args)) {
                    return ir_stop()
                }
                set result = ir_owned(current, ops, line.value)
                set owned = true
            }
            if result.slot < 0 {
                return ir_stop()
            }
            set ops = result.code
            slot = result.slot
            if line.op == "return" {
                set ops = ir_release(ops, locals, 0, moved, slot, before)
                set ops = append(ops, ir_unknown("ret", [slot], 0, "", false))
            } else if line.op == "fail" {
                set ops = append(ops, ir_unknown("fail", [slot], 0, "", false))
            } else if line.op == "set" {
                target = ir_slot(current, line.target)
                if target < 0 {
                    return ir_stop()
                }
                set ops = append(ops, ir_unknown("set", [target, slot], 0, "", false))
            } else {
                var id = slot
                if line.op == "var" {
                    set id = len(ops)
                    set ops = append(ops, ir_unknown("var", [slot], 0, "", true))
                } else if ops[slot].op == "var" {
                    set id = len(ops)
                    set ops = append(ops, ir_unknown("copy", [slot], 0, "", true))
                }
                set locals = append(locals, IrLocal(line.target, id, owned))
            }
        }
        set i = i + 1
    }
    if len(ops) > 0 and ops[len(ops) - 1].op != "ret" and ops[len(ops) - 1].op != "fail" {
        set ops = ir_release(ops, locals, len(scope.locals), -1, -1, 0)
    }
    return IrResult(ops, 0)
}

fn ir_nonnegative(code: List<IrAction>, id: Int) -> Bool {
    item = code[id]
    if item.low >= 0 {
        return true
    }
    if item.op != "var" or code[item.args[0]].low < 0 {
        return false
    }
    var i = id + 1
    while i < len(code) {
        if code[i].op == "set" and code[i].args[0] == id {
            rhs = code[code[i].args[1]]
            if rhs.low < 0 {
                if rhs.op != "+" or rhs.args[0] != id {
                    return false
                }
                if len(rhs.args) == 1 and rhs.number < 0 or len(rhs.args) == 2 and code[rhs.args[1]].low < 0 {
                    return false
                }
            }
        }
        set i = i + 1
    }
    return true
}

fn ir_bounded(code: List<IrAction>, at: Int, index: Int, limit: Int) -> Bool {
    var i = at
    var lower = limit < 0
    var upper = false
    while i > index {
        set i = i - 1
        item = code[i]
        if i == index and item.op == "copy" {
            return ir_bounded(code, i, item.args[0], limit)
        }
        if item.op == "label" {
            var k = item.number
            while k < i {
                if code[k].op == "set" and code[k].args[0] == index {
                    return upper and ir_nonnegative(code, index)
                }
                set k = k + 1
            }
            set i = item.number
        } else if item.op == "loop" or item.op == "back" or item.op == "jump" {
            set i = 0
        } else if item.op == "set" and item.args[0] == index {
            if item.mark == "below" and item.number == limit {
                return true
            }
            set i = 0
        } else if (item.op == "<" or item.op == "<=") and item.args[0] == index and len(item.args) == 1 and item.number >= 0 {
            set lower = true
        } else if item.op == ">=" and item.args[0] == index and (limit < 0 or len(item.args) == 2 and ir_same(code, item.args[1], limit)) {
            set upper = true
        } else if item.op == ">=" and item.args[0] == index and len(item.args) == 1 and limit >= 0 and code[limit].op == "const" and item.number <= code[limit].number {
            set upper = true
        } else if item.op == "<=" and len(item.args) == 2 and item.args[1] == index and (limit < 0 or item.args[0] == limit) {
            set upper = true
        } else if (item.op == "byte" or item.op == "index" or item.op == "packed") and item.args[1] == index {
            set lower = true
            if limit < 0 or len(item.args) == 3 and ir_same(code, item.args[2], limit) {
                set upper = true
            }
        }
        if lower and upper {
            return true
        }
    }
    return upper and ir_nonnegative(code, index)
}

fn ir_positive(code: List<IrAction>, at: Int, id: Int) -> Bool {
    var i = at
    while i > id {
        set i = i - 1
        item = code[i]
        if item.op == "label" or item.op == "loop" or item.op == "back" or item.op == "jump" or item.op == "set" and item.args[0] == id {
            return false
        }
        if len(item.args) == 1 and item.args[0] == id {
            if item.op == "<=" and item.number >= 0 or item.op == "<" and item.number > 0 {
                return true
            }
            if item.op == "==" and item.number == 0 and code[id].low >= 0 {
                return true
            }
        }
    }
    return false
}

fn ir_increment_fits(code: List<IrAction>, at: Int, base: Int, amount: Int) -> Bool {
    if amount == 1 {
        return ir_bounded(code, at, base, -1)
    }
    if amount <= 1 or code[base].op == "var" {
        return false
    }
    var i = at
    while i > base + 1 and at - i < 48 {
        set i = i - 1
        prior = code[i]
        if prior.op == "+" and len(prior.args) == 1 and prior.args[0] == base and prior.number == amount - 1 and ir_bounded(code, at, i, -1) {
            return true
        }
    }
    return false
}

fn ir_shifted_add(code: List<IrAction>, item: IrAction, at: Int) -> IrAction {
    var i = 1
    while i >= 0 {
        slot = item.args[i]
        shift = code[slot]
        if shift.op == "lsl" and at - slot <= 16 and code[shift.args[0]].op != "var" {
            return IrAction("shifted", [item.args[1 - i], shift.args[0]], shift.number, "add", item.low, item.high, true)
        }
        set i = i - 1
    }
    return item
}

fn ir_same(code: List<IrAction>, a: Int, b: Int) -> Bool {
    return a == b or code[a].op == "const" and code[b].op == "const" and code[a].number == code[b].number
}

fn ir_remainder(code: List<IrAction>, item: IrAction, at: Int) -> IrAction {
    a = item.args[0]
    b = item.args[1]
    sum = code[a]
    divisor = code[b]
    if item.pure and sum.op == "+" and divisor.op != "var" and divisor.high > 0 {
        r = sum.args[0]
        part = code[r]
        right = len(sum.args) == 2 and ir_same(code, sum.args[1], b) or len(sum.args) == 1 and divisor.op == "const" and divisor.number == sum.number
        if right and part.op == "%" and ir_same(code, part.args[1], b) {
            return IrAction("select", [r, a, r], 0, "<", 0, 9223372036854775807, true)
        }
    }
    var i = at
    while i > a + 1 and at - i < 80 {
        set i = i - 1
        prior = code[i]
        if prior.op == "/" and ir_same(code, prior.args[0], a) and ir_same(code, prior.args[1], b) {
            if divisor.op == "const" and ir_power(divisor.number) > 0 {
                return ir_unknown("shifted", [a, i], ir_power(divisor.number), "sub", true)
            }
            return ir_unknown("remainder", [a, b, i], 0, "", true)
        }
        if prior.op == "loop" or prior.op == "back" or prior.op == "jump" {
            return item
        }
        var first = i
        if prior.op == "label" {
            set first = prior.number
        }
        while i >= first {
            if code[i].op == "set" and (code[i].args[0] == a or code[i].args[0] == b) {
                return item
            }
            set i = i - 1
        }
        set i = first
    }
    return item
}

fn ir_stable_layout(code: List<IrAction>) -> Bool {
    var i = 0
    while i < len(code) {
        item = code[i]
        if item.op == "call" and item.mark != "_gi_borrow_at" and item.mark != "_gi_borrow_len" and item.mark != "_gi_borrow_equal" and item.mark != "_gi_borrow_text_equal" and item.mark != "_gi_text_key" {
            return false
        }
        set i = i + 1
    }
    return true
}

fn ir_header_slot(code: List<IrAction>, id: Int, op: Text) -> Int {
    if code[id].op != "arg" {
        return -1
    }
    var i = id + 1
    while i < len(code) and i < 32 {
        if code[i].op == op and code[i].args[0] == id {
            return i
        }
        set i = i + 1
    }
    return -1
}

fn ir_simplify(code: List<IrAction>) -> List<IrAction> {
    var result: List<IrAction> = []
    var nesting = 0
    var inline_reads = 0
    stable = ir_stable_layout(code)
    var i = 0
    while i < len(code) {
        var item = code[i]
        args = item.args
        if item.op == "loop" {
            set nesting = nesting + 1
        } else if item.op == "back" {
            set nesting = nesting - 1
        } else if item.op == "+" and len(args) == 1 and not item.pure and ir_increment_fits(code, i, args[0], item.number) {
            set item = ir_unknown("+", args, item.number, "", true)
        } else if item.op == "-" and len(args) == 1 and not item.pure and item.number >= 0 and ir_positive(code, i, args[0]) {
            set item = ir_unknown("-", args, item.number, "", true)
        } else if item.op == "+" and len(args) == 2 and item.pure {
            set item = ir_shifted_add(code, item, i)
        } else if item.op == "cmp" and item.mark == "==" and len(args) == 1 {
            var j = i
            while j > 0 and (code[j - 1].op == "load" or code[j - 1].op == "const" and code[j - 1].number >= 0) {
                set j = j - 1
            }
            if j > 0 {
                test = code[j - 1]
                if test.op == "range" and test.number == 0 and test.args[0] == args[0] {
                    if test.low == item.number and test.high - test.low == 1 {
                        set item = IrAction("flags", [], 0, "lo", 0, 1, true)
                    } else if test.high == item.number {
                        set item = IrAction("flags", [], 0, "eq", 0, 1, true)
                    }
                }
            }
        } else if item.op == "%" or item.op == "/" {
            if not item.pure {
                if ir_positive(code, i, args[1]) {
                    set item = ir_unknown(item.op, args, item.number, "", true)
                } else if code[args[1]].low >= 0 {
                    set item = ir_unknown(item.op, args, item.number, "nonnegative", false)
                }
            }
            if item.op == "%" {
                set item = ir_remainder(code, item, i)
                if item.op == "select" {
                    at = item.args[0]
                    part = result[at]
                    if part.op == "%" and part.pure and code[part.args[1]].op != "const" {
                        set result = put(result, at, IrAction("%", part.args, part.number, "wrap", part.low, part.high, true))
                    }
                }
            }
        } else if item.op == "packed" {
            set item = ir_array_check(code, item, i)
        } else if item.op == "byte" or item.op == "index" {
            if item.op == "index" and (nesting == 0 and (not stable or len(code) > 96) or inline_reads >= 3) {
                set item = ir_unknown("call", [args[0], args[1]], 0, "_gi_borrow_at", false)
            } else {
                if item.op == "index" {
                    set inline_reads = inline_reads + 1
                    set item = ir_unknown("index", args, i, item.mark, false)
                }
                if ir_bounded(code, i, args[1], args[2]) {
                    set item = IrAction(item.op, [args[0], args[1]], item.number, item.mark, item.low, item.high, true)
                }
                if stable and item.op == "index" and nesting > 0 {
                    layout = ir_header_slot(code, args[0], "layout")
                    if layout >= 0 {
                        var inputs = append(item.args, layout)
                        if item.mark == "scalar" {
                            set inputs = append(inputs, layout + 1)
                        }
                        set item = ir_unknown("flat", inputs, i, item.mark, item.pure)
                    }
                } else if item.op == "byte" and (nesting > 0 or stable) {
                    payload = ir_header_slot(code, args[0], "payload")
                    if payload >= 0 {
                        set item = IrAction("byte", put(item.args, 0, payload), 0, "payload", 0, 255, item.pure)
                    }
                }
            }
        }
        set result = append(result, item)
        set i = i + 1
    }
    return result
}

fn ir_marked(targets: List<Text>, name: Text) -> Bool {
    var i = len(targets)
    while i > 0 {
        set i = i - 1
        if targets[i] == name {
            return true
        }
    }
    return false
}

fn ir_tail(program: Program, caller: Int, code: List<IrAction>, i: Int) -> Bool {
    item = code[i]
    if item.number != 0 or len(item.args) > 8 or i + 1 == len(code) or code[i + 1].op != "ret" or code[i + 1].args[0] != i {
        return false
    }
    if native_prefix_at(item.mark, 0, "_gi_") {
        return true
    }
    var start = 3
    if native_prefix_at(item.mark, 0, "_go_") {
        set start = 4
    } else if not native_prefix_at(item.mark, 0, "_g_") {
        return false
    }
    index = native_lookup(program, slice(item.mark, start, byte_count(item.mark)))
    if index < 0 {
        return false
    }
    d = program.definitions[index]
    return d.start < caller and d.body != d.end
}

fn ir_reachable(program: Program, caller: Int, code: List<IrAction>) -> List<IrAction> {
    var targets: List<Text> = []
    var result: List<IrAction> = []
    var active = true
    var pending = -1
    dead = ir_unknown("dead", [], 0, "", true)
    var i = 0
    while i < len(code) {
        var item = code[i]
        op = item.op
        if op == "label" {
            if ir_marked(targets, item.mark) {
                if pending >= 0 and code[pending].mark == item.mark {
                    set result = put(result, pending, dead)
                }
                set pending = -1
                set active = true
            } else {
                set item = dead
            }
        } else if not active {
            if op == "back" or op == "loop" {
                set item = ir_unknown(op, [], item.number, item.mark, true)
            } else {
                set item = dead
            }
        } else {
            if op == "jump" or op == "cbz" or op == "cbnz" or op == "range" or comparison_operator(op) {
                set targets = append(targets, item.mark)
            }
            if op == "ret" or op == "fail" or op == "jump" or op == "back" and not item.pure {
                set active = false
            }
            if op == "jump" {
                set pending = i
            }
            if op == "set" and item.args[0] == item.args[1] {
                set item = dead
            } else if op == "call" and ir_tail(program, caller, code, i) {
                set item = ir_unknown("tail", item.args, 0, item.mark, false)
            }
        }
        set result = append(result, item)
        set i = i + 1
    }
    return result
}

record IrLive {
    last: List<Int>,
    call: List<Int>,
    nonleaf: Bool,
    reserve_args: Int
}

record IrAllocation {
    slot: List<Int>,
    highest: Int,
    frame: Bool
}

fn ir_call_arity(item: IrAction) -> Int {
    if item.number > 0 {
        return len(item.args) - item.number / 8 + 1
    }
    return len(item.args)
}

fn ir_needed(item: IrAction, i: Int, last: List<Int>) -> Bool {
    if item.op == "set" {
        return last[item.args[0]] >= i
    }
    return not item.pure or last[i] >= 0
}

fn ir_liveness(code: List<IrAction>) -> IrLive {
    n = len(code)
    var last = check_fill(n, -1)
    var calls = check_fill(n, n)
    var nearest = n
    var nonleaf = false
    var loops: List<Int> = []
    var nesting = 0
    var reserve_args = 0
    var i = n
    while i > 0 {
        set i = i - 1
        item = code[i]
        if item.op == "back" {
            if nesting == len(loops) {
                set loops = append(loops, i)
            } else {
                set loops = put(loops, nesting, i)
            }
            set nesting = nesting + 1
        } else if item.op == "loop" {
            set nesting = nesting - 1
        }
        if item.op == "set" and nesting > 0 or ir_needed(item, i, last) {
            var j = 0
            while j < len(item.args) {
                arg = item.args[j]
                var limit = i
                var k = 0
                while k < nesting and arg >= code[loops[k]].number {
                    set k = k + 1
                }
                if k < nesting {
                    set limit = loops[k]
                }
                if last[arg] < limit {
                    set last = put(last, arg, limit)
                }
                set j = j + 1
            }
            if item.op == "call" or item.op == "tail" {
                set reserve_args = ir_max(reserve_args, ir_min(8, ir_call_arity(item)))
            } else if item.op == "arg" and item.number < 8 and reserve_args > 0 {
                set reserve_args = ir_max(reserve_args, item.number + 1)
            }
        }
        set calls = put(calls, i, nearest)
        if item.op == "call" or item.op == "parts" or item.op == "words" or item.op == "patch" {
            if item.op == "call" or item.op == "parts" {
                set nonleaf = true
            }
            if i + 1 == n or code[i + 1].op != "ret" or code[i + 1].args[0] != i {
                set nonleaf = true
                set nearest = i
            }
        }
    }
    return IrLive(last, calls, nonleaf, reserve_args)
}

fn ir_products(code: List<IrAction>, last: List<Int>) -> List<IrAction> {
    var ops = code
    var changed = false
    var i = len(code)
    while i > 1 {
        set i = i - 1
        item = ops[i]
        if item.op == "+" and ops[i - 1].op == "*" {
            var group: List<Int> = []
            var total = 1
            var j = i
            var base = 0
            while j > 0 and len(group) < 6 {
                sum = ops[j]
                product = ops[j - 1]
                if sum.op != "+" or len(sum.args) != 2 or sum.args[1] != j - 1 or sum.args[0] == j - 1 or product.op != "*" or last[j - 1] != j or product.number < 2 or product.number > 65535 {
                    set j = 0
                } else {
                    set group = append(group, j)
                    set total = total + product.number
                    set base = sum.args[0]
                    var gap = j - 1
                    while gap > base + 1 and ops[gap - 1].op == "const" {
                        set gap = gap - 1
                    }
                    if gap == base + 1 and last[base] == j and product.args[0] != base {
                        set j = base
                    } else {
                        set j = 0
                    }
                }
            }
            if len(group) >= 3 {
                var args = [base]
                set j = len(group)
                while j > 0 {
                    set j = j - 1
                    at = group[j]
                    product = ops[at - 1]
                    set args = append(append(args, product.args[0]), product.args[1])
                    set ops = put(ops, at - 1, ir_unknown("dead", [], 0, "", true))
                    set ops = put(ops, at, ir_unknown("dead", [], 0, "", true))
                }
                var width = 63
                while total > 1 {
                    set total = (total + 1) / 2
                    set width = width - 1
                }
                set ops = put(ops, i, ir_unknown("sum", args, width, text(i), false))
                set changed = true
                set i = group[len(group) - 1] - 1
            }
        } else if item.op == "*" and item.pure and item.number > -9223372036854775807 and item.number != 0 {
            var power = ir_power(item.number - 1)
            var op = "add"
            if item.number < 0 {
                set power = ir_power(1 - item.number)
                set op = "sub"
            }
            if power > 0 {
                set ops = put(ops, i, ir_unknown("shifted", [item.args[0], item.args[0]], power, op, true))
                set changed = true
            }
        } else if item.op == "%" and item.pure and ir_power(item.number) > 0 and (last[i] == i + 1 or last[i] == i + 2 and ops[i + 1].op == "const") {
            test = ops[last[i]]
            if len(test.args) == 1 and test.args[0] == i and test.number == 0 and (test.op == "==" or test.op == "!=" or test.op == "cmp" and (test.mark == "==" or test.mark == "!=")) {
                set ops = put(ops, i, ir_unknown("mask", [item.args[0]], item.number - 1, "", true))
                if test.op == "cmp" and item.number == 2 and test.mark == "!=" {
                    set ops = put(ops, last[i], ir_unknown("copy", [i], 0, "", true))
                }
                set changed = true
            }
        } else if item.op == "*" and not item.pure and item.number > 1 {
            power = ir_power(item.number)
            if power > 0 {
                set ops = put(ops, i, ir_unknown("*", [item.args[0]], power, "shift", false))
                set changed = true
            }
        }
    }
    if changed {
        return ops
    }
    return []
}

fn ir_prioritize(code: List<IrAction>, slots: List<Int>, highest: Int) -> List<Int> {
    if highest < 28 {
        return slots
    }
    var cost = check_fill(highest + 1, 0)
    var nesting = 0
    var weight = 1
    var i = 0
    while i < len(code) {
        item = code[i]
        if item.op == "loop" {
            set nesting = nesting + 1
            if nesting <= 5 {
                set weight = weight * 8
            }
        } else if item.op == "back" {
            if nesting <= 5 {
                set weight = weight / 8
            }
            set nesting = nesting - 1
        } else if slots[i] >= 0 or not item.pure {
            if slots[i] >= 19 {
                set cost = put(cost, slots[i], cost[slots[i]] + weight)
            }
            var j = 0
            while j < len(item.args) {
                src = slots[item.args[j]]
                if src >= 19 {
                    set cost = put(cost, src, cost[src] + weight)
                }
                set j = j + 1
            }
        }
        set i = i + 1
    }
    var saved = [19, 20, 21, 22, 23, 24, 25, 26, 27]
    var remap = check_fill(highest + 1, -1)
    set i = 28
    while i <= highest {
        var victim = 0
        var j = 1
        while j < len(saved) {
            if cost[saved[j]] < cost[saved[victim]] {
                set victim = j
            }
            set j = j + 1
        }
        if cost[i] > cost[saved[victim]] {
            set remap = put(remap, saved[victim], i)
            set remap = put(remap, i, victim + 19)
            set saved = put(saved, victim, i)
        }
        set i = i + 1
    }
    var result = slots
    set i = 0
    while i < len(slots) {
        src = slots[i]
        if src >= 19 and remap[src] >= 0 {
            set result = put(result, i, remap[src])
        }
        set i = i + 1
    }
    return result
}

fn ir_incoming(code: List<IrAction>, id: Int, reg: Int, last: Int) -> Bool {
    var i = id + 1
    while i <= last {
        item = code[i]
        if len(item.args) > reg + 1 and (item.op == "call" or item.op == "tail") and (item.number > 0 or item.args[reg] != id) {
            var j = reg + 1
            while j < len(item.args) {
                if item.args[j] == id {
                    return false
                }
                set j = j + 1
            }
        }
        set i = i + 1
    }
    return true
}

fn ir_argument_slot(code: List<IrAction>, until: List<Int>, id: Int, last: Int) -> Int {
    call = code[last]
    if call.number != 0 {
        return -1
    }
    var reg = 0
    while reg < 8 and reg < len(call.args) {
        if call.args[reg] == id and until[reg] <= id and ir_incoming(code, id, reg, last - 1) {
            return reg
        }
        set reg = reg + 1
    }
    return -1
}

fn ir_copy_slot(code: List<IrAction>, live: IrLive, slots: List<Int>, id: Int) -> Int {
    source = code[id].args[0]
    if live.last[source] == id and slots[source] >= 19 {
        return slots[source]
    }
    if code[source].op != "var" or live.last[source] < live.last[id] {
        return -1
    }
    var j = id + 1
    while j <= live.last[id] {
        if code[j].op == "set" and code[j].args[0] == source {
            return -1
        }
        set j = j + 1
    }
    return slots[source]
}

fn ir_allocate(code: List<IrAction>, live: IrLive) -> IrAllocation {
    var assigned: List<Int> = []
    var until = check_fill(28, -1)
    var highest = 18
    var stack_args = false
    var i = 0
    while i < len(code) {
        var slot = -1
        if code[i].op == "arg" and code[i].number >= 8 and live.last[i] >= 0 {
            set stack_args = true
        }
        if live.last[i] == i + 1 and code[i + 1].op == "set" and code[i + 1].args[1] == i and code[i + 1].args[0] < i {
            set slot = assigned[code[i + 1].args[0]]
        } else if live.last[i] == i + 1 and code[i + 1].op == "ret" {
            set slot = 0
        } else if live.last[i] >= 0 {
            if code[i].op == "arg" and code[i].number < 8 and live.last[i] <= live.call[i] and (live.reserve_args == 0 or ir_incoming(code, i, i, live.last[i])) {
                set slot = code[i].number
            } else if (code[i].op == "call" or code[i].op == "parts") and live.last[i] <= live.call[i] and until[0] <= i and ir_incoming(code, i, 0, live.last[i]) {
                set slot = 0
            } else if code[i].op == "copy" {
                set slot = ir_copy_slot(code, live, assigned, i)
            }
            if slot < 0 and code[i].op != "arg" and code[i].op != "var" and live.last[i] <= live.call[i] and (code[live.last[i]].op == "tail" or code[live.last[i]].op == "call") {
                set slot = ir_argument_slot(code, until, i, live.last[i])
            }
            if slot < 0 and live.last[i] <= live.call[i] {
                set slot = live.reserve_args
                while slot < 15 and (slot == 9 or until[slot] > i) {
                    set slot = slot + 1
                }
                if slot == 15 {
                    set slot = -1
                } else if code[i].op == "*" and not code[i].pure and code[i].mark != "shift" and until[slot] == i and precedence(code[live.last[i]].op) > 4 {
                    var free = slot + 1
                    while free < 15 and (free == 9 or until[free] >= i) {
                        set free = free + 1
                    }
                    if free < 15 {
                        set slot = free
                    }
                }
            }
            if slot < 0 {
                set slot = 19
                while slot < len(until) and until[slot] > i {
                    set slot = slot + 1
                }
                if slot == len(until) {
                    set until = append(until, -1)
                }
                set highest = ir_max(highest, slot)
            }
            if code[i].op == "var" and code[i].args[0] == i - 1 and live.last[i - 1] == i and until[slot] < i {
                prev = code[i - 1]
                if prev.op == "const" or prev.op == "literal" or prev.op == "load" {
                    set assigned = put(assigned, i - 1, slot)
                }
            }
            set until = put(until, slot, ir_max(until[slot], live.last[i]))
        }
        set assigned = append(assigned, slot)
        set i = i + 1
    }
    return IrAllocation(ir_prioritize(code, assigned, highest), highest, live.nonleaf or highest > 18 or stack_args)
}

fn ir_spill(slot: Int) -> Text {
    return "[sp, #" + text((slot - 19) * 8) + "]\n"
}

fn ir_move(dst: Int, src: Int) -> Text {
    if dst < 0 or dst == src {
        return ""
    }
    if dst >= 28 {
        if src >= 28 {
            return "ldr x15, " + ir_spill(src) + "str x15, " + ir_spill(dst)
        }
        return "str x" + text(src) + ", " + ir_spill(dst)
    }
    if src >= 28 {
        return "ldr x" + text(dst) + ", " + ir_spill(src)
    }
    return "mov x" + text(dst) + ", x" + text(src) + "\n"
}

fn ir_value_reg(slot: Int, scratch: Int) -> Int {
    if slot >= 28 or slot < 0 {
        return scratch
    }
    return slot
}

fn ir_immediate(dst: Text, value: Int) -> Text {
    var n = value
    if value < 0 {
        set n = -(value + 1)
    }
    var score = 0
    var rest = n
    var shift = 0
    while n >= 4294967296 and shift < 64 {
        if rest % 65536 == 65535 {
            set score = score + 1
        } else if rest % 65536 == 0 {
            set score = score - 1
        }
        set rest = rest / 65536
        set shift = shift + 16
    }
    invert = (value < 0) != (score > 0)
    var op = "movz "
    if invert {
        set op = "movn "
    }
    if n < 65536 {
        return op + dst + ", #" + text(n) + "\n"
    }
    var out = ""
    set shift = 0
    while shift < 64 {
        var limb = n % 65536
        if score > 0 {
            set limb = 65535 - limb
        }
        if limb != 0 {
            if invert and op == "movk " {
                set limb = 65535 - limb
            }
            set out = out + op + dst + ", #" + text(limb)
            if shift > 0 {
                set out = out + ", lsl #" + text(shift)
            }
            set out = out + "\n"
            set op = "movk "
        }
        set n = n / 65536
        set shift = shift + 16
    }
    return out
}

fn ir_frame(allocation: IrAllocation, enter: Bool) -> Text {
    if not allocation.frame {
        if enter {
            return ""
        }
        return "ret\n"
    }
    width = (allocation.highest - 17) / 2 * 16
    var out = ""
    var op = "ldr"
    if enter {
        set op = "str"
        set out = "stp x29, x30, [sp, #-16]!\nmov x29, sp\n"
    }
    var slot = 19
    var release = ""
    if width > 0 {
        if width <= 504 or enter and width == 512 {
            set slot = 21
            if enter {
                set out = out + "stp x19, x20, [sp, #-" + text(width) + "]!\n"
            } else {
                set release = "ldp x19, x20, [sp], #" + text(width) + "\n"
            }
        } else if enter {
            set out = out + "sub sp, sp, #" + text(width) + "\n"
        } else {
            set release = "add sp, sp, #" + text(width) + "\n"
        }
    }
    while slot <= allocation.highest and slot < 28 {
        if slot + 1 <= allocation.highest and slot + 1 < 28 {
            var pair = "ldp"
            if enter {
                set pair = "stp"
            }
            set out = out + pair + " x" + text(slot) + ", x" + text(slot + 1) + ", " + ir_spill(slot)
            set slot = slot + 2
        } else {
            set out = out + op + " x" + text(slot) + ", " + ir_spill(slot)
            set slot = slot + 1
        }
    }
    if not enter {
        set out = out + release + "ldp x29, x30, [sp], #16\nret\n"
    }
    return out
}

fn ir_math(item: IrAction, dst: Text, a: Text, b: Text, prefix: Text, used: Bool) -> Text {
    if item.mark == "unsigned" or item.mark == "signed" {
        return ir_divide(item, dst, a, b)
    }
    op = item.op
    pair = a + ", " + b + "\n"
    checked = "b.vs " + prefix + "overflow\n"
    if op == "neg" {
        var negate = "negs " + dst + ", " + a + "\n"
        if not item.pure {
            set negate = negate + checked
        }
        return negate
    }
    if op == "+" or op == "-" {
        var name = "add"
        if op == "-" {
            set name = "sub"
        }
        if item.pure {
            return name + " " + dst + ", " + pair
        }
        return name + "s " + dst + ", " + pair + checked
    }
    if op == "*" {
        if item.mark == "shift" {
            if item.number == 1 {
                return "adds " + dst + ", " + a + ", " + a + "\n" + checked
            }
            guard = "asr x9, " + a + ", #" + text(63 - item.number) + "\ncmp x9, " + a + ", asr #63\nb.ne " + prefix + "overflow\n"
            if not used {
                return guard
            }
            return guard + "lsl " + dst + ", " + a + ", #" + text(item.number) + "\n"
        }
        var product = "mul " + dst + ", " + pair
        if item.number > 2 and ir_power(item.number - 1) > 0 {
            set product = "add " + dst + ", " + a + ", " + a + ", lsl #" + text(ir_power(item.number - 1)) + "\n"
        }
        if item.pure {
            return product
        }
        high = "smulh x9, " + pair
        test = "cmp x9, " + dst + ", asr #63\nb.ne " + prefix + "overflow\n"
        if dst != a and dst != b {
            return product + high + test
        }
        return high + product + test
    }
    var out = ""
    if not item.pure {
        set out = "cbz " + b + ", " + prefix + "zero\n"
        if item.mark != "nonnegative" {
            set out = out + "cmn " + b + ", #1\nb.ne 1f\nnegs x9, " + a + "\n" + checked + "1:\n"
        }
    }
    if not used {
        return out
    }
    if op == "%" {
        division = "sdiv x9, " + pair + "msub " + dst + ", x9, " + b + ", " + a + "\n"
        if item.mark == "wrap" and dst == a {
            return "cmp " + pair + "b.lo 1f\n" + division + "1:\n"
        }
        return out + division
    }
    return out + "sdiv " + dst + ", " + pair
}

fn ir_argument(dst: Int, src: Int, width: Int) -> Text {
    if src >= 28 {
        return "ldr x" + text(dst) + ", [sp, #" + text(width + (src - 19) * 8) + "]\n"
    }
    return ir_move(dst, src)
}

fn ir_pass(src: Int, width: Int, offset: Int) -> Text {
    temp = ir_value_reg(src, 15)
    return ir_argument(temp, src, width) + "str x" + text(temp) + ", [sp, #" + text(offset) + "]\n"
}

fn ir_record_argument(item: IrAction, slots: List<Int>, width: Int) -> Text {
    count = item.number / 8
    first = item.number % 8
    var out = "movn x9, #0\nmovz x15, #1\nmovk x15, #16384, lsl #48\nstp x9, x15, [sp, #0]\n"
    set out = out + "movz x9, #" + text(count) + "\nmovz x15, #0\nstp x9, x15, [sp, #16]\n"
    return out + ir_stage_words(item, slots, width, first, count, 32)
}

fn ir_stage_words(item: IrAction, slots: List<Int>, width: Int, first: Int, count: Int, base: Int) -> Text {
    var out = ""
    var i = 0
    while i < count {
        src = slots[item.args[first + i]]
        offset = base + i * 8
        pair = i + 1 < count and offset <= 504 and src < 28 and slots[item.args[first + i + 1]] < 28
        var address = ""
        var shift = width
        if offset == 0 and (pair or width <= 256) {
            set shift = 0
            set address = ", [sp, #-" + text(width) + "]!\n"
        } else {
            if offset == 0 {
                set out = "sub sp, sp, #" + text(width) + "\n"
            }
            set address = ", [sp, #" + text(offset) + "]\n"
        }
        if pair {
            other = slots[item.args[first + i + 1]]
            set out = out + "stp x" + text(src) + ", x" + text(other) + address
            set i = i + 2
        } else {
            temp = ir_value_reg(src, 15)
            set out = out + ir_argument(temp, src, shift) + "str x" + text(temp) + address
            set i = i + 1
        }
    }
    return out
}

fn ir_stage_call(item: IrAction, slots: List<Int>, dst: Int) -> Text {
    count = ir_call_arity(item)
    var out = ""
    var width = 0
    var record_arg = -1
    if item.number > 0 {
        set record_arg = item.number % 8
        set width = 32 + (item.number / 8 + 1) / 2 * 16
        set out = "sub sp, sp, #" + text(width) + "\n" + ir_record_argument(item, slots, width)
    } else if count > 8 {
        set width = (count - 7) / 2 * 16
        set out = "sub sp, sp, #" + text(width) + "\n"
    }
    var i = 0
    var j = 0
    while i < count {
        if i == record_arg {
            set out = out + "add x" + text(i) + ", sp, #0\n"
            set j = j + item.number / 8
        } else {
            src = slots[item.args[j]]
            if i >= 8 {
                set out = out + ir_pass(src, width, (i - 8) * 8)
            } else {
                set out = out + ir_argument(i, src, width)
            }
            set j = j + 1
        }
        set i = i + 1
    }
    if item.op == "tail" {
        return out + "b " + item.mark + "\n"
    }
    set out = out + "bl " + item.mark + "\n"
    if width > 0 {
        set out = out + "add sp, sp, #" + text(width) + "\n"
    }
    if item.mark == "_gi_retain" and dst >= 19 and dst == slots[item.args[0]] {
        return out
    }
    return out + ir_move(dst, 0)
}

fn ir_stage_parts(item: IrAction, slots: List<Int>, dst: Int) -> Text {
    var first = 0
    var out = ""
    var width = 0
    returns_text = native_prefix_at(item.mark, 0, "text:")
    local_text = returns_text or native_prefix_at(item.mark, 0, "read:")
    if item.mark == "_gi_update_record8" or item.mark == "_gi_update_member8" or item.mark == "_gi_append_record8" or item.mark == "_gi_reuse_record8" or item.mark == "_gi_concat" or local_text {
        set first = 1
    }
    if item.mark != "_gi_concat" and not local_text {
        count = len(item.args) - first
        set width = (count + 1) / 2 * 16
        set out = ir_stage_words(item, slots, width, first, count, 0)
    } else {
        set width = (len(item.args) - first) * 16
        if local_text {
            set width = width + 256
        }
        set out = "sub sp, sp, #" + text(width) + "\n"
        var i = first
        while i < len(item.args) {
            offset = (len(item.args) - i - 1) * 16
            set out = out + ir_pass(slots[item.args[i]], width, offset)
            set i = i + 1
        }
    }
    if item.mark == "_gi_concat" or local_text {
        set out = out + ir_argument(2, slots[item.args[0]], width) + ir_immediate("x0", len(item.args) - 1) + ir_immediate("x1", item.number)
        if local_text {
            var release_symbol = "_gi_end_local"
            if returns_text {
                set release_symbol = "_gi_end_local_text"
            }
            set out = out + "bl _gi_concat_local\nadd sp, sp, #" + text(width - 256) + "\n"
            set out = out + "bl _g_" + slice(item.mark, 5, byte_count(item.mark)) + "\nbl " + release_symbol + "\n"
            return out + "add sp, sp, #256\n" + ir_move(dst, 0)
        }
    } else if first == 0 {
        set out = out + ir_immediate("x0", len(item.args))
    } else {
        set out = out + ir_argument(0, slots[item.args[0]], width)
    }
    if item.mark == "_gi_reuse_record8" {
        set out = out + "cbz x0, 1f\nbl _gi_update_record8\nb 2f\n1:\n"
        set out = out + ir_immediate("x0", len(item.args) - 1) + ir_immediate("x1", item.number)
        return out + "bl _gi_pack_record8\n2:\nadd sp, sp, #" + text(width) + "\n" + ir_move(dst, 0)
    }
    if item.mark == "_gi_append_record8" {
        set out = out + ir_immediate("x1", len(item.args) - 1) + ir_immediate("x2", item.number)
    } else if item.mark == "_gi_update_member8" or item.mark == "_gi_pack_record8" {
        set out = out + ir_immediate("x1", item.number)
    }
    return out + "bl " + item.mark + "\nadd sp, sp, #" + text(width) + "\n" + ir_move(dst, 0)
}

fn ir_store_words(item: IrAction, slots: List<Int>, mask: Int) -> Text {
    var out = ""
    var bits = mask
    var at = 32
    var i = 1
    while i < len(item.args) {
        while bits > 0 and bits % 2 == 0 {
            set at = at + 8
            set bits = bits / 2
        }
        src = slots[item.args[i]]
        offset = "[x9, #" + text(at) + "]\n"
        if (bits == 0 or bits % 4 == 3) and at <= 504 and i + 1 < len(item.args) and src < 28 and slots[item.args[i + 1]] < 28 {
            set out = out + "stp x" + text(src) + ", x" + text(slots[item.args[i + 1]]) + ", " + offset
            set i = i + 2
            set at = at + 16
            set bits = bits / 4
        } else {
            temp = ir_value_reg(src, 15)
            set out = out + ir_move(temp, src) + "str x" + text(temp) + ", " + offset
            set i = i + 1
            set at = at + 8
            set bits = bits / 2
        }
    }
    return out
}

fn ir_patch_words(item: IrAction, slots: List<Int>, dst: Int, leaf: Bool) -> Text {
    var out = ir_move(9, slots[item.args[0]]) + "ldr x15, [x9]\ncmp x15, #1\nb.eq 1f\n"
    var save = ""
    var restore = ""
    var bytes = 0
    var i = 1
    while i < len(item.args) {
        src = slots[item.args[i]]
        if src < 19 {
            spill = " x" + text(src) + ", [sp, #" + text(bytes) + "]\n"
            set save = save + "str" + spill
            set restore = restore + "ldr" + spill
            set bytes = bytes + 8
        }
        set i = i + 1
    }
    if bytes > 0 {
        width = text((bytes + 15) / 16 * 16)
        set save = "sub sp, sp, #" + width + "\n" + save
        set restore = restore + "add sp, sp, #" + width + "\n"
    }
    if leaf {
        set save = "stp x29, x30, [sp, #-16]!\nmov x29, sp\n" + save
        set restore = restore + "ldp x29, x30, [sp], #16\n"
    }
    set out = out + save + "mov x0, x9\nbl _gi_unique_record\nmov x9, x0\n" + restore
    return out + "1:\n" + ir_store_words(item, slots, item.number) + ir_move(dst, 9)
}

fn ir_update_words(item: IrAction, slots: List<Int>, dst: Int, leaf: Bool) -> Text {
    owner = slots[item.args[0]]
    temp = ir_value_reg(owner, 17)
    base = "x" + text(temp)
    var out = ir_move(temp, owner) + "ldr x9, [" + base + ", #" + text(item.number) + "]\nldr x15, [" + base + "]\n"
    set out = out + "ldr x16, [x9]\norr x15, x15, x16\ncmp x15, #1\nb.ne 1f\n"
    set out = out + ir_store_words(item, slots, 0)
    set out = out + ir_move(dst, owner)
    if leaf {
        return out + "ret\n1:\nstp x29, x30, [sp, #-16]!\nmov x29, sp\n" + ir_stage_parts(item, slots, dst) + "ldp x29, x30, [sp], #16\n"
    }
    return out + "b 2f\n1:\n" + ir_stage_parts(item, slots, dst) + "2:\n"
}

fn ir_layout_arg(item: IrAction) -> Int {
    if item.pure {
        return 2
    }
    return 3
}

fn ir_scans(code: List<IrAction>, id: Int) -> Bool {
    if code[id].op != "var" {
        return false
    }
    var changed = false
    var i = id + 1
    while i < len(code) {
        item = code[i]
        if item.op == "set" and item.args[0] == id {
            rhs = code[item.args[1]]
            if rhs.op != "+" and rhs.op != "-" or len(rhs.args) != 1 or rhs.args[0] != id or rhs.number < 1 or rhs.number > 16 {
                return false
            }
            set changed = true
        }
        set i = i + 1
    }
    return changed
}

fn ir_scan_read(code: List<IrAction>, allocation: IrAllocation) -> Int {
    if allocation.frame {
        return -1
    }
    var selected = -1
    var i = 0
    while i < len(code) {
        if allocation.slot[i] >= 12 {
            return -1
        }
        item = code[i]
        if selected < 0 and item.op == "flat" and allocation.slot[i] >= 0 and ir_scans(code, item.args[1]) {
            set selected = i
        }
        set i = i + 1
    }
    return selected
}

fn ir_list_address(item: IrAction, slots: List<Int>, base: Text, index: Text) -> Text {
    if item.mark != "scalar" {
        return "add x9, " + base + ", " + index + ", lsl #4\n"
    }
    if item.op == "index" {
        return "cmp x9, #0\nadd x9, " + base + ", " + index + ", lsl #3\nadd x15, x9, " + index + ", lsl #3\ncsel x9, x9, x15, mi\n"
    }
    stride = slots[item.args[ir_layout_arg(item) + 1]]
    shift = ir_value_reg(stride, 15)
    return ir_move(shift, stride) + "lsl x9, " + index + ", x" + text(shift) + "\nadd x9, " + base + ", x9\n"
}

fn ir_operand_name(reg: Int, number: Int) -> Text {
    if reg < 0 {
        return "#" + text(number)
    }
    return "x" + text(reg)
}

fn ir_load_pair(code: List<IrAction>, slots: List<Int>, i: Int) -> Text {
    a = code[i]
    b = code[i + 1]
    if b.op != "load" or a.args[0] != b.args[0] or slots[i] >= 28 or slots[i + 1] < 0 or slots[i + 1] >= 28 {
        return ""
    }
    offset = ir_min(a.number, b.number)
    if offset > 504 or ir_max(a.number, b.number) != offset + 8 {
        return ""
    }
    var low = slots[i]
    var high = slots[i + 1]
    if offset != a.number {
        set low = slots[i + 1]
        set high = slots[i]
    }
    source = slots[a.args[0]]
    base = ir_value_reg(source, 16)
    return ir_move(base, source) + "ldp x" + text(low) + ", x" + text(high) + ", [x" + text(base) + ", #" + text(offset) + "]\n"
}

fn ir_save_argument(code: List<IrAction>, slots: List<Int>, i: Int) -> Text {
    dst = slots[i]
    if dst >= 28 and dst <= 83 {
        low = dst - dst % 2
        var j = 0
        while j < 8 and j < len(code) and code[j].op == "arg" {
            if slots[j] == low + 1 - dst % 2 {
                if j < i {
                    return ""
                }
                if dst == low {
                    return "stp x" + text(i) + ", x" + text(j) + ", " + ir_spill(low)
                }
                return "stp x" + text(j) + ", x" + text(i) + ", " + ir_spill(low)
            }
            set j = j + 1
        }
    }
    return ir_move(dst, i)
}

fn ir_same_compare(first: IrAction, second: IrAction) -> Bool {
    return first.op == "select" and len(first.args) == 4 and len(second.args) == 4 and first.args[0] == second.args[0] and first.args[1] == second.args[1]
}

fn ir_choose(item: IrAction, slots: List<Int>, dst: Int) -> Text {
    args = item.args
    yes = slots[args[len(args) - 2]]
    no = slots[args[len(args) - 1]]
    yes_reg = ir_value_reg(yes, 16)
    no_reg = ir_value_reg(no, 17)
    out = ir_move(yes_reg, yes) + ir_move(no_reg, no)
    target = ir_value_reg(dst, 15)
    return out + "csel x" + text(target) + ", x" + text(yes_reg) + ", x" + text(no_reg) + ", " + condition_code(item.mark) + "\n" + ir_move(dst, target)
}

fn ir_instruction(item: IrAction, slots: List<Int>, dst: Int, prefix: Text, leave: Text, cached: Bool) -> Text {
    op = item.op
    args = item.args
    if op == "label" or op == "loop" {
        return item.mark + ":\n"
    }
    if op == "jump" or op == "back" {
        return "b " + item.mark + "\n"
    }
    if op == "arg" {
        temp = ir_value_reg(dst, 15)
        load = "ldr x" + text(temp) + ", [x29, #" + text(16 + (item.number - 8) * 8) + "]\n"
        return load + ir_move(dst, temp)
    }
    if op == "literal" {
        return native_address(text_literal(item.mark, item.number), dst)
    }
    if op == "directory" {
        return native_address(item.mark, dst)
    }
    if op == "readback" {
        return ir_move(dst, item.number)
    }
    if op == "var" or op == "copy" {
        return ir_move(dst, slots[args[0]])
    }
    if op == "set" {
        return ir_move(slots[args[0]], slots[args[1]])
    }
    if op == "ret" {
        return ir_move(0, slots[args[0]]) + leave
    }
    if op == "fail" {
        return ir_move(0, slots[args[0]]) + "b _gi_fail\n"
    }
    if op == "parts" {
        return ir_stage_parts(item, slots, dst)
    }
    if op == "words" {
        return ir_update_words(item, slots, dst, leave == "ret\n")
    }
    if op == "patch" {
        return ir_patch_words(item, slots, dst, leave == "ret\n")
    }
    if op == "call" {
        return ir_stage_call(item, slots, dst)
    }
    result = ir_value_reg(dst, 15)
    target = "x" + text(result)
    save = ir_move(dst, result)
    if op == "const" {
        return ir_immediate(target, item.number) + save
    }
    if op == "flags" {
        return "cset " + target + ", " + item.mark + "\n" + save
    }
    left = slots[args[0]]
    lhs = ir_value_reg(left, 16)
    a = "x" + text(lhs)
    var out = ir_move(lhs, left)
    if op == "load" or op == "layout" {
        return out + "ldr " + target + ", [" + a + ", #" + text(item.number) + "]\n" + save
    }
    if op == "payload" {
        return out + "add " + target + ", " + a + ", #32\n" + save
    }
    if op == "stride" {
        return out + "lsr x9, " + a + ", #63\nmovz " + target + ", #4\nsub " + target + ", " + target + ", x9\n" + save
    }
    if op == "not" {
        return out + "eor " + target + ", " + a + ", #1\n" + save
    }
    if op == "lsl" or op == "lsr" {
        return out + op + " " + target + ", " + a + ", #" + text(item.number) + "\n" + save
    }
    if op == "mask" {
        return out + "and " + target + ", " + a + ", #" + text(item.number) + "\n" + save
    }
    if op == "member" {
        return out + ir_bit_test(item.number, item.mark, a, target, "x9") + save
    }
    if op == "cbz" or op == "cbnz" {
        return out + op + " " + a + ", " + item.mark + "\n"
    }
    if op == "range" {
        var cond = "hi"
        if item.number == 1 {
            set cond = "ls"
        }
        var input = a
        if item.low > 0 {
            set out = out + "sub x9, " + a + ", #" + text(item.low) + "\n"
            set input = "x9"
        }
        return out + "cmp " + input + ", #" + text(item.high - item.low) + "\nb." + cond + " " + item.mark + "\n"
    }
    var rhs = -1
    if len(args) != 1 and (op != "select" or len(args) != 3) and (op != "cinc" or len(args) != 2) {
        right = slots[args[1]]
        set rhs = ir_value_reg(right, 17)
        set out = out + ir_move(rhs, right)
    }
    b = ir_operand_name(rhs, item.number)
    if op == "adopt" {
        return out + "str " + b + ", [" + a + ", #" + text(item.number) + "]\n" + ir_move(dst, lhs)
    }
    if op == "cinc" {
        count = slots[args[len(args) - 1]]
        reg = ir_value_reg(count, 9)
        compare = out + "cmp " + a + ", " + b + "\n"
        return compare + ir_move(reg, count) + "cinc " + target + ", x" + text(reg) + ", " + condition_code(item.mark) + "\n" + save
    }
    if op == "byte" or op == "index" or op == "flat" or op == "packed" {
        if op == "packed" and item.mark != "" {
            set out = out + "cmp " + b + ", " + item.mark + "\nb.hs " + prefix + "bounds\n"
        } else if not item.pure {
            size = slots[args[2]]
            length = ir_value_reg(size, 15)
            set out = out + ir_move(length, size) + "cmp " + b + ", x" + text(length) + "\nb.hs " + prefix + "bounds\n"
        }
        if op == "packed" {
            return out + ir_array_load(item, result, a, b) + save
        }
        if op == "flat" or op == "index" {
            label = prefix + "read" + text(item.number)
            if cached {
                check = "sub x9, " + b + ", x12\ncmp x9, x13\nb.hs " + label + "tree\n"
                return out + check + ir_list_address(item, slots, "x14", "x9") + "ldr " + target + ", [x9, #32]\n" + label + ":\n" + save
            }
            var reg = 9
            if op == "flat" {
                layout = slots[args[ir_layout_arg(item)]]
                set reg = ir_value_reg(layout, 15)
                set out = out + ir_move(reg, layout)
            } else {
                set out = out + "ldr x9, [" + a + ", #8]\n"
            }
            set out = out + "cmp w" + text(reg) + ", #2\nb.hs " + label + "tree\n"
            return out + ir_list_address(item, slots, a, b) + "ldr " + target + ", [x9, #32]\n" + label + ":\n" + save
        }
        if item.mark == "payload" {
            return out + "ldrb w" + text(result) + ", [" + a + ", " + b + "]\n" + save
        }
        return out + "add x9, " + a + ", #32\nldrb w" + text(result) + ", [x9, " + b + "]\n" + save
    }
    if op == "cmp" {
        return out + "cmp " + a + ", " + b + "\ncset " + target + ", " + condition_code(item.mark) + "\n" + save
    }
    if op == "shifted" {
        return out + item.mark + " " + target + ", " + a + ", " + b + ", lsl #" + text(item.number) + "\n" + save
    }
    if op == "remainder" {
        quotient = slots[args[2]]
        temp = ir_value_reg(quotient, 9)
        return out + ir_move(temp, quotient) + "msub " + target + ", x" + text(temp) + ", " + b + ", " + a + "\n" + save
    }
    if op == "select" {
        return out + "cmp " + a + ", " + b + "\n" + ir_choose(item, slots, dst)
    }
    if comparison_operator(op) {
        if b == "#0" {
            if op == "==" {
                return out + "cbz " + a + ", " + item.mark + "\n"
            }
            if op == "!=" {
                return out + "cbnz " + a + ", " + item.mark + "\n"
            }
        }
        return out + "cmp " + a + ", " + b + "\nb." + condition_code(op) + " " + item.mark + "\n"
    }
    return out + ir_math(item, target, a, b, prefix, dst >= 0) + save
}

fn ir_descend(label: Text, item: IrAction, slots: List<Int>, dst: Int, cached: Bool, framed: Bool) -> Text {
    setup = ir_move(16, slots[item.args[0]]) + ir_move(17, slots[item.args[1]])
    result = ir_move(ir_value_reg(dst, 15), 16)
    var helper = "_gi_tree_value"
    if cached {
        set helper = "_gi_tree_block"
    }
    var call = "bl " + helper + "\n"
    if not framed {
        set call = "mov x9, x30\n" + call + "mov x30, x9\n"
    }
    return label + "tree:\n" + setup + call + result + "b " + label + "\n"
}

record IrPaths {
    fast: Text,
    checked: Text
}

fn ir_sum(prefix: Text, item: IrAction, slots: List<Int>, dst: Int) -> IrPaths {
    tag = prefix + "sum" + item.mark
    args = item.args
    base = slots[args[0]]
    initial = ir_value_reg(base, 15)
    var acc = "x" + text(initial)
    var mask = acc
    var test = ir_move(initial, base)
    var fast = ""
    var checked = ""
    var i = 1
    while i < len(args) {
        value = slots[args[i]]
        factor = slots[args[i + 1]]
        a = ir_value_reg(value, 16)
        b = ir_value_reg(factor, 17)
        pair = "x" + text(a) + ", x" + text(b) + ", "
        load = ir_move(a, value) + ir_move(b, factor)
        set test = test + ir_move(a, value) + "orr x9, " + mask + ", x" + text(a) + "\n"
        set mask = "x9"
        var target = "x15"
        if i + 2 == len(args) {
            set target = "x" + text(ir_value_reg(dst, 15))
        }
        set fast = fast + load + "madd " + target + ", " + pair + acc + "\n"
        operands = "x" + text(a) + ", x" + text(b) + "\n"
        set checked = checked + load + "smulh x9, " + operands + "mul x17, " + operands + "cmp x9, x17, asr #63\nb.ne " + prefix + "overflow\n"
        set checked = checked + "adds " + target + ", " + acc + ", x17\nb.vs " + prefix + "overflow\n"
        set acc = target
        set i = i + 2
    }
    set test = test + "lsr x9, x9, #" + text(item.number) + "\ncbnz x9, " + tag + "wide\n"
    return IrPaths(test + fast + tag + ":\n" + ir_move(dst, ir_value_reg(dst, 15)), tag + "wide:\n" + checked + "b " + tag + "\n")
}

fn ir_periodic(code: List<IrAction>, at: Int, value: IrAction) -> Bool {
    var period = value.number
    if value.op == "mask" {
        if period == 9223372036854775807 {
            return false
        }
        set period = period + 1
    }
    var base = value.args[0]
    if code[base].op == "copy" {
        set base = code[base].args[0]
    }
    if code[base].op != "var" {
        return false
    }
    var update = -1
    var i = base + 1
    while i < len(code) {
        part = code[i]
        if part.op == "set" and part.args[0] == base {
            rhs = code[part.args[1]]
            if update >= 0 or i < at or (rhs.op != "+" and rhs.op != "-") or len(rhs.args) != 1 or rhs.args[0] != base {
                return false
            }
            stride = rhs.number % period
            if stride == 0 or stride == period - stride {
                return false
            }
            set update = i
        } else if part.op == "back" and part.number < at and part.number > base {
            return update >= 0 and (value.args[0] == base or value.args[0] >= part.number)
        }
        set i = i + 1
    }
    return false
}

fn ir_separate_arm(code: List<IrAction>, at: Int) -> Int {
    item = code[at]
    if len(item.args) != 1 {
        return -1
    }
    value = code[item.args[0]]
    if value.op == "%" {
        if value.number <= 2 {
            return -1
        }
    } else if value.op != "mask" or value.number < 3 {
        return -1
    }
    if not ir_periodic(code, at, value) {
        return -1
    }
    var i = at + 1
    while i + 1 < len(code) {
        part = code[i]
        if part.op == "jump" and code[i + 1].op == "label" and code[i + 1].mark == item.mark {
            return i
        }
        if not part.pure and part.op != "set" and precedence(part.op) < 5 {
            return -1
        }
        set i = i + 1
    }
    return -1
}

fn ir_emit(header: Text, initial: List<IrAction>, prefix: Text) -> Text {
    var code = ir_reduce_division(initial)
    var live = ir_liveness(code)
    products = ir_products(code, live.last)
    if len(products) > 0 {
        set code = products
        set live = ir_liveness(code)
    }
    var allocation = ir_allocate(code, live)
    if allocation.highest >= 28 {
        var rematerialized = false
        var j = 0
        while j < len(code) {
            item = code[j]
            if item.op == "byte" and item.mark == "payload" {
                payload = item.args[0]
                base = code[payload].args[0]
                if allocation.slot[payload] >= 28 and allocation.slot[base] < 28 and live.last[base] >= live.last[payload] {
                    set code = put(code, j, IrAction("byte", put(item.args, 0, base), 0, "", 0, 255, item.pure))
                    set rematerialized = true
                }
            }
            set j = j + 1
        }
        if rematerialized {
            set live = ir_liveness(code)
            set allocation = ir_allocate(code, live)
        }
    }
    if allocation.highest > 527 {
        return ""
    }
    scan_read = ir_scan_read(code, allocation)
    var scan_layout = -1
    if scan_read >= 0 {
        read_item = code[scan_read]
        set scan_layout = read_item.args[ir_layout_arg(read_item)]
    }
    var out = header + ir_frame(allocation, true)
    var leave = "ret\n"
    if allocation.frame {
        set leave = "b " + prefix + "leave\n"
    }
    var overflow = false
    var divide = false
    var bounds = false
    var trees = ""
    var deferred = -1
    var hot = ""
    var remainder = -1
    var hit = -1
    var i = 0
    while i < len(code) {
        var item = code[i]
        if item.op == "loop" and not item.pure and not allocation.frame {
            candidate = ir_hit_test(code, live.last, allocation.slot, i)
            if candidate >= 0 {
                clock = code[i + 1].args[0]
                base = code[code[clock].args[0]].number
                period = code[candidate].number
                test = live.last[candidate]
                var first = base - base % period + code[test].number
                if first < base {
                    set first = first + period
                }
                if first <= 65535 {
                    set remainder = candidate
                    set hit = test
                    set out = out + ir_immediate("x11", first)
                }
            }
        }
        if i != remainder and i != remainder - 1 and ir_needed(item, i, live.last) {
            if item.op == "tuple" {
                return ""
            }
            if not item.pure {
                if item.op == "neg" or precedence(item.op) >= 5 and item.mark != "nonnegative" {
                    set overflow = true
                }
                if item.op == "/" or item.op == "%" {
                    set divide = true
                }
                if item.op == "byte" or item.op == "index" or item.op == "flat" or item.op == "packed" {
                    set bounds = true
                }
            }
            cached = i == scan_read
            if item.op == "index" or item.op == "flat" {
                set trees = trees + ir_descend(prefix + "read" + text(item.number), item, allocation.slot, allocation.slot[i], cached, allocation.frame)
            }
            if allocation.frame and i + 1 == len(code) {
                set leave = ""
            }
            var pair = ""
            if item.op == "load" and i + 1 < len(code) {
                set pair = ir_load_pair(code, allocation.slot, i)
                if pair != "" {
                    set i = i + 1
                }
            } else if not item.pure and item.mark != "" and deferred < 0 and i + 1 < len(code) and code[i + 1].op == "const" and comparison_operator(item.op) {
                updates = ir_counters(code, live.last, allocation.slot, i, prefix)
                if updates.end >= 0 {
                    set pair = updates.body
                    set overflow = overflow or updates.checked
                    set i = updates.end
                }
            }
            if pair != "" {
                set out = out + pair
            } else if item.op == "arg" and item.number < 8 {
                set out = out + ir_save_argument(code, allocation.slot, i)
            } else if item.op == "select" and i > 0 and live.last[i - 1] >= 0 and ir_same_compare(code[i - 1], item) {
                set out = out + ir_choose(item, allocation.slot, allocation.slot[i])
            } else if item.op == "sum" {
                paths = ir_sum(prefix, item, allocation.slot, allocation.slot[i])
                set out = out + paths.fast
                set trees = trees + paths.checked
                set overflow = true
            } else if item.op == "tail" and not allocation.frame {
                set out = out + ir_stage_call(item, allocation.slot, 0)
                set i = i + 1
            } else {
                if item.op == "tail" {
                    set item = ir_unknown("call", item.args, 0, item.mark, false)
                }
                if item.op == "!=" and deferred < 0 {
                    set deferred = ir_separate_arm(code, i)
                }
                if i == hit {
                    mod = code[remainder]
                    set out = out + "cmp x" + text(allocation.slot[mod.args[0]]) + ", x11\n"
                    increment = ", x11, #" + text(mod.number) + "\n"
                    if deferred > i {
                        tag = item.mark + "rare"
                        set hot = out + "b.eq " + tag + "\n"
                        set out = tag + ":\nadd x11" + increment
                    } else if item.op == "!=" {
                        set out = out + "b.ne " + item.mark + "\nadd x11" + increment
                    } else {
                        set out = out + "add x9" + increment + "csel x11, x9, x11, eq\nb.eq " + item.mark + "\n"
                    }
                } else if item.op == "!=" and deferred > i {
                    tag = item.mark + "rare"
                    probe = ir_unknown("==", item.args, item.number, tag, false)
                    set hot = out + ir_instruction(probe, allocation.slot, allocation.slot[i], prefix, leave, cached)
                    set out = tag + ":\n"
                } else {
                    set out = out + ir_instruction(item, allocation.slot, allocation.slot[i], prefix, leave, cached)
                }
                if i == deferred {
                    set trees = trees + out
                    set out = hot
                    set hot = ""
                    set deferred = -1
                }
                if i == scan_layout {
                    set out = out + "cmp w" + text(allocation.slot[i]) + ", #2\ncset x13, hs\nsub x13, x13, #1\nmovz x12, #0\n" + ir_move(14, allocation.slot[item.args[0]])
                }
            }
        }
        set i = i + 1
    }
    if allocation.frame {
        set out = out + prefix + "leave:\n" + ir_frame(allocation, false)
    }
    if bounds {
        set out = out + prefix + "bounds:\nb _gi_bounds\n"
    }
    if divide {
        set out = out + prefix + "zero:\nb _gi_divide_zero\n"
    }
    if overflow {
        set out = out + prefix + "overflow:\nb _gi_overflow\n"
    }
    return out + trees
}

fn ir_function(program: Program, d: Definition, fuel: Int, prefix: Text, body: IrBody) -> IrResult {
    if body.after != d.end {
        return ir_stop()
    }
    var args: List<IrAction> = []
    var locals: List<IrLocal> = []
    var i = 0
    while i < len(d.fields) {
        field = d.fields[i]
        var mode = ""
        if i == 0 and native_takes(program, d) {
            set mode = "owned"
        }
        set args = append(args, ir_unknown("arg", [], i, mode, true))
        set locals = append(locals, IrLocal(field.position, i, false))
        set i = i + 1
    }
    set i = 0
    while i < len(d.fields) {
        kind = d.fields[i].kind
        if kind == "Text" or list_type(kind) {
            set args = append(args, IrAction("load", [i], 16, "header", 0, 9223372036854775807, true))
        }
        set i = i + 1
    }
    set i = 0
    while i < len(d.fields) {
        kind = d.fields[i].kind
        if list_type(kind) {
            layout = len(args)
            set args = append(args, ir_unknown("layout", [i], 8, "", true))
            if scalar(element(kind)) {
                set args = append(args, IrAction("stride", [layout], 0, "", 3, 4, true))
            }
        } else if kind == "Text" {
            set args = append(args, ir_unknown("payload", [i], 32, "", true))
        }
        set i = i + 1
    }
    var builder = -1
    if d.result == "Text" {
        set i = 0
        while i < len(body.lines) {
            line = body.lines[i]
            if builder < 0 and line.op == "var" and line.value.kind == "Text" {
                set builder = line.target
            }
            set i = i + 1
        }
    }
    scope = IrContext(program, locals, prefix, d.start, fuel, builder)
    lowered = ir_select(scope, args, body.lines)
    if lowered.slot >= 0 {
        return ir_add(lowered.code, ir_unknown("ret", [lowered.slot], 0, "", false))
    }
    if fuel > 0 and len(args) > 0 and args[0].mark == "owned" {
        planned = ir_member_plan(program, d, body.lines)
        if len(planned) > 0 {
            trial = ir_statements(scope, args, planned)
            if trial.slot >= 0 {
                return trial
            }
        }
    }
    return ir_statements(scope, args, body.lines)
}

fn ir_limit_argument(parameter: Int) -> Text {
    if parameter < 8 {
        return ir_move(0, parameter)
    }
    return "ldr x0, [sp, #" + text((parameter - 8) * 8) + "]\n"
}

fn ir_nonnegative_limit(parameter: Int) -> Text {
    var code = ""
    var input = "x0"
    if parameter < 8 {
        set input = "x" + text(parameter)
    } else {
        set code = ir_limit_argument(parameter)
    }
    return code + "cmp " + input + ", #0\ncsel x0, " + input + ", xzr, gt\n"
}

fn ir_periods(period: Int, remainder: Text) -> Text {
    shift = ir_power(period)
    if shift > 0 {
        return "lsr x2, x0, #" + text(shift) + "\nand " + remainder + ", x0, #" + text(period - 1) + "\n"
    }
    return ir_immediate("x1", period) + "sdiv x2, x0, x1\nmsub " + remainder + ", x2, x1, x0\n"
}

fn ir_frequency(rule: Frequency) -> Text {
    var code = ir_nonnegative_limit(rule.parameter)
    if rule.width == 0 or rule.width == rule.period {
        if (rule.width == 0) == rule.inverse {
            return code + "ret\n"
        }
        return "movz x0, #0\nret\n"
    }
    var target = "x0"
    if rule.inverse {
        set target = "x2"
    }
    var remainder = "x0"
    repeated = rule.period < 9223372036854775807
    if repeated {
        set remainder = "x3"
        set code = code + ir_periods(rule.period, remainder)
    }
    if rule.width == 1 {
        if rule.first <= 4095 {
            set code = code + "cmp " + remainder + ", #" + text(rule.first) + "\n"
        } else {
            set code = code + ir_immediate("x1", rule.first) + "cmp " + remainder + ", x1\n"
        }
        if repeated {
            set code = code + "cinc " + target + ", x2, gt\n"
        } else {
            set code = code + "cset " + target + ", gt\n"
        }
    } else {
        set code = code + ir_immediate("x1", rule.width) + "cmp " + remainder + ", x1\n"
        if repeated {
            set code = code + "csel x3, x3, x1, lt\nmadd " + target + ", x2, x1, x3\n"
        } else {
            set code = code + "csel " + target + ", x0, x1, lt\n"
        }
    }
    if rule.inverse {
        return code + "sub x0, x0, x2\nret\n"
    }
    return code + "ret\n"
}

fn ir_reduction(sum: ReductionSum, prefix: Text) -> Text {
    if sum.period == 1 {
        return "movz x0, #0\nret\n"
    }
    var code = ir_nonnegative_limit(sum.parameter)
    if sum.first > 0 {
        set code = ir_limit_argument(sum.parameter) + ir_immediate("x1", sum.first) + "cmp x0, x1\ncsel x0, x0, x1, gt\nsub x0, x0, x1\nmov x2, x0\n"
    }
    if sum.period > 0 {
        set code = code + ir_periods(sum.period, "x0") + ir_immediate("x1", reduction_factor(sum))
    }
    base = sum.first > 0 or sum.period > 0
    if base {
        set code = code + ir_math(ir_unknown("*", [], 0, "", false), "x2", "x2", "x1", prefix, true)
    }
    set code = code + "sub x1, x0, #1\n"
    if sum.period == 0 {
        set code = code + "smulh x9, x0, x1\ncbnz x9, " + prefix + "overflow\n"
    }
    set code = code + "mul x0, x0, x1\nlsr x0, x0, #1\n"
    if base {
        set code = code + "adds x0, x0, x2\nb.vs " + prefix + "overflow\n"
    }
    return code + "ret\n" + prefix + "overflow:\nb _gi_overflow\n"
}

fn backend_function(program: Program, d: Definition, header: Text, bare: Bool) -> Text {
    fits = ir_body_fits(program.file, d)
    if not fits and (len(d.fields) != 1 or d.fields[0].kind != "Int" or not scalar(d.result) or word(program.file, d.body + 1) != "if" or word(program.file, d.body + 3) != "==") {
        return ""
    }
    if not scalar(d.result) and d.result != "Text" and not list_type(d.result) and not program.definitions[native_lookup(program, d.result)].compact {
        return ""
    }
    prefix = "Lir" + text(d.start) + "_"
    cases = native_cases(d, native_return_body(program, d))
    if cases.mask > 0 {
        return header + ir_case_mask(cases)
    }
    if len(cases.table) > 0 and (not bare or cases.table[0].mask != 0) {
        return header + ir_case_table(cases, d.start)
    }
    if not fits {
        return ""
    }
    parsed = cases.body
    body = scalar_records(program, d, native_columns(program, reduction_body(program.file, d, parsed)))
    frequencies = reduction_frequency(d, body)
    if len(frequencies) == 1 {
        return header + ir_frequency(frequencies[0])
    }
    sums = reduction_sum(d, body)
    if len(sums) == 1 {
        return header + ir_reduction(sums[0], prefix)
    }
    lowered = ir_function(program, d, 4, prefix, body)
    if lowered.slot < 0 {
        return ""
    }
    return ir_emit(header, ir_reachable(program, d.start, ir_simplify(lowered.code)), prefix)
}
