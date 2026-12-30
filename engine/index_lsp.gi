record IndexBuffer {
    uri: Text,
    version: Int,
    source: Text
}

record IndexSession {
    ready: Bool,
    shutdown: Bool,
    buffers: List<IndexBuffer>,
    status: Int
}

fn index_emit(body: Text) -> Int {
    return os_print(1, "Content-Length: " + text(byte_count(body)) + "\r\n\r\n" + body)
}

fn index_reply(id: Text, result: Text) -> Int {
    return index_emit("{\"jsonrpc\":\"2.0\",\"id\":" + id + ",\"result\":" + result + "}")
}

fn index_error(id: Text, code: Int, message: Text) -> Int {
    return index_emit("{\"jsonrpc\":\"2.0\",\"id\":" + id + ",\"error\":{\"code\":" + text(code) + ",\"message\":" + j_quote(message) + "}}")
}

fn index_publish(uri: Text, version: Text, issues: Text) -> Int {
    var params = "{\"uri\":" + j_quote(uri)
    if version != "" {
        set params = params + ",\"version\":" + version
    }
    set params = params + ",\"diagnostics\":" + issues + "}"
    return index_emit("{\"jsonrpc\":\"2.0\",\"method\":\"textDocument/publishDiagnostics\",\"params\":" + params + "}")
}

fn index_diagnostics(unit: Unit, uri: Text) -> Text {
    if len(unit.warnings) == 0 {
        return "[]"
    }
    lines = index_lines(unit.file.source)
    var diagnostics: List<Text> = []
    var i = 0
    while i < len(unit.warnings) {
        problem = gs_issue(unit.file, unit.warnings[i])
        set diagnostics = append(diagnostics, index_diagnostic(uri, lines, problem, 2))
        set i = i + 1
    }
    return j_join(diagnostics)
}

fn index_influence(source: Text, uri: Text) -> Text {
    file = syn_scan(source, true)
    parts = app_parts(file)
    program = app_validate(file, parts, analyze_file(parts.file, true)).program
    audit = inf_analyze(program, "", byte_count(source), false, inf_imports(program), false)
    lines = index_lines(source)
    var diagnostics: List<Text> = []
    var i = 0
    while i < len(audit.lints) {
        item = audit.lints[i]
        var severity = 2
        if not item.proven {
            set severity = 3
        }
        set diagnostics = append(diagnostics, index_diagnostic(uri, lines, inf_lint_json(program.file, item), severity))
        set i = i + 1
    }
    return j_join(diagnostics)
}

fn index_is_semantic(method: Text) -> Bool {
    return method == "textDocument/semanticTokens/full" or method == "textDocument/semanticTokens/range"
}

fn index_has_position(method: Text) -> Bool {
    return method == "textDocument/definition" or method == "textDocument/hover" or method == "textDocument/references"
}

fn index_is_query(method: Text) -> Bool {
    return index_is_semantic(method) or index_has_position(method) or method == "textDocument/documentSymbol" or method == "textDocument/foldingRange" or method == "textDocument/formatting"
}

fn index_valid_params(method: Text, params: Text) -> Bool {
    if index_has_position(method) {
        return index_point(j_get(params, "position")).line >= 0
    }
    if method == "textDocument/semanticTokens/range" {
        range = j_get(params, "range")
        from = index_point(j_get(range, "start"))
        to = index_point(j_get(range, "end"))
        return from.line >= 0 and to.line >= 0 and not index_less(to, from)
    }
    return true
}

fn index_mark_parsed(native: Bool) -> Int {
    header = os_current()
    if j_char(header, 0) != 123 {
        return 0
    }
    if native {
        return os_context("N" + header)
    }
    return os_context("P" + header)
}

fn index_lsp(source: Text, uri: Text, method: Text, params: Text, native: Bool) -> Text {
    if method == "initialize" {
        return index_capabilities()
    }
    if method == "textDocument/formatting" {
        return index_edits(source, native)
    }
    if method == "diagnostics" and (native or inf_is_native(source)) {
        return index_influence(source, uri)
    }
    outline = method == "textDocument/documentSymbol" or method == "textDocument/foldingRange"
    var symbols = SynIndex([], [])
    var unit = Unit(File("", [], []), [], [], [], [], ev_unprepared())
    if native {
        file = syn_scan(source, true)
        if index_is_semantic(method) {
            parsed = index_native_document(file, false)
            marked = index_mark_parsed(true)
        }
        document = index_native_document(file, not outline)
        set unit = document.unit
        if not outline and method != "diagnostics" {
            set symbols = index_native_symbols(document)
        }
    } else {
        set unit = syn_parse(source)
        if not outline {
            if index_is_semantic(method) {
                marked = index_mark_parsed(false)
            }
            set unit = syn_check(unit)
            if method != "diagnostics" {
                set symbols = syn_index(unit)
            }
        }
    }
    if method == "diagnostics" {
        return index_diagnostics(unit, uri)
    }
    if outline {
        return index_outline(unit, method == "textDocument/foldingRange")
    }
    if index_is_semantic(method) {
        return index_semantic(unit, symbols, native, params, method == "textDocument/semanticTokens/range")
    }
    return index_query(unit, symbols, uri, method, params)
}

fn index_native_diagnostic(source: Text, message: Text) -> Text {
    var i = 0
    while digit(j_char(message, i)) {
        set i = i + 1
    }
    var start = 0
    var after = 0
    if i > 0 and j_char(message, i) == 58 {
        row = j_num(slice(message, 0, i))
        first = i + 1
        set i = first
        while digit(j_char(message, i)) {
            set i = i + 1
        }
        col = j_num(slice(message, first, i))
        var line = 1
        var column = 1
        while start < byte_count(source) and (line < row or line == row and column < col) {
            c = byte_at(source, start)
            if line_break(source, start) {
                if c != 10 or j_char(source, start - 1) != 13 {
                    set line = line + 1
                }
                set column = 1
            } else {
                set column = column + 1
            }
            set start = start + syn_width(c)
        }
        if j_char(source, start) == 10 and j_char(source, start - 1) == 13 {
            set start = start + 1
        }
        set after = start
        file = syn_tokens(source, true, true)
        position = index_token(file, start)
        if position >= 0 {
            set after = index_end(file, position + 1)
        }
    } else {
        set i = 0
    }
    set i = j_ws(message, i)
    var stop = i
    while letter(j_char(message, stop)) or digit(j_char(message, stop)) {
        set stop = stop + 1
    }
    code = slice(message, i, stop)
    detail = slice(message, j_ws(message, stop), byte_count(message))
    return "{\"code\":" + j_quote(code) + ",\"message\":" + j_quote(detail) + ",\"span\":{\"start\":" + text(start) + ",\"end\":" + text(after) + "}}"
}

fn index_problem(source: Text, message: Text) -> Text {
    marker = "\n@hellfire "
    pos = gs_find(message, marker)
    if pos >= 0 {
        return slice(message, pos + byte_count(marker), byte_count(message))
    }
    return index_native_diagnostic(source, message)
}

fn index_failure(context: Text, message: Text) -> Int {
    cleared = os_context("")
    if context == "@index-json" {
        return 1
    }
    var header = context
    parsed = j_char(context, 0) == 80 or j_char(context, 0) == 78
    native = j_char(context, 0) == 78
    if parsed {
        set header = slice(context, 1, byte_count(context))
    }
    method = j_str(j_get(header, "method"))
    id = j_get(header, "id")
    source = j_str(j_get(header, "source"))
    if method == "diagnostics" {
        uri = j_str(j_get(header, "uri"))
        problem = index_problem(source, message)
        issue = index_diagnostic(uri, index_lines(source), problem, 1)
        sent = index_publish(uri, j_get(header, "version"), "[" + issue + "]")
    } else if index_is_semantic(method) {
        var unit = Unit(syn_tokens(source, true, true), [], [], [], [], ev_unprepared())
        if parsed {
            if native {
                set unit = index_native_document(unit.file, false).unit
            } else {
                set unit = syn_parse(source)
            }
        }
        partial = method == "textDocument/semanticTokens/range"
        result = index_semantic(unit, SynIndex([], []), native, j_get(header, "params"), partial)
        sent = index_reply(id, result)
    } else if method == "textDocument/definition" or method == "textDocument/hover" {
        sent = index_reply(id, "null")
    } else {
        sent = index_reply(id, "[]")
    }
    return 0
}

fn index_worker(buffer: IndexBuffer, id: Text, method: Text, params: Text) -> Int {
    if os_child() {
        var header = "{\"id\":" + id + ",\"method\":" + j_quote(method) + ",\"version\":" + text(buffer.version)
        set header = header + ",\"uri\":" + j_quote(buffer.uri) + ",\"source\":" + j_quote(buffer.source)
        if index_is_semantic(method) {
            set header = header + ",\"params\":" + params
        }
        active = os_context(header + "}")
        native = gs_native(buffer.source)
        result = index_lsp(buffer.source, buffer.uri, method, params, native)
        if method == "diagnostics" {
            sent = index_publish(buffer.uri, text(buffer.version), result)
        } else {
            sent = index_reply(id, result)
        }
        return os_done(0)
    }
    if os_child_status() != 0 and method != "diagnostics" {
        return index_error(id, -32603, "Language service request failed")
    }
    return 0
}

fn index_buffer(buffers: List<IndexBuffer>, uri: Text) -> Int {
    var i = 0
    while i < len(buffers) {
        if buffers[i].uri == uri {
            return i
        }
        set i = i + 1
    }
    return -1
}

fn index_notify(session: IndexSession, method: Text, params: Text) -> IndexSession {
    if method == "exit" {
        if session.shutdown {
            return IndexSession(false, true, [], 0)
        }
        return IndexSession(false, false, [], 1)
    }
    if not session.ready or session.shutdown {
        return session
    }
    doc = j_get(params, "textDocument")
    address = j_get(doc, "uri")
    if j_char(address, 0) != 34 {
        return session
    }
    uri = j_str(address)
    slot = index_buffer(session.buffers, uri)
    if method == "textDocument/didClose" {
        var remaining: List<IndexBuffer> = []
        var i = 0
        while i < len(session.buffers) {
            if i != slot {
                set remaining = append(remaining, session.buffers[i])
            }
            set i = i + 1
        }
        cleared = index_publish(uri, "", "[]")
        return IndexSession(true, false, remaining, -1)
    }
    revision = j_get(doc, "version")
    if not j_int(revision) {
        return session
    }
    version = j_num(revision)
    var raw = ""
    if method == "textDocument/didOpen" {
        set raw = j_get(doc, "text")
    } else if method == "textDocument/didChange" {
        if slot < 0 or version <= session.buffers[slot].version {
            return session
        }
        changes = j_array(j_get(params, "contentChanges"))
        if len(changes) == 0 {
            return session
        }
        last = changes[len(changes) - 1]
        range = j_get(last, "range")
        if range != "" and range != "null" {
            return session
        }
        set raw = j_get(last, "text")
    }
    if j_char(raw, 0) != 34 {
        return session
    }
    buffer = IndexBuffer(uri, version, j_str(raw))
    checked = index_worker(buffer, "null", "diagnostics", "{}")
    if slot < 0 {
        return IndexSession(true, false, append(session.buffers, buffer), -1)
    }
    return IndexSession(true, false, put(session.buffers, slot, buffer), -1)
}

fn index_request(session: IndexSession, id: Text, method: Text, params: Text) -> IndexSession {
    if session.shutdown {
        sent = index_error(id, -32600, "Server has shut down")
    } else if method == "initialize" {
        if session.ready {
            sent = index_error(id, -32600, "Server already initialized")
        } else {
            sent = index_reply(id, index_capabilities())
            return IndexSession(true, false, [], -1)
        }
    } else if not session.ready {
        sent = index_error(id, -32002, "Server is not initialized")
    } else if method == "shutdown" {
        sent = index_reply(id, "null")
        return IndexSession(true, true, [], -1)
    } else if not index_is_query(method) {
        sent = index_error(id, -32601, "Method not found")
    } else {
        raw = j_get(j_get(params, "textDocument"), "uri")
        slot = index_buffer(session.buffers, j_str(raw))
        if j_char(raw, 0) != 34 or not index_valid_params(method, params) {
            sent = index_error(id, -32602, "Invalid parameters")
        } else if slot < 0 {
            sent = index_error(id, -32602, "Document is not open")
        } else {
            sent = index_worker(session.buffers[slot], id, method, params)
        }
    }
    return session
}

fn index_accept(session: IndexSession, body: Text) -> IndexSession {
    if os_child() {
        active = os_context("@index-json")
        parsed = j_parse(body)
        status = os_done(0)
    }
    if os_child_status() != 0 {
        sent = index_error("null", -32700, "Invalid JSON")
        return session
    }
    message = j_parse(body)
    method = j_str(j_get(message, "method"))
    id = j_get(message, "id")
    params = j_get(message, "params")
    if j_str(j_get(message, "jsonrpc")) != "2.0" or method == "" or id != "" and id != "null" and j_char(id, 0) != 34 and not j_int(id) {
        sent = index_error("null", -32600, "Invalid JSON-RPC request")
        return session
    }
    if id == "" {
        return index_notify(session, method, params)
    }
    return index_request(session, id, method, params)
}

fn index_content_length(header: Text, start: Int, after: Int) -> Bool {
    field = "content-length"
    if after - start != byte_count(field) {
        return false
    }
    var i = start
    while i < after {
        var c = byte_at(header, i)
        if c >= 65 and c <= 90 {
            set c = c + 32
        }
        if c != byte_at(field, i - start) {
            return false
        }
        set i = i + 1
    }
    return true
}

fn index_read_size() -> Int {
    var size = -1
    var budget = 8192
    var more = true
    while more {
        line = os_line()
        n = byte_count(line)
        if n == 0 and budget == 8192 {
            return -1
        }
        if n == 0 or n > budget or byte_at(line, n - 1) != 10 {
            fail("InvalidData  Invalid LSP header")
        }
        set budget = budget - n
        first = j_ws(line, 0)
        if first == n {
            set more = false
        } else {
            var sep = first
            while sep < n and byte_at(line, sep) != 58 {
                set sep = sep + 1
            }
            if sep == n {
                fail("InvalidData  Expected an LSP header field")
            }
            var end = sep
            while end > first and (byte_at(line, end - 1) == 32 or byte_at(line, end - 1) == 9) {
                set end = end - 1
            }
            if index_content_length(line, first, end) {
                if size >= 0 {
                    fail("InvalidData  Duplicate Content-Length")
                }
                start = j_ws(line, sep + 1)
                var i = start
                set size = 0
                while i < n and digit(byte_at(line, i)) {
                    set size = size * 10 + byte_at(line, i) - 48
                    if size > 67108864 {
                        fail("InvalidData  LSP message exceeds 64 MiB")
                    }
                    set i = i + 1
                }
                if i == start or j_ws(line, i) != n {
                    fail("InvalidData  Expected a decimal Content-Length")
                }
            }
        }
    }
    if size < 0 {
        fail("InvalidData  Missing Content-Length")
    }
    return size
}

fn index_server() -> Int {
    var session = IndexSession(false, false, [], -1)
    while session.status < 0 {
        size = index_read_size()
        if size < 0 {
            return 0
        }
        body = os_packet(size)
        if byte_count(body) != size {
            fail("UnexpectedEof  Truncated LSP message")
        }
        set session = index_accept(session, body)
    }
    return session.status
}
