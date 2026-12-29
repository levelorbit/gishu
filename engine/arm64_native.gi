record ArmConstants {
    labels: ArmCode,
    words: List<Int>,
    size: Int
}

record ArmNative {
    code: ArmCode,
    constants: ArmConstants
}

record ArmCached {
    spelling: Text,
    value: Int
}

fn arm_native_row(rows: List<Text>, i: Int) -> ArmLine {
    if i >= len(rows) {
        fail(arm_error(ArmLine("", i + 1), "Incomplete literal section"))
    }
    return ArmLine(gs_trim(rows[i]), i + 1)
}

fn arm_literal_size(line: ArmLine) -> Int {
    s = line.source
    if gs_starts(s, ".quad ") {
        fields = gs_split(slice(s, 6, byte_count(s)), 44)
        if len(fields) == 4 and fields[0] == "-1" and fields[1] == "0" and fields[2] == fields[3] and j_int(fields[2]) {
            size = j_num(fields[2])
            if size >= 0 and size < 4294967296 {
                return size
            }
        }
    }
    fail(arm_error(line, "Expected a constant text header"))
}

fn arm_constants(rows: List<Text>) -> ArmConstants {
    var labels: List<ArmLabel> = []
    var heads = check_fill(len(rows) / 16 + 17, -1)
    var words: List<Int> = []
    var size = 0
    var i = 0
    while i < len(rows) {
        if rows[i] == ".section __TEXT,__const" or gs_starts(rows[i], ".section") and gs_trim(rows[i]) == ".section __TEXT,__const" {
            alignment = arm_native_row(rows, i + 1)
            if alignment.source != ".p2align 3" {
                fail(arm_error(alignment, "Expected eight-byte literal alignment"))
            }
            line = arm_native_row(rows, i + 2)
            if not gs_starts(line.source, "literal_") or not gs_ends(line.source, ":") {
                fail(arm_error(line, "Expected a literal label"))
            }
            name = slice(line.source, 0, byte_count(line.source) - 1)
            bucket = check_hash(name, len(heads))
            var prior = heads[bucket]
            while prior >= 0 {
                if labels[prior].name == name {
                    fail(arm_error(line, "Duplicate literal label"))
                }
                set prior = labels[prior].older
            }
            if not arm_name(name) {
                fail(arm_error(line, "Invalid literal name"))
            }
            set labels = append(labels, ArmLabel(name, len(words), heads[bucket]))
            set heads = put(heads, bucket, len(labels) - 1)
            header = arm_native_row(rows, i + 3)
            count = arm_literal_size(header)
            set size = len(words) * 4 + 32 + count
            set words = append(words, 4294967295)
            set words = append(words, 4294967295)
            set words = append(words, 0)
            set words = append(words, 0)
            set words = append(words, count)
            set words = append(words, 0)
            set words = append(words, count)
            set words = append(words, 0)
            set i = i + 4
            var consumed = 0
            var packed = 0
            var scale = 1
            while consumed < count {
                data = arm_native_row(rows, i)
                s = data.source
                if not gs_starts(s, ".byte ") {
                    fail(arm_error(data, "Expected literal data"))
                }
                var cursor = 6
                while cursor < byte_count(s) {
                    first = cursor
                    var byte = 0
                    while cursor < byte_count(s) and digit(byte_at(s, cursor)) {
                        set byte = byte * 10 + byte_at(s, cursor) - 48
                        if byte > 255 {
                            fail(arm_error(data, "Literal byte exceeds 255"))
                        }
                        set cursor = cursor + 1
                    }
                    if first == cursor or cursor < byte_count(s) and (byte_at(s, cursor) != 44 or cursor + 1 == byte_count(s)) {
                        fail(arm_error(data, "Malformed literal bytes"))
                    }
                    set packed = packed + byte * scale
                    set consumed = consumed + 1
                    if scale == 16777216 {
                        set words = append(words, packed)
                        set packed = 0
                        set scale = 1
                    } else {
                        set scale = scale * 256
                    }
                    set cursor = cursor + 1
                }
                set i = i + 1
            }
            if scale != 1 {
                set words = append(words, packed)
            }
            if len(words) % 2 == 1 {
                set words = append(words, 0)
            }
            end = arm_native_row(rows, i)
            if consumed != count or end.source != ".text" {
                fail(arm_error(header, "Literal length does not match its data"))
            }
        }
        set i = i + 1
    }
    return ArmConstants(ArmCode([], labels, heads, []), words, size)
}

fn arm_native_layout(assembly: Text) -> ArmNative {
    rows = gs_split(assembly, 10)
    return ArmNative(arm_read_lines(rows, true), arm_constants(rows))
}

fn arm_native_symbols(image: ArmNative, base: ArmSymbols, imports: List<Text>) -> ArmSymbols {
    literals = image.constants.labels.labels
    extra = len(literals)
    if extra + len(imports) + len(base.entries) / 4 > 16777216 {
        fail("ObjectTooLarge  ARM64 relocation indices require at most 16777216 symbols")
    }
    start = (len(image.code.lines) + 1) / 2 * 8
    var entries: List<Int> = []
    var strings = base.strings
    var i = 0
    while i < extra {
        label = literals[i]
        set entries = append(entries, len(strings))
        set entries = append(entries, arm_hex("020E"))
        set entries = append(entries, start + label.pc * 4)
        set entries = append(entries, 0)
        var j = 0
        while j < byte_count(label.name) {
            set strings = append(strings, byte_at(label.name, j))
            set j = j + 1
        }
        set strings = append(strings, 0)
        set i = i + 1
    }
    set i = 0
    while i < len(base.entries) {
        set entries = append(entries, base.entries[i])
        set i = i + 1
    }
    set i = 0
    while i < len(imports) {
        name = imports[i]
        set entries = append(entries, len(strings))
        set entries = append(entries, 1)
        set entries = append(entries, 0)
        set entries = append(entries, 0)
        var j = 0
        while j < byte_count(name) {
            set strings = append(strings, byte_at(name, j))
            set j = j + 1
        }
        set strings = append(strings, 0)
        set i = i + 1
    }
    while len(strings) % 8 != 0 {
        set strings = append(strings, 0)
    }
    return ArmSymbols([], base.local_count + extra, entries, strings)
}

record ArmObjectParts {
    parts: List<List<Int>>,
    strings: List<Int>
}

fn arm_native_literal(line: ArmLine, labels: ArmCode, prefix: Text, suffix: Text) -> Int {
    s = line.source
    start = byte_count(prefix)
    after = byte_count(s) - byte_count(suffix)
    if start < after and gs_starts(s, prefix) and gs_ends(s, suffix) {
        label = slice(s, start, after)
        slot = arm_named_label(labels, label)
        if slot >= 0 {
            return slot
        }
    }
    fail(arm_error(line, "Unknown literal address"))
}

fn arm_native_instruction(code: ArmCode, pc: Int) -> Int {
    line = code.lines[pc]
    s = line.source
    if s == "ldrb w0, [x9, x0]" {
        return arm_hex("38606920")
    }
    if s == "stp x1, x28, [sp, #-16]!" {
        return arm_hex("A9BF73E1")
    }
    if s == "ldp x1, x28, [sp], #16" {
        return arm_hex("A8C173E1")
    }
    if s == "sub x28, sp, #1536, lsl #12" {
        return arm_hex("D15803FC")
    }
    if gs_starts(s, "cmp w0, #") {
        return arm_hex("7100001F") + arm_imm(line, slice(s, 8, byte_count(s)), 0, 4095) * 1024
    }
    return arm_instruction(code, pc, arm_operands(line))
}

fn arm_native_contents(image: ArmNative) -> ArmObjectParts {
    code = image.code
    if len(code.lines) > 536870911 {
        fail("ObjectTooLarge  ARM64 relocation addresses exceed 31 bits")
    }
    base = arm_symbols(code)
    literal_count = len(image.constants.labels.labels)
    imported = literal_count + len(base.entries) / 4
    var names: List<Text> = []
    var pending: List<Int> = []
    var words: List<Int> = []
    var cache: List<ArmCached> = []
    empty = ArmCached("", 0)
    while len(cache) < 4096 {
        set cache = append(cache, empty)
    }
    branch26 = arm_hex("2D000000")
    page21 = arm_hex("3D000000")
    pageoff12 = arm_hex("4C000000")
    var cursor = 0
    var current = -1
    var pc = 0
    while pc < len(code.lines) {
        while cursor < len(code.labels) and code.labels[cursor].pc <= pc {
            if base.slots[cursor] >= 0 {
                set current = cursor
            }
            set cursor = cursor + 1
        }
        line = code.lines[pc]
        s = line.source
        var value = 0
        var relocation = 0
        if gs_starts(s, "bl _") or gs_starts(s, "b _") {
            var start = 2
            set value = arm_hex("14000000")
            if byte_at(s, 1) == 108 {
                set start = 3
                set value = arm_hex("94000000")
            }
            name = slice(s, start, byte_count(s))
            target = arm_named_label(code, name)
            if target < 0 {
                if not (gs_starts(name, "_gi_") or gs_starts(name, "_g_")) or not arm_name(slice(name, 1, byte_count(name))) {
                    fail(arm_error(line, "Invalid runtime symbol"))
                }
                var symbol = 0
                while symbol < len(names) and names[symbol] != name {
                    set symbol = symbol + 1
                }
                if symbol == len(names) {
                    set names = append(names, name)
                }
                set relocation = branch26 + imported + symbol
            } else if target == current {
                set value = value + arm_signed(line, code.labels[target].pc - pc, 67108864)
            } else {
                set relocation = branch26 + literal_count + base.slots[target]
            }
        } else if gs_starts(s, "adrp ") {
            set value = arm_hex("90000000")
            set relocation = page21 + arm_native_literal(line, image.constants.labels, "adrp x0, ", "@PAGE")
        } else if gs_ends(s, "@PAGEOFF") {
            set value = arm_hex("91000000")
            set relocation = pageoff12 + arm_native_literal(line, image.constants.labels, "add x0, x0, ", "@PAGEOFF")
        } else if byte_at(s, 0) == 98 or gs_starts(s, "cb") {
            set value = arm_instruction(code, pc, arm_operands(line))
        } else {
            slot = check_hash(s, len(cache))
            if cache[slot].spelling == s {
                set value = cache[slot].value
            } else {
                set value = arm_native_instruction(code, pc)
                set cache = put(cache, slot, ArmCached(s, value))
            }
        }
        if relocation != 0 {
            set pending = append(pending, relocation)
            set pending = append(pending, pc * 4)
        }
        set words = append(words, value)
        set pc = pc + 1
    }
    symbols = arm_native_symbols(image, base, names)
    header = arm_object_header(len(words) * 4, image.constants.size, len(pending) / 2, symbols, len(names))
    if len(words) % 2 == 1 {
        set words = append(words, 0)
    }
    var relocations: List<Int> = []
    var i = len(pending)
    while i > 0 {
        set i = i - 1
        set relocations = append(relocations, pending[i])
    }
    return ArmObjectParts([header, words, image.constants.words, relocations, symbols.entries], symbols.strings)
}

fn arm_native_object(assembly: Text) -> List<Int> {
    body = arm_native_contents(arm_native_layout(assembly))
    return arm_object_bytes(body.parts, body.strings)
}
