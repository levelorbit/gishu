record InfHost {
    id: Int,
    name: Text,
    signature: Text,
    path: List<Text>
}

record InfDelta {
    functions: List<Text>,
    hosts: List<InfHost>
}

fn inf_change_site(audit: InfAudit, id: Int) -> Int {
    file = audit.program.file
    d = audit.program.definitions[id]
    if token_start(file, d.start) < audit.cutoff {
        return d.start + 1
    }
    var child = id
    var parents = audit.parents
    if audit.effective[id] >= 0 {
        set parents = audit.effective
    }
    while parents[child] >= 0 and parents[child] != child {
        caller = parents[child]
        parent = audit.program.definitions[caller]
        if token_start(file, parent.start) < audit.cutoff {
            name = audit.program.definitions[child].name
            var i = parent.body + 1
            while i < parent.end - 1 {
                if word(file, i) == name and word(file, i + 1) == "(" {
                    return i
                }
                set i = i + 1
            }
        }
        set child = caller
    }
    return -1
}

fn inf_host_signature(program: Program, d: Definition) -> Text {
    var types: List<Text> = []
    var shapes: List<Int> = []
    var i = 0
    while i <= len(d.fields) {
        var kind = d.result
        if i < len(d.fields) {
            set kind = d.fields[i].kind
            set types = append(types, kind)
        }
        shape = inf_type(program, kind)
        if shape >= 0 {
            set shapes = inf_add(shapes, shape)
        }
        set i = i + 1
    }
    var signature = "(" + text_join(types, ", ") + ") -> " + d.result
    set i = 0
    while i < len(shapes) {
        if i == 0 {
            set signature = signature + " where "
        } else {
            set signature = signature + ", "
        }
        layout = program.definitions[shapes[i]]
        var fields: List<Text> = []
        var j = 0
        while j < len(layout.fields) {
            field = layout.fields[j]
            set fields = append(fields, field.name + ": " + field.kind)
            inner = inf_type(program, field.kind)
            if inner >= 0 {
                set shapes = inf_add(shapes, inner)
            }
            set j = j + 1
        }
        set signature = signature + layout.name + " {" + text_join(fields, ", ") + "}"
        set i = i + 1
    }
    return signature
}

fn inf_delta(audit: InfAudit, peer: InfAudit) -> InfDelta {
    var functions: List<Text> = []
    var hosts: List<InfHost> = []
    other = peer.program.definitions
    var i = 0
    while i < len(audit.program.definitions) {
        d = audit.program.definitions[i]
        if not d.shape {
            id = native_lookup(peer.program, d.name)
            exists = id >= 0 and not other[id].shape
            if d.body != d.end {
                if not exists or other[id].body == other[id].end {
                    set functions = append(functions, d.name)
                }
            } else if audit.effective[i] >= 0 {
                signature = inf_host_signature(audit.program, d)
                if not exists or other[id].body != other[id].end or peer.effective[id] < 0 or inf_host_signature(peer.program, other[id]) != signature {
                    set hosts = append(hosts, InfHost(i, d.name, signature, inf_path(audit.program, audit.effective, i)))
                }
            }
        }
        set i = i + 1
    }
    return InfDelta(functions, hosts)
}

fn inf_host_description(host: InfHost) -> Text {
    return host.name + host.signature + " via " + text_join(host.path, " -> ")
}

fn inf_hosts_json(hosts: List<InfHost>) -> Text {
    var items: List<Text> = []
    var i = 0
    while i < len(hosts) {
        host = hosts[i]
        set items = append(items, "{\"name\":" + j_quote(host.name) + ",\"signature\":" + j_quote(host.signature) + ",\"path\":" + gs_strings(host.path) + "}")
        set i = i + 1
    }
    return j_join(items)
}

fn inf_changes(added: InfDelta, removed: InfDelta, enforce: Bool, json: Bool) -> Text {
    if json {
        var out = ",\"no_new_hosts\":" + text(enforce) + ",\"changes\":{\"added_functions\":" + gs_strings(added.functions) + ",\"removed_functions\":" + gs_strings(removed.functions)
        return out + ",\"new_hosts\":" + inf_hosts_json(added.hosts) + ",\"removed_hosts\":" + inf_hosts_json(removed.hosts) + "}"
    }
    var out = ""
    if len(added.functions) > 0 {
        set out = out + "\nAdded functions  " + text_join(added.functions, ", ")
    }
    if len(removed.functions) > 0 {
        set out = out + "\nRemoved functions  " + text_join(removed.functions, ", ")
    }
    var i = 0
    while not enforce and i < len(added.hosts) {
        set out = out + "\nNew host dependency  " + inf_host_description(added.hosts[i])
        set i = i + 1
    }
    set i = 0
    while i < len(removed.hosts) {
        set out = out + "\nRemoved host dependency  " + inf_host_description(removed.hosts[i])
        set i = i + 1
    }
    return out
}
