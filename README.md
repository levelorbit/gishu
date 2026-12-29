# Hellfire

Hellfire exists to challenge conventions, inspire curiosity, make the simple effortless, the complex clear, and the unexplored as approachable as the familiar, while ensuring the unused costs nothing.

**0.5.1-unstable** targets macOS on Apple Silicon and implements language draft 0.2.

## Start with a function

```hellfire
fn add(a: Int, b: Int) -> Int {
    return a + b
}
```

```sh
./hellfire call examples/add.gi add 2 3
```

That prints `5`. A file of functions needs no entry point. Give an application a `main` function or select one with `build --entry`.

```sh
./hellfire run --std examples/calculator.gi "6 * 7"
./hellfire build --std examples/calculator.gi -o calculator
./calculator "84 / 2"
```

Both calculations give `42`. `--std` brings in [the standard library](std/core.gi). Use `--with FILE` to include additional definitions in the same namespace.

The native archive includes a working compiler. Building programs needs Apple’s Command Line Tools. For a first build from source, see [Rebuild Hellfire](#rebuild-hellfire).

## Read the language

`Int` has checked signed 64-bit arithmetic. `Bool` is `true` or `false`. `Text` holds Unicode. `len` counts Unicode scalars in text. `byte_count`, `byte_at` and `slice` use UTF-8 byte offsets. `List<T>` holds values of one type. A `record` groups named fields.

`name = value` captures an independent value. `var` and `set` allow local updates. Use `if`, `else` and `while` for control flow. Functions can call each other recursively.

Hellfire has no comments. Express intent through names, types, constraints and executable examples. Keep historical reasoning in design documents and version control.

## Understand a change

[The battery](examples/battery.gi) starts with 100 units and must keep 10 in reserve. `state` holds a value across ticks. `:=` defines a link that reads its dependencies on demand. A step proposes changes with `next`. Its writes and outputs commit together if every invariant holds.

```sh
./hellfire simulate examples/battery.gi --inputs 40,51 --save-trace battery.gtrace
./hellfire trace battery.gtrace usable
./hellfire replay battery.gtrace --fork-at 1 --call 'draw(49)' --inspect usable
```

The first command deliberately fails. The second draw would leave 9 units. Hellfire keeps the committed 60. The fork tries 49 instead and finishes with 11 units, one usable.

```sh
./hellfire verify examples/guarded.gi --backend bytecode
./hellfire compare examples/battery.gi --without reserve
./hellfire probe examples/shares.gi share --arg total=12 --arg people=-4..4
./hellfire trace examples/battery.gi --outline
./hellfire lsp
```

The guarded model passes 10,050 assignments. The probe isolates division by zero at `people=0`. `trace` on source shows possible dependencies. A model trace also shows the values actually read. The language server speaks LSP over standard input and output.

Traces embed source and inputs. Review them before sharing. Save commands require a new path.

## Search for a solution

```sh
./hellfire solve examples/cube.gi --algorithm bfs --prove
./hellfire solve examples/cube.gi --depth 6
./hellfire build examples/cube.gi --plan solve -o cube
./cube
```

[The puzzle](examples/cube.gi) is a 2×2×2 cube with one fixed corner. Moves 0 through 5 mean R, R′, U, U′, F and F′. The shortest solution is **F′ U R′ F R U′ R′**. Six moves are insufficient.

Choose `bfs`, `astar` or `idastar`. A proof covers the model, allowed events, input domains and bounds in the report. An interrupted or sampled search can still return a useful witness. Replay checks that witness. It does not repeat the optimality search.

## Compare trade-offs

[The delivery model](examples/routes.gi) offers five routes.

```hellfire
optimize dispatch {
    depth = 1
    event deliver when not delivered
    goal = delivered
    require wear <= 6
    minimize time
    minimize energy
}
```

```sh
./hellfire optimize examples/routes.gi --prove --save-witnesses routes
./hellfire replay routes/witness-2.gtrace
```

One route exceeds the wear limit. Another loses on both objectives. The remaining `(time, energy)` pairs are `(2, 48)`, `(5, 12)` and `(8, 4)`. Improving either score costs something on the other.

Use `require` for an endpoint condition and `invariant` for a rule that must hold throughout execution. `minimize moves` counts steps unless the program defines `moves`. An optimization can target an existing state by name. `trace FILE plan.cube` selects the optimization attached to `cube`.

### A motor for the cube

[The robot](examples/robot.gi) reuses the cube’s rules. It queues the turns and chooses one of three motor settings. The costs are illustrative.

```sh
./hellfire optimize --with examples/cube.gi examples/robot.gi --plan cube --prove --save-witnesses motor
./hellfire replay motor/witness-2.gtrace
```

All three schedules use seven turns. In `(time, energy, mechanical_wear)` order, the frontier is `(35, 14, 7)`, `(21, 21, 14)` and `(14, 49, 35)`. The middle setting trades a little more energy and wear for a shorter run.

## Ask the machine

[Handshakes](examples/handshakes.gi) asks for a 10,000× speedup. [Totals](examples/totals.gi) asks to use at most half the baseline memory.

```sh
./hellfire optimize examples/handshakes.gi --plan gathering --arg guests=-10..100000 --inputs 100000 --samples speed.json
./hellfire optimize examples/totals.gi --arg count=-10..400000 --inputs 400000 --samples memory.json
./hellfire emit examples/totals.gi --variant stream --show-source
./hellfire build examples/totals.gi --entry total --variant stream -o total
```

Hellfire tries eligible implementations. `register` keeps scalar expressions in registers. `inline` also expands small helpers. `series` replaces supported counting loops with checked sums. `stream` fuses compatible loops to remove a temporary list. `--show-source` shows the executable definitions for the last two rewrites. Repeat `--candidate FILE` to compare your own algorithms with the same function signature.

```sh
./hellfire optimize --with examples/experiments.gi examples/guarded.gi --plan storage --scenario two_draws --inputs 40,51 --samples storage.json
```

This compares the interpreter and bytecode engine with heap and arena allocation. `--cases` bounds behavior checks. Defaults are 100 native inputs or 10,000 scenario assignments. `--inputs` selects the timed case. A detected difference disqualifies the candidate.

Timing uses 20 warm-ups and 1,000 observations. Tiny native calls run in batches. `latency` means p99 in nanoseconds. Native `memory` measures peak process bytes for one standalone invocation. Scenario memory includes the worker. A separate untimed run counts allocation requests and bytes. Timings vary with hardware and load. A speedup describes this workload, and finite checks cannot prove universal equivalence.

### Keep the measured programs

`series` can also recognize a repeating sum after `stream` removes a temporary list. In `total`, every complete cycle of 100 terms contributes 4,950. Hellfire calculates that contribution at compile time.

```sh
./hellfire emit examples/totals.gi --variant series --show-source
./hellfire optimize examples/totals.gi --arg count=-10..400000 --inputs 400000 --save-builds compact
```

Open `compact/report.json` for the file names and SHA-256 hashes of the measured programs on the frontier. Identical executables share a measurement. An incomplete run saves only the report.

### Compile a scenario

```sh
./hellfire optimize --with examples/experiments.gi examples/guarded.gi --plan simulation --scenario two_draws --inputs 40,51 --specialize --save-builds draws
./draws/candidate-4 40 51
./draws/candidate-4 40 49
```

`--specialize` adds a native program to the four engine configurations. It takes the scenario’s choices as arguments. The first run accepts 40 and declines 51, leaving 60. The second accepts both requests and leaves 11.

Hellfire checks every input against the interpreter before timing. It compares calls, outputs, captures, committed states and the JSON result. One failing assignment stops the experiment. The full domain must fit within `--cases`, which defaults to 10,000. Recorded values must be `Int`, `Bool` or `Text`.

The timer includes recording the native results and checking them for consistency. It excludes JSON formatting. Peak memory covers each timing worker. A missed speedup target returns exit code `3`. A verified native build on the frontier is still available in `draws` alongside its generated `.gi` source and `report.json`. The other configurations run inside Hellfire.

### Measure the compiler

Hellfire’s compiler is an ordinary Hellfire program. Give it source text and an entry point. It returns assembly.

```sh
./hellfire optimize compiler/hellfire.gi --entry main --arg 'source=fn add(a: Int, b: Int) -> Int { return a + b }' --arg entry=add
```

This measures compilation of `add`. To compare two compilers, add `--candidate` with the path to the other compiler’s `.gi` file. Hellfire checks that both produce identical assembly and diagnostics on the chosen input before it times them.

Small files use a direct scan for names. From 24 declarations onward, the compiler builds an index so it can resolve names without repeatedly scanning the file.

## Choose a profile

| Profile | Result |
| --- | --- |
| `native` | An ARM64 application. Unused functions are stripped. |
| `bare` | A freestanding object or raw ARM64 code for the supported subset. |
| `simulate` | A packaged model with history, replay and search tools. |

```sh
./hellfire build examples/add.gi --profile bare --entry add --format flat -o add.bin
./hellfire build examples/guarded.gi --profile simulate -o battery
./battery verify
```

The compiler infers borrows, transfers ownership and keeps eligible short-lived aggregates on the stack. Dynamic values can still allocate and use reference counting. Shared lists use copy-on-write. Bare code traps on checked faults. Raw pointers, custom allocators and a complete operating-system target remain future work.

## Rebuild Hellfire

The macOS archive includes a working compiler. A Git checkout and the source archive include `bootstrap/hellfirec`, the ARM64 compiler from Hellfire’s 0.3.0-unstable macOS build. Its source is `compiler/hellfire.gi` in the first commit.

```sh
shasum -a 256 -c bootstrap/SHA256SUMS
./hellfire bootstrap
./hellfire rebuild
./hellfire test
```

The checksum verifies the compiler against the bundled manifest. Verify the origin of the checkout or archive separately. Bootstrap repeats the check before running the compiler and builds Hellfire from local sources. It downloads nothing. Use `./hellfire rebuild` to build with the installed compiler.

[The compiler](compiler/hellfire.gi), [ARM64 encoder](engine/assemble.gi) and [model tools](engine/service.gi) are written in Hellfire. Rebuilds compare assembly and executables from stages two and three on the same toolchain. The encoder also reproduces itself.

Hellfire assembles its own compiler output. The native archive includes runtime objects. Hellfire checks those objects against the runtime sources before reuse. A cold bootstrap or a missing or stale object needs Apple’s assembler. Hosted builds use the system linker and SDK.

`./hellfire test` includes G01–G28 from draft 0.2, both model evaluators, search and replay, native compilation, memory behavior and editor checks. Use `--json` for structured reports. Exit codes are `0` for success, `1` for failure or no solution, `2` for invalid input and `3` for incomplete work or an unmet speedup target.

## License

Hellfire is licensed under [Apache-2.0 WITH LLVM-exception](LICENSE).
