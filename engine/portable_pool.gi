record PortPool {
    sites: List<Int>,
    code: Text
}

fn port_pool(program: Program, roots: List<Int>, aliases: List<Int>, kernels: List<Text>) -> PortPool {
    file = program.file
    var names = check_fill(len(file.tokens) * 2 + 1, -1)
    var sites = check_fill(len(file.tokens), -1)
    var bytes: List<Text> = []
    var first: List<Int> = []
    var code = ""
    var i = 0
    while i < len(roots) {
        d = program.definitions[roots[i]]
        var at = d.body + 1
        include = aliases[roots[i]] == roots[i] or native_literal_provider(file, d)
        while include and kernels[i] == "" and at < d.end - 1 {
            token = word(file, at)
            if byte_at(token, 0) == 34 and byte_count(token) > 2 {
                value = syn_decode(token)
                target = native_pair_target(program, at)
                var pairs: List<Int> = []
                if target >= 0 {
                    set pairs = native_pair_layout(token, true)
                }
                var key = "t" + value
                if len(pairs) > 0 {
                    set key = "p" + value
                    set sites = put(sites, target, at)
                }
                slot = inf_probe(bytes, names, key)
                if names[slot] < 0 {
                    set names = put(names, slot, len(bytes))
                    set bytes = append(bytes, key)
                    set first = append(first, at)
                    if len(pairs) > 0 {
                        size = text(len(pairs))
                        set code = code + "static const struct { GiHeader h; unsigned char data[" + size + "]; } s" + text(at) + " GI_UNUSED = {\n"
                        set code = code + "    {-1, GI_TEXT, " + size + ", " + size + "}, {" + native_octets(pairs, "\n        ") + "\n    }\n};\n"
                    } else {
                        set code = code + port_constant(value, at)
                    }
                }
                set sites = put(sites, at, first[names[slot]])
            }
            set at = at + 1
        }
        set i = i + 1
    }
    set i = 0
    while i < len(program.tables) {
        data = program.tables[i].data
        if len(data) > 0 {
            set code = code + "static const unsigned char table" + text(i) + "[] GI_UNUSED = {" + native_octets(data, "\n    ") + "\n};\n"
        }
        set i = i + 1
    }
    return PortPool(sites, code)
}

fn port_aliases(program: Program, roots: List<Int>, traversal: PortOrder) -> List<Int> {
    include = native_mark(program, roots)
    var names = check_fill(len(roots) * 2 + 1, -1)
    var keys: List<Text> = []
    var aliases = check_fill(len(program.definitions), -1)
    var i = 0
    while i < len(traversal.ids) {
        id = traversal.ids[i]
        d = program.definitions[id]
        var key = ""
        var owner = id
        if include[id] != 0 and d.body != d.end and traversal.guards[id] == 0 {
            set key = inf_body_key(program, d, "", aliases).exact
            slot = inf_probe(keys, names, key)
            if names[slot] < 0 {
                set names = put(names, slot, i)
            } else {
                set owner = traversal.ids[names[slot]]
            }
        }
        set keys = append(keys, key)
        set aliases = put(aliases, id, owner)
        set i = i + 1
    }
    return aliases
}

fn port_alias(program: Program, d: Definition, owner: Definition, visible: Bool) -> Text {
    var code = ""
    if native_takes(program, d) {
        set code = "#define go_" + d.name + " go_" + owner.name + "\n"
    }
    if not visible {
        return code + "#define g_" + d.name + " g_" + owner.name + "\n"
    }
    var args: List<Text> = []
    var i = 0
    while i < len(d.fields) {
        set args = append(args, port_var(d.fields[i].position))
        set i = i + 1
    }
    return code + port_signature(d, false, true) + " {\n    return g_" + owner.name + "(" + text_join(args, ", ") + ");\n}\n"
}
