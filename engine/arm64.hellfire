record ArmLine {
    source: Text,
    row: Int
}

record ArmLabel {
    name: Text,
    pc: Int,
    older: Int
}

record ArmCode {
    lines: List<ArmLine>,
    labels: List<ArmLabel>,
    heads: List<Int>,
    exports: List<ArmLine>
}

fn arm_error(line: ArmLine, reason: Text) -> Text {
    return "UnsupportedInstruction  ARM64 line " + text(line.row) + "  " + reason + "  " + line.source
}

fn arm_name(name: Text) -> Bool {
    if name == "" or gs_starts(name, "_gi_") and name != "_gi_overflow" and name != "_gi_divide_zero" and name != "_gi_bounds" {
        return false
    }
    numeric = digit(byte_at(name, 0))
    var i = 0
    while i < byte_count(name) {
        c = byte_at(name, i)
        if not digit(c) and (numeric or not letter(c)) {
            return false
        }
        set i = i + 1
    }
    return true
}

fn arm_layout(assembly: Text) -> ArmCode {
    return arm_read_lines(gs_split(assembly, 10), false)
}

fn arm_read_lines(source: List<Text>, hosted: Bool) -> ArmCode {
    var lines: List<ArmLine> = []
    var labels: List<ArmLabel> = []
    var exports: List<ArmLine> = []
    var heads = check_fill(len(source) / 4 + 17, -1)
    var i = 0
    while i < len(source) {
        var s = source[i]
        if s != "" and (byte_at(s, 0) <= 32 or byte_at(s, byte_count(s) - 1) <= 32) {
            set s = gs_trim(s)
        }
        line = ArmLine(s, i + 1)
        if hosted and s == ".section __TEXT,__const" {
            while i < len(source) and gs_trim(source[i]) != ".text" {
                set i = i + 1
            }
        } else if gs_ends(s, ":") {
            name = slice(s, 0, byte_count(s) - 1)
            if not arm_name(name) {
                fail(arm_error(line, "Invalid label"))
            }
            var older = -1
            if not digit(byte_at(name, 0)) {
                bucket = check_hash(name, len(heads))
                set older = heads[bucket]
                var j = older
                while j >= 0 {
                    if labels[j].name == name {
                        fail(arm_error(line, "Duplicate label"))
                    }
                    set j = labels[j].older
                }
                set heads = put(heads, bucket, len(labels))
            }
            set labels = append(labels, ArmLabel(name, len(lines), older))
        } else if gs_starts(s, ".globl ") {
            name = gs_trim(slice(s, 7, byte_count(s)))
            if not arm_name(name) or digit(byte_at(name, 0)) {
                fail(arm_error(line, "Invalid global name"))
            }
            set exports = append(exports, line)
        } else if s != "" and s != ".text" and s != ".p2align 2" and s != ".subsections_via_symbols" {
            if gs_starts(s, ".") {
                fail(arm_error(line, "Unsupported directive"))
            }
            set lines = append(lines, line)
        }
        set i = i + 1
    }
    return ArmCode(lines, labels, heads, exports)
}

fn arm_named_label(code: ArmCode, name: Text) -> Int {
    var i = code.heads[check_hash(name, len(code.heads))]
    while i >= 0 {
        if code.labels[i].name == name {
            return i
        }
        set i = code.labels[i].older
    }
    return -1
}

fn arm_target(code: ArmCode, pc: Int, ref: Text) -> Int {
    if byte_count(ref) >= 2 and digit(byte_at(ref, 0)) and (gs_ends(ref, "f") or gs_ends(ref, "b")) {
        name = slice(ref, 0, byte_count(ref) - 1)
        var low = 0
        var high = len(code.labels)
        while low < high {
            mid = (low + high) / 2
            if code.labels[mid].pc <= pc {
                set low = mid + 1
            } else {
                set high = mid
            }
        }
        var stride = 1
        if gs_ends(ref, "b") {
            set low = low - 1
            set stride = -1
        }
        while low >= 0 and low < len(code.labels) {
            if code.labels[low].name == name {
                return code.labels[low].pc
            }
            set low = low + stride
        }
    } else {
        index = arm_named_label(code, ref)
        if index >= 0 {
            return code.labels[index].pc
        }
    }
    fail(arm_error(code.lines[pc], "Unresolved branch target '" + ref + "'"))
}

fn arm_signed(line: ArmLine, value: Int, width: Int) -> Int {
    if value < -width / 2 or value >= width / 2 {
        fail(arm_error(line, "Offset out of range"))
    }
    if value < 0 {
        return value + width
    }
    return value
}

fn arm_hex(s: Text) -> Int {
    var value = 0
    var i = 0
    while i < byte_count(s) {
        c = byte_at(s, i)
        if digit(c) {
            set value = value * 16 + c - 48
        } else {
            set value = value * 16 + c - 55
        }
        set i = i + 1
    }
    return value
}

fn arm_reg(line: ArmLine, s: Text, stack: Bool) -> Int {
    if stack and s == "sp" {
        return 31
    }
    if gs_starts(s, "x") {
        raw = slice(s, 1, byte_count(s))
        if j_int(raw) and not gs_starts(raw, "-") and j_num(raw) <= 30 {
            return j_num(raw)
        }
    }
    fail(arm_error(line, "Invalid register '" + s + "'"))
}

fn arm_imm(line: ArmLine, s: Text, low: Int, high: Int) -> Int {
    if gs_starts(s, "#") {
        raw = slice(s, 1, byte_count(s))
        if j_int(raw) {
            value = j_num(raw)
            if value >= low and value <= high {
                return value
            }
        }
    }
    fail(arm_error(line, "Invalid immediate '" + s + "'"))
}

fn arm_condition(line: ArmLine, name: Text) -> Int {
    names = ["eq", "ne", "hs", "lo", "mi", "pl", "vs", "vc", "hi", "ls", "ge", "lt", "gt", "le"]
    var i = 0
    while i < len(names) {
        if names[i] == name {
            return i
        }
        set i = i + 1
    }
    fail(arm_error(line, "Invalid condition '" + name + "'"))
}

fn arm_operands(line: ArmLine) -> List<Text> {
    s = line.source
    var stop = 0
    while stop < byte_count(s) and byte_at(s, stop) > 32 {
        set stop = stop + 1
    }
    var parts = [slice(s, 0, stop)]
    if stop < byte_count(s) {
        values = gs_split(slice(s, stop, byte_count(s)), 44)
        var i = 0
        while i < len(values) {
            set parts = append(parts, gs_trim(values[i]))
            set i = i + 1
        }
    }
    return parts
}

fn arm_memory(line: ArmLine, p: List<Text>) -> Int {
    rt = arm_reg(line, p[1], false)
    if len(p) == 4 {
        if p[0] == "str" and p[2] == "[sp" and gs_ends(p[3], "]!") {
            distance = arm_imm(line, slice(p[3], 0, byte_count(p[3]) - 2), -256, 255)
            return arm_hex("F8000FE0") + arm_signed(line, distance, 512) * 4096 + rt
        }
        if p[0] == "ldr" and p[2] == "[sp]" and p[3] == "#16" {
            return arm_hex("F84107E0") + rt
        }
    }
    last = p[len(p) - 1]
    if not gs_starts(p[2], "[") or not gs_ends(last, "]") {
        fail(arm_error(line, "Invalid address"))
    }
    var end = byte_count(p[2])
    var offset = 0
    if len(p) == 3 {
        set end = end - 1
    } else {
        set offset = arm_imm(line, slice(last, 0, byte_count(last) - 1), -256, 32760)
    }
    rn = arm_reg(line, slice(p[2], 1, end), true)
    var fields = rn * 32 + rt
    if p[0] == "ldr" {
        set fields = fields + 4194304
    }
    if offset >= 0 and offset % 8 == 0 {
        return arm_hex("F9000000") + offset / 8 * 1024 + fields
    }
    return arm_hex("F8000000") + arm_signed(line, offset, 512) * 4096 + fields
}

fn arm_data_load(line: ArmLine, p: List<Text>) -> Int {
    op = p[0]
    var scale = 1
    var shift = 0
    var target = p[1]
    if op == "ldrh" or op == "ldrsh" {
        set scale = 2
        set shift = 1
    } else if op == "ldr" and gs_starts(target, "x") {
        set scale = 8
        set shift = 3
    } else if op == "ldr" or op == "ldrsw" {
        set scale = 4
        set shift = 2
    }
    rn = arm_reg(line, slice(p[2], 1, byte_count(p[2])), true)
    var fields = shift * 1073741824 + rn * 32
    if gs_starts(op, "ldrs") {
        set fields = fields + 4194304
    } else if shift != 3 {
        if not gs_starts(target, "w") {
            fail(arm_error(line, "Expected a 32-bit destination"))
        }
        set target = "x" + slice(target, 1, byte_count(target))
    }
    set fields = fields + arm_reg(line, target, false)
    if gs_starts(p[3], "x") {
        var index = p[3]
        if len(p) == 5 {
            if p[4] != "lsl #" + text(shift) + "]" {
                fail(arm_error(line, "Invalid indexed load shift"))
            }
            set fields = fields + 4096
        } else {
            set index = slice(index, 0, byte_count(index) - 1)
        }
        return arm_hex("38606800") + fields + arm_reg(line, index, false) * 65536
    }
    offset = arm_imm(line, slice(p[3], 0, byte_count(p[3]) - 1), 0, 4095 * scale)
    if offset % scale != 0 {
        fail(arm_error(line, "Misaligned load offset"))
    }
    return arm_hex("39400000") + fields + offset / scale * 1024
}

fn arm_instruction(code: ArmCode, pc: Int, p: List<Text>) -> Int {
    line = code.lines[pc]
    op = p[0]
    n = len(p) - 1
    if op == "ret" and n == 0 {
        return arm_hex("D65F03C0")
    }
    if op == "brk" and n == 1 {
        return arm_hex("D4200000") + arm_imm(line, p[1], 1, 3) * 32
    }
    if n == 1 and (op == "b" or op == "bl" or gs_starts(op, "b.")) {
        delta = arm_target(code, pc, p[1]) - pc
        if op == "b" {
            return arm_hex("14000000") + arm_signed(line, delta, 67108864)
        }
        if op == "bl" {
            return arm_hex("94000000") + arm_signed(line, delta, 67108864)
        }
        cond = arm_condition(line, slice(op, 2, byte_count(op)))
        return arm_hex("54000000") + arm_signed(line, delta, 524288) * 32 + cond
    }
    if n == 2 and (op == "cbz" or op == "cbnz") {
        delta = arm_target(code, pc, p[2]) - pc
        fields = arm_signed(line, delta, 524288) * 32 + arm_reg(line, p[1], false)
        if op == "cbz" {
            return arm_hex("B4000000") + fields
        }
        return arm_hex("B5000000") + fields
    }
    post = op == "ldp" and n == 4 and p[3] == "[sp]"
    if post or (op == "ldp" or op == "stp") and n == 4 and gs_starts(p[3], "[") and (gs_ends(p[4], "]") or op == "stp" and p[3] == "[sp" and gs_ends(p[4], "]!")) {
        var rn = 31
        var end = byte_count(p[4])
        indexed = gs_ends(p[4], "]!")
        if not post {
            set rn = arm_reg(line, slice(p[3], 1, byte_count(p[3])), true)
            set end = end - 1
            if indexed {
                set end = end - 1
            }
        }
        offset = arm_imm(line, slice(p[4], 0, end), -512, 504)
        if offset % 8 != 0 {
            fail(arm_error(line, "Pair offset must be a multiple of eight"))
        }
        fields = arm_signed(line, offset / 8, 128) * 32768 + arm_reg(line, p[2], false) * 1024 + rn * 32 + arm_reg(line, p[1], false)
        if post {
            return arm_hex("A8C00000") + fields
        }
        if op == "ldp" {
            return arm_hex("A9400000") + fields
        }
        if indexed {
            return arm_hex("A9800000") + fields
        }
        return arm_hex("A9000000") + fields
    }
    if (n == 3 or n == 4) and gs_starts(p[2], "[") and gs_ends(p[n], "]") {
        address = gs_starts(p[3], "x")
        if address or n == 3 and gs_starts(p[3], "#") {
            if op == "ldrb" or op == "ldrh" or op == "ldrsb" or op == "ldrsh" or op == "ldrsw" or op == "ldr" and (address or gs_starts(p[1], "w")) {
                return arm_data_load(line, p)
            }
        }
    }
    if (op == "str" or op == "ldr") and (n == 2 or n == 3) {
        return arm_memory(line, p)
    }
    if (n == 2 or n == 3) and (op == "movz" or op == "movk" or op == "movn" or op == "mov" and n == 2 and gs_starts(p[2], "#")) {
        var shift = 0
        if n == 3 {
            if not gs_starts(p[3], "lsl #") {
                fail(arm_error(line, "Expected lsl shift"))
            }
            set shift = arm_imm(line, slice(p[3], 4, byte_count(p[3])), 0, 48)
            if shift % 16 != 0 {
                fail(arm_error(line, "Shift must be a multiple of 16"))
            }
        }
        fields = shift / 16 * 2097152 + arm_imm(line, p[2], 0, 65535) * 32 + arm_reg(line, p[1], false)
        if op == "movk" {
            return arm_hex("F2800000") + fields
        }
        if op == "movn" {
            return arm_hex("92800000") + fields
        }
        return arm_hex("D2800000") + fields
    }
    if op == "mov" and n == 2 {
        rd = arm_reg(line, p[1], true)
        rn = arm_reg(line, p[2], true)
        if rd == 31 or rn == 31 {
            return arm_hex("91000000") + rn * 32 + rd
        }
        return arm_hex("AA0003E0") + rn * 65536 + rd
    }
    if n == 3 and (op == "add" or op == "sub" or op == "adds" or op == "subs") and gs_starts(p[3], "#") {
        fields = arm_imm(line, p[3], 0, 4095) * 1024 + arm_reg(line, p[2], true) * 32 + arm_reg(line, p[1], op == "add" or op == "sub")
        if op == "adds" {
            return arm_hex("B1000000") + fields
        }
        if op == "subs" {
            return arm_hex("F1000000") + fields
        }
        if op == "add" {
            return arm_hex("91000000") + fields
        }
        return arm_hex("D1000000") + fields
    }
    if op == "negs" and n == 2 {
        return arm_hex("EB0003E0") + arm_reg(line, p[2], false) * 65536 + arm_reg(line, p[1], false)
    }
    if op == "cmp" and n == 2 and gs_starts(p[2], "#") {
        if gs_starts(p[1], "w") {
            rn = arm_reg(line, "x" + slice(p[1], 1, byte_count(p[1])), false)
            return arm_hex("7100001F") + arm_imm(line, p[2], 0, 4095) * 1024 + rn * 32
        }
        return arm_hex("F100001F") + arm_imm(line, p[2], 0, 4095) * 1024 + arm_reg(line, p[1], true) * 32
    }
    if op == "cmp" and n == 2 and p[1] == "sp" {
        return arm_hex("EB2063FF") + arm_reg(line, p[2], false) * 65536
    }
    if op == "cmp" and (n == 2 or n == 3 and p[3] == "asr #63") {
        fields = arm_reg(line, p[2], false) * 65536 + arm_reg(line, p[1], false) * 32
        if n == 2 {
            return arm_hex("EB00001F") + fields
        }
        return arm_hex("EB80FC1F") + fields
    }
    if op == "cmn" and n == 2 {
        return arm_hex("B100001F") + arm_imm(line, p[2], 0, 4095) * 1024 + arm_reg(line, p[1], false) * 32
    }
    if op == "cset" and n == 2 {
        cond = arm_condition(line, p[2])
        return arm_hex("9A9F07E0") + (cond + 1 - 2 * (cond % 2)) * 4096 + arm_reg(line, p[1], false)
    }
    if op == "cinc" and n == 3 {
        cond = arm_condition(line, p[3])
        base = arm_reg(line, p[2], false)
        return arm_hex("9A800400") + base * 65568 + (cond + 1 - 2 * (cond % 2)) * 4096 + arm_reg(line, p[1], false)
    }
    if (op == "csel" or op == "csinv" or op == "csinc") and n == 4 {
        var base = arm_hex("9A800000")
        if op == "csinv" {
            set base = arm_hex("DA800000")
        } else if op == "csinc" {
            set base = arm_hex("9A800400")
        }
        flags = arm_condition(line, p[4]) * 4096
        var other = 31
        if p[3] != "xzr" {
            set other = arm_reg(line, p[3], false)
        }
        return base + other * 65536 + flags + arm_reg(line, p[2], false) * 32 + arm_reg(line, p[1], false)
    }
    if op == "eor" and n == 3 and p[3] == "#1" {
        return arm_hex("D2400000") + arm_reg(line, p[2], false) * 32 + arm_reg(line, p[1], false)
    }
    if op == "asr" and n == 3 {
        fields = arm_reg(line, p[2], false) * 32 + arm_reg(line, p[1], false)
        return arm_hex("9340FC00") + arm_imm(line, p[3], 1, 63) * 65536 + fields
    }
    if (op == "lsl" or op == "lsr") and n == 3 {
        fields = arm_reg(line, p[2], false) * 32 + arm_reg(line, p[1], false)
        if gs_starts(p[3], "x") {
            rm = arm_reg(line, p[3], false)
            if op == "lsl" {
                return arm_hex("9AC02000") + rm * 65536 + fields
            }
            return arm_hex("9AC02400") + rm * 65536 + fields
        }
        shift = arm_imm(line, p[3], 1, 63)
        if op == "lsl" {
            return arm_hex("D3400000") + (64 - shift) * 65536 + (63 - shift) * 1024 + fields
        }
        return arm_hex("D340FC00") + shift * 65536 + fields
    }
    if op == "and" and n == 3 and gs_starts(p[3], "#") {
        var mask = arm_imm(line, p[3], 1, 9223372036854775807)
        var width = 0
        while mask % 2 == 1 {
            set width = width + 1
            set mask = mask / 2
        }
        if mask != 0 {
            fail(arm_error(line, "Expected contiguous low bits"))
        }
        fields = arm_reg(line, p[2], false) * 32 + arm_reg(line, p[1], false)
        return arm_hex("92400000") + (width - 1) * 1024 + fields
    }
    scaled = n == 4 and (op == "add" or op == "sub") and (gs_starts(p[4], "lsl #") or gs_starts(p[4], "lsr #"))
    if n == 3 or scaled or n == 4 and (op == "msub" or op == "madd") {
        var base = 0
        if op == "sub" {
            set base = arm_hex("CB000000")
        } else if op == "add" {
            set base = arm_hex("8B000000")
        } else if op == "adds" {
            set base = arm_hex("AB000000")
        } else if op == "subs" {
            set base = arm_hex("EB000000")
        } else if op == "and" {
            set base = arm_hex("8A000000")
        } else if op == "orr" {
            set base = arm_hex("AA000000")
        } else if op == "umulh" {
            set base = arm_hex("9BC07C00")
        } else if op == "smulh" {
            set base = arm_hex("9B407C00")
        } else if op == "mul" {
            set base = arm_hex("9B007C00")
        } else if op == "sdiv" {
            set base = arm_hex("9AC00C00")
        } else if (op == "msub" or op == "madd") and n == 4 {
            set base = arm_hex("9B000000") + arm_reg(line, p[4], false) * 1024
            if op == "msub" {
                set base = base + 32768
            }
        } else {
            fail(arm_error(line, "Unsupported operation or operands"))
        }
        if scaled {
            if gs_starts(p[4], "lsr #") {
                set base = base + 4194304
            }
            set base = base + arm_imm(line, slice(p[4], 4, byte_count(p[4])), 0, 63) * 1024
        }
        return base + arm_reg(line, p[3], false) * 65536 + arm_reg(line, p[2], false) * 32 + arm_reg(line, p[1], false)
    }
    fail(arm_error(line, "Unsupported operation or operands"))
}

fn arm_encode(assembly: Text) -> List<Int> {
    code = arm_layout(assembly)
    var bytes: List<Int> = []
    var pc = 0
    while pc < len(code.lines) {
        var value = arm_instruction(code, pc, arm_operands(code.lines[pc]))
        var i = 0
        while i < 4 {
            set bytes = append(bytes, value % 256)
            set value = value / 256
            set i = i + 1
        }
        set pc = pc + 1
    }
    return bytes
}
