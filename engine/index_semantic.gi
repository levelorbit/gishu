record IndexStyle {
    class: Int,
    flags: Int
}

fn index_capabilities() -> Text {
    types = "[\"namespace\",\"type\",\"parameter\",\"variable\",\"property\",\"event\",\"function\",\"method\",\"keyword\",\"string\",\"number\",\"operator\"]"
    modifiers = "[\"declaration\",\"readonly\",\"modification\",\"defaultLibrary\"]"
    legend = "{\"tokenTypes\":" + types + ",\"tokenModifiers\":" + modifiers + "}"
    features = "\"positionEncoding\":\"utf-16\",\"textDocumentSync\":{\"openClose\":true,\"change\":1},\"definitionProvider\":true,\"referencesProvider\":true,\"hoverProvider\":true,\"documentSymbolProvider\":true,\"foldingRangeProvider\":true,\"documentFormattingProvider\":true"
    tokens = "\"semanticTokensProvider\":{\"legend\":" + legend + ",\"range\":true,\"full\":true}"
    return "{\"serverInfo\":{\"name\":\"hellfire\",\"version\":\"" + gs_version() + "\"},\"capabilities\":{" + features + "," + tokens + "}}"
}

fn index_decl_style(tag: Text) -> IndexStyle {
    if tag == "plan" {
        return IndexStyle(0, 0)
    }
    if tag == "record" or tag == "type" {
        return IndexStyle(1, 0)
    }
    if tag == "parameter" or tag == "choice" {
        return IndexStyle(2, 2)
    }
    if tag == "state" or tag == "var" {
        return IndexStyle(3, 0)
    }
    if tag == "link" or tag == "invariant" or tag == "field" {
        return IndexStyle(4, 2)
    }
    if tag == "scenario" {
        return IndexStyle(5, 0)
    }
    if tag == "fn" {
        return IndexStyle(6, 0)
    }
    if tag == "step" {
        return IndexStyle(7, 0)
    }
    return IndexStyle(3, 2)
}

fn index_lexical(s: Text, native: Bool) -> IndexStyle {
    c = byte_at(s, 0)
    if c == 34 {
        return IndexStyle(9, 0)
    }
    if digit(c) {
        return IndexStyle(10, 0)
    }
    if s == "(" or s == ")" or s == "{" or s == "}" or s == "[" or s == "]" or s == "," or s == ":" {
        return IndexStyle(-1, 0)
    }
    if not letter(c) or s == "and" or s == "or" or s == "not" {
        return IndexStyle(11, 0)
    }
    if s == "Int" or s == "Bool" or s == "Text" or s == "List" {
        return IndexStyle(1, 8)
    }
    if s == "len" or s == "put" or native and intrinsic(s) {
        return IndexStyle(6, 8)
    }
    if s == "true" or s == "false" {
        return IndexStyle(8, 8)
    }
    if syn_reserved(s) or native and reserved(s) {
        return IndexStyle(8, 0)
    }
    return IndexStyle(3, 0)
}

fn index_styles(unit: Unit, symbols: SynIndex, native: Bool) -> List<IndexStyle> {
    file = unit.file
    var styles: List<IndexStyle> = []
    var i = 0
    while i + 1 < len(file.tokens) {
        set styles = append(styles, index_lexical(word(file, i), native))
        set i = i + 1
    }
    set i = 0
    while i < len(unit.decls) {
        d = unit.decls[i]
        if d.tag == "type" {
            set styles = put(styles, d.start, IndexStyle(8, 0))
        }
        if d.tag == "plan" {
            set styles = put(styles, d.start, IndexStyle(8, 0))
            options = fmt_plan_options(file, d)
            var j = 0
            while j < len(options) {
                option = options[j]
                set styles = put(styles, option.position, IndexStyle(8, 0))
                if option.direction == "preserve" or option.value.tag == "steps" {
                    set styles = put(styles, option.after - 1, IndexStyle(8, 0))
                } else if word(file, d.start) == "optimize" {
                    var k = option.value.start
                    while k < option.value.after {
                        if d.plan.mode == "measure" and styles[k].class == 3 {
                            set styles = put(styles, k, IndexStyle(4, 10))
                        } else if word(file, k) == "steps" or word(file, k) == "moves" {
                            set styles = put(styles, k, IndexStyle(8, 0))
                        }
                        set k = k + 1
                    }
                }
                if fmt_plan_suffix(file, option) {
                    set styles = put(styles, option.after - 1, IndexStyle(10, 0))
                }
                set j = j + 1
            }
        }
        if d.tag == "fn" or d.tag == "step" {
            var j = 0
            while j < len(d.params) {
                p = d.params[j]
                set styles = put(styles, p.position, IndexStyle(2, 3))
                if p.domain != "" {
                    set styles = put(styles, p.position + 2, IndexStyle(1, 0))
                }
                set j = j + 1
            }
        }
        label = index_decl_style(d.tag)
        set styles = put(styles, d.position, IndexStyle(label.class, label.flags + 1))
        set i = i + 1
    }
    set i = 0
    while i < len(symbols.symbols) {
        sym = symbols.symbols[i]
        style = index_decl_style(sym.tag)
        set styles = put(styles, sym.position, IndexStyle(style.class, style.flags + 1))
        set i = i + 1
    }
    set i = 0
    while i < len(symbols.uses) {
        usage = symbols.uses[i]
        style = styles[usage.target]
        var flags = style.flags - style.flags % 2
        if usage.kind == "write" {
            set flags = flags + 4
        }
        set styles = put(styles, usage.position, IndexStyle(style.class, flags))
        set i = i + 1
    }
    return styles
}

fn index_semantic(unit: Unit, symbols: SynIndex, native: Bool, params: Text, partial: Bool) -> Text {
    var from = IndexPosition(0, 0)
    var to = IndexPosition(9223372036854775807, 0)
    if partial {
        range = j_get(params, "range")
        set from = index_point(j_get(range, "start"))
        set to = index_point(j_get(range, "end"))
        if not index_less(from, to) {
            return "{\"data\":[]}"
        }
    }
    styles = index_styles(unit, symbols, native)
    file = unit.file
    lines = index_lines(file.source)
    var data = "{\"data\":["
    var comma = ""
    var row = 0
    var column = 0
    var offset = 0
    var last_row = 0
    var last_col = 0
    var i = 0
    while i < len(styles) {
        style = styles[i]
        if style.class >= 0 {
            token = file.tokens[i]
            token_offset = token_start(file, i)
            while row + 1 < len(lines.offsets) and lines.offsets[row + 1] <= token_offset {
                set row = row + 1
                set offset = lines.offsets[row]
                set column = 0
            }
            set column = column + index_units(file.source, offset, token_offset)
            width = index_units(token, 0, byte_count(token))
            if index_less(from, IndexPosition(row, column + width)) and index_less(IndexPosition(row, column), to) {
                var shift = column
                if row == last_row {
                    set shift = column - last_col
                }
                set data = data + comma + text(row - last_row) + "," + text(shift) + "," + text(width) + "," + text(style.class) + "," + text(style.flags)
                set comma = ","
                set last_row = row
                set last_col = column
            }
            set column = column + width
            set offset = token_offset + byte_count(token)
        }
        set i = i + 1
    }
    return data + "]}"
}
