fn sol_empty(settings: ExSettings, strategy: Text, prove: Bool, status: Text, stop: Text, problem: Issue) -> Solution {
    witness = SolWitness([], -1, ev_none(), ev_no_world(), [])
    return Solution(status, settings, strategy, prove, false, false, false, witness, 0, 0, 0, 0, 0, 0, 0, 0, 0, false, stop, problem, gs_no_issue(), [], 0, gs_no_issue(), [], [], settings.error)
}

fn sol_run(unit: Unit, opts: Options, strategy: Text, prove: Bool) -> Solution {
    return sol_search(unit, opts, strategy, prove, true)
}

fn sol_search(unit: Unit, opts: Options, strategy: Text, prove: Bool, record_selections: Bool) -> Solution {
    return opt_search(unit, opts, strategy, prove, record_selections).summary
}

fn opt_search(unit: Unit, opts: Options, strategy: Text, prove: Bool, record_selections: Bool) -> OptRun {
    settings = sol_settings(unit, opts, strategy)
    if settings.error.code != "" {
        return OptRun(sol_empty(settings, strategy, prove, "INVALID", "", gs_no_issue()), [])
    }
    var stop = ex_limit(settings, 0, -1)
    if stop != "" {
        return OptRun(sol_empty(settings, strategy, prove, "INCOMPLETE", stop, gs_no_issue()), [])
    }
    initial = ev_init(unit, false)
    if initial.error.code != "" {
        if initial.error.category == "Driver" {
            return OptRun(sol_empty(settings, strategy, prove, "INCOMPLETE", "initialization resource limit", initial.error), [])
        }
        return OptRun(sol_empty(settings, strategy, prove, "INVALID", "initialization failed", initial.error), [])
    }
    query = settings.query
    shortest = query.mode == "shortest"
    pareto = query.mode == "pareto"
    var points: List<OptPoint> = []
    axes = opt_axes(query.opt.clauses)
    var sweep_at = 64
    iterative = strategy == "idastar"
    breadth = strategy == "bfs"
    keep_selections = record_selections and ex_record_selections(settings)
    var attempts = 0
    var deepest = 0
    var expanded = 0
    var iterations = 0
    var peak = 0
    var duplicates = 0
    var visits = 0
    var rejected = 0
    var blocked = 0
    var earliest_sample = -1
    var problem = gs_no_issue()
    var invalid: List<ExInput> = []
    var ignored = 0
    var first_hint = gs_no_issue()
    var failures: List<ExViolation> = []
    var selections: List<ExSelection> = []
    empty = sol_empty_node()
    var best = empty
    var score = ev_none()
    first = ExPrefix(0, initial.world, model_initial(settings), [])
    tested = sol_check(unit, settings, initial.world)
    if tested.error.code != "" {
        set problem = tested.error
        set stop = "invalid query or event configuration"
    } else if tested.matched {
        set best = SolNode(first, [], 0)
        set score = tested.score
        if pareto {
            set points = [OptPoint(opt_scores(score), best)]
        }
        set stop = sol_goal_stop(query, 0, strategy, prove)
    }
    var root = SolNode(first, [], 0)
    if stop == "" {
        estimate = sol_priority(unit, settings, initial.world, strategy)
        if estimate.problem.code != "" {
            set ignored = 1
            set first_hint = estimate.problem
        }
        set root = SolNode(first, [], estimate.rank)
        set iterations = 1
        if not iterative {
            set peak = 1
        }
    }
    var threshold = root.rank
    if threshold < sol_rank(1, 0) {
        set threshold = sol_rank(1, 0)
    }
    infinity = 9223372036854775807
    var higher = infinity
    var deferred = infinity
    cells = sol_cells(unit)
    var capacity = opts.max_frontier
    if iterative and capacity > 4096 {
        set capacity = 4096
    }
    bucket_count = sol_bucket_count(capacity)
    var buckets: List<Int> = []
    var keys: List<SolKey> = []
    var epoch = 0
    var current: List<SolNode> = []
    var head = 0
    var agenda: List<SolNode> = []
    var queued = 0
    empty_work = ExExpansion([], false, gs_no_issue())
    empty_frame = SolFrame(empty, empty_work, ex_cursor(empty_work, 0))
    var stack: List<SolFrame> = []
    var active = 0
    var pending = root
    var running = true
    while running and stop == "" {
        if pending.prefix.id >= 0 {
            set stop = ex_limit(settings, visits, -1)
            if stop == "" {
                parent = pending.prefix
                work = ex_expand(unit, settings, parent.world, parent.positions)
                if work.error.code != "" {
                    set problem = work.error
                    set invalid = ex_history(parent.trail, ex_no_input())
                    set stop = "invalid query or event configuration"
                } else {
                    set expanded = expanded + 1
                    if work.open and (earliest_sample < 0 or parent.world.tick + 1 < earliest_sample) {
                        set earliest_sample = parent.world.tick + 1
                    }
                    if len(work.domains) > 0 {
                        frame = SolFrame(pending, work, ex_cursor(work, 0))
                        if active < len(stack) {
                            set stack = put(stack, active, frame)
                        } else {
                            set stack = append(stack, frame)
                        }
                        set active = active + 1
                        if active > peak {
                            set peak = active
                        }
                    } else if not work.open {
                        set blocked = blocked + 1
                        set visits = visits + 1
                    }
                }
            }
            set pending = empty
        } else if active > 0 {
            top = stack[active - 1]
            parent = top.node.prefix
            age = parent.world.tick
            if top.cursor.index >= len(top.work.domains) or not sol_useful(shortest, age, best) {
                set active = active - 1
                set stack = put(stack, active, empty_frame)
            } else if iterative and sol_rank(age, 0) >= threshold {
                if threshold + 1 < higher {
                    set higher = threshold + 1
                }
                if age < deferred {
                    set deferred = age
                }
                set active = active - 1
                set stack = put(stack, active, empty_frame)
            } else {
                set stop = ex_limit(settings, visits, attempts)
                if stop == "" {
                    row = ex_take(unit, settings, parent.world, parent.positions, top.work, top.cursor)
                    set stack = put(stack, active - 1, SolFrame(top.node, top.work, row.cursor))
                    result = ev_step(unit, parent.world, row.input.call, false)
                    set attempts = attempts + 1
                    if keep_selections {
                        set selections = append(selections, ExSelection(attempts, parent.id, row.input))
                    }
                    tick = age + 1
                    if tick > deepest {
                        set deepest = tick
                    }
                    if result.error.code != "" {
                        if result.error.category == "Driver" {
                            set problem = result.error
                            set invalid = ex_history(parent.trail, row.input)
                            set stop = "invalid query or event configuration"
                        } else {
                            set rejected = rejected + 1
                            set visits = visits + 1
                            set failures = ex_failure(failures, result.error, parent.trail, row.input, parent.world, result.candidate)
                        }
                    } else {
                        terminal = tick == settings.horizon
                        if terminal {
                            set visits = visits + 1
                        }
                        observed = sol_check(unit, settings, result.world)
                        var child = empty.prefix
                        var log = top.node.log
                        if observed.error.code != "" {
                            set problem = observed.error
                            set invalid = ex_history(parent.trail, row.input)
                            set stop = "invalid query or event configuration"
                        } else if observed.matched {
                            if pareto or sol_improves(query.mode, tick, observed.score, best, score) {
                                set child = ExPrefix(attempts, result.world, row.positions, [ExTrail(parent.trail, row.input)])
                                set log = sol_emissions(top.node.log, tick, result.outputs)
                                node = SolNode(child, log, 0)
                                if pareto {
                                    point = OptPoint(opt_scores(observed.score), node)
                                    if len(axes) == 2 and len(points) >= 32 {
                                        set points = append(points, point)
                                        if len(points) >= sweep_at {
                                            set points = opt_sweep(points, axes)
                                            set sweep_at = 2 * len(points)
                                            if sweep_at < 64 {
                                                set sweep_at = 64
                                            }
                                        }
                                    } else {
                                        set points = opt_insert(query.opt.clauses, points, point)
                                    }
                                } else {
                                    set best = node
                                    set score = observed.score
                                }
                            }
                            set stop = sol_goal_stop(query, tick, strategy, prove)
                        }
                        if stop == "" and not terminal and sol_useful(shortest, tick, best) {
                            if len(buckets) == 0 {
                                while len(buckets) < bucket_count {
                                    set buckets = append(buckets, -1)
                                }
                            }
                            if child.id < 0 {
                                set log = sol_emissions(top.node.log, tick, result.outputs)
                            }
                            digest = sol_digest(cells, result.world, row.positions, log)
                            slot = digest % bucket_count
                            key = SolKey(digest, result.world, row.positions, log, buckets[slot])
                            if sol_seen(keys, epoch, key) {
                                set duplicates = duplicates + 1
                            } else {
                                if len(keys) >= capacity {
                                    set epoch = epoch + len(keys)
                                    set keys = []
                                }
                                set buckets = put(buckets, slot, epoch + len(keys))
                                set keys = append(keys, key)
                                estimate = sol_priority(unit, settings, result.world, strategy)
                                if estimate.problem.code != "" {
                                    if ignored == 0 {
                                        set first_hint = estimate.problem
                                    }
                                    set ignored = ignored + 1
                                }
                                if iterative and estimate.rank > threshold {
                                    if estimate.rank < higher {
                                        set higher = estimate.rank
                                    }
                                    if tick < deferred {
                                        set deferred = tick
                                    }
                                } else {
                                    var size = queued + 1
                                    if iterative {
                                        set size = active + 1
                                    }
                                    if size > opts.max_frontier {
                                        set stop = "frontier limit"
                                    } else {
                                        if size > peak {
                                            set peak = size
                                        }
                                        if child.id < 0 {
                                            set child = ExPrefix(attempts, result.world, row.positions, [ExTrail(parent.trail, row.input)])
                                        }
                                        node = SolNode(child, log, estimate.rank)
                                        if iterative {
                                            set pending = node
                                        } else {
                                            if breadth {
                                                set agenda = append(agenda, node)
                                            } else {
                                                var at = queued
                                                if at == len(agenda) {
                                                    set agenda = append(agenda, node)
                                                }
                                                while at > 0 and sol_precedes(node, agenda[(at - 1) / 2]) {
                                                    set agenda = put(agenda, at, agenda[(at - 1) / 2])
                                                    set at = (at - 1) / 2
                                                }
                                                set agenda = put(agenda, at, node)
                                            }
                                            set queued = queued + 1
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        } else if iterative {
            if higher == infinity or not sol_useful(shortest, deferred, best) {
                set running = false
            } else {
                set threshold = higher
                set higher = infinity
                set deferred = infinity
                set iterations = iterations + 1
                set epoch = epoch + len(keys)
                set keys = []
                set pending = root
            }
        } else if queued == 0 {
            set running = false
        } else {
            var selected = empty
            set queued = queued - 1
            if breadth {
                if head == len(current) {
                    set current = agenda
                    set agenda = []
                    set head = 0
                }
                set selected = current[head]
                set current = put(current, head, empty)
                set head = head + 1
            } else {
                set selected = agenda[0]
                tail = agenda[queued]
                set agenda = put(agenda, queued, empty)
                if queued > 0 {
                    var at = 0
                    var descending = true
                    while descending and 2 * at + 1 < queued {
                        var below = 2 * at + 1
                        if below + 1 < queued and sol_precedes(agenda[below + 1], agenda[below]) {
                            set below = below + 1
                        }
                        if sol_precedes(agenda[below], tail) {
                            set agenda = put(agenda, at, agenda[below])
                            set at = below
                        } else {
                            set descending = false
                        }
                    }
                    set agenda = put(agenda, at, tail)
                }
            }
            if sol_useful(shortest, selected.prefix.world.tick, best) {
                if shortest and not prove and best.prefix.world.tick >= 0 and selected.rank >= sol_rank(best.prefix.world.tick, 0) {
                    set stop = "first solution"
                } else {
                    set pending = selected
                }
            }
        }
    }
    if len(axes) == 2 and len(points) > 32 {
        set points = opt_sweep(points, axes)
    }
    if pareto and stop == "" {
        set stop = gs_limit(opts.limits, -1, -1)
    }
    if len(points) > 0 {
        set best = points[0].node
        set score = opt_score(points[0])
    }
    witness = sol_witness(best, score)
    found = witness.tick >= 0
    uncertain = earliest_sample >= 0 and (not shortest or not found or earliest_sample < witness.tick)
    if stop == "shortest" {
        set stop = ""
    }
    if stop == "" and uncertain {
        set stop = "sampled input domain"
    }
    complete = stop == ""
    proven = complete or problem.code == "" and found and sol_feasibility(query)
    optimal = found and not sol_feasibility(query) and proven
    var status = "INCOMPLETE"
    if problem.code != "" {
        set status = "INVALID"
    } else if found {
        set status = "FOUND"
    } else if complete {
        set status = "UNREACHABLE"
    }
    summary = Solution(status, settings, strategy, prove, complete, proven, optimal, witness, attempts, deepest, expanded, iterations, peak, duplicates, visits, rejected, blocked, earliest_sample >= 0, stop, gs_no_issue(), problem, invalid, ignored, first_hint, failures, selections, gs_no_issue())
    return OptRun(summary, points)
}
