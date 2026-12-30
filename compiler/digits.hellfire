fn digit_operand(term: IrTerm, op: Text, slot: Int) -> Int {
    if term.op == op {
        if cache_named(term.args[0], slot) and term.args[1].op == "int" {
            return term.args[1].number
        }
        if cache_named(term.args[1], slot) and term.args[0].op == "int" {
            return term.args[0].number
        }
    }
    return -1
}

fn digit_constant(terms: List<Int>) -> Bool {
    var i = 0
    while i + 1 < len(terms) {
        if terms[i] != 0 {
            return false
        }
        set i = i + 1
    }
    return true
}

fn digit_safe(value: Int) -> Bool {
    bound = 9223372036854775807 / (8 * 255 + 1)
    return value >= -bound and value <= bound
}

fn digit_combine(op: Text, left: List<Int>, right: List<Int>) -> List<Int> {
    if len(left) == 0 or len(right) == 0 {
        return []
    }
    if op == "*" and not digit_constant(right) {
        if digit_constant(left) {
            return digit_combine(op, right, left)
        }
        return []
    }
    var result: List<Int> = []
    var i = 0
    while i < len(left) {
        var b = right[i]
        if op == "*" {
            set b = right[len(right) - 1]
        }
        if not integer_defined(op, left[i], b) {
            return []
        }
        coefficient = integer_result(op, left[i], b)
        if not digit_safe(coefficient) {
            return []
        }
        set result = append(result, coefficient)
        set i = i + 1
    }
    return result
}

fn digit_form(file: File, term: IrTerm, table: Int, lines: List<IrStatement>, forms: List<List<Int>>, zero: List<Int>) -> List<Int> {
    if term.op == "int" and digit_safe(term.number) {
        return put(zero, len(zero) - 1, term.number)
    }
    if term.op == "local" {
        var i = 0
        while i < len(forms) {
            if term.target == lines[i + 1].target {
                return forms[i]
            }
            set i = i + 1
        }
    } else if cache_builtin(file, term, "byte_at") and cache_named(term.args[0], table) {
        base = lines[0].target
        var lane = 0
        if not cache_named(term.args[1], base) {
            set lane = digit_operand(term.args[1], "+", base)
        }
        if lane >= 0 and lane < len(zero) - 1 {
            return put(zero, lane, 1)
        }
    } else if term.op == "neg" {
        return digit_combine("-", zero, digit_form(file, term.args[0], table, lines, forms, zero))
    } else if term.op == "+" or term.op == "-" or term.op == "*" {
        a = digit_form(file, term.args[0], table, lines, forms, zero)
        b = digit_form(file, term.args[1], table, lines, forms, zero)
        return digit_combine(term.op, a, b)
    }
    return []
}

fn digit_first(term: IrTerm, base: Int) -> Int {
    if term.op == "builtin" {
        if cache_named(term.args[1], base) {
            return 0
        }
        return digit_operand(term.args[1], "+", base)
    }
    var i = 0
    while i < len(term.args) {
        first = digit_first(term.args[i], base)
        if first >= 0 {
            return first
        }
        set i = i + 1
    }
    return -1
}

fn digit_table_slot(d: Definition) -> Int {
    if d.result == "Int" and len(d.fields) == 2 and d.body != d.end {
        if d.fields[0].kind == "Text" and d.fields[1].kind == "Int" {
            return 0
        }
        if d.fields[1].kind == "Text" and d.fields[0].kind == "Int" {
            return 1
        }
    }
    return -1
}

fn native_digit_parameters(program: Program, d: Definition, required: Int) -> List<Int> {
    table = digit_table_slot(d)
    if table < 0 or not ir_body_fits(program.file, d) {
        return []
    }
    lines = backend_body(program, d).lines
    if len(lines) < 2 or lines[0].op != "bind" or lines[len(lines) - 1].op != "return" {
        return []
    }
    width = digit_operand(lines[0].value, "*", d.fields[1 - table].position)
    if width < 2 or width > 8 or required != 0 and required != width {
        return []
    }
    zero = check_fill(width + 1, 0)
    var forms: List<List<Int>> = []
    var first = -1
    var i = 1
    while i < len(lines) {
        if i + 1 < len(lines) and lines[i].op != "bind" {
            return []
        }
        coefficients = digit_form(program.file, lines[i].value, d.fields[table].position, lines, forms, zero)
        if len(coefficients) == 0 {
            return []
        }
        if required == 0 and first < 0 {
            set first = digit_first(lines[i].value, lines[0].target)
            if first > 9223372036854775807 % width {
                return []
            }
        }
        set forms = append(forms, coefficients)
        set i = i + 1
    }
    result = forms[len(forms) - 1]
    radix = result[width - 2]
    if radix < 2 or radix > 256 or result[width - 1] != 1 {
        return []
    }
    var unit = 1
    set i = width - 1
    while i > 0 {
        if result[i - 1] != result[i] * radix {
            return []
        }
        set unit = unit + result[i - 1]
        set i = i - 1
    }
    bias = -result[width] / unit
    if bias < 0 or bias > 255 or -result[width] != bias * unit {
        return []
    }
    return [radix, bias, width, -result[width]]
}

record DigitKernel {
    radix: Int,
    offset: Int,
    width: Int,
    table: Int,
    search: Bool
}

fn native_digits(program: Program, d: Definition) -> List<DigitKernel> {
    table = digit_table_slot(d)
    if table < 0 {
        return []
    }
    methods = native_sorted_lookup(program, d)
    var decoder = d
    var required = 0
    if len(methods) != 0 {
        set decoder = methods[0].decoder
        set required = methods[0].width
    }
    params = native_digit_parameters(program, decoder, required)
    if len(params) == 0 {
        return []
    }
    return [DigitKernel(params[0], params[3], params[2], table, required != 0)]
}
