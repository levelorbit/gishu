record AppTable {
    ids: List<Int>,
    palette: List<Int>
}

fn app_palette(values: List<Int>) -> AppTable {
    var keys: List<Int> = []
    var codes: List<Int> = []
    var slots = check_fill(521, -1)
    var i = 0
    while i < len(values) {
        v = values[i]
        var pos = (v % len(slots) + len(slots)) % len(slots)
        while slots[pos] >= 0 and keys[slots[pos]] != v {
            set pos = (pos + 1) % len(slots)
        }
        if slots[pos] < 0 {
            if len(keys) >= 256 {
                return AppTable([], [])
            }
            set slots = put(slots, pos, len(keys))
            set keys = append(keys, v)
        }
        set codes = append(codes, slots[pos])
        set i = i + 1
    }
    return AppTable(codes, keys)
}

fn app_encode_table(array: NativeArray) -> AppTable {
    count = len(array.values)
    if count < 16 or array.width <= 1 or native_linear_table(array) {
        return AppTable([], [])
    }
    if integer_defined("-", array.high, array.low) {
        width = native_array_width(0, array.high - array.low)
        if count * (array.width - width) >= 256 {
            var codes: List<Int> = []
            var i = 0
            while i < count {
                set codes = append(codes, array.values[i] - array.low)
                set i = i + 1
            }
            return AppTable(codes, [])
        }
    }
    packed = app_palette(array.values)
    entries = len(packed.palette)
    if entries > 0 {
        width = native_array_width(0, entries - 1)
        if count * (array.width - width) >= 512 + entries * array.width {
            return packed
        }
    }
    return AppTable([], [])
}

fn app_table_edits(file: File, d: Definition, line: IrStatement, array: NativeArray, packed: AppTable) -> List<AppEdit> {
    name = word(file, line.target)
    var before = "("
    var after = " + " + spec_literal(ev_int(array.low)) + ")"
    var initial = ""
    if len(packed.palette) > 0 {
        var constants: List<Text> = []
        var k = 0
        while k < len(packed.palette) {
            set constants = append(constants, spec_literal(ev_int(packed.palette[k])))
            set k = k + 1
        }
        helper = cache_prefix(file) + "values"
        set initial = helper + " = [" + text_join(constants, ", ") + "]\n"
        set before = helper + "["
        set after = "]"
    }
    data = initial + name + " = " + gs_ints(packed.ids)
    var edits = [AppEdit(line.start, line.value.after, data)]
    var i = line.value.after
    while i < d.end {
        if word(file, i) == name and word(file, i - 1) != "." and word(file, i + 1) == "[" {
            var end = i + 2
            var level = 1
            while level > 0 {
                if word(file, end) == "[" {
                    set level = level + 1
                } else if word(file, end) == "]" {
                    set level = level - 1
                }
                set end = end + 1
            }
            set edits = cache_insert(edits, AppEdit(i, i, before))
            set edits = cache_insert(edits, AppEdit(end, end, after))
        }
        set i = i + 1
    }
    if len(edits) > 1 {
        return edits
    }
    return []
}

fn app_compress(program: Program, d: Definition) -> Text {
    file = program.file
    lines = backend_body(program, d).lines
    var i = 0
    while i < len(lines) {
        line = lines[i]
        if line.value.kind == "List<Int>" and d.end - line.value.after <= 96 {
            array = native_array_binding(program, d.start, line)
            if array.width > 0 {
                packed = app_encode_table(array)
                if len(packed.ids) > 0 {
                    edits = app_table_edits(file, d, line, array, packed)
                    if len(edits) > 0 {
                        return cache_emit(file, d, edits)
                    }
                }
            }
        }
        set i = i + 1
    }
    return ""
}
