fn tu_observe(unit: Unit, d: Decl, inputs: List<Int>, trace: Bool) -> TuObserved {
    initial = ev_init(unit, trace)
    if initial.error.code != "" {
        return TuObserved(initial, ev_path_failure(initial.error))
    }
    return TuObserved(initial, ev_checks(unit, d, initial.world, inputs, trace))
}

fn tu_attempts(path: Path) -> Int {
    var count = 0
    var i = 0
    while i < len(path.frames) {
        if path.frames[i].call.name != "" {
            set count = count + 1
        }
        set i = i + 1
    }
    return count
}

fn tu_workload(unit: Unit, d: Decl, inputs: List<Int>) -> TuWorkload {
    phase = tu_observe(unit, d, inputs, false)
    return TuWorkload(d.name, inputs, tu_attempts(phase.path), phase.path.error)
}

fn tu_next(choices: List<ParamSpec>, inputs: List<Int>) -> List<Int> {
    var tuple = inputs
    var i = len(tuple)
    while i > 0 {
        set i = i - 1
        bounds = choices[i].ranges[0]
        if tuple[i] < bounds.high {
            return put(tuple, i, tuple[i] + 1)
        }
        set tuple = put(tuple, i, bounds.low)
    }
    return tuple
}

fn tu_sample(choices: List<ParamSpec>, total: Text, wanted: List<Int>, index: Int, count: Int) -> List<Int> {
    if index == 0 {
        return wanted
    }
    middle = count / 2
    var slot = index - 1
    if slot >= middle {
        set slot = slot + 1
    }
    tuple = vr_pick(choices, total, slot, count)
    if tuple == wanted {
        return vr_pick(choices, total, middle, count)
    }
    return tuple
}

fn tu_scope_failure() -> Text {
    return "The allocation scope did not complete independently"
}

fn tu_match(unit: Unit, d: Decl, tuple: List<Int>, trace: Bool, expected: TuObserved, arena: Bool) -> Text {
    var token = 0
    if arena {
        set token = os_arena_start()
        if token == 0 {
            return tu_scope_failure()
        }
    }
    matched = tu_observe(unit, d, tuple, trace) == expected
    clean = os_arena_stop(token)
    if arena and clean != 1 {
        return tu_scope_failure()
    }
    if not matched {
        var reason = "Execution mismatch"
        if trace {
            set reason = "Trace mismatch"
        }
        if len(tuple) <= 16 {
            set reason = reason + " on " + gs_ints(tuple)
        }
        return reason
    }
    return ""
}

fn tu_cross_check(unit: Unit, d: Decl, wanted: List<Int>, total: Text, count: Int, limits: Limits) -> TuCheck {
    compiled = ev_engine(unit, true)
    var reasons = ["", "", "", ""]
    var counts = [0, 0, 0, 0]
    var stop = gs_limit(limits, 0, 0)
    var checked = 0
    var attempts = 0
    var tuple = vr_first(d.params)
    exhaustive = text(count) == total
    while checked < count and stop == "" {
        set stop = gs_limit(limits, attempts, checked)
        if stop == "" {
            if not exhaustive {
                set tuple = tu_sample(d.params, total, wanted, checked, count)
            }
            reference = tu_observe(unit, d, tuple, false)
            var round = 0
            while round == 0 or round == 1 and tuple == wanted {
                var expected = reference
                if round == 1 {
                    set expected = tu_observe(unit, d, tuple, true)
                }
                var i = 0
                while i < 4 {
                    if reasons[i] == "" {
                        var engine = unit
                        if i >= 2 {
                            set engine = compiled
                        }
                        issue = tu_match(engine, d, tuple, round == 1, expected, tu_arena(i))
                        if issue != "" {
                            if issue == tu_scope_failure() {
                                cleared = os_arena_release()
                                return TuCheck(checked, issue, reasons, counts)
                            }
                            set reasons = put(reasons, i, issue)
                        }
                        if round == 0 {
                            set counts = put(counts, i, counts[i] + 1)
                        }
                    }
                    set i = i + 1
                }
                set round = round + 1
            }
            set attempts = attempts + tu_attempts(reference.path)
            set checked = checked + 1
            if exhaustive and checked < count {
                set tuple = tu_next(d.params, tuple)
            }
        }
    }
    released = os_arena_release()
    if stop == "" {
        set stop = gs_limit(limits, -1, -1)
    }
    return TuCheck(checked, stop, reasons, counts)
}

fn tu_check_failed(reason: Text) -> TuCheck {
    return TuCheck(0, reason, ["", "", "", ""], [0, 0, 0, 0])
}

fn tu_check_worker(unit: Unit, d: Decl, inputs: List<Int>, total: Text, count: Int, limits: Limits) -> TuCheck {
    if not os_measure_open() {
        return tu_check_failed("Could not reserve shared measurement memory")
    }
    if os_child() {
        if not os_measure_quiet() {
            failed = os_done(2)
        }
        result = tu_cross_check(unit, d, inputs, total, count, limits)
        payload = "[" + text(result.checked) + "," + j_quote(result.stop) + "," + gs_strings(result.reasons) + "," + gs_ints(result.counts) + "]"
        quit = tu_send(0, payload, false)
    }
    raw = os_measure_result(0)
    closed = os_measure_close()
    if os_child_status() != 0 or raw == "" {
        return tu_check_failed("The equivalence worker did not return a result")
    }
    parts = j_array(raw)
    var reasons: List<Text> = []
    items = j_array(parts[2])
    var i = 0
    while i < len(items) {
        set reasons = append(reasons, j_str(items[i]))
        set i = i + 1
    }
    return TuCheck(j_num(parts[0]), j_str(parts[1]), reasons, tu_numbers(parts[3]))
}
