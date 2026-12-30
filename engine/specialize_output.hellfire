fn spd_list(parts: List<Text>) -> Text {
    return "[" + text_join(parts, ", ") + "]"
}

fn spd_kind(kind: Text) -> Text {
    if kind == "Int" {
        return "1"
    }
    if kind == "Bool" {
        return "2"
    }
    if kind == "Text" {
        return "3"
    }
    fail("UnsupportedType  Scenario output requires scalar values.")
}

fn spd_literal(value: Text) -> Text {
    quoted = j_quote(value)
    var out = ""
    var start = 0
    var i = 0
    while i < byte_count(quoted) {
        if line_break(quoted, i) {
            set out = out + slice(quoted, start, i)
            if byte_at(quoted, i) == 194 {
                set out = out + "\\u0085"
                set start = i + 2
            } else {
                set out = out + "\\u202" + text(byte_at(quoted, i + 2) - 160)
                set start = i + 3
            }
        }
        set i = i + 1
    }
    return j_quote(out + slice(quoted, start, i))
}

fn spd_world_fields(unit: Unit, tag: Text) -> Text {
    var fields: List<Text> = []
    var i = 0
    while i < len(unit.layout.owners) {
        d = unit.decls[unit.layout.owners[i]]
        if d.tag == tag {
            set fields = append(fields, "TranscriptField(" + spd_literal(d.name) + ", " + text(i) + ", " + spd_kind(d.result) + ")")
        }
        set i = i + 1
    }
    return spd_list(fields)
}

fn spd_calls(unit: Unit, scene: Decl) -> List<Text> {
    var calls: List<Text> = []
    var skip = 0
    var i = 0
    while i < len(scene.body) {
        line = scene.body[i]
        if line.tag == "capture" {
            set skip = skip + 2
        } else if line.tag == "do" {
            d = unit.decls[gs_lookup(unit, line.name)]
            var kinds: List<Text> = []
            var j = 0
            while j < len(d.params) {
                set kinds = append(kinds, spd_kind(d.params[j].kind))
                set j = j + 1
            }
            set calls = append(calls, "RecordedCall(" + spd_literal(line.name) + ", " + spd_list(kinds) + ", " + text(skip) + ")")
            set skip = 0
        }
        set i = i + 1
    }
    return [spd_list(calls), text(skip)]
}

fn spd_entries(scene: Decl) -> Text {
    size = vr_size(scene.params)
    if vr_compare(size, "9223372036854775807") > 0 {
        fail("DomainTooLarge  Scenario domains must fit a native batch index.")
    }
    var fields: List<Text> = []
    var names: List<Text> = []
    var choices: List<Text> = []
    var args: List<Text> = []
    var stride = vr_to_int(size)
    var i = 0
    while i < len(scene.params) {
        param = scene.params[i]
        width = vr_to_int(vr_width(param))
        set stride = stride / width
        name = "input_" + param.name
        set fields = append(fields, name + ": Int")
        set names = append(names, name)
        set args = append(args, "inputs[" + text(i) + "]")
        var expr = text(param.ranges[0].low)
        if width > 1 {
            set expr = expr + " + ordinal / " + text(stride) + " % " + text(width)
        }
        set choices = append(choices, expr)
        set i = i + 1
    }
    return text_join([
        "fn main(" + text_join(fields, ", ") + ") -> Text {",
        "    return render_result([" + text_join(names, ", ") + "], sp_run(" + text_join(names, ", ") + "))",
        "}",
        "",
        "fn batch(offset: Int, count: Int) -> Text {",
        "    if offset < 0 or count < 0 {",
        "        fail(\"InvalidRange  Batch offset and count must be nonnegative.\")",
        "    }",
        "    var ordinal = offset",
        "    var out = \"\"",
        "    while ordinal < " + size + " and ordinal - offset < count {",
        "        inputs: List<Int> = [" + text_join(choices, ", ") + "]",
        "        words = sp_run(" + text_join(args, ", ") + ")",
        "        if ordinal > offset {",
        "            set out = out + \"\\n\"",
        "        }",
        "        set out = out + render_integers(words) + \"\\t\" + render_result(inputs, words)",
        "        set ordinal = ordinal + 1",
        "    }",
        "    return out",
        "}"
    ], "\n")
}

fn sp_driver(unit: Unit, scene: Decl, literals: List<Text>) -> Text {
    schedule = spd_calls(unit, scene)
    header = j_quote("{\"scenario\":" + j_quote(scene.name) + ",\"inputs\":")
    var strings: List<Text> = []
    var i = 0
    while i < len(literals) {
        set strings = append(strings, spd_literal(literals[i]))
        set i = i + 1
    }
    return text_join([
        "",
        "record TranscriptField {",
        "    name: Text,",
        "    slot: Int,",
        "    kind: Int",
        "}",
        "",
        "record RecordedCall {",
        "    name: Text,",
        "    kinds: List<Int>,",
        "    skip: Int",
        "}",
        "",
        "fn render_integers(items: List<Int>) -> Text {",
        "    var out = \"[\"",
        "    var i = 0",
        "    while i < len(items) {",
        "        if i > 0 {",
        "            set out = out + \",\"",
        "        }",
        "        set out = out + text(items[i])",
        "        set i = i + 1",
        "    }",
        "    return out + \"]\"",
        "}",
        "",
        "fn render_value(kind: Int, value: Int, literals: List<Text>) -> Text {",
        "    if kind == 1 {",
        "        return text(value)",
        "    }",
        "    if kind == 2 and (value == 0 or value == 1) {",
        "        return text(value == 1)",
        "    }",
        "    if kind == 3 and value >= 0 and value < len(literals) {",
        "        return literals[value]",
        "    }",
        "    fail(\"InvalidTranscript  Invalid scalar kind or value.\")",
        "}",
        "",
        "fn render_cells(words: List<Int>, base: Int, fields: List<TranscriptField>, literals: List<Text>) -> Text {",
        "    var out = \"{\"",
        "    var i = 0",
        "    while i < len(fields) {",
        "        item = fields[i]",
        "        if i > 0 {",
        "            set out = out + \",\"",
        "        }",
        "        set out = out + item.name + \":\" + render_value(item.kind, words[base + item.slot], literals)",
        "        set i = i + 1",
        "    }",
        "    return out + \"}\"",
        "}",
        "",
        "fn render_result(inputs: List<Int>, words: List<Int>) -> Text {",
        "    literals: List<Text> = " + spd_list(strings),
        "    states: List<TranscriptField> = " + spd_world_fields(unit, "state"),
        "    saved: List<TranscriptField> = " + spd_world_fields(unit, "capture"),
        "    calls: List<RecordedCall> = " + schedule[0],
        "    width = " + text(len(unit.layout.owners)),
        "    initial = render_cells(words, 0, states, literals)",
        "    captures = render_cells(words, 0, saved, literals)",
        "    var current = initial",
        "    var out = " + header + " + render_integers(inputs) + \",\\\"status\\\":\\\"PASS\\\",\\\"tick\\\":\" + text(len(calls)) + \",\\\"steps\\\":[\"",
        "    var at = width",
        "    var tick = 0",
        "    while tick < len(calls) {",
        "        item = calls[tick]",
        "        if tick > 0 {",
        "            set out = out + \",\"",
        "        }",
        "        set tick = tick + 1",
        "        set at = at + item.skip",
        "        set out = out + \"{\\\"step\\\":\" + item.name + \",\\\"arguments\\\":[\"",
        "        var i = 0",
        "        while i < len(item.kinds) {",
        "            if i > 0 {",
        "                set out = out + \",\"",
        "            }",
        "            set out = out + render_value(item.kinds[i], words[at], literals)",
        "            set at = at + 1",
        "            set i = i + 1",
        "        }",
        "        set out = out + \"],\\\"outputs\\\":[\"",
        "        start = at",
        "        while words[at] != 0 {",
        "            if at > start {",
        "                set out = out + \",\"",
        "            }",
        "            set out = out + render_value(words[at], words[at + 1], literals)",
        "            set at = at + 2",
        "        }",
        "        set at = at + 1",
        "        set current = render_cells(words, at, states, literals)",
        "        set out = out + \"],\\\"tick\\\":\" + text(tick) + \",\\\"state\\\":\" + current + \"}\"",
        "        set at = at + width",
        "    }",
        "    if at + " + schedule[1] + " != len(words) {",
        "        fail(\"InvalidTranscript  Unexpected transcript length.\")",
        "    }",
        "    return out + \"],\\\"initial\\\":\" + initial + \",\\\"state\\\":\" + current + \",\\\"captures\\\":\" + captures + \"}\"",
        "}",
        "",
        spd_entries(scene),
        ""
    ], "\n")
}
