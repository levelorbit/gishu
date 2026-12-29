fn gs_wire_argument(kind: Text, value: Text, input: Text) -> Text {
    if kind == "Text" {
        if value == "-" {
            return j_quote(input)
        }
        return j_quote(value)
    }
    if kind == "Bool" and (value == "true" or value == "false") {
        return value
    }
    if kind == "Int" and j_int(value) {
        return text(j_num(value))
    }
    fail("InvalidArgument  Expected " + kind + ".")
}

fn gs_prepare_function(raw: List<Text>) -> Int {
    profile = raw[2]
    action = raw[3]
    file = raw[4]
    shown = raw[5]
    entry = raw[6]
    folder = raw[7]
    reading = gs_filename(shown, "")
    source = os_read(file)
    compiling = gs_filename(shown, source)
    if profile != "native" and profile != "bare" and not gs_native(source) and (action != "run" or len(raw) == 8) {
        var extra: List<Text> = []
        if action == "call" {
            set extra = append(extra, entry)
        }
        var k = 8
        while k < len(raw) {
            set extra = append(extra, raw[k])
            set k = k + 1
        }
        args = gs_validate_args(GsArgs(action, shown, extra, ["json"], ["true"], true, false))
        checked = syn_compile(source)
        if action == "check" {
            return gs_deliver(gs_check(checked, args), true)
        }
        return gs_deliver(gs_commands(ev_engine(checked, false), args), true)
    }
    original = syn_scan(source, true)
    parts = app_parts(original)
    if profile == "bare" and parts.model {
        unsupported = bare_program(source)
    }
    program = app_check(original, parts).program
    if profile == "bare" {
        validated = bare_assembly(program, entry)
    }
    if action == "check" {
        return gs_deliver(gs_check_native(source, GsArgs(action, shown, [], [], [], true, false)), true)
    }
    assembly = compile_native(program, entry)
    declaration = program.definitions[lookup(program.definitions, entry)]
    if len(raw) - 8 != len(declaration.fields) {
        fail("Arity  Expected " + text(len(declaration.fields)) + " arguments, found " + text(len(raw) - 8) + ".")
    }
    var arguments_json: List<Text> = []
    var consumed = false
    var i = 0
    while i < len(declaration.fields) {
        value = raw[8 + i]
        kind = declaration.fields[i].kind
        var input = ""
        if kind == "Text" and value == "-" and not consumed {
            set input = os_read("-")
            if not os_save(folder + "/input", input, false) {
                fail("FileError  Cannot retain standard input for this call.")
            }
            set consumed = true
        }
        set arguments_json = append(arguments_json, gs_wire_argument(kind, value, input))
        set i = i + 1
    }
    name = j_quote(entry)
    prefix = "{\"status\":\"PASS\",\"program_id\":" + j_quote(gs_id(source)) + ",\"function\":" + name + ",\"arguments\":" + j_join(arguments_json) + ",\"result\":"
    if not os_save(folder + "/wire", declaration.result + "\n" + prefix, false) or not os_save(folder + "/unit.s", assembly, false) {
        fail("FileError  Cannot prepare native function.")
    }
    return 0
}

fn gs_function_output(folder: Text, succeeded: Bool) -> Int {
    if not succeeded {
        message = gs_trim(os_read(folder + "/diagnostic"))
        code = app_status(message)
        issue = "{\"category\":\"Execution\",\"code\":" + j_quote(code) + ",\"message\":" + j_quote(message) + ",\"span\":null,\"notes\":[]}"
        return gs_deliver(gs_problem("", "", issue, true), true)
    }
    wire = os_read(folder + "/wire")
    split_at = gs_find(wire, "\n")
    prefix = slice(wire, split_at + 1, byte_count(wire))
    raw = os_read(folder + "/result")
    if not gs_ends(raw, "\n") {
        fail("InvalidOutput  Expected a complete native return value.")
    }
    value = slice(raw, 0, byte_count(raw) - 1)
    var output = value
    if slice(wire, 0, split_at) == "Text" {
        set output = j_quote(value)
    }
    return gs_deliver(GsOutput(0, prefix + output + "}"), true)
}
