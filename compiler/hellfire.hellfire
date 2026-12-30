record File {
    source: Text,
    tokens: List<Text>,
    offsets: List<Int>
}

record Binding {
    name: Text,
    kind: Text,
    changeable: Bool,
    position: Int,
    borrowed: Bool,
    width: Int
}

fn native_binding(name: Text, kind: Text, changeable: Bool, position: Int) -> Binding {
    return Binding(name, kind, changeable, position, false, 0)
}

record Definition {
    name: Text,
    fields: List<Binding>,
    result: Text,
    shape: Bool,
    start: Int,
    body: Int,
    end: Int,
    compact: Bool
}

record Program {
    file: File,
    definitions: List<Definition>,
    slots: List<Int>,
    raw_literals: List<Text>,
    tables: List<SearchTable>,
    entries: List<Text>
}

fn native_unit(file: File, definitions: List<Definition>, slots: List<Int>) -> Program {
    return Program(file, definitions, slots, [], [], [])
}

record TypeRead {
    kind: Text,
    after: Int
}

record Expr {
    kind: Text,
    after: Int,
    code: Text,
    loan: Text,
    stable: Bool,
    parts: List<Expr>,
    constant: Bool,
    number: Int
}

fn native_value(kind: Text, after: Int, code: Text) -> Expr {
    return Expr(kind, after, code, "", false, [], false, 0)
}

fn native_view(kind: Text, after: Int, stable: Bool) -> Expr {
    return Expr(kind, after, "", "", stable, [], false, 0)
}

fn native_reference(kind: Text, after: Int, loan: Text, stable: Bool) -> Expr {
    if scalar(kind) {
        return native_value(kind, after, loan)
    }
    return Expr(kind, after, loan + "bl _gi_retain\n", loan, stable, [], false, 0)
}

record Block {
    after: Int,
    code: Text,
    terminal: Bool,
    direct: Text
}

fn location(source: Text, offset: Int) -> Text {
    var line = 1
    var column = 1
    var i = 0
    while i < offset {
        c = byte_at(source, i)
        if line_break(source, i) {
            if c != 10 or i == 0 or byte_at(source, i - 1) != 13 {
                set line = line + 1
            }
            set column = 1
        } else if c < 128 or c >= 192 {
            set column = column + 1
        }
        set i = i + 1
    }
    return text(line) + ":" + text(column) + "  "
}

fn line_break(s: Text, i: Int) -> Bool {
    c = byte_at(s, i)
    if c == 10 or c == 13 or c == 194 and byte_at(s, i + 1) == 133 {
        return true
    }
    return c == 226 and byte_at(s, i + 1) == 128 and (byte_at(s, i + 2) == 168 or byte_at(s, i + 2) == 169)
}

fn digit(c: Int) -> Bool {
    return c >= 48 and c <= 57
}

fn letter(c: Int) -> Bool {
    return c == 95 or c >= 65 and c <= 90 or c >= 97 and c <= 122
}

fn space_width(s: Text, i: Int) -> Int {
    a = byte_at(s, i)
    if a == 32 or a >= 9 and a <= 13 {
        return 1
    }
    if a < 128 or i + 1 >= byte_count(s) {
        return 0
    }
    b = byte_at(s, i + 1)
    if a == 194 and (b == 133 or b == 160) {
        return 2
    }
    if i + 2 >= byte_count(s) {
        return 0
    }
    c = byte_at(s, i + 2)
    if a == 225 and b == 154 and c == 128 or a == 227 and b == 128 and c == 128 {
        return 3
    }
    if a == 226 and (b == 128 and (c <= 138 or c == 168 or c == 169 or c == 175) or b == 129 and c == 159) {
        return 3
    }
    return 0
}

fn escaped(c: Int) -> Int {
    if c == 110 {
        return 10
    }
    if c == 114 {
        return 13
    }
    if c == 116 {
        return 9
    }
    if c == 34 or c == 92 {
        return c
    }
    return -1
}

fn string_end(s: Text, start: Int) -> Int {
    var i = start + 1
    while i < byte_count(s) {
        c = byte_at(s, i)
        if c == 34 {
            return i + 1
        }
        if line_break(s, i) {
            fail(location(s, start) + "UnterminatedString  Text cannot span lines")
        }
        if c == 92 {
            set i = i + 1
            if i == byte_count(s) or escaped(byte_at(s, i)) < 0 {
                fail(location(s, i - 1) + "InvalidEscape  Unknown escape in text")
            }
        }
        set i = i + 1
    }
    fail(location(s, start) + "UnterminatedString  Expected a closing quote")
}

fn single_symbol(c: Int) -> Bool {
    return c == 37 or c >= 40 and c <= 47 or c == 58 or c >= 60 and c <= 62 or c == 91 or c == 93 or c == 123 or c == 125
}

fn symbol_end(s: Text, i: Int) -> Int {
    a = byte_at(s, i)
    if i + 1 < byte_count(s) {
        b = byte_at(s, i + 1)
        if a == 47 and (b == 47 or b == 42) or a == 42 and b == 47 {
            fail(location(s, i) + "CommentsUnsupported  Hellfire has no comments")
        }
        if a == 45 and b == 62 or b == 61 and (a == 33 or a == 60 or a == 61 or a == 62) {
            return i + 2
        }
    }
    if single_symbol(a) {
        return i + 1
    }
    fail(location(s, i) + "UnexpectedCharacter  Expected a Hellfire token")
}

fn token_cache(size: Int) -> List<Int> {
    if size < 512 {
        return []
    }
    return check_fill(ir_min(4096, size / 16), -1)
}

fn token_slot(first: Int, last: Int, width: Int, count: Int) -> Int {
    return (first * 131 + last * 31 + width % 4096) % count
}

fn scan(source: Text) -> File {
    var tokens: List<Text> = []
    var offsets: List<Int> = []
    var i = 0
    size = byte_count(source)
    var recent = token_cache(size)
    while i < size {
        spaces = space_width(source, i)
        if spaces > 0 {
            set i = i + spaces
        } else {
            first = byte_at(source, i)
            start = i
            if letter(first) {
                set i = i + 1
                while i < size and (letter(byte_at(source, i)) or digit(byte_at(source, i))) {
                    set i = i + 1
                }
            } else if digit(first) {
                set i = i + 1
                while i < size and digit(byte_at(source, i)) {
                    set i = i + 1
                }
            } else if first == 34 {
                set i = string_end(source, i)
            } else {
                set i = symbol_end(source, i)
            }
            var prior = -1
            if len(recent) > 0 {
                width = i - start
                slot = token_slot(first, byte_at(source, i - 1), width, len(recent))
                at = recent[slot]
                if at >= 0 and byte_count(tokens[at]) == width and native_prefix_at(source, start, tokens[at]) {
                    set prior = at
                } else {
                    set recent = put(recent, slot, len(tokens))
                }
            }
            if prior < 0 {
                set tokens = append(tokens, slice(source, start, i))
            } else {
                set tokens = append(tokens, tokens[prior])
            }
            set offsets = append(offsets, start)
        }
    }
    set tokens = append(tokens, "")
    set offsets = append(offsets, size)
    return File(source, tokens, offsets)
}

fn word(file: File, i: Int) -> Text {
    if i >= len(file.tokens) {
        return ""
    }
    return file.tokens[i]
}

fn token_start(file: File, i: Int) -> Int {
    if i >= len(file.tokens) {
        return byte_count(file.source)
    }
    return file.offsets[i]
}

fn diagnostic(file: File, i: Int, message: Text) -> Text {
    return location(file.source, token_start(file, i)) + message
}

fn need(file: File, i: Int, expected: Text) -> Int {
    actual = word(file, i)
    if actual == "" {
        fail(diagnostic(file, i, "UnexpectedEnd  Expected '" + expected + "'"))
    }
    if actual != expected {
        fail(diagnostic(file, i, "UnexpectedToken  Expected '" + expected + "', found '" + actual + "'"))
    }
    return i + 1
}

fn native_text_result(s: Text) -> Bool {
    return s == "text" or s == "slice" or s == "text_lower" or s == "text_upper" or s == "text_fold" or s == "text_nfc" or s == "text_nfd" or s == "text_nfkc" or s == "text_nfkd" or s == "text_trim" or s == "text_repeat" or s == "text_join"
}

fn intrinsic(s: Text) -> Bool {
    if s == "len" or s == "put" or s == "append" or s == "byte_count" or s == "byte_at" or s == "fail" or s == "reserve" {
        return true
    }
    return s == "text_find" or s == "text_find_from" or s == "text_matches_at" or s == "text_filter" or native_text_result(s)
}

fn reserved(s: Text) -> Bool {
    if intrinsic(s) or s == "record" or s == "fn" or s == "return" or s == "var" or s == "set" or s == "if" or s == "else" or s == "while" {
        return true
    }
    if s == "Int" or s == "Bool" or s == "Text" or s == "List" or s == "true" or s == "false" or s == "and" or s == "or" or s == "not" {
        return true
    }
    return s == "state" or s == "step" or s == "next" or s == "emit" or s == "invariant" or s == "scenario" or s == "choose" or s == "in" or s == "do" or s == "expect" or s == "simulate" or s == "depth" or s == "futures" or s == "event" or s == "when"
}

fn identifier(file: File, i: Int) -> Text {
    value = word(file, i)
    if value == "" or not letter(byte_at(value, 0)) {
        fail(diagnostic(file, i, "ExpectedName  Expected an identifier"))
    }
    if reserved(value) {
        fail(diagnostic(file, i, "ReservedName  '" + value + "' is reserved"))
    }
    return value
}

fn type_at(file: File, start: Int) -> TypeRead {
    var i = start
    var kind = ""
    var count = 0
    while word(file, i) == "List" {
        set count = count + 1
        if count > 64 {
            fail(diagnostic(file, start, "NestingLimit  List type is too deeply nested"))
        }
        set i = need(file, i + 1, "<")
        set kind = kind + "List<"
    }
    item = word(file, i)
    if item == "" or not letter(byte_at(item, 0)) {
        fail(diagnostic(file, i, "ExpectedType  Expected a type name"))
    }
    set i = i + 1
    set kind = kind + item
    while count > 0 {
        set i = need(file, i, ">")
        set kind = kind + ">"
        set count = count - 1
    }
    return TypeRead(kind, i)
}

fn slot_of(bindings: List<Binding>, name: Text) -> Int {
    var i = len(bindings)
    while i > 0 {
        set i = i - 1
        if bindings[i].name == name {
            return i
        }
    }
    return -1
}

fn read_definition(file: File, start: Int, imported: Bool) -> Definition {
    shape = word(file, start) == "record"
    if not shape and word(file, start) != "fn" {
        fail(diagnostic(file, start, "ExpectedDeclaration  Native programs contain functions and records"))
    }
    name = identifier(file, start + 1)
    var fields: List<Binding> = []
    var close = ")"
    var open = "("
    if shape {
        set open = "{"
        set close = "}"
    }
    var i = need(file, start + 2, open)
    if word(file, i) != close {
        var more = true
        while more {
            key = identifier(file, i)
            if slot_of(fields, key) >= 0 {
                fail(diagnostic(file, i, "DuplicateName  '" + key + "' is already declared"))
            }
            kind = type_at(file, need(file, i + 1, ":"))
            set fields = append(fields, Binding(key, kind.kind, false, i, true, 0))
            set i = kind.after
            set more = word(file, i) == ","
            if more {
                set i = i + 1
            }
        }
    }
    set i = need(file, i, close)
    if shape {
        return Definition(name, fields, name, true, start, i, i, len(fields) > 0 and len(fields) <= 63)
    }
    if len(fields) > 255 {
        fail(diagnostic(file, start, "LocalLimit  A function can have up to 255 live bindings"))
    }
    result = type_at(file, need(file, i, "->"))
    body = result.after
    if imported {
        return Definition(name, fields, result.kind, false, start, body, body, false)
    }
    set i = need(file, body, "{")
    var nesting = 1
    while nesting != 0 {
        symbol = word(file, i)
        if symbol == "" {
            fail(diagnostic(file, body, "UnexpectedEnd  Missing closing brace in '" + name + "'"))
        }
        if symbol == "{" {
            set nesting = nesting + 1
        }
        if symbol == "}" {
            set nesting = nesting - 1
        }
        set i = i + 1
    }
    return Definition(name, fields, result.kind, false, start, body, i, false)
}

fn lookup(definitions: List<Definition>, name: Text) -> Int {
    var i = 0
    while i < len(definitions) {
        if definitions[i].name == name {
            return i
        }
        set i = i + 1
    }
    return -1
}

fn check_hash(name: Text, size: Int) -> Int {
    var hash = 0
    var i = 0
    while i < byte_count(name) {
        set hash = (hash * 131 + byte_at(name, i)) % 36028797018963968
        set i = i + 1
    }
    return hash % size
}

fn has_id(items: List<Int>, item: Int) -> Bool {
    var i = 0
    while i < len(items) {
        if items[i] == item {
            return true
        }
        set i = i + 1
    }
    return false
}

fn check_fill(size: Int, value: Int) -> List<Int> {
    var values: List<Int> = []
    while len(values) < size {
        set values = append(values, value)
    }
    return values
}

fn native_slot(definitions: List<Definition>, slots: List<Int>, name: Text) -> Int {
    var at = check_hash(name, len(slots))
    while slots[at] >= 0 and definitions[slots[at]].name != name {
        set at = (at + 1) % len(slots)
    }
    return at
}

fn native_slots(definitions: List<Definition>) -> List<Int> {
    if len(definitions) < 24 {
        return []
    }
    var slots = check_fill(len(definitions) * 3 + 1, -1)
    var i = 0
    while i < len(definitions) {
        at = native_slot(definitions, slots, definitions[i].name)
        if slots[at] < 0 {
            set slots = put(slots, at, i)
        }
        set i = i + 1
    }
    return slots
}

fn native_lookup(program: Program, name: Text) -> Int {
    if len(program.slots) == 0 {
        return lookup(program.definitions, name)
    }
    return program.slots[native_slot(program.definitions, program.slots, name)]
}

fn list_type(kind: Text) -> Bool {
    return byte_count(kind) > 5 and byte_at(kind, 4) == 60
}

fn element(kind: Text) -> Text {
    return slice(kind, 5, byte_count(kind) - 1)
}

fn needs_element(kind: Text) -> Bool {
    var base = kind
    while list_type(base) {
        set base = element(base)
    }
    return base == "?"
}

fn scalar(kind: Text) -> Bool {
    return kind == "Int" or kind == "Bool"
}

fn require_type(program: Program, position: Int, kind: Text) -> Text {
    var base = kind
    while list_type(base) {
        set base = element(base)
    }
    if not scalar(base) and base != "Text" {
        index = native_lookup(program, base)
        if index < 0 or not program.definitions[index].shape {
            fail(diagnostic(program.file, position, "UnknownType  No type named '" + base + "'"))
        }
    }
    return kind
}

fn analyze(file: File) -> Program {
    return analyze_file(file, false)
}

fn native_layouts(program: Program) -> Program {
    return native_exposed_layouts(program, "!")
}

fn native_exposed_layouts(program: Program, export: Text) -> Program {
    var pending: List<Text> = []
    var i = 0
    while i < len(program.definitions) {
        d = program.definitions[i]
        if not d.shape and (d.body == d.end or export == "" or d.name == export) {
            set pending = append(pending, d.result)
            var j = 0
            while j < len(d.fields) {
                set pending = append(pending, d.fields[j].kind)
                set j = j + 1
            }
        }
        set i = i + 1
    }
    if len(pending) == 0 {
        return program
    }
    var definitions = program.definitions
    var seen = check_fill(len(definitions), 0)
    set i = 0
    while i < len(pending) {
        var kind = pending[i]
        while list_type(kind) {
            set kind = element(kind)
        }
        at = native_lookup(program, kind)
        if at >= 0 and seen[at] == 0 {
            set seen = put(seen, at, 1)
            d = definitions[at]
            set definitions = put(definitions, at, Definition(d.name, d.fields, d.result, d.shape, d.start, d.body, d.end, false))
            var j = 0
            while j < len(d.fields) {
                set pending = append(pending, d.fields[j].kind)
                set j = j + 1
            }
        }
        set i = i + 1
    }
    return Program(program.file, definitions, program.slots, program.raw_literals, program.tables, [])
}

fn native_field_offset(layout: Definition, slot: Int) -> Int {
    if layout.compact {
        return 32 + slot * 8
    }
    return 32 + slot * 16
}

fn analyze_file(file: File, allow_host: Bool) -> Program {
    var definitions: List<Definition> = []
    var slots: List<Int> = []
    var i = 0
    while word(file, i) != "" {
        imported = allow_host and word(file, i) == "host" and word(file, i + 1) == "fn"
        if imported {
            set i = i + 1
        }
        item = read_definition(file, i, imported)
        var duplicate = len(slots) == 0 and lookup(definitions, item.name) >= 0
        if len(slots) != 0 {
            at = native_slot(definitions, slots, item.name)
            set duplicate = slots[at] >= 0
            set slots = put(slots, at, len(definitions))
        }
        if duplicate {
            fail(diagnostic(file, i + 1, "DuplicateName  '" + item.name + "' is already declared"))
        }
        set definitions = append(definitions, item)
        if len(definitions) >= 24 and len(definitions) * 2 >= len(slots) {
            set slots = native_slots(definitions)
        }
        set i = item.end
    }
    if i == 0 {
        fail(diagnostic(file, 0, "EmptyProgram  Expected at least one declaration"))
    }
    program = native_unit(file, definitions, slots)
    set i = 0
    while i < len(definitions) {
        fn_def = definitions[i]
        checked_result = require_type(program, fn_def.start + 1, fn_def.result)
        var j = 0
        while j < len(fn_def.fields) {
            param = fn_def.fields[j]
            checked_param = require_type(program, param.position + 2, param.kind)
            if not fn_def.shape and native_lookup(program, param.name) >= 0 {
                fail(diagnostic(file, param.position, "Shadowing  Parameter '" + param.name + "' hides a declaration"))
            }
            set j = j + 1
        }
        set i = i + 1
    }
    if allow_host {
        return native_layouts(program)
    }
    return program
}

fn immediate(n: Int) -> Text {
    return ir_immediate("x0", n)
}

fn int_literal(file: File, position: Int) -> Int {
    token = word(file, position)
    var i = 0
    var value = 0
    while i < byte_count(token) {
        d = byte_at(token, i) - 48
        if value > 922337203685477580 or value == 922337203685477580 and d > 7 {
            fail(diagnostic(file, position, "IntegerOutOfRange  Maximum literal is 9223372036854775807. Write the minimum Int as `-9223372036854775807 - 1`"))
        }
        set value = value * 10 + d
        set i = i + 1
    }
    return value
}

fn text_literal(token: Text, position: Int) -> Text {
    var i = 1
    var data = ""
    var count = 0
    while i + 1 < byte_count(token) {
        var value = byte_at(token, i)
        if value == 92 {
            set i = i + 1
            set value = escaped(byte_at(token, i))
        }
        if count % 32 == 0 {
            set data = data + "\n.byte "
        } else {
            set data = data + ","
        }
        set data = data + text(value)
        set count = count + 1
        set i = i + 1
    }
    return "literal_" + text(position) + ":\n.quad -1,0," + text(count) + "," + text(count) + data
}

fn push() -> Text {
    return "str x0, [sp, #-16]!\n"
}

fn pop(reg: Int) -> Text {
    return "ldr x" + text(reg) + ", [sp], #16\n"
}

fn arguments(count: Int) -> Text {
    if count <= 1 {
        return ""
    }
    var i = count - 1
    var code = "mov x" + text(i) + ", x0\n"
    while i > 0 {
        set i = i - 1
        set code = code + pop(i)
    }
    return code
}

fn access(op: Text, slot: Int) -> Text {
    offset = text((slot + 1) * 16)
    if slot < 16 {
        return op + " x0, [x29, #-" + offset + "]\n"
    }
    return "sub x9, x29, #" + offset + "\n" + op + " x0, [x9]\n"
}

fn native_invoke(symbol: Text, count: Int, temps: List<Bool>) -> Text {
    var i = 0
    var release = ""
    while i < len(temps) {
        if temps[i] {
            set release = release + "ldr x0, [sp, #" + text((count - i) * 16) + "]\nbl _gi_drop\n"
        }
        set i = i + 1
    }
    if release == "" and count <= 8 {
        return arguments(count) + "bl " + symbol + "\n"
    }
    var extra = 0
    var code = push()
    if count > 8 {
        set extra = (count - 7) / 2 * 16
        set code = code + "sub sp, sp, #" + text(extra) + "\n"
    }
    set i = 0
    while i < count {
        offset = extra + (count - i - 1) * 16
        if i < 8 {
            set code = code + "ldr x" + text(i) + ", [sp, #" + text(offset) + "]\n"
        } else {
            set code = code + "ldr x9, [sp, #" + text(offset) + "]\nstr x9, [sp, #" + text((i - 8) * 8) + "]\n"
        }
        set i = i + 1
    }
    set code = code + "bl " + symbol + "\n"
    if extra > 0 {
        set code = code + "add sp, sp, #" + text(extra) + "\n"
    }
    if release != "" {
        set code = code + push() + release + pop(0)
    }
    return code + "add sp, sp, #" + text(count * 16) + "\n"
}

fn pointer_flag(kind: Text) -> Text {
    if scalar(kind) {
        return "0"
    }
    return "1"
}

fn append_flag(kind: Text, list_item: Bool) -> Text {
    if list_item and scalar(kind) {
        return "2"
    }
    return pointer_flag(kind)
}

fn append_value(kind: Text, list_item: Bool) -> Text {
    return "mov x1, x0\n" + pop(0) + "mov x2, #" + append_flag(kind, list_item) + "\nbl _gi_append\n"
}

fn cleanup(locals: List<Binding>, start: Int, moved: Int) -> Text {
    var i = len(locals)
    var code = ""
    while i > start {
        set i = i - 1
        if i != moved and not scalar(locals[i].kind) and not locals[i].borrowed {
            set code = code + access("ldr", i) + "bl _gi_drop\n"
        }
    }
    return code
}

fn finish(locals: List<Binding>, moved: Int) -> Text {
    release = cleanup(locals, 0, moved)
    var code = ""
    if release != "" {
        set code = push() + release + pop(0)
    }
    return code + "mov sp, x29\nldp x29, x30, [sp], #16\nret\n"
}

fn match_type(file: File, position: Int, expected: Text, actual: Text) -> Text {
    if expected == actual or expected == "?" {
        return actual
    }
    if actual == "?" {
        return expected
    }
    if list_type(expected) and list_type(actual) {
        return "List<" + match_type(file, position, element(expected), element(actual)) + ">"
    }
    fail(diagnostic(file, position, "TypeMismatch  Expected " + expected + ", found " + actual))
}

fn reverse_comparison(op: Text) -> Text {
    if op == "<" {
        return ">"
    }
    if op == ">" {
        return "<"
    }
    if op == "<=" {
        return ">="
    }
    if op == ">=" {
        return "<="
    }
    return op
}

fn comparison_operator(op: Text) -> Bool {
    level = precedence(op)
    return level == 3 or level == 4
}

fn precedence(op: Text) -> Int {
    if op == "or" {
        return 1
    }
    if op == "and" {
        return 2
    }
    if op == "==" or op == "!=" {
        return 3
    }
    if op == "<" or op == ">" or op == "<=" or op == ">=" {
        return 4
    }
    if op == "+" or op == "-" {
        return 5
    }
    if op == "*" or op == "/" or op == "%" {
        return 6
    }
    return 0
}

fn overflow_branch() -> Text {
    return "b.vc 1f\nb _gi_overflow\n1:\n"
}

fn arithmetic(op: Text, left: Text, right: Text) -> Text {
    pair = left + ", " + right + "\n"
    if op == "+" {
        return "adds x0, " + pair + overflow_branch()
    }
    if op == "-" {
        return "subs x0, " + pair + overflow_branch()
    }
    if op == "*" {
        return "smulh x9, " + pair + "mul x0, " + pair + "cmp x9, x0, asr #63\nb.eq 1f\nb _gi_overflow\n1:\n"
    }
    checks = "cbnz " + right + ", 1f\nb _gi_divide_zero\n1:\ncmn " + right + ", #1\nb.ne 2f\nnegs x9, " + left + "\n" + overflow_branch() + "2:\n"
    if op == "%" {
        return checks + "sdiv x9, " + pair + "msub x0, x9, " + right + ", " + left + "\n"
    }
    return checks + "sdiv x0, " + pair
}

fn condition_code(op: Text) -> Text {
    if op == "==" {
        return "eq"
    }
    if op == "!=" {
        return "ne"
    }
    if op == "<" {
        return "lt"
    }
    if op == "<=" {
        return "le"
    }
    if op == ">" {
        return "gt"
    }
    return "ge"
}

fn fold_int(after: Int, number: Int) -> Expr {
    return Expr("Int", after, immediate(number), "", false, [], true, number)
}

fn fold_bool(after: Int, result: Bool) -> Expr {
    if result {
        return Expr("Bool", after, "mov x0, #1\n", "", false, [], true, 1)
    }
    return Expr("Bool", after, "mov x0, #0\n", "", false, [], true, 0)
}

fn fold_compare(op: Text, left: Int, right: Int) -> Bool {
    if op == "==" {
        return left == right
    }
    if op == "!=" {
        return left != right
    }
    if op == "<" {
        return left < right
    }
    if op == "<=" {
        return left <= right
    }
    if op == ">" {
        return left > right
    }
    return left >= right
}

fn integer_defined(op: Text, left: Int, right: Int) -> Bool {
    maximum = 9223372036854775807
    minimum = -maximum - 1
    if op == "+" {
        return not (right > 0 and left > maximum - right or right < 0 and left < minimum - right)
    }
    if op == "-" {
        return not (right < 0 and left > maximum + right or right > 0 and left < minimum + right)
    }
    if op == "*" {
        if left > 0 {
            return right <= maximum / left and right >= minimum / left
        }
        if left == -1 {
            return right != minimum
        }
        if left < -1 {
            return right <= minimum / left and right >= maximum / left
        }
        return true
    }
    return (op == "/" or op == "%") and right != 0 and not (left == minimum and right == -1)
}

fn integer_result(op: Text, left: Int, right: Int) -> Int {
    if op == "+" {
        return left + right
    }
    if op == "-" {
        return left - right
    }
    if op == "*" {
        return left * right
    }
    if op == "/" {
        return left / right
    }
    return left % right
}

fn binary_type(file: File, position: Int, op: Text, rank: Int, kind: Text) -> Text {
    if rank <= 2 {
        return match_type(file, position, "Bool", kind)
    }
    if op == "+" and kind == "Text" {
        return "Text"
    }
    if rank == 3 {
        if needs_element(kind) {
            fail(diagnostic(file, position, "UnknownElementType  Give one of the lists a concrete type"))
        }
        return "Bool"
    }
    if kind != "Int" {
        fail(diagnostic(file, position, "TypeMismatch  Operator '" + op + "' requires integers"))
    }
    if rank == 4 {
        return "Bool"
    }
    return "Int"
}

fn binary(file: File, left: Expr, right: Expr, generate: Bool) -> Expr {
    position = left.after
    op = word(file, position)
    kind = match_type(file, position, left.kind, right.kind)
    rank = precedence(op)
    result = binary_type(file, position, op, rank, kind)
    if not generate {
        return native_value(result, right.after, "")
    }
    if rank <= 2 {
        if left.constant {
            if op == "and" and left.number == 0 or op == "or" and left.number == 1 {
                return fold_bool(right.after, left.number == 1)
            }
            return right
        }
        if right.constant and (op == "and" and right.number == 1 or op == "or" and right.number == 0) {
            return native_value("Bool", right.after, left.code)
        }
        label = "Lshort" + text(position)
        var branch = "cbnz"
        if op == "or" {
            set branch = "cbz"
        }
        return native_value(result, right.after, left.code + branch + " x0, 1f\nb " + label + "\n1:\n" + right.code + label + ":\n")
    }
    if op == "+" and kind == "Text" {
        return native_concat(left, right)
    }
    pair = left.code + push() + right.code
    code = pair + pop(1)
    if rank == 3 and not scalar(kind) {
        if left.loan != "" and right.loan != "" {
            var compare = "bl _gi_borrow_equal\n"
            if kind == "Text" {
                set compare = "bl _gi_borrow_text_equal\n"
            }
            if op == "!=" {
                set compare = compare + "eor x0, x0, #1\n"
            }
            return native_value("Bool", right.after, left.loan + push() + right.loan + pop(1) + compare)
        }
        var equal = "bl _gi_equal\n"
        if kind == "Text" {
            set equal = "bl _gi_text_equal\n"
        }
        if op == "!=" {
            set equal = equal + "eor x0, x0, #1\n"
        }
        return native_value("Bool", right.after, code + equal)
    }
    if left.constant and right.constant {
        if rank == 3 or rank == 4 {
            return fold_bool(right.after, fold_compare(op, left.number, right.number))
        }
        if integer_defined(op, left.number, right.number) {
            return fold_int(right.after, integer_result(op, left.number, right.number))
        }
    }
    if rank > 4 {
        if left.constant and (op == "+" and left.number == 0 or op == "*" and left.number == 1) {
            return right
        }
        if right.constant and ((op == "+" or op == "-") and right.number == 0 or (op == "*" or op == "/") and right.number == 1) {
            return native_value("Int", right.after, left.code)
        }
    }
    if rank == 3 or rank == 4 {
        return native_value("Bool", right.after, code + "cmp x1, x0\ncset x0, " + condition_code(op) + "\n")
    }
    return native_value("Int", right.after, code + arithmetic(op, "x1", "x0"))
}

fn native_fixed(parts: List<Expr>) -> Bool {
    if len(parts) == 0 or len(parts) > 32 {
        return false
    }
    var i = 0
    while i < len(parts) {
        item = parts[i]
        if not scalar(item.kind) and not item.stable {
            return false
        }
        set i = i + 1
    }
    return true
}

fn native_local_only(file: File, name: Text, value: Expr, used: Int) -> Bool {
    if value.kind == "Text" or not native_fixed(value.parts) {
        return false
    }
    return native_projections(file, name, value.after, list_type(value.kind), used + len(value.parts))
}

fn native_projections(file: File, name: Text, after: Int, list: Bool, occupied: Int) -> Bool {
    var slots = occupied
    var level = 1
    var i = after
    while level > 0 and slots <= 255 {
        token = word(file, i)
        if token == "" {
            return false
        }
        if token == "{" {
            set level = level + 1
        } else if token == "}" {
            set level = level - 1
        } else if token == "=" {
            set slots = slots + 1
        } else if token == name and word(file, i - 1) != "." {
            next_token = word(file, i + 1)
            projection = list and next_token == "[" or not list and next_token == "."
            length = list and next_token == ")" and word(file, i - 1) == "(" and word(file, i - 2) == "len"
            if not projection and not length {
                return false
            }
        }
        set i = i + 1
    }
    return slots <= 255
}

fn native_parts(parts: List<Expr>, store: Bool) -> Text {
    var code = ""
    var i = 0
    while i < len(parts) {
        item = parts[i]
        if scalar(item.kind) {
            set code = code + item.code
        } else {
            set code = code + item.loan
        }
        if store {
            set code = code + push()
        }
        set i = i + 1
    }
    return code
}

fn native_record_mask(fields: List<Binding>) -> Int {
    var mask = 0
    var i = len(fields)
    while i > 0 {
        set i = i - 1
        set mask = mask * 2
        if not scalar(fields[i].kind) {
            set mask = mask + 1
        }
    }
    return mask
}

fn native_pack_words(parts: List<Expr>, setup: Text) -> Text {
    width = (len(parts) + 1) / 2 * 16
    var i = 0
    var code = ""
    if width <= 256 {
        set code = parts[0].code + "str x0, [sp, #-" + text(width) + "]!\n"
        set i = 1
    } else {
        set code = "sub sp, sp, #" + text(width) + "\n"
    }
    while i < len(parts) {
        set code = code + parts[i].code + "str x0, [sp, #" + text(i * 8) + "]\n"
        set i = i + 1
    }
    return code + setup + "add sp, sp, #" + text(width) + "\n"
}

fn native_pack_record(d: Definition, args: List<Expr>) -> Text {
    width = len(d.fields)
    args_code = immediate(native_record_mask(d.fields)) + "mov x1, x0\nmov x0, #" + text(width) + "\n"
    if d.compact {
        return native_pack_words(args, args_code + "bl _gi_pack_record8\n")
    }
    return native_pack_words(args, args_code + "bl _gi_pack_fields8\n")
}

fn native_indexed(width: Int, base: Text) -> Text {
    guard = "cmp x0, #" + text(width) + "\nb.lo 1f\nb _gi_bounds\n1:\n"
    return guard + base + "mov x1, #16\nmul x0, x0, x1\nsub x9, x9, x0\nldr x0, [x9]\n"
}

fn builtin_type(file: File, start: Int, args: List<Expr>) -> Text {
    name = word(file, start)
    var count = 1
    if name == "byte_at" or name == "append" or name == "reserve" or name == "text_find" or name == "text_repeat" or name == "text_join" or name == "text_filter" {
        set count = 2
    }
    if name == "slice" or name == "put" or name == "text_find_from" or name == "text_matches_at" {
        set count = 3
    }
    if len(args) != count {
        fail(diagnostic(file, start, "Arity  '" + name + "' expects " + text(count) + " arguments"))
    }
    first = args[0].kind
    if name == "text_find" or name == "text_find_from" or name == "text_matches_at" {
        if first != "Text" or args[1].kind != "Text" or count == 3 and args[2].kind != "Int" {
            fail(diagnostic(file, start, "TypeMismatch  Expected two texts and an integer for the optional offset"))
        }
        if name == "text_matches_at" {
            return "Bool"
        }
        return "Int"
    }
    if name == "text_join" or name == "text_filter" {
        if first != "List<Text>" or args[1].kind != "Text" {
            fail(diagnostic(file, start, "TypeMismatch  " + name + " requires List<Text> and Text"))
        }
        if name == "text_filter" {
            return "List<Int>"
        }
        return "Text"
    }
    if name == "reserve" {
        if not list_type(first) or args[1].kind != "Int" {
            fail(diagnostic(file, start, "TypeMismatch  reserve requires a list and an integer capacity"))
        }
        if needs_element(first) {
            fail(diagnostic(file, start, "UnknownElementType  Give the reserved list a concrete type"))
        }
        return first
    }
    if name == "text" {
        if not scalar(first) {
            fail(diagnostic(file, start, "TypeMismatch  text accepts Int or Bool"))
        }
        return "Text"
    }
    if name == "len" {
        if first != "Text" and not list_type(first) {
            fail(diagnostic(file, start, "TypeMismatch  len requires a list or text"))
        }
        return "Int"
    }
    if name == "append" or name == "put" {
        if not list_type(first) {
            fail(diagnostic(file, start, "TypeMismatch  '" + name + "' needs a list"))
        }
        if name == "put" and args[1].kind != "Int" {
            fail(diagnostic(file, start, "TypeMismatch  List indices are integers"))
        }
        inner = match_type(file, start, element(first), args[count - 1].kind)
        return "List<" + inner + ">"
    }
    if first != "Text" or count > 1 and args[1].kind != "Int" or count > 2 and args[2].kind != "Int" {
        fail(diagnostic(file, start, "TypeMismatch  Expected text followed by integer offsets"))
    }
    if native_text_result(name) {
        return "Text"
    }
    return "Int"
}

fn builtin_call(program: Program, start: Int, args: List<Expr>, after: Int, code: Text, result: Text) -> Expr {
    file = program.file
    name = word(file, start)
    count = len(args)
    first = args[0].kind
    if name == "text_find" or name == "text_find_from" or name == "text_matches_at" {
        var symbol = "_gi_text_find"
        borrowed = args[0].loan != "" and args[1].loan != ""
        if borrowed {
            set symbol = "_gi_borrow_find"
        }
        if name == "text_matches_at" {
            set symbol = "_gi_text_matches_at"
            if borrowed {
                set symbol = "_gi_borrow_matches"
            }
        }
        var load = code
        if borrowed {
            set load = args[0].loan + push() + args[1].loan
            if count == 3 {
                set load = load + push() + args[2].code
            }
            set load = load + arguments(count)
        }
        if count == 2 {
            set load = load + "mov x2, #0\n"
        }
        return native_value(result, after, load + "bl " + symbol + "\n")
    }
    if name == "text_filter" {
        if args[0].loan != "" and args[1].loan != "" {
            load = args[0].loan + push() + args[1].loan + "mov x1, x0\n" + pop(0)
            return native_value(result, after, load + "bl _gi_borrow_filter\n")
        }
        return native_value(result, after, code + "bl _gi_text_filter\n")
    }
    if name == "reserve" {
        return native_value(result, after, code + "mov x2, #" + append_flag(element(first), true) + "\nbl _gi_reserve\n")
    }
    if name == "text" {
        if first == "Int" {
            return Expr(result, after, code + "bl _gi_text_int\n", "", false, args, false, 0)
        }
        return native_value(result, after, code + "bl _gi_text_bool\n")
    }
    if name == "len" {
        if first != "Text" and native_fixed(args[0].parts) {
            parts = args[0].parts
            return native_value("Int", after, native_parts(parts, false) + immediate(len(parts)))
        }
        if args[0].loan != "" {
            if list_type(first) {
                return native_value("Int", after, args[0].loan + "ldr x0, [x0, #16]\n")
            }
            return native_value("Int", after, args[0].loan + "bl _gi_borrow_len\n")
        }
        return native_value("Int", after, code + "bl _gi_len\n")
    }
    if name == "append" or name == "put" {
        return native_value(result, after, code + "mov x" + text(count) + ", #" + append_flag(element(result), true) + "\nbl _gi_" + name + "\n")
    }
    if name == "slice" and native_pair_target(program, start + 2) == start {
        pairs = native_pair_data(word(file, start + 2))
        if len(pairs) > 0 {
            literal = native_address(native_literal_bytes(pairs, start + 2), 0)
            load = literal + push() + args[1].code + push() + args[2].code + arguments(3)
            return native_value("Text", after, load + "bl _gi_pair_slice\n")
        }
    }
    if args[0].loan != "" {
        if name == "byte_count" {
            return native_value("Int", after, args[0].loan + "ldr x0, [x0, #16]\n")
        }
        if name == "byte_at" {
            pair = args[0].loan + push() + args[1].code + pop(1)
            return native_value("Int", after, pair + "ldr x8, [x1, #16]\ncmp x0, x8\nb.lo 1f\nb _gi_bounds\n1:\nadd x9, x1, #32\nldrb w0, [x9, x0]\n")
        }
    }
    return native_value(result, after, code + "bl _gi_" + name + "\n")
}

fn call_expr(program: Program, locals: List<Binding>, start: Int, level: Int, context: Text, take: Bool) -> Expr {
    return native_call_expr(program, locals, start, level, context, take, true)
}

fn native_call_expr(program: Program, locals: List<Binding>, start: Int, level: Int, context: Text, take: Bool, generate: Bool) -> Expr {
    file = program.file
    name = word(file, start)
    index = native_lookup(program, name)
    if name == "fail" {
        fail(diagnostic(file, start, "InvalidCall  fail terminates a block"))
    }
    if index < 0 and not intrinsic(name) {
        fail(diagnostic(file, start, "UnknownFunction  No function or record named '" + name + "'"))
    }
    shape = index >= 0 and program.definitions[index].shape
    incremental = generate and shape and (len(program.definitions[index].fields) == 0 or len(program.definitions[index].fields) > 63)
    borrows = generate and index >= 0 and not shape and program.definitions[index].body != program.definitions[index].end
    var temporary: List<Bool> = []
    var i = start + 2
    var args: List<Expr> = []
    var code = ""
    if incremental {
        width = len(program.definitions[index].fields)
        if width == 0 {
            set code = "bl _gi_empty\n"
        } else {
            set code = immediate(width) + "bl _gi_tagged\n"
        }
    }
    if word(file, i) != ")" {
        var more = true
        while more {
            var expected = ""
            if index >= 0 and len(args) < len(program.definitions[index].fields) {
                set expected = program.definitions[index].fields[len(args)].kind
            }
            if len(args) == 0 and (name == "append" or name == "put" or name == "reserve") and list_type(context) {
                set expected = context
            }
            if len(args) == 0 and (name == "text_join" or name == "text_filter") {
                set expected = "List<Text>"
            }
            if (name == "append" and len(args) == 1 or name == "put" and len(args) == 2) and list_type(args[0].kind) {
                set expected = element(args[0].kind)
            }
            item = native_expression(program, locals, i, 1, level + 1, expected, generate)
            if expected != "" and item.kind != expected and not needs_element(expected) {
                fail(diagnostic(file, i, "TypeMismatch  Argument " + text(len(args) + 1) + " to '" + name + "' expects " + expected + ", found " + item.kind))
            }
            if incremental {
                set code = code + push() + item.code + append_value(item.kind, false)
            } else if generate and not shape {
                if len(args) > 0 {
                    set code = code + push()
                }
                if borrows and item.loan != "" {
                    set code = code + item.loan
                } else {
                    set code = code + item.code
                }
            }
            if borrows {
                set temporary = append(temporary, not scalar(item.kind) and item.loan == "")
            }
            set args = append(args, item)
            set i = item.after
            set more = word(file, i) == ","
            if more {
                set i = i + 1
            }
        }
    }
    after = need(file, i, ")")
    if index < 0 {
        result = builtin_type(file, start, args)
        if not generate {
            return native_value(result, after, "")
        }
        return builtin_call(program, start, args, after, code + arguments(len(args)), result)
    }
    fn_def = program.definitions[index]
    if len(args) != len(fn_def.fields) {
        fail(diagnostic(file, start, "Arity  '" + name + "' expects " + text(len(fn_def.fields)) + " arguments, found " + text(len(args))))
    }
    if shape {
        if generate and not incremental {
            set code = native_pack_record(fn_def, args)
        }
        return Expr(name, after, code, "", false, args, false, 0)
    }
    if not generate {
        return native_value(fn_def.result, after, "")
    }
    if borrows {
        if take or len(temporary) > 0 and temporary[0] and native_consumes(program, fn_def) {
            return native_value(fn_def.result, after, code + native_invoke("_go_" + name, len(args), put(temporary, 0, false)))
        }
    }
    return native_value(fn_def.result, after, code + native_invoke("_g_" + name, len(args), temporary))
}

fn list_expr(program: Program, locals: List<Binding>, start: Int, level: Int, expected: Text, generate: Bool) -> Expr {
    file = program.file
    var i = start + 1
    var kind = "?"
    if list_type(expected) {
        set kind = element(expected)
    }
    var code = ""
    if generate {
        set code = "bl _gi_empty\n"
    }
    var parts: List<Expr> = []
    var more = word(file, i) != "]"
    while more {
        item = native_expression(program, locals, i, 1, level + 1, kind, generate)
        if i == start + 1 {
            set kind = item.kind
        }
        set kind = match_type(file, i, kind, item.kind)
        if generate {
            set code = code + push() + item.code + append_value(kind, true)
        }
        if len(parts) < 33 {
            set parts = append(parts, item)
        }
        set i = item.after
        set more = word(file, i) == ","
        if more {
            set i = i + 1
        }
    }
    if generate and len(parts) > 0 and len(parts) <= 32 {
        var helper = "_gi_pack_refs8"
        if scalar(kind) {
            set helper = "_gi_pack_scalars8"
        }
        set code = native_pack_words(parts, immediate(len(parts)) + "bl " + helper + "\n")
    }
    return Expr("List<" + kind + ">", need(file, i, "]"), code, "", false, parts, false, 0)
}

fn primary(program: Program, locals: List<Binding>, start: Int, level: Int, expected: Text, generate: Bool) -> Expr {
    file = program.file
    token = word(file, start)
    if token == "" {
        fail(diagnostic(file, start, "UnexpectedEnd  Expected an expression"))
    }
    if token == "(" {
        inside = native_expression(program, locals, start + 1, 1, level + 1, expected, generate)
        return Expr(inside.kind, need(file, inside.after, ")"), inside.code, inside.loan, inside.stable, inside.parts, inside.constant, inside.number)
    }
    if token == "[" {
        return list_expr(program, locals, start, level, expected, generate)
    }
    if token == "not" or token == "-" {
        value = native_expression(program, locals, start + 1, 7, level + 1, "", generate)
        if token == "not" {
            flag = match_type(file, start, "Bool", value.kind)
            if not generate {
                return native_value(flag, value.after, "")
            }
            if value.constant {
                return fold_bool(value.after, value.number == 0)
            }
            return native_value(flag, value.after, value.code + "eor x0, x0, #1\n")
        }
        number = match_type(file, start, "Int", value.kind)
        if not generate {
            return native_value(number, value.after, "")
        }
        if value.constant and value.number != -9223372036854775807 - 1 {
            return fold_int(value.after, -value.number)
        }
        return native_value(number, value.after, value.code + "negs x0, x0\n" + overflow_branch())
    }
    if token == "true" or token == "false" {
        if not generate {
            return native_value("Bool", start + 1, "")
        }
        return fold_bool(start + 1, token == "true")
    }
    first = byte_at(token, 0)
    if first == 34 {
        if not generate {
            return native_view("Text", start + 1, true)
        }
        literal = native_address(text_literal(token, start), 0)
        return Expr("Text", start + 1, literal, literal, true, [], false, 0)
    }
    if digit(first) {
        value = int_literal(file, start)
        if not generate {
            return native_value("Int", start + 1, "")
        }
        return fold_int(start + 1, value)
    }
    if token == "len" and word(file, start + 1) == "(" and word(file, start + 3) == ")" {
        source_slot = slot_of(locals, word(file, start + 2))
        if source_slot >= 0 and locals[source_slot].width > 0 and list_type(locals[source_slot].kind) {
            if not generate {
                return native_value("Int", start + 4, "")
            }
            return fold_int(start + 4, locals[source_slot].width)
        }
    }
    if letter(first) and word(file, start + 1) == "(" {
        return native_call_expr(program, locals, start, level, expected, false, generate)
    }
    slot = slot_of(locals, token)
    if slot < 0 {
        name = identifier(file, start)
        fail(diagnostic(file, start, "UnknownName  No value named '" + name + "'"))
    }
    kind = locals[slot].kind
    if not generate {
        return native_view(kind, start + 1, not locals[slot].changeable)
    }
    if locals[slot].width > 0 {
        if list_type(kind) {
            index = native_expression(program, locals, need(file, start + 1, "["), 1, level + 1, "Int", generate)
            if index.kind != "Int" {
                fail(diagnostic(file, start + 1, "TypeMismatch  List indices are integers"))
            }
            base = "sub x9, x29, #" + text((slot + 1) * 16) + "\n"
            code = index.code + native_indexed(locals[slot].width, base)
            return native_reference(element(kind), need(file, index.after, "]"), code, true)
        }
        fields = program.definitions[native_lookup(program, kind)].fields
        key = identifier(file, need(file, start + 1, "."))
        member = slot_of(fields, key)
        if member < 0 {
            fail(diagnostic(file, start + 2, "UnknownField  No field '" + key + "' in " + kind))
        }
        return native_reference(fields[member].kind, start + 3, access("ldr", slot + member), true)
    }
    return native_reference(kind, start + 1, access("ldr", slot), not locals[slot].changeable)
}

fn postfix(program: Program, locals: List<Binding>, value: Expr, level: Int, generate: Bool) -> Expr {
    file = program.file
    if word(file, value.after) == "[" {
        if not list_type(value.kind) {
            fail(diagnostic(file, value.after, "TypeMismatch  Only a list can be indexed"))
        }
        if element(value.kind) == "?" {
            fail(diagnostic(file, value.after, "UnknownElementType  Give the indexed list a concrete type"))
        }
        index = native_expression(program, locals, value.after + 1, 1, level + 1, "Int", generate)
        if index.kind != "Int" {
            fail(diagnostic(file, value.after, "TypeMismatch  List indices are integers"))
        }
        if not generate {
            return native_view(element(value.kind), need(file, index.after, "]"), value.stable or native_fixed(value.parts))
        }
        if native_fixed(value.parts) {
            width = len(value.parts)
            base = "add x9, sp, #" + text((width - 1) * 16) + "\n"
            load = native_parts(value.parts, true) + index.code + native_indexed(width, base)
            release = "add sp, sp, #" + text(width * 16) + "\n"
            return native_reference(element(value.kind), need(file, index.after, "]"), load + release, true)
        }
        if value.loan != "" {
            address = value.loan + push() + index.code + "mov x1, x0\n" + pop(0) + "bl _gi_borrow_at\n"
            return native_reference(element(value.kind), need(file, index.after, "]"), address, value.stable)
        }
        access_code = value.code + push() + index.code + "mov x1, x0\n" + pop(0)
        return native_value(element(value.kind), need(file, index.after, "]"), access_code + "bl _gi_at\n")
    }
    type_index = native_lookup(program, value.kind)
    var slot = -1
    if type_index >= 0 {
        set slot = slot_of(program.definitions[type_index].fields, word(file, value.after + 1))
    }
    if slot < 0 {
        key = identifier(file, value.after + 1)
        if type_index < 0 {
            fail(diagnostic(file, value.after, "TypeMismatch  A field needs a record"))
        }
        fail(diagnostic(file, value.after + 1, "UnknownField  No field '" + key + "' in " + value.kind))
    }
    layout = program.definitions[type_index]
    fields = layout.fields
    if not generate {
        return native_view(fields[slot].kind, value.after + 2, value.stable or native_fixed(value.parts))
    }
    if native_fixed(value.parts) {
        width = len(value.parts)
        load = "ldr x0, [sp, #" + text((width - slot - 1) * 16) + "]\n"
        release = "add sp, sp, #" + text(width * 16) + "\n"
        return native_reference(fields[slot].kind, value.after + 2, native_parts(value.parts, true) + load + release, true)
    }
    if value.loan != "" {
        var address = value.loan
        if len(fields) <= 255 {
            set address = address + "ldr x0, [x0, #" + text(native_field_offset(layout, slot)) + "]\n"
        } else {
            set address = address + "mov x1, #" + text(slot) + "\nbl _gi_borrow_at\n"
        }
        return native_reference(fields[slot].kind, value.after + 2, address, value.stable)
    }
    return native_value(fields[slot].kind, value.after + 2, value.code + "mov x1, #" + text(slot) + "\nbl _gi_at\n")
}

fn expression(program: Program, locals: List<Binding>, start: Int, minimum: Int, level: Int, expected: Text) -> Expr {
    return native_expression(program, locals, start, minimum, level, expected, true)
}

fn native_expression(program: Program, locals: List<Binding>, start: Int, minimum: Int, level: Int, expected: Text, generate: Bool) -> Expr {
    file = program.file
    if level > 128 {
        fail(diagnostic(file, start, "NestingLimit  Expression exceeds 128 levels"))
    }
    var left = primary(program, locals, start, level, expected, generate)
    while word(file, left.after) == "." or word(file, left.after) == "[" {
        set left = postfix(program, locals, left, level, generate)
    }
    var rank = precedence(word(file, left.after))
    while rank >= minimum {
        var context = ""
        if rank == 3 {
            set context = left.kind
        }
        right = native_expression(program, locals, left.after + 1, rank + 1, level + 1, context, generate)
        set left = binary(file, left, right, generate)
        new_rank = precedence(word(file, left.after))
        if new_rank == rank and (rank == 3 or rank == 4) {
            fail(diagnostic(file, left.after, "ChainedComparison  Use 'and' to combine comparisons"))
        }
        set rank = new_rank
    }
    if expected != "" and list_type(expected) and needs_element(left.kind) {
        resolved = match_type(file, start, expected, left.kind)
        return Expr(resolved, left.after, left.code, left.loan, left.stable, left.parts, left.constant, left.number)
    }
    return left
}

fn assign(program: Program, locals: List<Binding>, start: Int, generate: Bool) -> Expr {
    file = program.file
    name = word(file, start + 1)
    slot = slot_of(locals, name)
    if slot < 0 or name == "" {
        key = identifier(file, start + 1)
        fail(diagnostic(file, start + 1, "UnknownName  No local named '" + key + "'"))
    }
    target = locals[slot]
    if not target.changeable {
        fail(diagnostic(file, start + 1, "ImmutableBinding  Only a 'var' local can be set"))
    }
    i = need(file, start + 2, "=")
    var store = ""
    if generate {
        set store = access("str", slot)
    }
    if target.kind == "Text" and word(file, i) == name and word(file, i + 1) == "+" {
        part = native_expression(program, locals, i + 2, 1, 0, "Text", generate)
        kind = match_type(file, i, "Text", part.kind)
        if not generate {
            return native_value(kind, part.after, "")
        }
        return native_value(kind, part.after, native_append_text(part, slot) + store)
    }
    if list_type(target.kind) and word(file, i) == "append" and word(file, i + 1) == "(" and word(file, i + 2) == name and word(file, i + 3) == "," {
        item = native_expression(program, locals, i + 4, 1, 0, element(target.kind), generate)
        following = word(file, item.after + 1)
        if word(file, item.after) == ")" and following != "[" and following != "." and precedence(following) == 0 {
            kind = match_type(file, i + 4, element(target.kind), item.kind)
            if not generate {
                return native_value(target.kind, item.after + 1, "")
            }
            if len(item.parts) > 0 and kind != "Text" and not list_type(kind) and program.definitions[native_lookup(program, kind)].compact {
                layout = program.definitions[native_lookup(program, kind)]
                parameters = immediate(native_record_mask(layout.fields)) + "mov x2, x0\nmov x1, #" + text(len(layout.fields)) + "\n"
                packed = native_pack_words(item.parts, parameters + access("ldr", slot) + "bl _gi_append_record8\n")
                return native_value(target.kind, item.after + 1, packed + store)
            }
            own = "mov x1, x0\n" + access("ldr", slot) + "mov x2, #" + append_flag(kind, true) + "\n"
            return native_value(target.kind, item.after + 1, item.code + own + "bl _gi_append\n" + store)
        }
    }
    if list_type(target.kind) and word(file, i) == "put" and word(file, i + 1) == "(" and word(file, i + 2) == name and word(file, i + 3) == "," {
        index = native_expression(program, locals, i + 4, 1, 0, "Int", generate)
        start_value = need(file, index.after, ",")
        item = native_expression(program, locals, start_value, 1, 0, element(target.kind), generate)
        following = word(file, item.after + 1)
        if word(file, item.after) == ")" and following != "[" and following != "." and precedence(following) == 0 {
            checked_index = match_type(file, i + 4, "Int", index.kind)
            kind = match_type(file, start_value, element(target.kind), item.kind)
            if not generate {
                return native_value(target.kind, item.after + 1, "")
            }
            own = "mov x2, x0\n" + pop(1) + access("ldr", slot) + "mov x3, #" + append_flag(kind, true) + "\n"
            return native_value(target.kind, item.after + 1, index.code + push() + item.code + own + "bl _gi_put\n" + store)
        }
    }
    value = native_expression(program, locals, i, 1, 0, target.kind, generate)
    kind = match_type(file, i, target.kind, value.kind)
    if not generate {
        return native_value(kind, value.after, "")
    }
    if scalar(kind) {
        return native_value(kind, value.after, value.code + store)
    }
    transfer = native_transfer(program, locals, slot, i, value)
    if transfer != "" {
        return native_value(kind, value.after, transfer + store)
    }
    drop_old = push() + access("ldr", slot) + "bl _gi_drop\n" + pop(0)
    return native_value(kind, value.after, value.code + drop_old + store)
}

fn control(program: Program, fn_def: Definition, locals: List<Binding>, start: Int, level: Int, generate: Bool) -> Block {
    file = program.file
    loop = word(file, start) == "while"
    test = native_expression(program, locals, start + 1, 1, 0, "Bool", generate)
    if test.kind != "Bool" {
        fail(diagnostic(file, start + 1, "TypeMismatch  A condition must be Bool"))
    }
    yes = block(program, fn_def, locals, test.after, level + 1, generate)
    alternative = not loop and word(file, yes.after) == "else"
    var no = Block(yes.after, "", false, "")
    if alternative {
        if word(file, yes.after + 1) == "if" {
            set no = control(program, fn_def, locals, yes.after + 1, level + 1, generate)
        } else {
            set no = block(program, fn_def, locals, yes.after + 1, level + 1, generate)
        }
    }
    after = no.after
    terminal = yes.terminal and no.terminal
    if not generate {
        return Block(after, "", terminal, "")
    }
    suffix = text(start)
    out = "Lend" + suffix
    var skip = out
    var code = ""
    if loop {
        set code = "Lloop" + suffix + ":\n"
    }
    if alternative {
        set skip = "Lelse" + suffix
    }
    set code = code + test.code + "cbnz x0, 1f\nb " + skip + "\n1:\n" + yes.code
    if loop and not yes.terminal {
        set code = code + "b Lloop" + suffix + "\n"
    }
    if alternative {
        if not yes.terminal {
            set code = code + "b " + out + "\n"
        }
        set code = code + skip + ":\n" + no.code
    }
    if test.constant {
        if test.number == 0 {
            return Block(after, no.code, terminal, "")
        }
        if not loop {
            return Block(after, yes.code, terminal, "")
        }
    }
    if loop {
        set code = native_filter_loop(program, fn_def, locals, start, code)
        set code = native_range_loop(program, fn_def, locals, start, code)
    }
    return Block(after, code + out + ":\n", terminal, "")
}

fn native_return(program: Program, d: Definition, locals: List<Binding>, start: Int, result: Expr, pair_return: Bool) -> Text {
    if pair_return {
        tail = "bl _gi_slice\n"
        last = byte_count(result.code) - byte_count(tail)
        if not native_prefix_at(result.code, last, tail) {
            fail("InternalError  Expected a literal slice.")
        }
        return slice(result.code, 0, last) + "bl _gi_pair_slice\n" + finish(locals, -1)
    }
    if not scalar(result.kind) {
        if result.after == start + 1 {
            slot = slot_of(locals, word(program.file, start))
            if slot >= 0 and not locals[slot].borrowed {
                return access("ldr", slot) + finish(locals, slot)
            }
        }
        if len(d.fields) > 0 and not locals[0].borrowed {
            transfer = native_transfer(program, locals, 0, start, result)
            if transfer != "" {
                return transfer + finish(locals, 0)
            }
        }
    }
    return result.code + finish(locals, -1)
}

fn block(program: Program, fn_def: Definition, initial: List<Binding>, start: Int, level: Int, generate: Bool) -> Block {
    file = program.file
    if level > 64 {
        fail(diagnostic(file, start, "NestingLimit  Block exceeds 64 levels"))
    }
    var i = need(file, start, "{")
    var locals = initial
    var code = ""
    var terminal = false
    var direct = ""
    var pair_return = false
    while word(file, i) != "}" {
        token = word(file, i)
        if terminal {
            fail(diagnostic(file, i, "Unreachable  This statement cannot run"))
        }
        if token == "return" {
            result = native_expression(program, locals, i + 1, 1, 0, fn_def.result, generate)
            checked = match_type(file, i + 1, fn_def.result, result.kind)
            if generate {
                if level == 0 and i == start + 1 and result.constant and len(initial) == 0 {
                    set direct = result.code + "ret\n"
                }
                set code = code + native_return(program, fn_def, locals, i + 1, result, pair_return)
            }
            set i = result.after
            set terminal = true
        } else if token == "fail" {
            message = native_expression(program, locals, need(file, i + 1, "("), 1, 0, "Text", generate)
            checked = match_type(file, i, "Text", message.kind)
            set i = need(file, message.after, ")")
            if generate {
                set code = code + message.code + "bl _gi_fail\n"
            }
            set terminal = true
        } else if token == "if" or token == "while" {
            branch = control(program, fn_def, locals, i, level, generate)
            set i = branch.after
            if generate {
                set code = code + branch.code
            }
            set terminal = branch.terminal
        } else if token == "set" {
            assignment = assign(program, locals, i, generate)
            set i = assignment.after
            if generate {
                set code = code + assignment.code
            }
        } else {
            changeable = token == "var"
            if changeable {
                set i = i + 1
            }
            position = i
            name = identifier(file, i)
            if slot_of(locals, name) >= 0 or native_lookup(program, name) >= 0 {
                fail(diagnostic(file, i, "Shadowing  '" + name + "' is already visible"))
            }
            if len(locals) >= 255 {
                fail(diagnostic(file, i, "LocalLimit  Too many live local bindings"))
            }
            set i = i + 1
            var expected = ""
            if word(file, i) == ":" {
                annotation = type_at(file, i + 1)
                set expected = require_type(program, i + 1, annotation.kind)
                set i = annotation.after
            }
            value = native_expression(program, locals, need(file, i, "="), 1, 0, expected, generate)
            if needs_element(value.kind) {
                fail(diagnostic(file, i + 1, "UnknownElementType  Give an empty list a type such as List<Int>"))
            }
            if expected != "" and expected != value.kind {
                fail(diagnostic(file, i, "TypeMismatch  Expected " + expected + ", found " + value.kind))
            }
            if not changeable and native_local_only(file, name, value, len(locals)) {
                width = len(value.parts)
                if generate {
                    set code = code + native_parts(value.parts, true)
                }
                set locals = append(locals, Binding(name, value.kind, false, position, true, width))
                var member = 1
                while member < width {
                    set locals = append(locals, native_binding("", "Int", false, position))
                    set member = member + 1
                }
            } else if not generate {
                set locals = append(locals, native_binding(name, value.kind, changeable, position))
            } else {
                borrowed = not changeable and value.stable and value.loan != ""
                if borrowed {
                    var literal = value.loan
                    if value.after == i + 2 and native_pair_target(program, i + 1) == i + 3 {
                        pairs = native_pair_data(word(file, i + 1))
                        if len(pairs) > 0 {
                            set literal = native_address(native_literal_bytes(pairs, i + 1), 0)
                            set pair_return = true
                        }
                    }
                    set code = code + literal + push()
                } else {
                    set code = code + value.code + push()
                }
                set locals = append(locals, Binding(name, value.kind, changeable, position, borrowed, 0))
            }
            set i = value.after
        }
    }
    if generate and not terminal and len(locals) > len(initial) {
        released = (len(locals) - len(initial)) * 16
        set code = code + cleanup(locals, len(initial), -1) + "add sp, sp, #" + text(released) + "\n"
    }
    return Block(i + 1, code, terminal, direct)
}

fn register_return(file: File, fn_def: Definition) -> Text {
    start = fn_def.body + 2
    width = fn_def.end - start - 1
    if word(file, start - 1) != "return" or width > 3 or not scalar(fn_def.result) or len(fn_def.fields) > 8 {
        return ""
    }
    var i = 0
    while i < len(fn_def.fields) {
        if not scalar(fn_def.fields[i].kind) {
            return ""
        }
        set i = i + 1
    }
    first = word(file, start)
    if width == 1 and digit(byte_at(first, 0)) {
        return immediate(int_literal(file, start)) + "ret\n"
    }
    if width == 1 and (first == "true" or first == "false") {
        if first == "true" {
            return "mov x0, #1\nret\n"
        }
        return "mov x0, #0\nret\n"
    }
    last = slot_of(fn_def.fields, word(file, start + width - 1))
    if last < 0 {
        return ""
    }
    right = "x" + text(last)
    if width == 1 {
        if last == 0 {
            return "ret\n"
        }
        return "mov x0, " + right + "\nret\n"
    }
    if width == 2 {
        if first == "not" {
            return "eor x0, " + right + ", #1\nret\n"
        }
        return "negs x0, " + right + "\n" + overflow_branch() + "ret\n"
    }
    index = slot_of(fn_def.fields, first)
    op = word(file, start + 1)
    if index < 0 or precedence(op) == 0 {
        return ""
    }
    left = "x" + text(index)
    if op == "and" {
        return "and x0, " + left + ", " + right + "\nret\n"
    }
    if op == "or" {
        return "orr x0, " + left + ", " + right + "\nret\n"
    }
    if precedence(op) <= 4 {
        return "cmp " + left + ", " + right + "\ncset x0, " + condition_code(op) + "\nret\n"
    }
    return arithmetic(op, left, right) + "ret\n"
}

fn native_body(program: Program, fn_def: Definition, parameters: List<Binding>, generate: Bool) -> Block {
    body = block(program, fn_def, parameters, fn_def.body, 0, generate)
    if not body.terminal {
        fail(diagnostic(program.file, fn_def.end - 1, "MissingReturn  '" + fn_def.name + "' must return " + fn_def.result + " on every path"))
    }
    return body
}

fn native_check(program: Program, fn_def: Definition) -> Bool {
    return native_body(program, fn_def, fn_def.fields, false).terminal
}

fn native_validate(program: Program) -> Bool {
    var i = 0
    while i < len(program.definitions) {
        d = program.definitions[i]
        if not d.shape and d.body != d.end {
            verified = native_check(program, d)
        }
        set i = i + 1
    }
    return true
}

fn native_fallback(program: Program, fn_def: Definition) -> Block {
    consumes = native_takes(program, fn_def)
    var parameters = fn_def.fields
    if consumes {
        first = parameters[0]
        set parameters = put(parameters, 0, native_binding(first.name, first.kind, false, first.position))
    }
    return native_body(program, fn_def, parameters, true)
}

fn native_emit_function(program: Program, fn_def: Definition, guard: Bool, bare: Bool) -> Text {
    var code = native_header(fn_def.name)
    contains = native_substring(program, fn_def)
    if len(contains) > 0 {
        if fn_def.result == "Int" {
            return code + native_reorder(contains) + "mov x2, #0\nb _gi_borrow_find\n"
        }
        return code + native_reorder(contains) + "b _gi_borrow_contains\n"
    }
    scan_order = native_byte_scan(program, fn_def)
    if len(scan_order) > 0 {
        return code + native_reorder(scan_order) + "b _gi_borrow_scan\n"
    }
    table_code = native_table(program, fn_def)
    if table_code != "" {
        return code + table_code
    }
    dispatch = native_dispatch(program, fn_def)
    if len(dispatch) > 0 {
        return code + "mov x1, x0\n" + native_address(native_literal_bytes(dispatch, fn_def.start), 0) + "b _gi_dispatch\n"
    }
    if native_range(program, fn_def) {
        return code + "b _gi_range\n"
    }
    filter_code = native_filter(program, fn_def)
    if filter_code != "" {
        return code + filter_code
    }
    direct = register_return(program.file, fn_def)
    if direct != "" {
        return code + direct
    }
    var body = Block(-1, "", false, "")
    if len(fn_def.fields) == 0 and scalar(fn_def.result) and word(program.file, fn_def.body + 1) == "return" {
        set body = native_fallback(program, fn_def)
        if body.direct != "" {
            return code + body.direct
        }
    }
    if native_takes(program, fn_def) {
        owned = "_go_" + fn_def.name
        set code = code + "mov x9, x30\nbl _gi_retain\nmov x30, x9\nb " + owned + "\n" + owned + ":\n"
    }
    if guard {
        set code = code + "cmp sp, x28\nb.hs 1f\nb _gi_stack\n1:\n"
    }
    assembly = backend_function(program, fn_def, code, bare)
    if assembly != "" and (not bare or not native_has(assembly, ".section")) {
        return assembly
    }
    if body.after < 0 {
        set body = native_fallback(program, fn_def)
    }
    set code = code + "stp x29, x30, [sp, #-16]!\nmov x29, sp\n"
    var i = 0
    while i < len(fn_def.fields) {
        if i < 8 {
            set code = code + "str x" + text(i) + ", [sp, #-16]!\n"
        } else {
            set code = code + "ldr x9, [x29, #" + text(16 + (i - 8) * 8) + "]\nstr x9, [sp, #-16]!\n"
        }
        set i = i + 1
    }
    return code + body.code
}

fn wire_type(file: File, position: Int, kind: Text) -> Text {
    if kind == "Int" {
        return "int"
    }
    if kind == "Bool" {
        return "bool"
    }
    if kind == "Text" {
        return "text"
    }
    fail(diagnostic(file, position, "EntryType  Native command arguments and results must be Int, Bool or Text"))
}

fn entry_code(program: Program, entry: Text) -> Text {
    index = native_lookup(program, entry)
    if index < 0 or program.definitions[index].shape {
        fail("MissingEntry  No function named '" + entry + "'")
    }
    fn_def = program.definitions[index]
    count = len(fn_def.fields)
    var code = ".p2align 2\n.globl _main\n_main:\nstp x29, x30, [sp, #-16]!\nmov x29, sp\nstp x1, x28, [sp, #-16]!\nsub x28, sp, #1536, lsl #12\n"
    set code = code + "cmp w0, #" + text(count + 1) + "\nb.eq 1f\nb _gi_arity\n1:\n"
    var temps: List<Bool> = []
    var i = 0
    while i < count {
        param = fn_def.fields[i]
        set temps = append(temps, not scalar(param.kind))
        reader = wire_type(program.file, param.position, param.kind)
        if i > 0 {
            set code = code + push()
        }
        set code = code + "ldr x8, [x29, #-16]\nldr x0, [x8, #" + text((i + 1) * 8) + "]\nbl _gi_arg_" + reader + "\n"
        set i = i + 1
    }
    printer = wire_type(program.file, fn_def.start + 1, fn_def.result)
    set code = code + native_invoke("_g_" + entry, count, temps) + "bl _gi_print_" + printer + "\n"
    return code + "ldp x1, x28, [sp], #16\nldp x29, x30, [sp], #16\nret"
}

fn main(source: Text, entry: Text) -> Text {
    if byte_count(entry) > 0 and byte_at(entry, 0) == 35 {
        return bare_assembly(bare_program(source), slice(entry, 1, byte_count(entry)))
    }
    if byte_count(entry) > 0 and byte_at(entry, 0) == 64 {
        if byte_count(entry) > 1 and byte_at(entry, 1) == 43 {
            return native_library(analyze_file(scan(source), true), slice(entry, 2, byte_count(entry)))
        }
        return compile_native(analyze_file(scan(source), true), slice(entry, 1, byte_count(entry)))
    }
    return compile_native(analyze(scan(source)), entry)
}

fn bare_program(source: Text) -> Program {
    file = scan(source)
    var i = 0
    var level = 0
    while i + 1 < len(file.tokens) {
        token = word(file, i)
        if token == "{" {
            set level = level + 1
        } else if token == "}" {
            set level = level - 1
        } else if level == 0 and (token == "state" or token == "step" or token == "scenario" or token == "invariant" or token == "simulate" or token == "=") {
            fail(diagnostic(file, i, "BareUnsupported  Use a scalar function as a bare entry point."))
        }
        set i = i + 1
    }
    return analyze(file)
}

fn native_bodies(program: Program, selected: List<Int>, guard: Bool, bare: Bool) -> List<Text> {
    verified = native_validate(program)
    var unit = native_literal_layout(program, selected, false)
    if not bare {
        set unit = native_entries(unit, selected, guard)
    }
    var bodies: List<Text> = []
    var i = 0
    while i < len(program.definitions) {
        d = program.definitions[i]
        var body = ""
        if not d.shape and d.body != d.end and (len(selected) == 0 or selected[i] != 0) {
            if len(unit.entries) > 0 and unit.entries[i] != "" {
                set body = unit.entries[i]
            } else {
                set body = native_emit_function(unit, d, guard, bare)
            }
        }
        set bodies = append(bodies, body)
        set i = i + 1
    }
    if bare {
        return bodies
    }
    return native_destinations(unit, bodies, guard)
}

fn native_selected(program: Program, entry: Text, guard: Bool) -> List<Text> {
    var selected: List<Int> = []
    if byte_count(entry) > 1 and byte_at(entry, 0) == 33 {
        initial = native_exports(program, slice(entry, 1, byte_count(entry)), false)
        if len(initial) > 0 {
            set selected = native_mark(program, native_dependencies(program, initial))
            var i = 0
            while i < len(initial) {
                set selected = put(selected, initial[i], 2)
                set i = i + 1
            }
        }
    } else if entry != "" and entry != "!" {
        at = native_lookup(program, entry)
        if at >= 0 and not program.definitions[at].shape {
            set selected = native_mark(program, native_dependencies(program, [at]))
        }
    }
    return native_bodies(program, selected, guard, false)
}

fn compile_native(program: Program, entry: Text) -> Text {
    return native_assemble(program, entry, native_selected(program, entry, entry != ""))
}

fn native_roots(program: Program, root_name: Text) -> List<Int> {
    if root_name != "" {
        at = native_lookup(program, root_name)
        if at >= 0 and not program.definitions[at].shape {
            return native_dependencies(program, [at])
        }
        fail("MissingEntry  No function named '" + root_name + "'")
    }
    var all: List<Int> = []
    var i = 0
    while i < len(program.definitions) {
        if not program.definitions[i].shape {
            set all = append(all, i)
        }
        set i = i + 1
    }
    if len(all) == 0 {
        fail("MissingEntry  No function named ''")
    }
    return all
}

fn native_dependencies(program: Program, initial: List<Int>) -> List<Int> {
    return native_callees(program, initial, false)
}

fn native_callees(program: Program, initial: List<Int>, unconditional: Bool) -> List<Int> {
    var roots = initial
    var seen = native_mark(program, roots)
    var i = 0
    while i < len(roots) {
        d = program.definitions[roots[i]]
        var k = d.body + 1
        while k < d.end - 1 {
            if unconditional {
                token = word(program.file, k)
                if token == "if" or token == "while" or token == "and" or token == "or" or token == "fail" {
                    set k = d.end
                }
            }
            if k < d.end - 1 and word(program.file, k + 1) == "(" {
                id = native_lookup(program, word(program.file, k))
                if id >= 0 and not program.definitions[id].shape and seen[id] == 0 {
                    set seen = put(seen, id, 1)
                    set roots = append(roots, id)
                }
            }
            set k = k + 1
        }
        set i = i + 1
    }
    return roots
}

fn native_has(code: Text, needle: Text) -> Bool {
    var i = 0
    count = byte_count(needle)
    while i + count <= byte_count(code) {
        var k = 0
        while k < count and byte_at(code, i + k) == byte_at(needle, k) {
            set k = k + 1
        }
        if k == count {
            return true
        }
        set i = i + 1
    }
    return false
}

fn bare_assembly(program: Program, root_name: Text) -> Text {
    roots = native_roots(program, root_name)
    bodies = native_bodies(program, native_mark(program, roots), false, true)
    var out = ".subsections_via_symbols\n.text\n"
    var i = 0
    while i < len(roots) {
        slot = roots[i]
        d = program.definitions[slot]
        var supported = scalar(d.result)
        var j = 0
        while j < len(d.fields) {
            if not scalar(d.fields[j].kind) {
                set supported = false
            }
            set j = j + 1
        }
        code = bodies[slot]
        if not supported or native_has(code, "bl _gi_") or native_has(code, ".section") {
            fail(diagnostic(program.file, d.start + 1, "BareUnsupported  '" + d.name + "' requires a hosted operation or a non-scalar interface"))
        }
        set out = out + code
        set i = i + 1
    }
    if native_has(out, "b _gi_overflow") {
        set out = out + "_gi_overflow:\nbrk #1\n"
    }
    if native_has(out, "b _gi_divide_zero") {
        set out = out + "_gi_divide_zero:\nbrk #2\n"
    }
    if native_has(out, "b _gi_bounds") {
        set out = out + "_gi_bounds:\nbrk #3\n"
    }
    return out
}
