# Hellfire

Hellfire exists to challenge conventions, inspire curiosity, make the simple effortless, the complex clear, and the unexplored as approachable as the familiar, while ensuring the unused costs nothing.

**0.6.0-unstable** implements language draft 0.2. Use macOS on Apple Silicon to build native programs or cross-compile for Windows x64.

Hellfire is unstable. Language rules, generated code and the host interface can change between releases.

**Efficiency is a continuing goal.** Hellfire looks for changes that make a program faster, smaller and less demanding on memory at the same time. Ordinary builds use compiler analysis. Optional simulation compares alternatives on the workloads you supply and reports where they lose.

A clean `check --strict` means the checker found no blocking issue. It can miss equivalent functions, and a call whose result is ignored can still matter if it performs a check or causes an observable effect. Use `explain --why` to trace a dependency and `compare` to look for an input that distinguishes two implementations.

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

### Text and lists

`text_find(value, part)` returns the first matching byte offset or `-1`. `text_find_from(value, part, start)` starts at a UTF-8 boundary. `text_matches_at(value, part, offset)` checks one position. `text_filter(values, query)` returns matching row indexes in order.

Use `text_join(parts, separator)`, `text_repeat(value, count)` and `text_trim(value)` to build and clean text. `text_lower`, `text_upper` and `text_fold` handle Unicode case conversion. `text_nfc`, `text_nfd`, `text_nfkc` and `text_nfkd` normalize text. Search compares the supplied bytes. Normalize and fold both sides when those distinctions should disappear.

`--std` adds `next_scalar`, `previous_scalar`, `scalar_at`, `split` and `replace_all`. `reserve(values, capacity)` reserves list storage without changing the list’s length.

## Find work that changes nothing

```sh
./hellfire check examples/add.gi --entry add --strict --no-alloc add
./hellfire explain examples/search.gi --why main.rename --workloads examples/search.json --save-witnesses change
./hellfire replay change/original.gtrace
./hellfire replay change/candidate.gtrace
```

`check` follows values through calls, branches, record fields and writes. It can catch a parameter that gets passed around but never affects an answer or a check. `--strict` blocks proven findings. Similar functions and discarded results that might still fail or have effects need review.

`explain --why` shows a dependency path and possible allocations. With inputs, it also changes the selected function, binding or field in a temporary copy. Here it replaces reads of `rename` with `false`. The third call, `[256, "東京", true]`, changes the result from `219033562` to `851945223`.

`compare --without HELPER` forwards the one parameter matching the helper’s return type. All arguments still run. Use `--candidate-entry` to compare two functions and `--challenge` to try generated inputs. A difference gives you a witness. Agreement on sampled inputs leaves other inputs open.

### Keep a change within budget

```sh
./hellfire size --std examples/calculator.gi --json
./hellfire build examples/add.gi --entry add --strict --no-alloc add --max-bytes 65536 --max-code-bytes 4096 -o add
./hellfire check examples/add.gi --entry add --against main --no-new-hosts
./hellfire size examples/add.gi --entry add --against main --max-growth 0
```

`size` accounts for linked code, constants, resources and other file bytes. `--no-alloc` checks ordinary ARM64 code and its callees for possible Hellfire allocations. A failed build limit leaves the previous output intact.

The last two commands use a Git checkout. `--against` also accepts a file. Both sides use the current compiler. `check` flags new proven findings and allocation regressions. `--no-new-hosts` rejects new reachable host dependencies. `compare --against` checks behavior and can enforce `--max-slowdown-percent` on explicit workloads.

With an entry point, `check --against` counts distinct places where reachable code may allocate. It also counts how many can run repeatedly in a loop or through recursion. Moving work into a helper keeps it in scope. Removing one site can offset adding another, and a single site can run many times. Use `compare` to measure requests and bytes on concrete inputs.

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

Ordinary builds keep loop values in registers, reuse uniquely owned storage and merge identical private code and literals. The compiler can replace dense branches with packed lookups, regular tables with arithmetic and eligible loops with checked formulas. [Handshakes](examples/handshakes.gi) and [totals](examples/totals.gi) already run in constant time. Standalone macOS builds omit private and exported symbols by default. Set `HELLFIRE_KEEP_SYMBOLS=1` to keep them for debugging. Library exports stay available.

```sh
./hellfire optimize examples/handshakes.gi --plan gathering --arg guests=99991..100000 --inputs 100000 --samples speed.json
./hellfire optimize examples/totals.gi --arg count=399991..400000 --inputs 400000 --samples memory.json
./hellfire emit examples/totals.gi --variant stream --show-source
./hellfire build examples/totals.gi --entry total --variant stream -o total
```

The examples ask for a 10,000× speedup and half the baseline process memory. Expect `TARGET_UNMET` or `NO_MATCH` when the ordinary build leaves too little room for those gains. The samples show what each candidate actually cost.

```sh
./hellfire optimize --with examples/experiments.gi examples/guarded.gi --plan storage --scenario two_draws --inputs 40,51 --samples storage.json
```

This compares the interpreter and bytecode engine with heap and arena allocation. `--cases` bounds behavior checks. Defaults are 100 native inputs or 10,000 scenario assignments. `--inputs` selects the timed case. A detected difference disqualifies the candidate.

Timing uses 20 warm-ups and 1,000 observations per round. Tiny native calls run in batches. `latency` means p99 in nanoseconds. Native `memory` measures peak process bytes for a standalone invocation. Scenario memory includes the worker. A separate untimed run counts allocation requests and bytes. Timings vary with hardware and load. A speedup describes this workload, and finite checks cannot prove universal equivalence.

### Try several workloads

```sh
./hellfire optimize examples/search.gi --workloads examples/search.json --arg count=0..8 --rounds 3 --save-builds searches
./hellfire emit examples/search.gi --variant indexed --show-source >indexed.gi
./hellfire compare examples/search.gi indexed.gi --workloads examples/search.json
./hellfire build examples/search.gi --variant indexed -o search
./search 256 東京 true
```

Each JSON row supplies one timed call. The extra range adds nine behavior checks. Pass an odd number of rounds from 1 to 9 to vary candidate order. Hellfire uses the median round by mean time per call and the median peak memory across standalone runs. It checks each repeated result.

Hellfire first looks for a faster, smaller build that also uses fewer resources. Next it prefers a faster, smaller build, then other improvements. Every choice must satisfy the plan. On each workload, Hellfire protects mean time, p99, executable bytes, linked code and constant bytes, peak process memory, allocation counts and requested bytes, including heap costs. It also protects each objective you specify. For example, `minimize p95` rules out a higher p95 even when the average improves. Hellfire compares direct timing metrics before rounding. A gain on one workload cannot cancel a slowdown on another.

If nothing qualifies, Hellfire keeps the baseline when it meets the plan. Otherwise it reports `NO_MATCH`. Add `--allow-tradeoffs` to consider compromises only after checking for improvements that preserve all protected metrics. The report lists losses under `protected_regressions`. It numbers compound objectives in plan order, starting at `objective_1`. `fastest` identifies the best worst-case speedup. `selected` identifies the recommendation and determines whether the speed target was met.

`register` and `inline` try alternative ARM64 code generation. `stream` and `series` rewrite loops. `memo`, `adaptive`, `indexed` and `postings` explore reuse across queries. `lookup` and `unpack` change data access. `compact` encodes integer tables with offsets or a dictionary. `capacity` reserves bounded list storage. `specialize` simplifies calls using constants established from the program. `fused` combines compatible rewrites.

`snapshots` stores only the values a program will read from eligible list histories. On ARM64, `reuse` lets a call reuse storage from private records after their last reference is released. `chunks64` and `chunks512` change how many elements fit in each block of a shared list. The default is 128. These two variants change the runtime linked into an ARM64 executable, so use `build`, `run` or `size` to try them. Larger blocks can save allocations and make each copy more expensive.

After linking the first set, Hellfire uses actual file and section sizes to choose up to four programs for a second pass. It tries up to six additional combinations. Use a reported name such as `--variant specialize+series` to reproduce a combination. Repeat `--candidate FILE` to include your own implementations.

Open `searches/report.json` for the file names and SHA-256 hashes of the measured programs on the frontier. The frontier includes alternatives with trade-offs so you can inspect them. Identical executables share a measurement. An incomplete run saves only the report.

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

Hellfire’s compiler is an ordinary Hellfire program. Combine its source files in build order.

```sh
export LC_ALL=C
cat compiler/*.gi >build/compiler.gi
./hellfire optimize build/compiler.gi --entry main --arg 'source=fn add(a: Int, b: Int) -> Int { return a + b }' --arg entry=add
```

Run `./tools/benchmark.sh` to measure arithmetic, Unicode, parsing, collections, snapshots, orders and self-compilation. It prints the directory containing the reports.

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

### Build for a host

```sh
./hellfire build examples/add.gi --entry add --library -o add.o
./hellfire emit examples/add.gi --target windows-x64 --entry add >add.c
./hellfire build examples/add.gi --target windows-x64 --entry add -o add.exe
```

`--library` exports the chosen function as `g_add`. Omit `--entry` to export all functions. On macOS, link the object with the required runtime objects. Windows output goes through C and Clang. Set `HELLFIRE_WINDOWS_SDK` to an existing xwin SDK and `HELLFIRE_LLD_LINK` to `lld-link`. Emitting C needs neither. `--library` produces a COFF object on Windows.

## Rebuild Hellfire

The macOS archive includes a working compiler. A Git checkout and the source archive include `bootstrap/hellfirec`, the ARM64 compiler from Hellfire’s 0.3.0-unstable macOS build. Its source is `compiler/hellfire.gi` in the first commit.

```sh
shasum -a 256 -c bootstrap/SHA256SUMS
./hellfire bootstrap
./hellfire rebuild
./hellfire test
```

The checksum verifies the compiler against the bundled manifest. Verify the origin of the checkout or archive separately. Bootstrap repeats the check before running the compiler and builds Hellfire from local sources. It downloads nothing. Use `./hellfire rebuild` to build with the installed compiler.

[The compiler](compiler/), [ARM64 encoder](engine/assemble.gi) and [model tools](engine/service.gi) are written in Hellfire. Rebuilds compare assembly and executables from stages two and three on the same toolchain. The encoder also reproduces itself.

Hellfire assembles its own compiler output. The native archive includes runtime objects. Hellfire checks those objects against the runtime sources before reuse. A cold bootstrap or a missing or stale object needs Apple’s assembler. Hosted builds use the system linker and SDK.

`./hellfire test` includes G01–G28 from draft 0.2, both model evaluators, search and replay, native compilation, memory behavior and editor checks. Use `--json` for structured reports. Exit codes are `0` for success, `1` for failure or no solution, `2` for invalid input and `3` for incomplete work or an unmet speedup target.

## License

Hellfire is licensed under [Apache-2.0 WITH LLVM-exception](LICENSE).
