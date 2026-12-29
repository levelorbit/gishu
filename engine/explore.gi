record ExPrefix {
    id: Int,
    world: World,
    positions: List<Text>,
    trail: List<ExTrail>
}

record ExTerminal {
    parent: Int,
    trail: List<ExTrail>,
    last: ExInput,
    terminal: Text,
    diagnostic: Issue
}

record ExWatch {
    histories: Bool,
    selections: Bool,
    position: Int,
    expression: Int
}

record ExGather {
    report: Exploration,
    terminals: List<ExTerminal>,
    affected: Int,
    first: Int,
    inputs: List<ExInput>
}

record Explorer {
    unit: Unit,
    watch: ExWatch,
    result: ExGather,
    queue: List<ExPrefix>,
    children: List<ExPrefix>,
    head: Int,
    work: ExExpansion,
    cursor: ExCursor,
    finished: Bool
}

fn ex_materialize(item: ExTerminal) -> ExHistory {
    return ExHistory(ex_history(item.trail, item.last), item.terminal, item.diagnostic)
}

fn ex_empty(settings: ExSettings, status: Text, stop: Text, pending: Int, problem: Issue) -> ExGather {
    report = Exploration(settings, status, false, 0, 0, 0, 0, 0, 0, pending, false, stop, [], problem, gs_no_issue(), [], [], [], [], settings.error)
    return ExGather(report, [], 0, -1, [])
}

fn ex_run(unit: Unit, opts: Options, record_histories: Bool) -> Exploration {
    gathered = ex_gather(unit, opts, record_histories, true)
    r = gathered.report
    if len(gathered.terminals) == 0 {
        return r
    }
    var histories: List<ExHistory> = []
    var i = 0
    while i < len(gathered.terminals) {
        set histories = append(histories, ex_materialize(gathered.terminals[i]))
        set i = i + 1
    }
    return Exploration(r.settings, r.status, r.complete, r.terminal_paths, r.passed, r.failed, r.blocked, r.attempts, r.deepest_attempt, r.pending_prefixes, r.sampled, r.stopped_by, r.failures, r.initialization_error, r.configuration_error, r.invalid_prefix, r.first_blocked, r.selections, histories, r.error)
}

fn ex_gather(unit: Unit, opts: Options, record_histories: Bool, record_selections: Bool) -> ExGather {
    return ex_search(unit, opts, ExWatch(record_histories, record_selections, -1, -1))
}

fn ex_search(unit: Unit, opts: Options, watch: ExWatch) -> ExGather {
    return ex_resume(ex_begin(unit, opts, watch), -1).result
}

fn ex_start(unit: Unit, opts: Options) -> Explorer {
    return ex_begin(unit, opts, ExWatch(false, true, -1, -1))
}

fn ex_report(search: Explorer) -> Exploration {
    return search.result.report
}

fn ex_step(search: Explorer) -> Explorer {
    return ex_resume(search, 1)
}

fn ex_finish(search: Explorer) -> Exploration {
    return ex_report(ex_resume(search, -1))
}

fn ex_initial(unit: Unit, watch: ExWatch, result: ExGather, queue: List<ExPrefix>) -> Explorer {
    work = ExExpansion([], false, gs_no_issue())
    return Explorer(unit, watch, result, queue, [], 0, work, ExCursor(-1, 0, GenTuples([], [], -1, true)), len(queue) == 0)
}

fn ex_begin(unit: Unit, opts: Options, watch: ExWatch) -> Explorer {
    settings = ex_settings(unit, opts)
    if settings.error.code != "" {
        return ex_initial(unit, watch, ex_empty(settings, "INVALID", "", 0, gs_no_issue()), [])
    }
    stop = ex_limit(settings, 0, -1)
    if stop != "" {
        return ex_initial(unit, watch, ex_empty(settings, "INCOMPLETE", stop, 1, gs_no_issue()), [])
    }
    initial = ev_init(unit, false)
    if initial.error.code != "" {
        if initial.error.category == "Driver" {
            return ex_initial(unit, watch, ex_empty(settings, "INCOMPLETE", "initialization resource limit", 0, initial.error), [])
        }
        return ex_initial(unit, watch, ex_empty(settings, "FAIL", "initialization failed", 0, initial.error), [])
    }
    root = ExPrefix(0, initial.world, model_initial(settings), [])
    return ex_initial(unit, watch, ex_empty(settings, "INCOMPLETE", "", 1, gs_no_issue()), [root])
}

fn ex_resume(search: Explorer, count: Int) -> Explorer {
    if search.finished or count == 0 {
        return search
    }
    unit = search.unit
    watch = search.watch
    prior = search.result
    progress = prior.report
    settings = progress.settings
    opts = settings.options
    keep_selections = watch.selections and ex_record_selections(settings)
    var affected = prior.affected
    var first = prior.first
    var inputs = prior.inputs
    var queue = search.queue
    var children = search.children
    var head = search.head
    var work = search.work
    var cursor = search.cursor
    var pending = progress.pending_prefixes
    var passed = progress.passed
    var failed = progress.failed
    var blocked = progress.blocked
    var visits = progress.terminal_paths
    var attempts = progress.attempts
    var deepest = progress.deepest_attempt
    var sampled = progress.sampled
    var problem = gs_no_issue()
    var invalid: List<ExInput> = []
    var first_blocked = progress.first_blocked
    var failures = progress.failures
    var selections = progress.selections
    var terminals = prior.terminals
    var remaining = count
    var stop = ""
    empty = ExPrefix(-1, ev_no_world(), [], [])
    passed_check = gs_no_issue()
    inactive = ExCursor(-1, 0, GenTuples([], [], -1, true))
    while head < len(queue) and stop == "" and remaining != 0 {
        set stop = ex_limit(settings, visits, -1)
        if stop == "" {
            prefix = queue[head]
            if cursor.index < 0 {
                set work = ex_expand(unit, settings, prefix.world, prefix.positions)
                set cursor = ex_cursor(work, 0)
            }
            if work.error.code != "" {
                set problem = work.error
                set invalid = ex_history(prefix.trail, ex_no_input())
                set stop = "invalid event configuration"
            } else {
                set sampled = sampled or work.open
                if len(work.domains) == 0 and not work.open {
                    if blocked == 0 {
                        set first_blocked = ex_history(prefix.trail, ex_no_input())
                    }
                    set blocked = blocked + 1
                    set visits = visits + 1
                    if remaining > 0 {
                        set remaining = remaining - 1
                    }
                    if watch.histories {
                        set terminals = append(terminals, ExTerminal(prefix.id, prefix.trail, ex_no_input(), "blocked", passed_check))
                    }
                }
                while cursor.index < len(work.domains) and stop == "" and remaining != 0 {
                    set stop = ex_limit(settings, visits, attempts)
                    if stop == "" {
                        row = ex_take(unit, settings, prefix.world, prefix.positions, work, cursor)
                        result = ev_step(unit, prefix.world, row.input.call, false)
                        set attempts = attempts + 1
                        if remaining > 0 {
                            set remaining = remaining - 1
                        }
                        if keep_selections {
                            set selections = append(selections, ExSelection(attempts, prefix.id, row.input))
                        }
                        tick = prefix.world.tick + 1
                        if tick > deepest {
                            set deepest = tick
                        }
                        var terminal = ""
                        if result.error.code != "" and result.error.category == "Driver" {
                            set problem = result.error
                            set invalid = ex_history(prefix.trail, row.input)
                            set stop = "invalid driver input"
                        } else {
                            set cursor = row.cursor
                            if result.error.code != "" {
                                set terminal = "failed"
                                set failed = failed + 1
                                set failures = ex_failure(failures, result.error, prefix.trail, row.input, prefix.world, result.candidate)
                                if watch.position >= 0 and vr_triggered(result.error, watch.position, watch.expression) {
                                    if first < 0 {
                                        set first = visits
                                        set inputs = ex_history(prefix.trail, row.input)
                                    }
                                    set affected = affected + 1
                                }
                            } else if tick == settings.horizon {
                                set terminal = "passed"
                                set passed = passed + 1
                            } else if ex_blocked(unit, settings, result.world, row.positions) {
                                set terminal = "blocked"
                                if blocked == 0 {
                                    set first_blocked = ex_history(prefix.trail, row.input)
                                }
                                set blocked = blocked + 1
                            } else {
                                child = ExPrefix(attempts, result.world, row.positions, [ExTrail(prefix.trail, row.input)])
                                set children = append(children, child)
                            }
                            if terminal != "" {
                                set visits = visits + 1
                                if watch.histories {
                                    var reason = passed_check
                                    if terminal == "failed" {
                                        set reason = result.error
                                    }
                                    set terminals = append(terminals, ExTerminal(prefix.id, prefix.trail, row.input, terminal, reason))
                                }
                            }
                            if (cursor.index < len(work.domains) or head + 1 < len(queue) + len(children)) and visits >= settings.budget {
                                set stop = "futures limit"
                            } else if len(queue) + len(children) - head - 1 > opts.max_frontier {
                                set stop = "frontier limit"
                            }
                        }
                    }
                }
                if cursor.index >= len(work.domains) {
                    set queue = put(queue, head, empty)
                    set cursor = inactive
                    set head = head + 1
                }
                if head == len(queue) {
                    set queue = children
                    set children = []
                    set head = 0
                }
                set pending = len(queue) + len(children) - head
            }
        }
    }
    if stop == "" and pending == 0 {
        if attempts == 0 and blocked != 0 {
            set stop = "blocked root"
        } else if sampled {
            set stop = "sampled input domain"
        }
    }
    var status = "INCOMPLETE"
    if problem.code != "" {
        set status = "INVALID"
    } else if failed > 0 {
        set status = "FAIL"
    } else if stop == "" and pending == 0 {
        set status = "PASS"
    }
    report = Exploration(settings, status, stop == "" and pending == 0, visits, passed, failed, blocked, attempts, deepest, pending, sampled, stop, failures, gs_no_issue(), problem, invalid, first_blocked, selections, [], gs_no_issue())
    gathered = ExGather(report, terminals, affected, first, inputs)
    if stop != "" or pending == 0 {
        return ex_initial(unit, watch, gathered, [])
    }
    return Explorer(unit, watch, gathered, queue, children, head, work, cursor, false)
}
