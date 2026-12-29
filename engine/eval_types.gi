record Val {
    tag: Int,
    num: Int,
    str: Text,
    items: List<Val>
}

record EvOp {
    opcode: Int,
    operand: Int,
    term: Term,
    literal: Val
}

record EvTape {
    after: Int,
    ops: List<EvOp>
}

record World {
    tick: Int,
    values: List<Val>,
    committed: Bool,
    origin: Text
}

record Call {
    name: Text,
    args: List<Val>
}

record EvRead {
    tick: Int,
    owner: Text,
    name: Text,
    start: Int,
    after: Int,
    value: Val
}

record EvWrite {
    name: Text,
    start: Int,
    after: Int,
    expr_start: Int,
    expr_after: Int,
    previous: Val,
    value: Val
}

record EvResult {
    value: Val,
    reads: List<EvRead>,
    error: Issue
}

record Frame {
    start: Int,
    after: Int,
    call: Call,
    world: World,
    reads: List<EvRead>,
    writes: List<EvWrite>,
    outputs: List<Val>,
    candidate: World,
    error: Issue
}

record Path {
    start: World,
    frames: List<Frame>,
    locals: List<Val>,
    world: World,
    error: Issue
}

record EvCursor {
    pc: Int,
    locals: List<Val>,
    frame: Frame
}

record EvNode {
    anchor: Val,
    parent: Int,
    children: List<Int>,
    incoming: Frame,
    rejected: List<Frame>
}

record EvHistory {
    nodes: List<EvNode>,
    current: Int,
    error: Issue
}

record VrCounts {
    total: Text,
    covered: Text,
    passed: Text,
    failed: Text,
    step_attempts: Int,
    failing_prefixes: Int
}

record VrFailure {
    diagnostic: Issue,
    assignments: Text,
    witness: List<Int>,
    last_committed_tick: Int
}

record VrScenario {
    name: Text,
    choices: List<ParamSpec>,
    status: Text,
    counts: VrCounts,
    failures: List<VrFailure>,
    sampled: Bool,
    sampled_inputs: List<List<Int>>
}

record VrReport {
    status: Text,
    complete: Bool,
    counts: VrCounts,
    scenarios: List<VrScenario>,
    stopped_by: Text,
    initialization_error: Issue,
    error: Issue
}

fn ev_int(n: Int) -> Val {
    return Val(1, n, "", [])
}

fn ev_bool(b: Bool) -> Val {
    if b {
        return Val(2, 1, "", [])
    }
    return Val(2, 0, "", [])
}

fn ev_text(s: Text) -> Val {
    return Val(3, 0, s, [])
}

fn ev_list(items: List<Val>) -> Val {
    return Val(4, 0, "", items)
}

fn ev_none() -> Val {
    return Val(0, 0, "", [])
}

fn ev_no_world() -> World {
    return World(-1, [], false, "")
}

fn ev_no_call() -> Call {
    return Call("", [])
}

record VrInterval {
    low: Int,
    high: Int,
    diagnostic: Issue
}

record VrCompared {
    report: VrReport,
    compared: Text,
    affected: Text,
    scenario_name: Text,
    inputs: List<Int>,
    intervals: List<VrInterval>,
    truncated: Bool
}

record EvEvidence {
    name: Text,
    left_expression: Text,
    left: Val,
    operator: Text,
    right_expression: Text,
    right: Val
}

record EvPosition {
    anchor: Val,
    index: Int
}

record EvPlayback {
    history: EvHistory,
    consumed: Int
}
