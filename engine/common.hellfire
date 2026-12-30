fn gs_version() -> Text {
    return "0.6.0-unstable"
}

fn gs_id(source: Text) -> Text {
    return "sha256:" + os_sha(source)
}

fn gs_limit(limits: Limits, attempts: Int, paths: Int) -> Text {
    if os_cancelled() {
        return "cancelled"
    }
    if limits.timeout >= 0 and os_now() - limits.started >= limits.timeout {
        return "timeout"
    }
    if limits.memory_bytes >= 0 and os_peak() >= limits.memory_bytes {
        return "memory limit"
    }
    if limits.max_paths >= 0 and paths >= limits.max_paths {
        return "path limit"
    }
    if limits.max_steps >= 0 and attempts >= limits.max_steps {
        return "step limit"
    }
    return ""
}

fn gs_model_start(file: File, i: Int) -> Bool {
    token = word(file, i)
    if token == "=" or token == ":=" {
        return true
    }
    if token != "state" and token != "scenario" and token != "step" and token != "simulate" and token != "invariant" {
        return false
    }
    return word(file, i + 1) != ":" and (i == 0 or word(file, i - 1) != "fn")
}

fn gs_native(source: Text) -> Bool {
    file = syn_scan(source, true)
    var i = 0
    var braces = 0
    var extended = false
    var functions = false
    var optimization = false
    var returns_text = false
    var expression_level = 0
    var returned = false
    var text_params: List<Text> = []
    var declared: List<Text> = []
    var calls: List<Text> = []
    while i + 1 < len(file.tokens) {
        token = word(file, i)
        following = word(file, i + 1)
        if braces == 0 and gs_model_start(file, i) {
            return false
        }
        if token == "{" {
            set braces = braces + 1
        } else if token == "}" {
            set braces = braces - 1
        } else if braces == 0 {
            if token == "host" and following == "fn" {
                set extended = true
            } else if token == "optimize" and syn_is_name(following) and word(file, i + 2) == "{" {
                set optimization = true
            } else if token == "record" and syn_is_name(following) and word(file, i + 2) == "{" {
                set extended = true
            } else if token == "fn" {
                set functions = true
                set text_params = []
                set returned = false
                set expression_level = 0
                if intrinsic(following) {
                    set declared = append(declared, following)
                }
            } else if following == ":" and word(file, i + 2) == "Text" {
                set text_params = append(text_params, token)
            } else if token == "->" {
                set returns_text = following == "Text"
            }
        } else if not extended and braces > 0 {
            before = word(file, i - 1)
            if token == "if" or token == ":" or token == "[" and following == "]" {
                set extended = true
            } else if token == "return" {
                set returned = true
            } else if token == "(" or token == "[" {
                set expression_level = expression_level + 1
            } else if token == ")" or token == "]" {
                set expression_level = expression_level - 1
            } else if token == "+" and (returns_text and returned and expression_level == 0 or j_char(before, 0) == 34 or j_char(following, 0) == 34) {
                set extended = true
            } else if token == "len" and following == "(" {
                arg = word(file, i + 2)
                if j_char(arg, 0) == 34 {
                    set extended = true
                }
                var k = 0
                while k < len(text_params) {
                    if text_params[k] == arg {
                        set extended = true
                    }
                    set k = k + 1
                }
            } else if token != "len" and token != "put" and intrinsic(token) and following == "(" {
                set calls = append(calls, token)
            } else if before == "{" or before == "}" or syn_native_value(before) {
                if token == "while" and following != "=" or (token == "set" or token == "var") and syn_is_name(following) and word(file, i + 2) == "=" {
                    set extended = true
                }
            }
        }
        set i = i + 1
    }
    if extended or functions and optimization {
        return true
    }
    set i = 0
    while i < len(calls) {
        var j = 0
        while j < len(declared) and declared[j] != calls[i] {
            set j = j + 1
        }
        if j == len(declared) {
            return true
        }
        set i = i + 1
    }
    return false
}

fn gs_span_json(file: File, start: Int, after: Int) -> Text {
    if start < 0 or start >= len(file.tokens) or after <= start or after > len(file.tokens) {
        return "null"
    }
    return "{\"start\":" + text(token_start(file, start)) + ",\"end\":" + text(gs_token_end(file, after)) + "}"
}

fn gs_issue(file: File, problem: Issue) -> Text {
    if problem.code == "" {
        return "null"
    }
    var notes: List<Text> = []
    var i = 0
    while i < len(problem.notes) {
        note = problem.notes[i]
        set notes = append(notes, "{\"span\":" + gs_span_json(file, note.start, note.after) + ",\"message\":" + j_quote(note.message) + "}")
        set i = i + 1
    }
    return "{\"category\":" + j_quote(problem.category) + ",\"code\":" + j_quote(problem.code) + ",\"message\":" + j_quote(problem.message) + ",\"span\":" + gs_span_json(file, problem.start, problem.after) + ",\"notes\":" + j_join(notes) + "}"
}

fn gs_message(file: File, problem: Issue) -> Text {
    if problem.code == "" {
        return ""
    }
    var out = problem.code + "  " + problem.message
    if problem.after > problem.start and problem.start >= 0 {
        set out = diagnostic(file, problem.start, out)
    }
    var i = 0
    while i < len(problem.notes) {
        note = problem.notes[i]
        set out = out + "\n  " + note.message
        set i = i + 1
    }
    return out
}

fn gs_fault(file: File, problem: Issue) -> Text {
    return gs_message(file, problem) + "\n@hellfire " + gs_issue(file, problem)
}

fn gs_strings(items: List<Text>) -> Text {
    var parts: List<Text> = []
    var i = 0
    while i < len(items) {
        set parts = append(parts, j_quote(items[i]))
        set i = i + 1
    }
    return j_join(parts)
}

fn gs_ints(items: List<Int>) -> Text {
    var parts: List<Text> = []
    var i = 0
    while i < len(items) {
        set parts = append(parts, text(items[i]))
        set i = i + 1
    }
    return j_join(parts)
}

record GsOutput {
    status: Int,
    body: Text
}

fn gs_save(path: Text, raw: Text) -> Text {
    if path == "" {
        return "null"
    }
    if not os_save(path, raw + "\n", false) {
        fail("FileError  Cannot save " + path + ". Choose a writable location and a new filename.")
    }
    return j_quote(path)
}

fn gs_exit(status: Text) -> Int {
    if status == "PASS" or status == "FOUND" or status == "SOLVED" {
        return 0
    }
    if status == "FAIL" or status == "UNREACHABLE" {
        return 1
    }
    if status == "INCOMPLETE" {
        return 3
    }
    return 2
}

fn gs_status(problem: Issue) -> Text {
    if problem.category == "Driver" and (problem.code == "NestingLimit" or problem.code == "ResourceLimit" or problem.code == "TickLimit") {
        return "INCOMPLETE"
    }
    if problem.code == "" {
        return "PASS"
    }
    if problem.category == "Execution" or problem.category == "Contract" {
        return "FAIL"
    }
    return "INVALID"
}
