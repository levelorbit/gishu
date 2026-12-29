record EvSize {
    weight: Int,
    height: Int,
    valid: Bool
}

fn ev_match(kind: Text, value: Val) -> Bool {
    if value.tag != 4 {
        return ev_kind(value) == kind
    }
    return ev_measure(value, kind).valid
}

fn ev_measure(value: Val, kind: Text) -> EvSize {
    var frontier = [value]
    var weights = [1]
    var height = 0
    var total = 0
    var expected = kind
    while len(frontier) > 0 and height <= 128 {
        set height = height + 1
        if kind != "" {
            if not list_type(expected) {
                return EvSize(0, 0, false)
            }
            set expected = element(expected)
        }
        nested = list_type(expected)
        var children: List<Val> = []
        var counts: List<Int> = []
        var heads: List<Int> = []
        var links: List<Int> = []
        var i = 0
        while i < len(frontier) {
            items = frontier[i].items
            count = weights[i]
            if total <= 4096 {
                set total = total + 2 * count
            }
            var k = 0
            while k < len(items) {
                child = items[k]
                if kind != "" and (nested != (child.tag == 4) or not nested and ev_kind(child) != expected) {
                    return EvSize(0, 0, false)
                }
                var size = 9
                if child.tag == 4 {
                    set size = 1
                    if len(children) >= len(heads) {
                        capacity = len(children) * 2 + 7
                        set heads = []
                        while len(heads) < capacity {
                            set heads = append(heads, -1)
                        }
                        var j = 0
                        while j < len(children) {
                            bucket = os_bucket(children[j], capacity)
                            set links = put(links, j, heads[bucket])
                            set heads = put(heads, bucket, j)
                            set j = j + 1
                        }
                    }
                    bucket = os_bucket(child, len(heads))
                    var j = heads[bucket]
                    while j >= 0 and not os_same(children[j], child) {
                        set j = links[j]
                    }
                    if j < 0 {
                        set links = append(links, heads[bucket])
                        set heads = put(heads, bucket, len(children))
                        set children = append(children, child)
                        set counts = append(counts, count)
                    } else if counts[j] <= 4096 {
                        set counts = put(counts, j, counts[j] + count)
                    }
                } else if child.tag == 3 {
                    set size = 3 + byte_count(child.str)
                }
                if total <= 4096 {
                    set total = total + size * count
                }
                set k = k + 1
            }
            set i = i + 1
        }
        set frontier = children
        set weights = counts
    }
    return EvSize(total, height, height <= 128)
}

fn ev_render(v: Val) -> Text {
    if v.tag == 1 {
        return text(v.num)
    }
    if v.tag == 2 {
        return text(v.num == 1)
    }
    if v.tag == 3 {
        return ev_quote(v.str)
    }
    if v.tag == 4 {
        var result = "["
        var i = 0
        while i < len(v.items) {
            if i != 0 {
                set result = result + ", "
            }
            set result = result + ev_render(v.items[i])
            set i = i + 1
        }
        return result + "]"
    }
    return ""
}

fn ev_show(v: Val) -> Text {
    if v.tag == 3 and byte_count(v.str) > 4096 {
        return "<Text, " + text(byte_count(v.str)) + " bytes>"
    }
    if v.tag == 4 {
        size = ev_measure(v, "")
        if size.height > 128 {
            return "<List, " + text(len(v.items)) + " items, depth exceeds 128>"
        }
        if size.weight > 4096 or size.height > 16 {
            return "<List, " + text(len(v.items)) + " items, depth " + text(size.height) + ">"
        }
    }
    return ev_render(v)
}

fn ev_show_call(call: Call) -> Text {
    var result = call.name + "("
    var i = 0
    while i < len(call.args) {
        if i > 0 {
            set result = result + ", "
        }
        set result = result + ev_show(call.args[i])
        set i = i + 1
    }
    return result + ")"
}

fn ev_quote(s: Text) -> Text {
    var out = "\""
    var start = 0
    var i = 0
    while i < byte_count(s) {
        c = byte_at(s, i)
        if c == 34 or c == 92 or c == 10 or c == 13 or c == 9 {
            set out = out + slice(s, start, i) + "\\"
            if c == 10 {
                set out = out + "n"
            } else if c == 13 {
                set out = out + "r"
            } else if c == 9 {
                set out = out + "t"
            } else {
                set out = out + slice(s, i, i + 1)
            }
            set start = i + 1
        }
        set i = i + 1
    }
    return out + slice(s, start, i) + "\""
}
