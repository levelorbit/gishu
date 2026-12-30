record ArmSymbols {
    slots: List<Int>,
    local_count: Int,
    entries: List<Int>,
    strings: List<Int>
}

record ArmBranch {
    address: Int,
    symbol: Int
}

fn arm_symbols(code: ArmCode) -> ArmSymbols {
    var visible = check_fill(len(code.labels), 0)
    var i = 0
    while i < len(code.exports) {
        line = code.exports[i]
        name = gs_trim(slice(line.source, 7, byte_count(line.source)))
        slot = arm_named_label(code, name)
        if slot < 0 {
            fail(arm_error(line, "Missing global definition"))
        }
        if gs_starts(name, "_gi_") {
            fail(arm_error(line, "Trap labels must be local"))
        }
        set visible = put(visible, slot, 1)
        set i = i + 1
    }
    var slots = check_fill(len(code.labels), -1)
    var entries: List<Int> = []
    var strings = [0]
    var local_count = 0
    var external = 0
    while external <= 1 {
        set i = 0
        while i < len(code.labels) {
            label = code.labels[i]
            name = label.name
            private = digit(byte_at(name, 0)) or gs_starts(name, "L")
            if visible[i] == external and (external == 1 or not private) {
                set slots = put(slots, i, len(entries) / 4)
                set entries = append(entries, len(strings))
                set entries = append(entries, arm_hex("010E") + external)
                set entries = append(entries, label.pc * 4)
                set entries = append(entries, 0)
                var j = 0
                while j < byte_count(name) {
                    set strings = append(strings, byte_at(name, j))
                    set j = j + 1
                }
                set strings = append(strings, 0)
            }
            set i = i + 1
        }
        if external == 0 {
            set local_count = len(entries) / 4
        }
        set external = external + 1
    }
    if len(entries) / 4 > 16777216 {
        fail("ObjectTooLarge  ARM64 relocation indices require at most 16777216 symbols")
    }
    while len(strings) % 8 != 0 {
        set strings = append(strings, 0)
    }
    return ArmSymbols(slots, local_count, entries, strings)
}

fn arm_object_header(size: Int, constants: Int, branches: Int, symbols: ArmSymbols, undefined: Int) -> List<Int> {
    var sections = 1
    var extent = size
    data_start = (size + 7) / 8 * 8
    if constants > 0 {
        set sections = 2
        set extent = data_start + constants
    }
    segment = 72 + 80 * sections
    commands = segment + 24 + 24 + 80
    offset = 32 + commands
    aligned = (offset + extent + 7) / 8 * 8
    var relocations = 0
    if branches > 0 {
        set relocations = aligned
    }
    table = aligned + branches * 8
    count = len(symbols.entries) / 4
    local = symbols.local_count
    strings = table + count * 16
    if strings + len(symbols.strings) >= 4294967296 {
        fail("ObjectTooLarge  Mach-O file offsets exceed 32 bits")
    }
    arm64 = arm_hex("0100000C")
    subsections = arm_hex("2000")
    instructions = arm_hex("80000400")
    macos = 1
    minimum = 14 * 65536
    var header = [
        arm_hex("FEEDFACF"), arm64, 0, 1, 4, commands, subsections, 0,
        25, segment, 0, 0, 0, 0, 0, 0, extent, 0, offset, 0, extent, 0, 7, 7, sections, 0,
        arm_hex("65745F5F"), arm_hex("7478"), 0, 0,
        arm_hex("45545F5F"), arm_hex("5458"), 0, 0,
        0, 0, size, 0, offset, 2, relocations, branches, instructions, 0, 0, 0
    ]
    if constants > 0 {
        section = [
            arm_hex("6F635F5F"), arm_hex("74736E"), 0, 0,
            arm_hex("45545F5F"), arm_hex("5458"), 0, 0,
            data_start, 0, constants, 0, offset + data_start, 3, 0, 0, 0, 0, 0, 0
        ]
        var j = 0
        while j < len(section) {
            set header = append(header, section[j])
            set j = j + 1
        }
    }
    tail = [
        50, 24, macos, minimum, 0, 0,
        2, 24, table, count, strings, len(symbols.strings),
        11, 80, 0, local, local, count - local - undefined, count - undefined, undefined,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
    ]
    var i = 0
    while i < len(tail) {
        set header = append(header, tail[i])
        set i = i + 1
    }
    return header
}

fn arm_object_bytes(parts: List<List<Int>>, strings: List<Int>) -> List<Int> {
    var bytes: List<Int> = []
    var i = 0
    while i < len(parts) {
        words = parts[i]
        var j = 0
        while j < len(words) {
            var value = words[j]
            var k = 0
            while k < 4 {
                set bytes = append(bytes, value % 256)
                set value = value / 256
                set k = k + 1
            }
            set j = j + 1
        }
        set i = i + 1
    }
    set i = 0
    while i < len(strings) {
        set bytes = append(bytes, strings[i])
        set i = i + 1
    }
    return bytes
}

fn arm_object(assembly: Text) -> List<Int> {
    code = arm_layout(assembly)
    if len(code.lines) > 536870911 {
        fail("ObjectTooLarge  ARM64 relocation addresses exceed 31 bits")
    }
    symbols = arm_symbols(code)
    var words: List<Int> = []
    var branches: List<ArmBranch> = []
    var pc = 0
    var cursor = 0
    var current = -1
    while pc < len(code.lines) {
        while cursor < len(code.labels) and code.labels[cursor].pc <= pc {
            if symbols.slots[cursor] >= 0 {
                set current = cursor
            }
            set cursor = cursor + 1
        }
        line = code.lines[pc]
        args = arm_operands(line)
        var value = arm_instruction(code, pc, args)
        if args[0] == "bl" or args[0] == "b" {
            target = arm_named_label(code, args[1])
            if target >= 0 and target != current and symbols.slots[target] >= 0 {
                set branches = append(branches, ArmBranch(pc * 4, symbols.slots[target]))
                set value = arm_hex("14000000")
                if args[0] == "bl" {
                    set value = arm_hex("94000000")
                }
            }
        }
        set words = append(words, value)
        set pc = pc + 1
    }
    header = arm_object_header(len(words) * 4, 0, len(branches), symbols, 0)
    if len(words) % 2 == 1 {
        set words = append(words, 0)
    }
    var relocations: List<Int> = []
    branch26 = arm_hex("2D000000")
    var i = len(branches)
    while i > 0 {
        set i = i - 1
        set relocations = append(relocations, branches[i].address)
        set relocations = append(relocations, branch26 + branches[i].symbol)
    }
    return arm_object_bytes([header, words, relocations, symbols.entries], symbols.strings)
}
