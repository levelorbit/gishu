fn app_record_loop(program: Program, root: Int) -> Bool {
    reachable = native_dependencies(program, [root])
    entry = program.definitions[root].name
    var loops = false
    var i = 0
    while i < len(reachable) {
        d = program.definitions[reachable[i]]
        var at = d.body + 1
        while at < d.end {
            token = word(program.file, at)
            if token == "while" {
                set loops = true
            } else if token == entry and word(program.file, at + 1) == "(" {
                return false
            }
            set at = at + 1
        }
        set i = i + 1
    }
    return loops
}

fn app_record_reuse(program: Program, entry: Text, assembly: Text) -> Text {
    original = "bl _gi_pack_record8\n"
    var site = text_find(assembly, original)
    if site < 0 or entry == "" {
        return ""
    }
    root = native_lookup(program, entry)
    if root < 0 or len(program.definitions[root].fields) > 8 or not app_record_loop(program, root) {
        return ""
    }
    header = native_header(program.definitions[root].name)
    start = text_find(assembly, header)
    if start < 0 or site < start + byte_count(header) {
        return ""
    }
    var kept = start + byte_count(header)
    var out = slice(assembly, 0, kept) + "stp x29, x30, [sp, #-16]!\nmov x29, sp\nsub sp, sp, #64\nmovz x9, #0\nstp x28, x9, [sp, #0]\nstp x9, x9, [sp, #16]\nstp x9, x9, [sp, #32]\nstp x9, x9, [sp, #48]\nsub x28, sp, #1536, lsl #12\nbl Lrecord_scope\nbl _gi_end_records\nldr x28, [sp, #0]\nadd sp, sp, #64\nldp x29, x30, [sp], #16\nret\nLrecord_scope:\n"
    while site >= 0 {
        set out = out + slice(assembly, kept, site)
        set out = out + "bl _gi_local_record\n"
        set kept = site + byte_count(original)
        set site = text_find_from(assembly, original, kept)
    }
    return out + slice(assembly, kept, byte_count(assembly))
}
