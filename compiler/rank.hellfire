fn native_rank_index(keys: List<Int>, budget: Int) -> List<Int> {
    count = len(keys)
    pages = keys[count - 1] / 256 + 1
    header = 8 + (pages + 3) / 4 * 8
    limit = ir_min(budget, 32767)
    if count > 32767 or header + 40 > limit {
        return []
    }
    var data = [count % 256, count / 256, pages % 256, pages / 256, 8, 0, 0, 1]
    while len(data) < header {
        set data = append(data, 0)
    }
    var cursor = 0
    var page = 0
    while page < pages {
        var entry = cursor
        if keys[cursor] / 256 == page {
            if len(data) + 40 > limit {
                return []
            }
            set entry = 32768 + len(data)
            var prefix = len(data)
            while len(data) < prefix + 8 {
                set data = append(data, 0)
            }
            var lo = page * 256
            while lo < (page + 1) * 256 {
                set data = put(put(data, prefix, cursor % 256), prefix + 1, cursor / 256)
                set prefix = prefix + 2
                end = lo + 64
                while lo < end {
                    var byte = 0
                    var bit = 1
                    var at = lo
                    while cursor < count and keys[cursor] < lo + 8 {
                        if keys[cursor] < at {
                            return []
                        }
                        while at < keys[cursor] {
                            set bit = bit * 2
                            set at = at + 1
                        }
                        set byte = byte + bit
                        set cursor = cursor + 1
                        if cursor < count and keys[cursor] == at {
                            return []
                        }
                    }
                    set data = append(data, byte)
                    set lo = lo + 8
                }
            }
        }
        set data = put(data, 8 + page * 2, entry % 256)
        set data = put(data, 9 + page * 2, entry / 256)
        set page = page + 1
    }
    return data
}

fn native_sorted_values(program: Program, method: LookupMethod, data: List<Int>) -> List<Int> {
    count = len(data) / method.width
    if count < 4 or count > 32767 {
        return []
    }
    params = native_digit_parameters(program, method.decoder, method.width)
    if len(params) == 0 {
        return native_lookup_values(program, method, data)
    }
    radix = params[0]
    bias = params[1]
    var keys: List<Int> = []
    var i = 0
    var previous = 0
    while len(keys) < count {
        var value = 0
        end = i + method.width
        while i < end {
            set value = value * radix + data[i] - bias
            set i = i + 1
        }
        if value < previous {
            return []
        }
        set keys = append(keys, value)
        set previous = value
    }
    return keys
}

fn native_page_index(keys: List<Int>, budget: Int, digits: List<Int>) -> List<Int> {
    count = len(keys)
    high = keys[count - 1]
    var width = 0
    var upper = 0
    var extra = 1
    if len(digits) > 0 {
        set width = digits[2]
        set extra = 4 * width + 2
        if high >= 65536 {
            set upper = 4
            if high >= 1048576 {
                set upper = 8
            }
            set extra = extra + (count * upper + 7) / 8
        }
    }
    var shift = 1
    var span = 2
    var scale = 0
    var available = (budget - 10 - extra - count) / 2
    if width != 0 {
        set scale = 1
        set available = (budget - 10 - extra - count * 2) / 2
    }
    while shift < 16 and (high / span >= count / 4 or high / span >= available) {
        set span = span * 2
        set shift = shift + 1
        if shift == 9 {
            set scale = 1
            set available = (budget - 10 - extra - count * 2) / 2
        }
    }
    pages = high / span + 1
    if pages > available or pages > 65535 {
        return []
    }
    var out = [count % 256, count / 256, pages % 256, pages / 256, shift, scale, width, upper]
    var first = 0
    var page = 0
    while page <= pages {
        while first < count and keys[first] < page * span {
            set first = first + 1
        }
        set out = append(append(out, first % 256), first / 256)
        set page = page + 1
    }
    if width != 0 {
        set span = 65536
    }
    var i = 0
    while i < count {
        value = keys[i] % span
        set out = append(out, value % 256)
        if scale == 1 {
            set out = append(out, value / 256)
        }
        set i = i + 1
    }
    if width == 0 {
        return append(out, 0)
    }
    var powers = [1]
    while len(powers) < width {
        set powers = append(powers, ir_min(16777216, powers[len(powers) - 1] * digits[0]))
    }
    set i = width
    while i > 0 {
        set i = i - 1
        var j = 0
        var value = powers[i]
        while j < 4 {
            set out = append(out, value % 256)
            set value = value / 256
            set j = j + 1
        }
    }
    set out = append(append(out, digits[0] - 1), digits[1])
    if upper != 0 {
        set i = 0
        while i < count {
            var top = keys[i] / 65536
            set i = i + 1
            if upper == 4 and i < count {
                set top = top + keys[i] / 65536 * 16
                set i = i + 1
            }
            set out = append(out, top)
        }
    }
    return out
}

fn native_rank_series(keys: List<Int>) -> List<RankSeries> {
    count = len(keys)
    first = keys[0]
    var run = 1
    while run < count and keys[run] == first {
        set run = run + 1
    }
    var stride = 1
    if run < count {
        set stride = keys[run] - first
    }
    var i = run + 1
    while i < count {
        if i % run == 0 {
            if keys[i] - keys[i - 1] != stride {
                return []
            }
        } else if keys[i] != keys[i - 1] {
            return []
        }
        set i = i + 1
    }
    return [RankSeries(first, keys[count - 1], stride, run, count)]
}

fn native_table_plan(program: Program, methods: List<Int>, method: LookupMethod, token: Text, raw: Bool, bytes: Bool) -> List<SearchTable> {
    overhead = 160
    data = native_lookup_bytes(token)
    if len(data) < overhead {
        return []
    }
    keys = native_sorted_values(program, method, data)
    if len(keys) == 0 {
        return []
    }
    series = native_rank_series(keys)
    if len(series) > 0 {
        return [SearchTable(token, methods, series, [])]
    }
    if raw {
        return []
    }
    packed = native_table_storage(program, method, data, keys, len(keys) * method.width - overhead, bytes)
    if len(packed) == 0 {
        return []
    }
    return [SearchTable(token, methods, [], packed)]
}

fn native_table_storage(program: Program, method: LookupMethod, data: List<Int>, keys: List<Int>, budget: Int, bytes: Bool) -> List<Int> {
    if bytes {
        if len(data) % method.width != 0 or keys[len(keys) - 1] >= 16777216 {
            return []
        }
        digits = native_digit_parameters(program, method.decoder, method.width)
        if len(digits) == 0 {
            return []
        }
        var i = 0
        while i < len(data) {
            digit_value = data[i] - digits[1]
            if digit_value < 0 or digit_value >= digits[0] {
                return []
            }
            set i = i + 1
        }
        return native_page_index(keys, budget - 128, digits)
    }
    rank = native_rank_index(keys, budget)
    if len(rank) > 0 {
        return rank
    }
    return native_page_index(keys, budget, [])
}

fn native_rank_helper(data: List<Int>) -> Text {
    if data[7] == 1 {
        return "gi_rank_bits"
    }
    return "gi_rank_pages"
}
