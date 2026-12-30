record AppSeed {
    path: Text,
    name: Text,
    size: Int,
    content: Int
}

fn app_passes() -> List<Text> {
    return ["series", "stream", "memo", "adaptive", "lookup", "unpack", "indexed", "postings", "fused", "specialize", "capacity", "compact", "snapshots"]
}

fn app_extensions(name: Text) -> List<Text> {
    if name == "stream" {
        return ["series", "specialize", "adaptive", "indexed", "postings", "compact", "unpack", "lookup", "capacity"]
    }
    if name == "fused" or name == "indexed" or name == "postings" {
        return ["specialize", "compact", "capacity", "series"]
    }
    return ["series", "specialize", "stream", "compact", "unpack", "lookup", "capacity"]
}

fn app_source_variant(variant: Text) -> Bool {
    parts = gs_split(variant, 43)
    if len(parts) == 1 {
        return gs_has(app_passes(), variant)
    }
    return len(parts) == 2 and parts[0] != parts[1] and gs_has(app_passes(), parts[0]) and gs_has(app_extensions(parts[0]), parts[1])
}

fn app_seed(seeds: List<AppSeed>, next_seed: AppSeed) -> List<AppSeed> {
    var ordered = append(seeds, next_seed)
    var i = len(seeds)
    while i > 0 and (ordered[i - 1].size > next_seed.size or ordered[i - 1].size == next_seed.size and ordered[i - 1].content > next_seed.content) {
        set ordered = put(ordered, i, ordered[i - 1])
        set i = i - 1
    }
    return put(ordered, i, next_seed)
}

record AppExpansion {
    name: Text,
    path: Text,
    position: Int
}

fn app_refine(folder: Text) -> Int {
    total = j_num(os_read(folder + "/count"))
    manifest = gs_split(os_read(folder + "/refine"), 10)
    automatic = j_num(manifest[0])
    manual = j_num(manifest[1])
    target = os_read(folder + "/0.entry")
    var binaries: List<Text> = []
    var emitted: List<Text> = []
    var i = 0
    while i < total {
        path = folder + "/" + text(i)
        if i < automatic {
            set binaries = append(binaries, os_read(path + ".digest"))
        }
        if i < automatic or i >= manual {
            set emitted = append(emitted, gs_id(os_read(path + ".s")))
        }
        set i = i + 1
    }
    var seeds: List<AppSeed> = []
    var alternatives: List<AppSeed> = []
    set i = 2
    while i < len(manifest) {
        fields = gs_split(manifest[i], 32)
        image = folder + "/" + fields[0]
        bytes = j_num(gs_trim(os_read(image + ".size")))
        linked = size_map(os_read(image + ".map"))
        seed = AppSeed(folder + "/" + fields[2], fields[1], bytes, linked.code + linked.constants)
        if seed.path == image and exp_duplicate(binaries, j_num(fields[0])) < 0 {
            set seeds = app_seed(seeds, seed)
        } else {
            set alternatives = app_seed(alternatives, seed)
        }
        set i = i + 1
    }
    set i = 0
    while len(seeds) < 4 and i < len(alternatives) {
        set seeds = append(seeds, alternatives[i])
        set i = i + 1
    }
    var queue: List<AppExpansion> = []
    set i = 0
    while i < len(seeds) and i < 4 {
        set queue = append(queue, AppExpansion(seeds[i].name, seeds[i].path, 0))
        set i = i + 1
    }
    var count = total
    set i = 0
    while i < len(queue) and count - total < 6 {
        seed = queue[i]
        program = app_rewritten(os_read(seed.path + ".gi"), "!")
        next_passes = app_extensions(seed.name)
        var j = seed.position
        before = count
        while j < len(next_passes) and count == before {
            pass = next_passes[j]
            if pass != seed.name {
                source = app_rewrite(program, pass)
                if source != "" {
                    other = analyze(scan(source))
                    code = compile_native(other, target)
                    key = gs_id(code)
                    if not gs_has(emitted, key) {
                        saved = app_save(folder + "/" + text(count) + ".gi", source)
                        generated = app_variant(folder, app_entry(other, target), code, seed.name + "+" + pass, count, gs_id(source))
                        set emitted = append(emitted, key)
                        set count = count + 1
                    }
                }
            }
            set j = j + 1
        }
        if j < len(next_passes) {
            set queue = append(queue, AppExpansion(seed.name, seed.path, j))
        }
        set i = i + 1
    }
    saved_count = app_save(folder + "/refined", text(count))
    return 0
}
