record ExOutcome {
    name: Text,
    args: List<Val>,
    from: Text,
    to: Text
}

record ExModel {
    name: Text,
    adapter: Text,
    version: Text,
    initial: Text,
    sampled: Bool,
    outcomes: List<ExOutcome>
}

record ExInput {
    call: Call,
    outcome: ExOutcome
}

record ExEvent {
    rule: PlanEvent,
    decl: Int,
    model: Int,
    sampled: Bool,
    ordered: List<ExOutcome>
}

record ExSettings {
    options: Options,
    plan: Text,
    query: PlanSpec,
    horizon: Int,
    budget: Int,
    events: List<ExEvent>,
    omitted_steps: List<Text>,
    checks: List<Text>,
    models: List<ExModel>,
    search_version: Text,
    error: Issue
}

record ExEligibility {
    allowed: Bool,
    positions: List<Text>,
    error: Issue
}

record ExHistory {
    inputs: List<ExInput>,
    terminal: Text,
    diagnostic: Issue
}

record ExViolation {
    diagnostic: Issue,
    histories: Int,
    inputs: List<ExInput>,
    committed: World,
    candidate: World
}

record ExSelection {
    prefix: Int,
    parent: Int,
    input: ExInput
}

record Exploration {
    settings: ExSettings,
    status: Text,
    complete: Bool,
    terminal_paths: Int,
    passed: Int,
    failed: Int,
    blocked: Int,
    attempts: Int,
    deepest_attempt: Int,
    pending_prefixes: Int,
    sampled: Bool,
    stopped_by: Text,
    failures: List<ExViolation>,
    initialization_error: Issue,
    configuration_error: Issue,
    invalid_prefix: List<ExInput>,
    first_blocked: List<ExInput>,
    selections: List<ExSelection>,
    histories: List<ExHistory>,
    error: Issue
}

record SolWitness {
    inputs: List<ExInput>,
    tick: Int,
    score: Val,
    world: World,
    outputs: List<Val>
}

record Solution {
    status: Text,
    settings: ExSettings,
    strategy: Text,
    proof_requested: Bool,
    complete: Bool,
    proven: Bool,
    optimal: Bool,
    witness: SolWitness,
    attempts: Int,
    deepest_attempt: Int,
    expanded: Int,
    iterations: Int,
    peak_frontier: Int,
    duplicates: Int,
    terminal_visits: Int,
    rejected: Int,
    blocked: Int,
    sampled: Bool,
    stopped_by: Text,
    initialization_error: Issue,
    configuration_error: Issue,
    invalid_prefix: List<ExInput>,
    ignored_heuristics: Int,
    first_heuristic_error: Issue,
    failures: List<ExViolation>,
    selections: List<ExSelection>,
    error: Issue
}

fn ex_no_outcome() -> ExOutcome {
    return ExOutcome("", [], "", "")
}

fn ex_no_input() -> ExInput {
    return ExInput(ev_no_call(), ex_no_outcome())
}

fn ex_problem(code: Text, message: Text) -> Issue {
    return Issue("Driver", code, message, 0, 0, [])
}
