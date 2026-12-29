record IndexWide {
    start: Int,
    after: Int,
    excess: Int
}

record IndexLines {
    source: Text,
    offsets: List<Int>,
    wide: List<IndexWide>,
    utf16: Bool
}

record IndexPosition {
    line: Int,
    column: Int
}

fn index_lines(source: Text) -> IndexLines {
    return index_read_lines(source, true)
}

fn index_read_lines(source: Text, utf16: Bool) -> IndexLines {
    var offsets = [0]
    var wide: List<IndexWide> = []
    var excess = 0
    var start = -1
    var after = 0
    var i = 0
    while i < byte_count(source) {
        c = byte_at(source, i)
        width = syn_width(c)
        if c >= 128 {
            if start >= 0 and i - start >= 128 {
                set wide = append(wide, IndexWide(start, after, excess))
                set start = -1
            }
            if start < 0 {
                set start = i
            }
            set after = i + width
            set excess = excess + width - 1
            if utf16 and width == 4 {
                set excess = excess - 1
            }
        }
        if c == 10 or c == 13 and j_char(source, i + 1) != 10 or not utf16 and c >= 128 and line_break(source, i) {
            set offsets = append(offsets, i + width)
        }
        set i = i + width
    }
    if start >= 0 {
        set wide = append(wide, IndexWide(start, after, excess))
    }
    return IndexLines(source, offsets, wide, utf16)
}

fn index_line(lines: IndexLines, offset: Int) -> Int {
    var lo = 0
    var hi = len(lines.offsets)
    while lo + 1 < hi {
        middle = (lo + hi) / 2
        if lines.offsets[middle] <= offset {
            set lo = middle
        } else {
            set hi = middle
        }
    }
    return lo
}

fn index_units(source: Text, start: Int, after: Int) -> Int {
    var width = 0
    var i = start
    while i < after {
        c = byte_at(source, i)
        if c >= 240 {
            set width = width + 1
        }
        set width = width + 1
        set i = i + syn_width(c)
    }
    return width
}

fn index_excess(lines: IndexLines, offset: Int) -> Int {
    var lo = 0
    var hi = len(lines.wide)
    while lo < hi {
        mid = (lo + hi) / 2
        if lines.wide[mid].start < offset {
            set lo = mid + 1
        } else {
            set hi = mid
        }
    }
    if lo == 0 {
        return 0
    }
    block_info = lines.wide[lo - 1]
    if offset >= block_info.after {
        return block_info.excess
    }
    var units = 0
    if lines.utf16 {
        set units = index_units(lines.source, offset, block_info.after)
    } else {
        set units = len(slice(lines.source, offset, block_info.after))
    }
    return block_info.excess - (block_info.after - offset - units)
}

fn index_column(lines: IndexLines, row: Int, offset: Int) -> Int {
    start = lines.offsets[row]
    if len(lines.wide) == 0 {
        return offset - start
    }
    return offset - start - index_excess(lines, offset) + index_excess(lines, start)
}

fn index_position(lines: IndexLines, offset: Int) -> Text {
    row = index_line(lines, offset)
    column = index_column(lines, row, offset)
    return "{\"line\":" + text(row) + ",\"character\":" + text(column) + "}"
}

fn index_range(lines: IndexLines, start: Int, after: Int) -> Text {
    return "{\"start\":" + index_position(lines, start) + ",\"end\":" + index_position(lines, after) + "}"
}

fn index_end(file: File, after: Int) -> Int {
    if after <= 0 or after >= len(file.tokens) {
        return byte_count(file.source)
    }
    last = file.tokens[after - 1]
    return last.offset + byte_count(last.spelling)
}

fn index_token_range(lines: IndexLines, file: File, start: Int, after: Int) -> Text {
    return index_range(lines, file.tokens[start].offset, index_end(file, after))
}

fn index_json_range(lines: IndexLines, span: Text) -> Text {
    return index_range(lines, j_num(j_get(span, "start")), j_num(j_get(span, "end")))
}

fn index_point(value: Text) -> IndexPosition {
    row = j_get(value, "line")
    col = j_get(value, "character")
    if not j_int(row) or not j_int(col) or j_num(row) < 0 or j_num(col) < 0 {
        return IndexPosition(-1, -1)
    }
    return IndexPosition(j_num(row), j_num(col))
}

fn index_less(a: IndexPosition, b: IndexPosition) -> Bool {
    return a.line < b.line or a.line == b.line and a.column < b.column
}

fn index_offset(lines: IndexLines, point: IndexPosition) -> Int {
    if point.line < 0 or point.line >= len(lines.offsets) {
        return -1
    }
    var cursor = lines.offsets[point.line]
    var remaining = point.column
    while remaining > 0 and cursor < byte_count(lines.source) {
        c = byte_at(lines.source, cursor)
        if c == 10 or c == 13 {
            return -1
        }
        if c >= 240 {
            set remaining = remaining - 1
        }
        set remaining = remaining - 1
        set cursor = cursor + syn_width(c)
    }
    if remaining != 0 {
        return -1
    }
    return cursor
}

fn index_token(file: File, offset: Int) -> Int {
    if offset < 0 or offset >= byte_count(file.source) {
        return -1
    }
    var lo = 0
    var hi = len(file.tokens)
    while lo + 1 < hi {
        middle = (lo + hi) / 2
        if file.tokens[middle].offset <= offset {
            set lo = middle
        } else {
            set hi = middle
        }
    }
    if offset < file.tokens[lo].offset or offset >= index_end(file, lo + 1) {
        return -1
    }
    return lo
}

fn index_location(uri: Text, lines: IndexLines, file: File, i: Int) -> Text {
    return "{\"uri\":" + j_quote(uri) + ",\"range\":" + index_token_range(lines, file, i, i + 1) + "}"
}

fn index_diagnostic(uri: Text, lines: IndexLines, problem: Text, severity: Int) -> Text {
    span = index_json_range(lines, j_get(problem, "span"))
    var out = "{\"source\":\"hellfire\",\"severity\":" + text(severity) + ",\"range\":" + span + ",\"code\":" + j_get(problem, "code") + ",\"message\":" + j_get(problem, "message")
    notes = j_array(j_get(problem, "notes"))
    var related: List<Text> = []
    var i = 0
    while i < len(notes) {
        where = j_get(notes[i], "span")
        if where != "null" and where != "" {
            range = index_json_range(lines, where)
            site = "{\"uri\":" + j_quote(uri) + ",\"range\":" + range + "}"
            set related = append(related, "{\"location\":" + site + ",\"message\":" + j_get(notes[i], "message") + "}")
        }
        set i = i + 1
    }
    if len(related) > 0 {
        set out = out + ",\"relatedInformation\":" + j_join(related)
    }
    return out + "}"
}
