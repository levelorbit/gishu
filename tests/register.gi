fn qa_reg_require(ok: Bool, label: Text) -> Bool {
    if not ok {
        fail("RegisterFailed  " + label)
    }
    return true
}

fn qa_reg_fallback(source: Text) -> Bool {
    program = analyze(scan(source))
    baseline = compile_native(program, "main")
    return qa_reg_require(reg_assembly(program, "main", "register") == baseline and reg_assembly(program, "main", "inline") == baseline, "unexpected lowering for " + source)
}

fn qa_reg_arithmetic() -> Bool {
    source = "fn main(a: Int, b: Int, c: Int) -> Int { plus = a + b minus = a - c return plus * minus + a % (b + c) }"
    program = analyze(scan(source))
    original = compile_native(program, "main")
    baseline = qa_reg_require(reg_assembly(program, "main", "baseline") == original, "baseline changed")
    leaf = reg_assembly(program, "", "register")
    frame = qa_reg_require(not native_has(leaf, "[sp") and not native_has(leaf, "[x29") and not native_has(leaf, "\nbl "), "eligible scalar expression used the stack")
    inputs = qa_reg_require(native_has(leaf, "adds x10, x0, x1") and native_has(leaf, "subs x11, x0, x2") and native_has(leaf, "mov x0, x12\nret"), "parameter or local register was lost")
    checked = qa_reg_require(native_has(leaf, "smulh x9, x10, x11") and native_has(leaf, "b _gi_overflow") and native_has(leaf, "b _gi_divide_zero") and native_has(leaf, "msub "), "checked arithmetic branches")
    guarded = reg_assembly(program, "!", "register")
    library = qa_reg_require(native_has(guarded, "b _gi_stack") and not native_has(guarded, ".globl _main\n") and not native_has(leaf, "b _gi_stack"), "guarded library ABI")
    hosted = reg_assembly(program, "main", "register")
    d = program.definitions[0]
    stack = native_body(program, d, d.fields, true).code
    default_code = compile_native(program, "")
    size = qa_reg_require(len(arm_layout(default_code).lines) <= len(arm_layout(leaf).lines) and len(arm_layout(leaf).lines) < len(arm_layout(stack).lines), "register allocation must reduce instruction count")
    return qa_reg_require(native_has(hosted, entry_code(program, "main")) and native_has(hosted, "b _gi_stack") and native_has(original, "b _gi_stack"), "host ABI or stack guard")
}

fn qa_reg_calls() -> Bool {
    helpers = "fn safe(x: Int, y: Int) -> Bool { return y == 0 or x / y > 0 }"
    entry = "fn main(a: Int, b: Int, c: Int) -> Bool { return safe(a, b) and (safe(a, c) or safe(b, c)) }"
    program = analyze(scan(helpers + entry))
    plain = reg_assembly(program, "", "register")
    expanded = reg_assembly(program, "", "inline")
    automatic = compile_native(program, "")
    calls = qa_reg_require(not native_has(automatic, "\nbl _g_safe") and not native_has(plain, "\nbl _g_safe") and not native_has(expanded, "\nbl _g_safe") and not native_has(expanded, "[sp") and not native_has(automatic, "[sp"), "small helpers should inline without stack traffic")
    lazy = qa_reg_require(native_has(expanded, "cbz x10, Lreg_") and native_has(expanded, "cbnz x10, Lreg_") and native_has(expanded, "b _gi_divide_zero"), "preserve short-circuit evaluation")
    unused = analyze(scan("fn first(a: Int, b: Int) -> Int { return a } fn main(x: Int) -> Int { return first(x * x, 7 / x) }"))
    strict = reg_assembly(unused, "", "inline")
    checked = compile_native(unused, "")
    eager = qa_reg_require(not native_has(checked, "\nbl _g_first") and native_has(checked, "smulh x9") and native_has(checked, "b _gi_divide_zero"), "default inlining must preserve strict arguments")
    return qa_reg_require(not native_has(strict, "\nbl _g_first") and native_has(strict, "smulh x9") and native_has(strict, "b _gi_divide_zero"), "unused arguments must still be evaluated")
}

fn qa_reg_capacity() -> Bool {
    prefix = "fn main(x: Int) -> Int { a=x+1 b=a+1 c=b+1 d=c+1 e=d+1 f=e+1 g=f+1 h=g+1 "
    limit = analyze(scan(prefix + "return h }"))
    code = reg_assembly(limit, "", "register")
    last = qa_reg_require(native_has(code, "mov x0, x17\nret") and not native_has(code, "x18") and not native_has(code, "[sp"), "last available temporary")
    return qa_reg_fallback(prefix + "return a+h }")
}

fn gs_register_tests() -> Text {
    arithmetic_cases = qa_reg_arithmetic()
    inlining = qa_reg_calls()
    capacity = qa_reg_capacity()
    direct = qa_reg_fallback("fn main(x: Int, y: Int) -> Int { return x + y }")
    array = qa_reg_fallback("fn main(i: Int) -> Int { return [1, 2][i] }")
    mutation = qa_reg_fallback("fn main(a: Int) -> Int { var x = a set x = x + 1 return x }")
    recursion = qa_reg_fallback("fn main(n: Int) -> Int { return main(n - 1) }")
    strings = qa_reg_fallback("fn main(s: Text) -> Text { return s + s }")
    var nested = "a"
    var i = 0
    while i < 10 {
        set nested = "(a + 1) * (" + nested + ")"
        set i = i + 1
    }
    pressure = qa_reg_fallback("fn main(a: Int) -> Int { return " + nested + " }")
    return "PASS  Checked register arithmetic, short-circuit inlining and scalar fallbacks"
}
