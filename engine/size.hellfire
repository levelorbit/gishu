record SizeSymbol {
    name: Text,
    category: Text,
    bytes: Int
}

record SizeMap {
    code: Int,
    functions: Int,
    runtime: Int,
    constants: Int,
    literals: Int,
    sections: List<SizeSymbol>,
    symbols: List<SizeSymbol>
}

fn size_column(line: Text, pos: Int) -> Int {
    var i = pos
    while j_char(line, i) == 9 or j_char(line, i) == 32 {
        set i = i + 1
    }
    return i
}

fn size_end(line: Text, pos: Int) -> Int {
    var i = pos
    while j_char(line, i) > 32 {
        set i = i + 1
    }
    return i
}

fn size_hex(line: Text, start: Int, end: Int) -> Int {
    if end <= start + 2 or not native_prefix_at(line, start, "0x") {
        fail("InvalidLinkMap  Expected a hexadecimal field.")
    }
    var n = 0
    var i = start + 2
    while i < end {
        c = byte_at(line, i)
        if digit(c) {
            set n = n * 16 + (c - 48)
        } else if c >= 65 and c <= 70 {
            set n = n * 16 + (c - 55)
        } else if c >= 97 and c <= 102 {
            set n = n * 16 + (c - 87)
        } else {
            fail("InvalidLinkMap  Invalid address or byte count.")
        }
        set i = i + 1
    }
    return n
}

fn size_map(data: Text) -> SizeMap {
    if gs_starts(data, "Address  Size") {
        return size_windows(data)
    }
    rows = gs_split(data, 10)
    var sections: List<SizeSymbol> = []
    var symbols: List<SizeSymbol> = []
    var section = ""
    var start = 0
    var width = 0
    var functions = 0
    var runtime = 0
    var constants = 0
    var literals = 0
    var i = 0
    while i < len(rows) {
        line = rows[i]
        if gs_starts(line, "# Sections:") {
            set section = "sections"
        } else if gs_starts(line, "# Symbols:") {
            set section = "symbols"
        } else if gs_starts(line, "# Dead Stripped") {
            set section = ""
        } else if section != "" and gs_starts(line, "0x") {
            end = size_end(line, 0)
            address = size_hex(line, 0, end)
            first = size_column(line, end)
            after = size_end(line, first)
            n = size_hex(line, first, after)
            if section == "sections" {
                segment = size_column(line, after)
                last = size_end(line, segment)
                name = slice(line, size_column(line, last), byte_count(line))
                group = slice(line, segment, last)
                set sections = append(sections, SizeSymbol(name, group, n))
                if group == "__TEXT" and name == "__text" {
                    set start = address
                    set width = n
                } else if name == "__const" or name == "__cstring" {
                    set constants = constants + n
                }
            } else if n > 0 {
                close = native_character(line, after, 93)
                if close == byte_count(line) {
                    fail("InvalidLinkMap  Expected an object index.")
                }
                name = slice(line, size_column(line, close + 1), byte_count(line))
                if address >= start and address < start + width {
                    var category = "runtime"
                    if gs_starts(name, "_g_") or gs_starts(name, "_go_") or gs_starts(name, "_gb_") or name == "_main" {
                        set category = "function"
                        set functions = functions + n
                    } else {
                        set runtime = runtime + n
                    }
                    set symbols = append(symbols, SizeSymbol(name, category, n))
                } else if gs_starts(name, "literal_") {
                    set literals = literals + n
                    set symbols = append(symbols, SizeSymbol(name, "literal", n))
                }
            }
        }
        set i = i + 1
    }
    if width == 0 or functions + runtime > width or literals > constants {
        fail("InvalidLinkMap  The linked sections and symbols do not agree.")
    }
    return SizeMap(width, functions, runtime, constants, literals, sections, symbols)
}

fn size_windows(data: Text) -> SizeMap {
    rows = gs_split(data, 10)
    var sections: List<SizeSymbol> = []
    var symbols: List<SizeSymbol> = []
    var width = 0
    var functions = 0
    var runtime = 0
    var constants = 0
    var literals = 0
    var section = ""
    var pending = 0
    var i = 1
    while i < len(rows) {
        row = rows[i]
        if byte_count(row) >= 25 {
            column = size_column(row, 23)
            if column == 24 or column == 32 {
                bytes = size_hex("0x" + slice(row, 9, 17), 0, 10)
                set pending = 0
                if column == 24 {
                    set section = slice(row, column, size_end(row, column))
                    set sections = append(sections, SizeSymbol(section, "PE", bytes))
                    if section == ".text" {
                        set width = bytes
                    }
                    if section == ".rdata" {
                        set constants = bytes
                    }
                } else {
                    set pending = bytes
                }
            } else if column == 40 and pending > 0 and column < byte_count(row) {
                name = slice(row, column, byte_count(row))
                if section == ".text" {
                    var category = "runtime"
                    if gs_starts(name, "g_") or gs_starts(name, "go_") or name == "main" {
                        set category = "function"
                        set functions = functions + pending
                    } else {
                        set runtime = runtime + pending
                    }
                    set symbols = append(symbols, SizeSymbol(name, category, pending))
                } else if section == ".rdata" and byte_count(name) > 1 and byte_at(name, 0) == 115 and digit(byte_at(name, 1)) and j_int(slice(name, 1, byte_count(name))) {
                    set literals = literals + pending
                    set symbols = append(symbols, SizeSymbol(name, "literal", pending))
                }
                set pending = 0
            }
        }
        set i = i + 1
    }
    if width == 0 or functions == 0 or functions + runtime > width or literals > constants {
        fail("InvalidLinkMap  The Windows sections and symbols do not agree.")
    }
    return SizeMap(width, functions, runtime, constants, literals, sections, symbols)
}

record SizeOrigins {
    labels: List<Text>,
    totals: List<Int>,
    sources: List<Text>,
    resources: Int
}

fn size_origins(raw: List<Text>, linked: SizeMap) -> SizeOrigins {
    labels = ["application", "standard_library", "shared", "generated", "simulation", "runtime", "platform", "unattributed"]
    var totals = check_fill(len(labels), 0)
    var names: List<Text> = []
    var codes: List<Int> = []
    var sources: List<Text> = []
    var resources = 0
    var i = 0
    while i < len(linked.sections) {
        part = linked.sections[i]
        if part.name == ".rsrc" {
            set resources = resources + part.bytes
        }
        set i = i + 1
    }
    package = len(raw) > 10 and raw[11] == "package"
    var path = 13
    while not package and path < len(raw) {
        var group = 2
        if path == 13 {
            set group = 0
        } else if raw[path] == raw[14] {
            set group = 1
        }
        file = syn_scan(os_read(raw[path]), true)
        set i = 0
        while i + 1 < len(file.tokens) {
            if word(file, i) == "fn" {
                set names = append(names, word(file, i + 1))
                set codes = append(codes, group)
            }
            set i = i + 1
        }
        set path = path + 1
        if path == 14 {
            set path = path + 1
        }
    }
    var slots = check_fill(len(names) * 2 + 1, -1)
    set i = 0
    while i < len(names) {
        set slots = put(slots, inf_probe(names, slots, names[i]), i)
        set i = i + 1
    }
    windows = linked.sections[0].category == "PE"
    var covered = 0
    set i = 0
    while i < len(linked.symbols) {
        item = linked.symbols[i]
        if item.category == "literal" {
            set sources = append(sources, "literal")
        } else {
            var code = 5
            name = item.name
            if item.category == "function" {
                set code = 0
                if name == "main" or name == "_main" {
                    set code = 3
                } else if package {
                    set code = 4
                } else if len(raw) > 10 {
                    var prefix = 2
                    if not windows {
                        set prefix = 3
                    }
                    if gs_starts(name, "_go_") or gs_starts(name, "_gb_") or gs_starts(name, "go_") {
                        set prefix = prefix + 1
                    }
                    last = native_character(name, prefix, 46)
                    symbol = slice(name, prefix, last)
                    id = slots[inf_probe(names, slots, symbol)]
                    set code = 3
                    if id >= 0 {
                        set code = codes[id]
                    }
                }
            } else if windows and not gs_starts(name, "gi_") or gs_starts(name, "host_") or gs_starts(name, "_gi_print_") or gs_starts(name, "_gi_arg_") or name == "_gi_write" {
                set code = 6
            }
            set sources = append(sources, labels[code])
            set totals = put(totals, code, totals[code] + item.bytes)
            set covered = covered + item.bytes
        }
        set i = i + 1
    }
    set totals = put(totals, 7, linked.code - covered)
    return SizeOrigins(labels, totals, sources, resources)
}

fn size_breakdown(info: SizeOrigins, old: Text, json: Bool) -> Text {
    var values: List<Text> = []
    var i = 0
    while i < len(info.labels) {
        label = info.labels[i]
        var n = info.totals[i]
        if old != "" {
            set n = n - j_num(j_get(old, label))
        }
        if json {
            set values = append(values, j_quote(label) + ":" + text(n))
        } else if n != 0 {
            set values = append(values, label + " " + text(n))
        }
        set i = i + 1
    }
    if json {
        return "{" + text_join(values, ",") + "}"
    }
    return text_join(values, "    ")
}

fn size_symbols(items: List<SizeSymbol>, origins: List<Text>) -> Text {
    var out: List<Text> = []
    var i = 0
    while i < len(items) {
        item = items[i]
        var source = ""
        if len(origins) > 0 {
            set source = ",\"origin\":" + j_quote(origins[i])
        }
        set out = append(out, "{\"name\":" + j_quote(item.name) + ",\"category\":" + j_quote(item.category) + source + ",\"bytes\":" + text(item.bytes) + "}")
        set i = i + 1
    }
    return "[" + text_join(out, ",") + "]"
}

fn size_top(items: List<SizeSymbol>) -> Text {
    var shown: List<Int> = []
    var out = ""
    var more = true
    while more and len(shown) < 10 {
        var best = -1
        var i = 0
        while i < len(items) {
            if best < 0 or items[i].bytes > items[best].bytes {
                var j = 0
                while j < len(shown) and shown[j] != i {
                    set j = j + 1
                }
                if j == len(shown) {
                    set best = i
                }
            }
            set i = i + 1
        }
        if best < 0 {
            set more = false
        } else {
            item = items[best]
            set out = out + "\n  " + text(item.bytes) + "  " + item.category + "  " + item.name
            set shown = append(shown, best)
        }
    }
    return out
}

fn size_limit(value: Text) -> Int {
    if not j_int(value) {
        fail("InvalidLimit  Expected an integer byte count.")
    }
    return j_num(value)
}

fn size_report(raw: List<Text>) -> GsOutput {
    linked = size_map(os_read(raw[1]))
    origins = size_origins(raw, linked)
    bytes = size_limit(raw[2])
    total = size_limit(raw[3])
    code = size_limit(raw[4])
    growth = size_limit(raw[5])
    json = raw[7] == "yes"
    other = bytes - linked.code - linked.constants
    if other < 0 {
        fail("InvalidLinkMap  Sections exceed the executable size.")
    }
    var violations: List<Text> = []
    if total >= 0 and bytes > total {
        set violations = append(violations, "Executable exceeds " + text(total) + " bytes by " + text(bytes - total))
    }
    if code >= 0 and linked.code > code {
        set violations = append(violations, "Machine code exceeds " + text(code) + " bytes by " + text(linked.code - code))
    }
    var compare = ""
    if raw[6] != "" {
        old = j_parse(os_read(raw[6]))
        distribution = j_get(old, "code_breakdown")
        delta = bytes - j_num(j_get(old, "file_bytes"))
        instructions = linked.code - j_num(j_get(old, "code_bytes"))
        if growth >= 0 and delta > growth {
            set violations = append(violations, "Executable growth exceeds " + text(growth) + " bytes by " + text(delta - growth))
        }
        if json {
            set compare = ",\"against\":" + j_quote(raw[9]) + ",\"delta_bytes\":" + text(delta) + ",\"delta_code_bytes\":" + text(instructions)
            if distribution != "" {
                set compare = compare + ",\"delta_code_breakdown\":" + size_breakdown(origins, distribution, true)
            }
        } else {
            set compare = "\nChange from " + raw[9] + "    File " + text(delta) + " bytes    Code " + text(instructions) + " bytes"
            if distribution != "" {
                differences = size_breakdown(origins, distribution, false)
                if differences != "" {
                    set compare = compare + "\n  " + differences
                }
            }
        }
    }
    var status = "PASS"
    var result = 0
    if len(violations) > 0 {
        set status = "FAIL"
        set result = 1
    }
    if json {
        header = "{\"status\":" + j_quote(status) + ",\"file\":" + j_quote(raw[8]) + ",\"file_bytes\":" + text(bytes) + ",\"code_bytes\":" + text(linked.code)
        detail = ",\"function_code_bytes\":" + text(linked.functions) + ",\"runtime_code_bytes\":" + text(linked.runtime) + ",\"constant_bytes\":" + text(linked.constants) + ",\"literal_bytes\":" + text(linked.literals) + ",\"other_bytes\":" + text(other)
        var build = ""
        if len(raw) >= 15 {
            set build = ",\"target\":" + j_quote(raw[10]) + ",\"variant\":" + gs_optional(raw[12])
        }
        groups = ",\"code_breakdown\":" + size_breakdown(origins, "", true) + ",\"resource_bytes\":" + text(origins.resources)
        body = ",\"sections\":" + size_symbols(linked.sections, []) + ",\"symbols\":" + size_symbols(linked.symbols, origins.sources)
        return GsOutput(result, header + build + detail + groups + compare + body + ",\"violations\":" + gs_strings(violations) + "}")
    }
    summary = status + "  " + raw[8] + "    " + text(bytes) + " bytes" + compare
    machine = "\nCode " + text(linked.code) + "    " + size_breakdown(origins, "", false)
    data = "\nRead-only data " + text(linked.constants) + "    Literals and tables " + text(linked.literals) + "    Other file bytes " + text(other) + "    Resources " + text(origins.resources)
    var out = summary + machine + data + "\nLargest linked symbols" + size_top(linked.symbols)
    if result != 0 {
        set out = out + "\nSizeLimit  " + text_join(violations, "\nSizeLimit  ")
    }
    return GsOutput(result, out)
}
