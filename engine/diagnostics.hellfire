fn gs_filename(file: Text, source: Text) -> Int {
    return os_context("@cli:" + text(byte_count(file)) + "|" + file + source)
}

fn gs_source_part(file: Text, start: Int, end: Int) -> Text {
    return "[" + j_quote(file) + "," + text(start) + "," + text(end) + "]"
}

fn gs_source_context(names: Text, source: Text) -> Int {
    return os_context("@cli:+" + text(byte_count(names)) + "|" + names + source)
}

fn gs_context_parts(header: Text) -> List<Text> {
    if not gs_starts(header, "@cli:+") {
        return []
    }
    sep = gs_find(header, "|")
    return j_array(slice(header, sep + 1, sep + 1 + j_num(slice(header, 6, sep))))
}

fn gs_source_parts(file: Text, source: Text) -> List<Text> {
    parts = gs_context_parts(os_current())
    if len(parts) == 0 or file != j_str(j_array(parts[0])[0]) or byte_count(source) != j_num(j_array(parts[len(parts) - 1])[2]) {
        return []
    }
    return parts
}

fn gs_context_file(header: Text) -> Text {
    parts = gs_context_parts(header)
    if len(parts) > 0 {
        return j_str(j_array(parts[0])[0])
    }
    sep = gs_find(header, "|")
    if sep < 5 {
        return ""
    }
    return slice(header, sep + 1, sep + 1 + j_num(slice(header, 5, sep)))
}

fn gs_context_source(header: Text) -> Text {
    sep = gs_find(header, "|")
    if sep < 5 {
        return ""
    }
    var start = 5
    if gs_starts(header, "@cli:+") {
        set start = 6
    }
    return slice(header, sep + 1 + j_num(slice(header, start, sep)), byte_count(header))
}

record GsSourceSite {
    file: Text,
    source: Text,
    offset: Int
}

fn gs_source_site(file: Text, source: Text, offset: Int) -> GsSourceSite {
    parts = gs_source_parts(file, source)
    var i = 0
    while i < len(parts) {
        unit = j_array(parts[i])
        start = j_num(unit[1])
        end = j_num(unit[2])
        if offset >= start and offset <= end {
            return GsSourceSite(j_str(unit[0]), slice(source, start, end), offset - start)
        }
        set i = i + 1
    }
    return GsSourceSite(file, source, offset)
}

fn gs_location(file: Text, source: Text, offset: Int) -> Text {
    if offset < 0 or offset > byte_count(source) {
        return "in-memory scenario"
    }
    site = gs_source_site(file, source, offset)
    return site.file + ":" + gs_trim(location(site.source, site.offset))
}

fn gs_excerpt(source: Text, offset: Int, limit: Int) -> Text {
    if offset < 0 or offset > byte_count(source) {
        return ""
    }
    var start = 0
    var i = 0
    var left = 0
    var line = 1
    while i < offset {
        c = byte_at(source, i)
        if line_break(source, i) {
            if c != 10 or i == 0 or byte_at(source, i - 1) != 13 {
                set line = line + 1
            }
            set start = i + space_width(source, i)
            set left = 0
        } else if c < 128 or c >= 192 {
            set left = left + 1
        }
        set i = i + 1
    }
    var marker = ""
    if left > 72 {
        set marker = "…"
    }
    while left > 72 {
        set start = start + 1
        if start == offset or byte_at(source, start) < 128 or byte_at(source, start) >= 192 {
            set left = left - 1
        }
    }
    var prefix = ""
    if marker != "" {
        set prefix = " "
    }
    set i = start
    while i < offset {
        c = byte_at(source, i)
        if c == 9 {
            set prefix = prefix + "\t"
        } else if c < 128 or c >= 192 {
            set prefix = prefix + " "
        }
        set i = i + 1
    }
    var right = 0
    var width = 0
    var tail = ""
    while i < byte_count(source) and not line_break(source, i) and right <= 115 {
        c = byte_at(source, i)
        if c < 128 or c >= 192 {
            if right == 115 {
                set tail = "…"
            }
            if i < limit and width < 80 {
                set width = width + 1
            }
            set right = right + 1
        }
        if right <= 115 {
            set i = i + 1
        }
    }
    var carets = "^"
    while len(carets) < width {
        set carets = carets + "^"
    }
    var pad = ""
    while len(pad) < len(text(line)) {
        set pad = pad + " "
    }
    return "\n  " + text(line) + " | " + marker + slice(source, start, i) + tail + "\n  " + pad + " | " + prefix + carets
}

fn gs_explain(file: Text, source: Text, problem: Text) -> Text {
    var out = j_str(j_get(problem, "code")) + "  " + j_str(j_get(problem, "message"))
    span = j_get(problem, "span")
    if span != "" and span != "null" {
        offset = j_num(j_get(span, "start"))
        origin = gs_source_site(file, source, offset)
        set out = out + "\n  --> " + gs_location(file, source, offset) + gs_excerpt(origin.source, origin.offset, origin.offset + j_num(j_get(span, "end")) - offset)
    }
    notes = j_array(j_get(problem, "notes"))
    var i = 0
    while i < len(notes) {
        site = j_get(notes[i], "span")
        set out = out + "\n  " + j_str(j_get(notes[i], "message"))
        if site != "" and site != "null" {
            set out = out + "  " + gs_location(file, source, j_num(j_get(site, "start")))
        }
        set i = i + 1
    }
    return out
}

fn gs_unit_problem(unit: Unit, issue: Issue, json: Bool) -> GsOutput {
    return gs_problem(gs_context_file(os_current()), unit.file.source, gs_issue(unit.file, issue), json)
}

fn gs_problem(file: Text, source: Text, raw: Text, json: Bool) -> GsOutput {
    category = j_str(j_get(raw, "category"))
    code = j_str(j_get(raw, "code"))
    status = gs_status(Issue(category, code, "", 0, 0, []))
    if json {
        span = j_get(raw, "span")
        var label = "null"
        if span != "" and span != "null" {
            set label = j_quote(gs_location(file, source, j_num(j_get(span, "start"))))
        }
        return GsOutput(gs_exit(status), "{\"status\":" + j_quote(status) + ",\"diagnostic\":" + raw + ",\"location\":" + label + "}")
    }
    var out = status + "  " + gs_explain(file, source, raw)
    if gs_find(raw, "before tick 0") >= 0 {
        set out = out + "\nInitialization failed. No world was published."
    }
    return GsOutput(gs_exit(status), out)
}

fn gs_deliver(output: GsOutput, json: Bool) -> Int {
    var stream = 1
    if not json and output.status == 2 {
        set stream = 2
    }
    if gs_ends(output.body, "\n") {
        sent = os_print(stream, output.body)
    } else {
        sent = os_print(stream, output.body + "\n")
    }
    return output.status
}

fn gs_fallback_error(message: Text, args: List<Text>) -> Text {
    var code = "DriverError"
    var description = message
    var category = "Driver"
    sep = gs_find(message, "  ")
    if sep > 0 {
        set code = slice(message, 0, sep)
        set description = slice(message, sep + 2, byte_count(message))
        if digit(j_char(code, 0)) and gs_find(code, ":") >= 0 {
            detail = index_native_diagnostic(gs_context_source(os_current()), message)
            return gs_extend(detail, "\"category\":\"Static\",\"notes\":[]")
        }
        if code == "FileError" and description == "stream did not contain valid UTF-8" {
            path = gs_context_file(os_current())
            if path != "" {
                set description = path + "  " + description
            }
        }
    }
    if code == "InvalidJson" {
        if gs_has(args, "replay") or gs_has(args, "shrink") or gs_has(args, "trace") {
            set code = "InvalidTrace"
        } else if gs_has(args, "--models") {
            set code = "InvalidModel"
        } else if gs_has(args, "call") or gs_has(args, "probe") {
            set code = "InvalidArgument"
        } else {
            set code = "InvalidCall"
        }
    }
    return "{\"category\":" + j_quote(category) + ",\"code\":" + j_quote(code) + ",\"message\":" + j_quote(description) + ",\"span\":null,\"notes\":[]}"
}

fn gs_error(message: Text) -> Int {
    header = os_current()
    if header != "" and not gs_starts(header, "@cli:") {
        return index_failure(header, message)
    }
    args = os_args()
    json = gs_has(args, "--json")
    marker = "\n@hellfire "
    pos = gs_find(message, marker)
    var problem = ""
    if pos >= 0 {
        set problem = slice(message, pos + byte_count(marker), byte_count(message))
    } else {
        set problem = gs_fallback_error(message, args)
    }
    return gs_deliver(gs_problem(gs_context_file(header), gs_context_source(header), problem, json), json)
}
