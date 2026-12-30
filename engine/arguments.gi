record GsArgs {
    action: Text,
    file: Text,
    extra: List<Text>,
    flags: List<Text>,
    values: List<Text>,
    json: Bool,
    bytecode: Bool
}

fn gs_has(values: List<Text>, name: Text) -> Bool {
    var i = 0
    while i < len(values) {
        if values[i] == name {
            return true
        }
        set i = i + 1
    }
    return false
}

fn gs_find(s: Text, needle: Text) -> Int {
    n = byte_count(needle)
    if n == 0 {
        return 0
    }
    var i = 0
    while i + n <= byte_count(s) {
        var j = 0
        while j < n and byte_at(s, i + j) == byte_at(needle, j) {
            set j = j + 1
        }
        if j == n {
            return i
        }
        set i = i + 1
    }
    return -1
}

fn gs_starts(s: Text, prefix: Text) -> Bool {
    if byte_count(s) < byte_count(prefix) {
        return false
    }
    var i = 0
    while i < byte_count(prefix) {
        if byte_at(s, i) != byte_at(prefix, i) {
            return false
        }
        set i = i + 1
    }
    return true
}

fn gs_ends(s: Text, suffix: Text) -> Bool {
    base = byte_count(s) - byte_count(suffix)
    if base < 0 {
        return false
    }
    var i = 0
    while i < byte_count(suffix) {
        if byte_at(s, i + base) != byte_at(suffix, i) {
            return false
        }
        set i = i + 1
    }
    return true
}

fn gs_split(s: Text, delimiter: Int) -> List<Text> {
    var values: List<Text> = []
    var i = 0
    var start = 0
    while i <= byte_count(s) {
        if i == byte_count(s) or byte_at(s, i) == delimiter {
            set values = append(values, slice(s, start, i))
            set start = i + 1
        }
        set i = i + 1
    }
    return values
}

fn gs_trim(s: Text) -> Text {
    start = j_ws(s, 0)
    var i = byte_count(s)
    while i > start and byte_at(s, i - 1) <= 32 {
        set i = i - 1
    }
    return slice(s, start, i)
}

fn gs_flag(args: GsArgs, key: Text) -> Bool {
    return gs_has(args.flags, key)
}

fn gs_option(args: GsArgs, key: Text, fallback: Text) -> Text {
    var i = 0
    while i < len(args.flags) {
        if args.flags[i] == key {
            return args.values[i]
        }
        set i = i + 1
    }
    return fallback
}

fn gs_opt(args: GsArgs, key: Text) -> Text {
    return gs_option(args, key, "")
}

fn gs_many(args: GsArgs, key: Text) -> List<Text> {
    var out: List<Text> = []
    var i = 0
    while i < len(args.flags) {
        if args.flags[i] == key {
            if key == "inspect" or key == "scenario" or key == "inputs" or key == "require-model" {
                fields = gs_split(args.values[i], 44)
                var j = 0
                while j < len(fields) {
                    set out = append(out, fields[j])
                    set j = j + 1
                }
            } else {
                set out = append(out, args.values[i])
            }
        }
        set i = i + 1
    }
    return out
}

fn gs_natural(s: Text, name: Text) -> Int {
    if not j_int(s) or byte_at(s, 0) == 45 {
        fail("Arguments  Expected a nonnegative integer for --" + name + ".")
    }
    return j_num(s)
}

fn gs_number(args: GsArgs, name: Text, fallback: Int) -> Int {
    if not gs_flag(args, name) {
        return fallback
    }
    return gs_natural(gs_opt(args, name), name)
}

fn gs_duration(s: Text) -> Int {
    var digits = 0
    var unit_size = 2
    if gs_ends(s, "ms") {
        set digits = 6
    } else if gs_ends(s, "us") or gs_ends(s, "µs") {
        set digits = 3
        if gs_ends(s, "µs") {
            set unit_size = 3
        }
    } else if not gs_ends(s, "ns") {
        if not gs_ends(s, "s") {
            fail("Arguments  Expected a duration in s, ms, us or ns.")
        }
        set digits = 9
        set unit_size = 1
    }
    parts = gs_split(slice(s, 0, byte_count(s) - unit_size), 46)
    var fraction = ""
    if len(parts) == 2 {
        set fraction = parts[1]
    }
    if len(parts) > 2 or byte_count(fraction) > digits or parts[0] == "" or not j_int(parts[0] + fraction) or byte_at(parts[0], 0) == 45 {
        fail("Arguments  Invalid duration '" + s + "'.")
    }
    while byte_count(fraction) < digits {
        set fraction = fraction + "0"
    }
    return gs_natural(parts[0] + fraction, "duration")
}

fn gs_read_seed(raw: Text) -> Int {
    var hi = 0
    var lo = 0
    var i = 0
    while i < byte_count(raw) {
        c = byte_at(raw, i)
        if not digit(c) {
            fail("Arguments  Expected an unsigned 64-bit seed.")
        }
        scaled = lo * 10 + c - 48
        set hi = hi * 10 + scaled / 4294967296
        if hi >= 4294967296 {
            fail("Arguments  Seed exceeds 64 bits.")
        }
        set lo = scaled % 4294967296
        set i = i + 1
    }
    if i == 0 {
        fail("Arguments  Expected a seed.")
    }
    if hi >= 2147483648 {
        return (hi - 4294967296) * 4294967296 + lo
    }
    return hi * 4294967296 + lo
}

fn gs_limits(args: GsArgs) -> Limits {
    var timeout = -1
    if gs_flag(args, "timeout") {
        set timeout = gs_duration(gs_opt(args, "timeout"))
    }
    var memory = gs_number(args, "max-memory", -1)
    if memory > 8796093022207 {
        fail("InvalidLimit  Memory limit is too large.")
    }
    if memory != -1 {
        set memory = memory * 1048576
    }
    return Limits(gs_number(args, "sample", -1), gs_number(args, "max-paths", -1), gs_number(args, "max-steps", -1), timeout, memory, os_now())
}

fn gs_options(args: GsArgs) -> Options {
    var data: List<Text> = []
    if gs_flag(args, "models") {
        raw = j_parse(os_read(gs_opt(args, "models")))
        if j_char(raw, 0) != 91 {
            fail("InvalidModel  Expected an array of offline model bindings.")
        }
        set data = j_array(raw)
        var binding_index = 0
        while binding_index < len(data) {
            if j_get(data[binding_index], "builtin") != "" {
                fail("InvalidModel  Use --model STEP=ADAPTER for a built-in adapter.")
            }
            set binding_index = binding_index + 1
        }
    }
    bindings = gs_many(args, "model")
    var i = 0
    while i < len(bindings) {
        pair = gs_split(bindings[i], 61)
        if len(pair) != 2 or pair[0] == "" or pair[1] == "" {
            fail("InvalidModel  Specify a step and an offline adapter, e.g. --model reply=network.")
        }
        set data = append(data, "{\"step\":" + j_quote(pair[0]) + ",\"builtin\":" + j_quote(pair[1]) + "}")
        set i = i + 1
    }
    return Options(gs_opt(args, "plan"), gs_number(args, "depth", -1), gs_number(args, "futures", -1), gs_number(args, "max-frontier", 100000), gs_read_seed(gs_option(args, "seed", "0")), gs_number(args, "max-text", 16), gs_number(args, "max-list", 8), j_join(data), gs_many(args, "require-model"), gs_limits(args))
}

fn gs_alias(key: Text) -> Text {
    if key == "engine" {
        return "backend"
    }
    if key == "path-budget" {
        return "max-paths"
    }
    if key == "step-budget" {
        return "max-steps"
    }
    if key == "output" {
        return "save-reduced"
    }
    return key
}

fn gs_allowed(action: Text, key: Text) -> Bool {
    if key == "with" {
        return gs_has(["check", "explain", "call", "run", "simulate", "verify", "explore", "solve", "optimize", "compare", "bench", "trace", "report", "probe", "replay"], action)
    }
    if key == "json" or key == "backend" or key == "help" {
        return true
    }
    if action == "check" {
        return gs_has(["entry", "strict", "no-alloc", "against", "no-new-hosts", "library"], key)
    }
    if action == "explain" {
        return gs_has(["entry", "why", "library", "inputs", "challenge", "cases", "workloads", "arg", "timeout", "max-memory", "save-witnesses"], key)
    }
    if action == "optimize" {
        return gs_allowed("solve", key) or gs_has(["scenario", "inputs", "entry", "arg", "candidate", "cases", "samples", "save-builds", "specialize", "workloads", "rounds", "allow-tradeoffs"], key)
    }
    if gs_has(["compare", "report", "explore", "solve"], action) and gs_has(["plan", "depth", "futures", "max-frontier", "max-text", "max-list", "model", "models", "require-model", "seed"], key) {
        return true
    }
    if gs_has(["verify", "probe", "compare", "report", "explore", "solve"], action) and gs_has(["max-steps", "max-memory", "timeout"], key) {
        return true
    }
    if gs_has(["verify", "probe", "compare", "report"], action) and (key == "sample" or key == "max-paths") {
        return true
    }
    if gs_has(["verify", "probe", "report", "run", "simulate", "explore"], action) and key == "save-failure" {
        return true
    }
    if gs_has(["run", "simulate", "trace"], action) and gs_has(["inputs", "driver", "scenario", "call"], key) {
        return true
    }
    if gs_has(["run", "simulate", "replay"], action) and (key == "save-trace" or key == "inspect") {
        return true
    }
    if (action == "simulate" or action == "replay") and (key == "at" or key == "fork-at") {
        return true
    }
    if key == "scenario" and gs_has(["verify", "compare", "bench", "report"], action) {
        return true
    }
    if action == "compare" {
        return gs_has(["without", "save-witnesses", "entry", "candidate-entry", "arg", "cases", "inputs", "workloads", "challenge", "expect-difference", "max-slowdown-percent"], key)
    }
    if action == "fmt" {
        return key == "check" or key == "stdout"
    }
    if action == "solve" {
        return key == "algorithm" or key == "prove" or key == "save-solution" or key == "save-witnesses"
    }
    if action == "bench" {
        return key == "inputs" or key == "p99-under" or key == "samples"
    }
    if action == "shrink" {
        return key == "plan" or key == "budget" or key == "shrink-budget" or key == "save-reduced"
    }
    if action == "explore" {
        return key == "save-reduced" or key == "shrink-budget"
    }
    if action == "replay" {
        return key == "source" or key == "call"
    }
    if action == "trace" {
        return key == "outline"
    }
    return action == "probe" and key == "arg"
}

fn gs_validate_args(args: GsArgs) -> GsArgs {
    action = args.action
    if gs_flag(args, "help") {
        return args
    }
    if args.file == "" and action != "lsp" {
        fail("Arguments  Expected a source file or a trace.")
    }
    var i = 0
    while i < len(args.flags) {
        key = args.flags[i]
        if not gs_allowed(action, key) {
            fail("Arguments  Unknown option --" + key + " for " + action + ".")
        }
        if gs_has(["why", "entry", "candidate-entry", "against", "no-alloc", "workloads"], key) and (args.values[i] == "" or gs_starts(args.values[i], "--")) {
            fail("Arguments  Expected a value after --" + key + ".")
        }
        set i = i + 1
    }
    if action == "call" {
        if len(args.extra) < 1 {
            fail("Arguments  Expected a function name.")
        }
    } else if action == "compare" and gs_flag(args, "candidate-entry") {
        if len(args.extra) > 1 or gs_flag(args, "without") {
            fail("Arguments  --candidate-entry accepts at most one candidate file and cannot be combined with --without.")
        }
    } else if action == "probe" or action == "compare" and not gs_flag(args, "without") or action == "trace" and not gs_flag(args, "outline") {
        if len(args.extra) != 1 {
            fail("Arguments  Expected one name or candidate path after the file.")
        }
    } else if len(args.extra) > 0 {
        fail("Arguments  Unexpected argument '" + args.extra[0] + "'.")
    }
    if gs_flag(args, "check") and gs_flag(args, "stdout") or gs_flag(args, "driver") and gs_flag(args, "call") or gs_flag(args, "save-trace") and gs_flag(args, "save-failure") {
        fail("Arguments  These options cannot be used together.")
    }
    if action == "check" and gs_flag(args, "no-new-hosts") and not gs_flag(args, "against") {
        fail("Arguments  --no-new-hosts requires --against FILE or --against REVISION.")
    }
    if action == "explain" {
        if not gs_flag(args, "why") {
            fail("Arguments  Specify a function, binding or field with --why NAME.")
        }
        trial = gs_flag(args, "challenge") or gs_flag(args, "workloads") or gs_flag(args, "arg") or gs_flag(args, "inputs")
        if trial and gs_flag(args, "library") {
            fail("Arguments  Test a standalone entry. Use --library for static explanations.")
        }
        if not trial and (gs_flag(args, "cases") or gs_flag(args, "timeout") or gs_flag(args, "max-memory") or gs_flag(args, "save-witnesses")) {
            fail("Arguments  Choose --challenge or supply inputs to test a change.")
        }
    }
    if action == "compare" and gs_flag(args, "scenario") and not gs_flag(args, "without") {
        fail("Arguments  Use --scenario with --without.")
    }
    if action == "compare" and gs_flag(args, "max-slowdown-percent") and (gs_flag(args, "challenge") or gs_flag(args, "expect-difference")) {
        fail("Arguments  --max-slowdown-percent requires matching behavior on declared inputs. Remove --challenge and --expect-difference.")
    }
    if gs_flag(args, "rounds") {
        rounds = gs_number(args, "rounds", 1)
        if rounds > 9 or rounds % 2 == 0 {
            fail("InvalidLimit  Use an odd number of timing rounds from 1 through 9.")
        }
    }
    if action == "replay" and (gs_flag(args, "fork-at") != gs_flag(args, "call") or gs_flag(args, "save-trace") and not gs_flag(args, "fork-at")) {
        fail("Arguments  A continuation needs --fork-at and --call together.")
    }
    if not gs_has(["bfs", "astar", "idastar"], gs_option(args, "algorithm", "bfs")) {
        fail("Arguments  Choose bfs, astar or idastar.")
    }
    return args
}

fn gs_arguments(raw: List<Text>) -> GsArgs {
    var action = ""
    var file = ""
    var extra: List<Text> = []
    var flags: List<Text> = []
    var values: List<Text> = []
    var options = true
    var bytecode = false
    var i = 0
    while i < len(raw) {
        item = raw[i]
        if options and item == "--" {
            set options = false
        } else if options and gs_starts(item, "--") {
            split_at = gs_find(item, "=")
            var key = slice(item, 2, byte_count(item))
            var value = ""
            if split_at >= 2 {
                set value = slice(item, split_at + 1, byte_count(item))
                set key = slice(item, 2, split_at)
            }
            set key = gs_alias(key)
            if gs_has(["json", "help", "check", "stdout", "outline", "prove", "specialize", "allow-tradeoffs", "strict", "challenge", "expect-difference", "no-new-hosts", "library"], key) {
                if split_at >= 2 {
                    fail("Arguments  --" + key + " does not take a value.")
                }
                set value = "true"
            } else if split_at < 0 {
                set i = i + 1
                if i >= len(raw) {
                    fail("Arguments  Expected a value after --" + key + ".")
                }
                set value = raw[i]
            }
            if gs_has(flags, key) and not gs_has(["arg", "call", "model", "require-model", "inspect", "inputs", "scenario", "candidate", "with", "no-alloc"], key) {
                fail("Arguments  --" + key + " was supplied twice.")
            }
            if key == "backend" {
                if value != "interpreter" and value != "bytecode" {
                    fail("Arguments  Choose interpreter or bytecode.")
                }
                set bytecode = value == "bytecode"
            }
            set flags = append(flags, key)
            set values = append(values, value)
        } else if action == "" {
            if gs_ends(item, ".gi") {
                set action = "report"
                set file = item
            } else {
                set action = item
            }
        } else if file == "" {
            set file = item
        } else {
            set extra = append(extra, item)
        }
        set i = i + 1
    }
    return gs_validate_args(GsArgs(action, file, extra, flags, values, gs_has(flags, "json"), bytecode))
}

fn gs_inputs(args: GsArgs) -> List<Int> {
    raw = gs_many(args, "inputs")
    var out: List<Int> = []
    var i = 0
    while i < len(raw) {
        if not j_int(raw[i]) {
            fail("Arguments  Expected comma-separated Int values for --inputs.")
        }
        set out = append(out, j_num(raw[i]))
        set i = i + 1
    }
    return out
}
