record _gs_Trial {
    after: Int,
    enabled: Bool,
    value: _gs_World,
    label: Text
}

record _gs_Node {
    _gs_world: _gs_World,
    _gs_parent: Int,
    _gs_steps: Int,
    _gs_move: Text,
    _gs_chain: Int
}

record _gs_Best {
    _gs_found: Bool,
    _gs_node: _gs_Node,
    _gs_rank: Int
}

fn _gs_seen(_gs_nodes: List<_gs_Node>, _gs_first: Int, _gs_probe: _gs_World) -> Bool {
    var _gs_idx = _gs_first
    while _gs_idx >= 0 {
        _gs_item = _gs_nodes[_gs_idx]
        if _gs_item._gs_world == _gs_probe {
            return true
        }
        set _gs_idx = _gs_item._gs_chain
    }
    return false
}

fn _gs_update(_gs_old: _gs_Best, _gs_new: _gs_Node, _gs_policy: Text) -> _gs_Best {
    if not _gs_goal(_gs_new._gs_world) {
        return _gs_old
    }
    if _gs_policy == "find" or _gs_policy == "shortest" {
        return _gs_Best(true, _gs_new, _gs_new._gs_steps)
    }
    _gs_value = _gs_score(_gs_new._gs_world)
    if not _gs_old._gs_found or _gs_policy == "minimize" and _gs_value < _gs_old._gs_rank or _gs_policy == "maximize" and _gs_value > _gs_old._gs_rank {
        return _gs_Best(true, _gs_new, _gs_value)
    }
    return _gs_old
}

fn _gs_path(_gs_nodes: List<_gs_Node>, _gs_last: _gs_Node) -> Text {
    if _gs_last._gs_parent < 0 {
        return "initial world"
    }
    var _gs_reverse: List<Text> = []
    var _gs_at = _gs_last
    while _gs_at._gs_parent >= 0 {
        set _gs_reverse = append(_gs_reverse, _gs_at._gs_move)
        set _gs_at = _gs_nodes[_gs_at._gs_parent]
    }
    var _gs_i = len(_gs_reverse) - 1
    var _gs_result = _gs_reverse[_gs_i]
    while _gs_i > 0 {
        set _gs_i = _gs_i - 1
        set _gs_result = _gs_result + " → " + _gs_reverse[_gs_i]
    }
    return _gs_result
}

fn _gs_report(_gs_nodes: List<_gs_Node>, _gs_winner: _gs_Best, _gs_stop: Text, _gs_attempts: Int, _gs_ends: Int, _gs_rejected: Int, _gs_blocked: Int, _gs_duplicates: Int) -> Text {
    _gs_scored = _gs_mode() == "minimize" or _gs_mode() == "maximize"
    var _gs_out = "UNREACHABLE\nProof   no solution within depth " + text(_gs_limit())
    if _gs_stop != "" {
        set _gs_out = "INCOMPLETE\nProof   unresolved at the " + _gs_stop
    }
    if _gs_winner._gs_found {
        if _gs_stop == "" {
            set _gs_out = "FOUND\nProof   goal reached"
            if _gs_mode() == "shortest" {
                set _gs_out = "FOUND\nProof   shortest path"
            }
            if _gs_scored {
                set _gs_out = "FOUND\nProof   optimal within depth " + text(_gs_limit())
            }
        } else {
            set _gs_out = _gs_out + "\nBest observed"
        }
        set _gs_out = _gs_out + "\nPath   " + _gs_path(_gs_nodes, _gs_winner._gs_node)
        set _gs_out = _gs_out + "\nSteps   " + text(_gs_winner._gs_node._gs_steps)
        if _gs_scored {
            set _gs_out = _gs_out + "\nScore   " + text(_gs_winner._gs_rank)
        }
    }
    set _gs_out = _gs_out + "\nAttempts   " + text(_gs_attempts) + "   terminal visits   " + text(_gs_ends)
    return _gs_out + "   rejected   " + text(_gs_rejected) + "   blocked   " + text(_gs_blocked) + "   duplicates   " + text(_gs_duplicates)
}

fn _gs_solve() -> Text {
    _gs_policy = _gs_mode()
    _gs_first_hit = _gs_policy == "find" or _gs_policy == "shortest"
    _gs_max = _gs_limit()
    _gs_cap = _gs_budget()
    _gs_max_attempts = _gs_attempt_limit()
    _gs_size = _gs_count()
    if _gs_max < 0 or _gs_cap <= 0 or _gs_max_attempts < 0 or _gs_size < 0 or not _gs_first_hit and _gs_policy != "minimize" and _gs_policy != "maximize" {
        return "INVALID\nInvalid search settings"
    }
    _gs_start = _gs_initial()
    if not _gs_valid(_gs_start) {
        return "INVALID\nInitial world violates an invariant"
    }
    _gs_root = _gs_Node(_gs_start, -1, 0, "", -1)
    var _gs_nodes = [_gs_root]
    var _gs_best = _gs_update(_gs_Best(false, _gs_root, 0), _gs_root, _gs_policy)
    if _gs_max == 0 or _gs_first_hit and _gs_best._gs_found {
        return _gs_report(_gs_nodes, _gs_best, "", 0, 0, 0, 0, 0)
    }
    var _gs_heads: List<Int> = []
    while len(_gs_heads) < 8191 {
        set _gs_heads = append(_gs_heads, -1)
    }
    set _gs_heads = put(_gs_heads, _gs_hash(_gs_start) % len(_gs_heads), 0)
    var _gs_head = 0
    var _gs_attempts = 0
    var _gs_ends = 0
    var _gs_rejected = 0
    var _gs_blocked = 0
    var _gs_duplicates = 0
    while _gs_head < len(_gs_nodes) {
        if _gs_ends >= _gs_cap {
            return _gs_report(_gs_nodes, _gs_best, "futures limit", _gs_attempts, _gs_ends, _gs_rejected, _gs_blocked, _gs_duplicates)
        }
        _gs_here = _gs_nodes[_gs_head]
        _gs_length = _gs_here._gs_steps + 1
        var _gs_n = _gs_enabled(_gs_here._gs_world, 0)
        if _gs_n < 0 or _gs_n > _gs_size {
            return "INVALID\nInvalid enabled event"
        }
        if _gs_n == _gs_size {
            set _gs_blocked = _gs_blocked + 1
            set _gs_ends = _gs_ends + 1
        }
        while _gs_n < _gs_size {
            if _gs_ends >= _gs_cap {
                return _gs_report(_gs_nodes, _gs_best, "futures limit", _gs_attempts, _gs_ends, _gs_rejected, _gs_blocked, _gs_duplicates)
            }
            if _gs_attempts >= _gs_max_attempts {
                return _gs_report(_gs_nodes, _gs_best, "step limit", _gs_attempts, _gs_ends, _gs_rejected, _gs_blocked, _gs_duplicates)
            }
            _gs_trial = _gs_try(_gs_here._gs_world, _gs_n)
            if not _gs_trial.enabled or _gs_trial.after != _gs_n + 1 {
                return "INVALID\nInconsistent event enumeration"
            }
            set _gs_attempts = _gs_attempts + 1
            if not _gs_valid(_gs_trial.value) {
                set _gs_ends = _gs_ends + 1
                set _gs_rejected = _gs_rejected + 1
            } else {
                if _gs_length == _gs_max {
                    set _gs_ends = _gs_ends + 1
                }
                _gs_bucket = _gs_hash(_gs_trial.value) % len(_gs_heads)
                _gs_previous = _gs_heads[_gs_bucket]
                if _gs_seen(_gs_nodes, _gs_previous, _gs_trial.value) {
                    set _gs_duplicates = _gs_duplicates + 1
                } else {
                    _gs_child = _gs_Node(_gs_trial.value, _gs_head, _gs_length, _gs_trial.label, _gs_previous)
                    set _gs_best = _gs_update(_gs_best, _gs_child, _gs_policy)
                    if _gs_first_hit and _gs_best._gs_found {
                        return _gs_report(_gs_nodes, _gs_best, "", _gs_attempts, _gs_ends, _gs_rejected, _gs_blocked, _gs_duplicates)
                    }
                    if _gs_length < _gs_max {
                        set _gs_heads = put(_gs_heads, _gs_bucket, len(_gs_nodes))
                        set _gs_nodes = append(_gs_nodes, _gs_child)
                    }
                }
            }
            set _gs_n = _gs_enabled(_gs_here._gs_world, _gs_trial.after)
            if _gs_n < _gs_trial.after or _gs_n > _gs_size {
                return "INVALID\nInvalid enabled event"
            }
        }
        set _gs_head = _gs_head + 1
    }
    return _gs_report(_gs_nodes, _gs_best, "", _gs_attempts, _gs_ends, _gs_rejected, _gs_blocked, _gs_duplicates)
}
