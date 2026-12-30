fn native_forwarded(program: Program, value: IrTerm) -> IrTerm {
    file = program.file
    if value.op != "call" {
        return value
    }
    d = program.definitions[native_lookup(program, word(file, value.start))]
    if d.end == d.body or d.end - d.body > 72 or word(file, d.body + 1) != "return" {
        return value
    }
    parsed = backend_body(program, d)
    if parsed.after != d.end or len(parsed.lines) != 1 {
        return value
    }
    inner = parsed.lines[0].value
    if inner.op != "builtin" or len(inner.args) != len(d.fields) {
        return value
    }
    var i = 0
    while i < len(d.fields) {
        if not cache_named(inner.args[i], d.fields[i].position) {
            return value
        }
        set i = i + 1
    }
    return IrTerm(value.kind, "builtin", inner.start, value.after, value.target, 0, value.args)
}

fn native_forwards(program: Program, value: IrTerm, name: Text) -> Bool {
    return cache_builtin(program.file, native_forwarded(program, value), name)
}
