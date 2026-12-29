record RegLocal {
    name: Text,
    slot: Int
}

record RegScope {
    program: Program,
    locals: List<RegLocal>,
    path: List<Int>,
    inline: Bool
}

record RegValue {
    after: Int,
    slot: Int,
    code: Text,
    remaining: Int
}

fn reg_fallback() -> RegValue {
    return RegValue(0, -1, "", 0)
}

fn reg_eligible(d: Definition) -> Bool {
    if d.shape or d.body == d.end or not scalar(d.result) or len(d.fields) > 8 or d.end - d.body > 2048 {
        return false
    }
    var i = 0
    while i < len(d.fields) {
        if not scalar(d.fields[i].kind) {
            return false
        }
        set i = i + 1
    }
    return true
}

fn reg_move(destination: Int, source: Int) -> Text {
    if destination == source {
        return ""
    }
    return "mov x" + text(destination) + ", x" + text(source) + "\n"
}

fn reg_literal(token: Text, slot: Int) -> Text {
    var value = 0
    var i = 0
    while i < byte_count(token) {
        set value = value * 10 + (byte_at(token, i) - 48)
        set i = i + 1
    }
    target = "x" + text(slot)
    var code = "movz " + target + ", #" + text(value % 65536) + "\n"
    set value = value / 65536
    var shift = 16
    while value > 0 {
        if value % 65536 != 0 {
            set code = code + "movk " + target + ", #" + text(value % 65536) + ", lsl #" + text(shift) + "\n"
        }
        set value = value / 65536
        set shift = shift + 16
    }
    return code
}

fn reg_binary(op: Text, slot: Int, a: Int, b: Int) -> Text {
    dst = "x" + text(slot)
    left = "x" + text(a)
    right = "x" + text(b)
    pair = left + ", " + right + "\n"
    if precedence(op) <= 4 {
        return "cmp " + pair + "cset " + dst + ", " + condition_code(op) + "\n"
    }
    if op == "+" {
        return "adds " + dst + ", " + pair + overflow_branch()
    }
    if op == "-" {
        return "subs " + dst + ", " + pair + overflow_branch()
    }
    if op == "*" {
        return "smulh x9, " + pair + "mul " + dst + ", " + pair + "cmp x9, " + dst + ", asr #63\nb.eq 1f\nb _gi_overflow\n1:\n"
    }
    checks = "cbnz " + right + ", 1f\nb _gi_divide_zero\n1:\ncmn " + right + ", #1\nb.ne 2f\nnegs x9, " + left + "\n" + overflow_branch() + "2:\n"
    if op == "%" {
        return checks + "sdiv x9, " + pair + "msub " + dst + ", x9, " + right + ", " + left + "\n"
    }
    return checks + "sdiv " + dst + ", " + pair
}

fn reg_call(scope: RegScope, start: Int, free: Int, level: Int, budget: Int) -> RegValue {
    if not scope.inline or len(scope.path) >= 5 {
        return reg_fallback()
    }
    file = scope.program.file
    target = lookup(scope.program.definitions, word(file, start))
    if target < 0 {
        return reg_fallback()
    }
    d = scope.program.definitions[target]
    if not reg_eligible(d) or d.end - d.body > 128 {
        return reg_fallback()
    }
    var i = 0
    while i < len(scope.path) {
        if d.start == scope.path[i] {
            return reg_fallback()
        }
        set i = i + 1
    }
    var args: List<RegLocal> = []
    var code = ""
    var next_slot = free
    var cursor = start + 2
    var remaining = budget
    set i = 0
    while i < len(d.fields) {
        arg = reg_expr(scope, cursor, 1, next_slot, level + 1, remaining)
        if arg.slot < 0 {
            return reg_fallback()
        }
        set code = code + arg.code
        set remaining = arg.remaining
        set args = append(args, RegLocal(d.fields[i].name, arg.slot))
        if arg.slot == next_slot {
            set next_slot = next_slot + 1
        }
        set cursor = arg.after
        if word(file, cursor) == "," {
            set cursor = cursor + 1
        }
        set i = i + 1
    }
    if word(file, cursor) != ")" {
        return reg_fallback()
    }
    nested = RegScope(scope.program, args, append(scope.path, d.start), true)
    result = reg_body(nested, d, next_slot, level + 1, remaining)
    if result.slot < 0 {
        return reg_fallback()
    }
    set code = code + result.code
    if result.slot > free {
        return RegValue(cursor + 1, free, code + reg_move(free, result.slot), result.remaining)
    }
    return RegValue(cursor + 1, result.slot, code, result.remaining)
}

fn reg_primary(scope: RegScope, start: Int, free: Int, level: Int, budget: Int) -> RegValue {
    file = scope.program.file
    token = word(file, start)
    if token == "(" {
        inside = reg_expr(scope, start + 1, 1, free, level + 1, budget)
        if inside.slot < 0 or word(file, inside.after) != ")" {
            return reg_fallback()
        }
        return RegValue(inside.after + 1, inside.slot, inside.code, inside.remaining)
    }
    if free <= 17 {
        if token == "not" or token == "-" {
            value = reg_expr(scope, start + 1, 7, free, level + 1, budget)
            if value.slot < 0 {
                return reg_fallback()
            }
            pair = "x" + text(free) + ", x" + text(value.slot)
            if token == "not" {
                return RegValue(value.after, free, value.code + "eor " + pair + ", #1\n", value.remaining)
            }
            return RegValue(value.after, free, value.code + "negs " + pair + "\n" + overflow_branch(), value.remaining)
        }
        if token == "true" or token == "false" {
            var number = "0"
            if token == "true" {
                set number = "1"
            }
            return RegValue(start + 1, free, "mov x" + text(free) + ", #" + number + "\n", budget)
        }
        if token != "" and digit(byte_at(token, 0)) {
            return RegValue(start + 1, free, reg_literal(token, free), budget)
        }
    }
    if word(file, start + 1) == "(" {
        return reg_call(scope, start, free, level, budget)
    }
    var i = 0
    while i < len(scope.locals) {
        if scope.locals[i].name == token {
            return RegValue(start + 1, scope.locals[i].slot, "", budget)
        }
        set i = i + 1
    }
    return reg_fallback()
}

fn reg_expr(scope: RegScope, start: Int, minimum: Int, free: Int, level: Int, budget: Int) -> RegValue {
    if budget <= 0 or level > 96 {
        return reg_fallback()
    }
    file = scope.program.file
    var left = reg_primary(scope, start, free, level, budget - 1)
    if left.slot < 0 {
        return reg_fallback()
    }
    var rank = precedence(word(file, left.after))
    while rank >= minimum {
        if free > 17 {
            return reg_fallback()
        }
        op = word(file, left.after)
        var next_slot = free
        if left.slot == free and rank > 2 {
            set next_slot = next_slot + 1
        }
        right = reg_expr(scope, left.after + 1, rank + 1, next_slot, level + 1, left.remaining)
        if right.slot < 0 {
            return reg_fallback()
        }
        var code = left.code
        if rank <= 2 {
            label = "Lreg_" + text(scope.path[0]) + "_" + text(left.remaining)
            var branch = "cbz"
            if op == "or" {
                set branch = "cbnz"
            }
            set code = code + reg_move(free, left.slot) + branch + " x" + text(free) + ", " + label + "\n"
            set code = code + right.code + reg_move(free, right.slot) + label + ":\n"
        } else {
            set code = code + right.code + reg_binary(op, free, left.slot, right.slot)
        }
        set left = RegValue(right.after, free, code, right.remaining)
        set rank = precedence(word(file, left.after))
    }
    return left
}

fn reg_body(scope: RegScope, d: Definition, first: Int, level: Int, budget: Int) -> RegValue {
    file = scope.program.file
    var locals = scope.locals
    var code = ""
    var free = first
    var i = d.body + 1
    var remaining = budget
    while i < d.end - 1 {
        token = word(file, i)
        var start = i + 1
        if token != "return" {
            if reserved(token) or not letter(byte_at(token, 0)) {
                return reg_fallback()
            }
            if word(file, start) == ":" and scalar(word(file, start + 1)) {
                set start = start + 2
            }
            if word(file, start) != "=" {
                return reg_fallback()
            }
            set start = start + 1
        }
        current = RegScope(scope.program, locals, scope.path, scope.inline)
        value = reg_expr(current, start, 1, free, level, remaining)
        if value.slot < 0 {
            return reg_fallback()
        }
        set code = code + value.code
        set remaining = value.remaining
        if token == "return" {
            if value.after != d.end - 1 {
                return reg_fallback()
            }
            return RegValue(value.after, value.slot, code, remaining)
        }
        set locals = append(locals, RegLocal(token, value.slot))
        if value.slot == free {
            set free = free + 1
        }
        set i = value.after
    }
    return reg_fallback()
}

fn reg_function(program: Program, d: Definition, guard: Bool, inline: Bool, stock: Text) -> Text {
    if not reg_eligible(d) or register_return(program.file, d) != "" {
        return stock
    }
    var args: List<RegLocal> = []
    var i = 0
    while i < len(d.fields) {
        set args = append(args, RegLocal(d.fields[i].name, i))
        set i = i + 1
    }
    body = reg_body(RegScope(program, args, [d.start], inline), d, 10, 0, 512)
    if body.slot < 0 or byte_count(body.code) > 65536 {
        return stock
    }
    symbol = "_g_" + d.name
    var code = ".p2align 2\n.globl " + symbol + "\n" + symbol + ":\n"
    if guard {
        set code = code + "mov x9, sp\ncmp x9, x28\nb.hs 1f\nb _gi_stack\n1:\n"
    }
    return code + body.code + reg_move(0, body.slot) + "ret\n"
}

fn reg_assembly(program: Program, entry: Text, variant: Text) -> Text {
    if variant == "series" or variant == "stream" {
        stock = compile_native(program, entry)
        candidate = app_rewrite(program, variant)
        if candidate == "" {
            return stock
        }
        return compile_native(analyze(scan(candidate)), entry)
    }
    if variant != "register" and variant != "inline" {
        return compile_native(program, entry)
    }
    var originals: List<Text> = []
    var i = 0
    while i < len(program.definitions) {
        d = program.definitions[i]
        if not d.shape and d.body != d.end {
            set originals = append(originals, emit_function(program, d, entry != ""))
        } else {
            set originals = append(originals, "")
        }
        set i = i + 1
    }
    var code = ".subsections_via_symbols\n.text\n"
    set i = 0
    while i < len(originals) {
        if originals[i] != "" {
            set code = code + reg_function(program, program.definitions[i], entry != "", variant == "inline", originals[i])
        }
        set i = i + 1
    }
    if entry != "" and entry != "!" {
        set code = code + entry_code(program, entry)
    }
    return code
}
