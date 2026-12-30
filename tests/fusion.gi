fn fx_source(bound: Text, item: Text, update: Text, tail: Text) -> Text {
    header = "fn sum(n:Int,v:Int,data:List<Int>)->Int { var xs:List<Int> = [] var i:Int = 0 "
    writer = "while i<" + bound + " { set xs=append(xs," + item + ") set i=i+1 } "
    reader = "var total=0 var j=0 while j<len(xs) { " + update + " set j=j+1 } "
    return header + writer + reader + tail + " }"
}

fn fx_test(source: Text, eligible: Bool) -> Text {
    program = analyze(scan(source))
    valid = native_validate(program)
    candidate = app_rewrite(program, "stream")
    if eligible {
        selected = reg_assembly(program, "", "stream")
        if candidate == "" or native_has(selected, "bl _gi_append") {
            fail("FusionFailed  Expected one streaming loop for " + source)
        }
        checked = analyze(scan(candidate))
        if selected != compile_native(checked, "") or app_rewrite(checked, "stream") != "" {
            fail("FusionFailed  The emitted source must describe the selected implementation")
        }
    } else if candidate != "" {
        fail("FusionFailed  Unsafe rewrite of " + source)
    }
    return candidate
}

fn fx_series(source: Text, eligible: Bool) -> Bool {
    program = analyze(scan(source))
    valid = native_validate(program)
    candidate = app_rewrite(program, "series")
    if not eligible {
        if candidate != "" {
            fail("SeriesFailed  Changed a loop without a safe closed form  " + source)
        }
    } else {
        selected = reg_assembly(program, "", "series")
        if candidate == "" or native_has(candidate, "while") or native_has(selected, "bl _gi_append") {
            fail("SeriesFailed  Expected a closed form  " + source)
        }
        checked = analyze(scan(candidate))
        if selected != compile_native(checked, "") or app_rewrite(checked, "series") != "" {
            fail("SeriesFailed  The generated source must describe the selected implementation")
        }
    }
    return true
}

fn gs_fusion_tests() -> Text {
    reduce = "set total=total+xs[j]"
    tail = "return total"
    sample = fx_test(fx_source("n", "i%100", reduce, tail), true)
    projected = analyze(scan(sample))
    lines = backend_body(projected, projected.definitions[0]).lines
    if len(lines) != 4 or lines[2].op != "while" or len(lines[2].yes) != 3 or native_has(sample, "len(xs)") {
        fail("FusionFailed  Expected one streaming loop")
    }
    body = lines[2].yes
    term = body[0].value
    if body[0].op != "bind" or term.op != "%" or not cache_named(term.args[0], lines[2].value.args[0].target) or not cache_integer(term.args[1], 100) or body[1].value.op != "+" or not cache_named(body[1].value.args[1], body[0].target) {
        fail("FusionFailed  Expected one value per iteration")
    }
    repeated = fx_test(fx_source("n", "(i%100)*7-v%3", "if xs[j]!=0 { set total=total+v/xs[j] }", tail), true)
    indexed = fx_test(fx_source("len(data)", "data[i]%7", reduce, tail), true)
    bounded = fx_test(fx_source("100", "i*i+1", reduce, tail), true)
    endpoint = fx_test(fx_source("n", "i+1", reduce, tail), true)
    safe_product = fx_test(fx_source("n", "(i%100)*(9223372036854775807/99)", reduce, tail), true)
    unsafe_product = fx_test(fx_source("n", "(i%100)*(9223372036854775807/99+1)", reduce, tail), false)
    constant_item = fx_test(fx_source("n", "v", "set total=total-xs[j]", "return total+j"), true)
    hazards = ["i+2", "i*i", "v+1", "-v", "1/i", "v%0", "i%(v%3)", "v/(i-2)", "data[i]", "len(xs)"]
    var i = 0
    while i < len(hazards) {
        fallback = fx_test(fx_source("n", hazards[i], "if xs[j]==0 { fail(\"consumer\") }", tail), false)
        set i = i + 1
    }
    unsafe_reads = ["set total=total+xs[0]", "set total=total+xs[j+1]", "set j=j+1 " + reduce, "alias=xs " + reduce, "set xs=append(xs,1) " + reduce, "set total=xs[j]+i"]
    set i = 0
    while i < len(unsafe_reads) {
        fallback = fx_test(fx_source("n", "i", unsafe_reads[i], tail), false)
        set i = i + 1
    }
    escape = fx_test(fx_source("n", "i", reduce, "return total+len(xs)"), false)
    counter = fx_test(fx_source("n", "i", reduce, "return total+i"), false)
    mismatch = fx_test(fx_source("len(data)", "data[i+1]", reduce, tail), false)
    closed = fx_series(fx_source("n", "i%100", reduce, tail), true)
    summed = fx_series(fx_source("n", "i", "set total=xs[j]+total", tail), true)
    times = fx_series(fx_source("n", "v", "set total=total-xs[j]", tail), true)
    excluded = fx_series(fx_source("n", "i%100", "set total=total+xs[j]+v", tail), false)
    header = "fn sum(n:Int,v:Int)->Int { var i=0 var result=0 while i<n { "
    end = " set i=i+1 } return result }"
    accepted = ["set result=result+i%1", "set result=i%3+result", "set result=result-i%4294967296", "part=i%7 set result=part+result", "part=i*i set result=result+part"]
    set i = 0
    while i < len(accepted) {
        ok = fx_series(header + accepted[i] + end, true)
        set i = i + 1
    }
    rejected = ["set result=result+i%0", "set result=result+i%v", "set result=result+i%4294967297", "set result=i%2-result", "part=i%0 set result=result+i", "part=i*i set result=result+part+1", "set result=result+i%3+i"]
    set i = 0
    while i < len(rejected) {
        ok = fx_series(header + rejected[i] + end, false)
        set i = i + 1
    }
    return "PASS  Streaming list reductions, checked producer ranges, transient storage and safe fallback"
}
