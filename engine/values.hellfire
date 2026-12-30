fn gs_primitive(v: Val) -> Text {
    if v.tag == 1 {
        return text(v.num)
    }
    if v.tag == 2 {
        return text(v.num == 1)
    }
    if v.tag == 3 {
        return j_quote(v.str)
    }
    return "null"
}

fn gs_plain(v: Val) -> Text {
    if v.tag != 4 {
        return gs_primitive(v)
    }
    var out = "["
    var i = 0
    while i < len(v.items) {
        if i > 0 {
            set out = out + ","
        }
        set out = out + gs_plain(v.items[i])
        set i = i + 1
    }
    return out + "]"
}

record GsNode {
    value: Val,
    height: Int,
    weight: Int,
    older: Int
}

fn gs_find_node(nodes: List<GsNode>, heads: List<Int>, value: Val) -> Int {
    var id = heads[os_bucket(value, len(heads))]
    while id >= 0 {
        if os_same(nodes[id].value, value) {
            return id
        }
        set id = nodes[id].older
    }
    return -1
}

fn gs_graph_item(nodes: List<GsNode>, heads: List<Int>, value: Val) -> Text {
    if value.tag < 3 {
        return gs_primitive(value)
    }
    return "{\"ref\":" + text(gs_find_node(nodes, heads, value)) + "}"
}

fn gs_delta(nodes: List<GsNode>, heads: List<Int>, id: Int) -> Text {
    items = nodes[id].value.items
    var base = id - 1
    var trials = 0
    while base >= 0 and trials < 2 {
        prev = nodes[base]
        if len(prev.value.items) == len(items) and prev.height <= nodes[id].height {
            set trials = trials + 1
            var edits: List<Text> = []
            var i = 0
            while i < len(items) and len(edits) <= len(items) / 8 {
                old = prev.value.items[i]
                val = items[i]
                if old.tag != val.tag or val.tag < 3 and val.num != old.num or val.tag >= 3 and not os_same(val, old) {
                    set edits = append(edits, "[" + text(i) + "," + gs_graph_item(nodes, heads, val) + "]")
                }
                set i = i + 1
            }
            if len(edits) <= len(items) / 8 {
                return "{\"base\":" + text(base) + ",\"edits\":" + j_join(edits) + "}"
            }
        }
        set base = base - 1
    }
    return ""
}

fn gs_graph(nodes: List<GsNode>, heads: List<Int>) -> Text {
    var version = "list/1"
    var entries: List<Text> = []
    var i = 0
    while i < len(nodes) {
        v = nodes[i].value
        if v.tag == 3 {
            set entries = append(entries, j_quote(v.str))
        } else {
            var encoded = ""
            if len(v.items) >= 512 {
                set encoded = gs_delta(nodes, heads, i)
            }
            if encoded != "" {
                set version = "list-delta/1"
            } else {
                var j = 0
                var parts: List<Text> = []
                while j < len(v.items) {
                    set parts = append(parts, gs_graph_item(nodes, heads, v.items[j]))
                    set j = j + 1
                }
                set encoded = j_join(parts)
            }
            set entries = append(entries, encoded)
        }
        set i = i + 1
    }
    return "{\"$hellfire\":" + j_quote(version) + ",\"nodes\":" + j_join(entries) + "}"
}

fn gs_val(v: Val) -> Text {
    if v.tag != 4 {
        return gs_primitive(v)
    }
    var direct = true
    var k = 0
    while k < len(v.items) and direct {
        set direct = v.items[k].tag < 3
        set k = k + 1
    }
    if direct {
        return gs_plain(v)
    }
    var stack = [v]
    var cursor = [0]
    var size = [2]
    var height = [1]
    var parent = [-1]
    var level = 0
    var shared = false
    var nodes: List<GsNode> = []
    var heads: List<Int> = []
    var buckets = 127
    if len(v.items) > 1024 {
        set buckets = len(v.items) * 2 + 1
    }
    while len(heads) < buckets {
        set heads = append(heads, -1)
    }
    while level >= 0 {
        value = stack[level]
        pos = cursor[level]
        if pos < len(value.items) {
            child = value.items[pos]
            set cursor = put(cursor, level, pos + 1)
            if child.tag < 3 {
                if size[level] <= 65536 {
                    set size = put(size, level, size[level] + 9)
                }
            } else {
                known = gs_find_node(nodes, heads, child)
                if known >= 0 {
                    set shared = true
                    if size[level] <= 65536 {
                        set size = put(size, level, size[level] + nodes[known].weight + 1)
                    }
                    if height[level] <= nodes[known].height {
                        set height = put(height, level, nodes[known].height + 1)
                    }
                } else {
                    set parent = append(parent, level)
                    set stack = append(stack, child)
                    set cursor = append(cursor, 0)
                    set level = len(stack) - 1
                    if child.tag == 3 {
                        set size = append(size, byte_count(child.str) + 2)
                        set height = append(height, 0)
                    } else {
                        set size = append(size, 2)
                        set height = append(height, 1)
                    }
                }
            }
        } else {
            bucket = os_bucket(value, len(heads))
            set nodes = append(nodes, GsNode(value, height[level], size[level], heads[bucket]))
            set heads = put(heads, bucket, len(nodes) - 1)
            prev = parent[level]
            if prev >= 0 {
                if size[prev] <= 65536 {
                    set size = put(size, prev, size[prev] + size[level] + 1)
                }
                if height[prev] <= height[level] {
                    set height = put(height, prev, height[level] + 1)
                }
            }
            set level = prev
        }
    }
    if height[0] > 128 {
        fail("NestingLimit  Hellfire list exceeds the supported nesting depth")
    }
    if height[0] > 64 or shared and size[0] > 65536 {
        return gs_graph(nodes, heads)
    }
    return gs_plain(v)
}

fn gs_vals(values: List<Val>) -> Text {
    var parts: List<Text> = []
    var i = 0
    while i < len(values) {
        set parts = append(parts, gs_val(values[i]))
        set i = i + 1
    }
    return j_join(parts)
}

fn gs_read_atom(raw: Text) -> Val {
    if j_char(raw, 0) == 34 {
        return ev_text(j_str(raw))
    }
    if raw == "true" or raw == "false" {
        return ev_bool(raw == "true")
    }
    if j_int(raw) {
        return ev_int(j_num(raw))
    }
    return ev_none()
}

fn gs_read_index(raw: Text, upper: Int) -> Int {
    if not j_int(raw) {
        return -1
    }
    index = j_num(raw)
    if index < 0 or index >= upper {
        return -1
    }
    return index
}

fn gs_read_graph(raw: Text, outer: Int) -> Val {
    if len(j_keys(raw)) != 2 or j_char(j_get(raw, "nodes"), 0) != 91 {
        return ev_none()
    }
    nodes = j_array(j_get(raw, "nodes"))
    var entries: List<Val> = []
    var heights: List<Int> = []
    var used: List<Bool> = []
    var version = "list/1"
    var i = 0
    while i < len(nodes) {
        node = nodes[i]
        tag = j_char(node, 0)
        if tag == 34 {
            set entries = append(entries, ev_text(j_str(node)))
            set heights = append(heights, 0)
        } else {
            var height = 1
            var items: List<Val> = []
            var encoded: List<Text> = []
            delta = tag == 123
            if delta {
                set version = "list-delta/1"
                base = gs_read_index(j_get(node, "base"), i)
                edits = j_get(node, "edits")
                if base < 0 or entries[base].tag != 4 or len(j_keys(node)) != 2 or j_char(edits, 0) != 91 {
                    return ev_none()
                }
                set used = put(used, base, true)
                set items = entries[base].items
                set height = heights[base]
                set encoded = j_array(edits)
            } else if tag == 91 {
                set encoded = j_array(node)
            } else {
                return ev_none()
            }
            var k = 0
            var last = -1
            while k < len(encoded) {
                var item = encoded[k]
                if delta {
                    pair = j_array(item)
                    if len(pair) != 2 {
                        return ev_none()
                    }
                    index = gs_read_index(pair[0], len(items))
                    if index <= last {
                        return ev_none()
                    }
                    set last = index
                    set item = pair[1]
                }
                var v = gs_read_atom(item)
                if j_char(item, 0) == 123 {
                    id = gs_read_index(j_get(item, "ref"), i)
                    if id < 0 or len(j_keys(item)) != 1 {
                        return ev_none()
                    }
                    set used = put(used, id, true)
                    set v = entries[id]
                    if heights[id] >= height {
                        set height = heights[id] + 1
                    }
                } else if v.tag != 1 and v.tag != 2 {
                    return ev_none()
                }
                if delta {
                    set items = put(items, last, v)
                } else {
                    set items = append(items, v)
                }
                set k = k + 1
            }
            if height + outer > 128 {
                return ev_none()
            }
            set entries = append(entries, ev_list(items))
            set heights = append(heights, height)
        }
        set used = append(used, false)
        set i = i + 1
    }
    if i == 0 or entries[i - 1].tag != 4 or j_str(j_get(raw, "$hellfire")) != version {
        return ev_none()
    }
    var j = 0
    while j + 1 < i {
        if not used[j] {
            return ev_none()
        }
        set j = j + 1
    }
    return entries[i - 1]
}

fn gs_read_nested(raw: Text, level: Int) -> Val {
    if j_char(raw, 0) == 123 {
        return gs_read_graph(raw, level)
    }
    if j_char(raw, 0) != 91 {
        return gs_read_atom(raw)
    }
    if level >= 128 {
        return ev_none()
    }
    parts = j_array(raw)
    var items: List<Val> = []
    var i = 0
    while i < len(parts) {
        child = gs_read_nested(parts[i], level + 1)
        if child.tag == 0 {
            return child
        }
        set items = append(items, child)
        set i = i + 1
    }
    return ev_list(items)
}

fn gs_read_val(raw: Text) -> Val {
    return gs_read_nested(raw, 0)
}

fn gs_world(unit: Unit, world: World) -> Text {
    if world.tick < 0 {
        return "null"
    }
    var out = "{\"tick\":" + text(world.tick) + ",\"values\":{"
    var separator = ""
    var i = 0
    while i < len(world.values) {
        d = unit.decls[unit.layout.owners[i]]
        if world.values[i].tag != 0 {
            set out = out + separator + j_quote(d.name) + ":" + gs_val(world.values[i])
            set separator = ","
        }
        set i = i + 1
    }
    return out + "}}"
}
