# Hellfire guide

[Install Hellfire](../README.md#install) and run these examples from the project root. They use the 0.7 checkout and a POSIX shell. With a standalone compiler, substitute its path for `./hellfire`. In PowerShell, use `.\hellfire.exe` and give Windows executables an `.exe` extension. For the published `.gi` examples, use the [0.6.0-unstable guide](https://github.com/levelorbit/hellfire/blob/0.6.0-unstable/README.md).

## Start with a function

[One function](../examples/add.hellfire) is enough to get started.

```hellfire
fn add(a: Int, b: Int) -> Int {
    return a + b
}
```

```console
$ ./hellfire call examples/add.hellfire add 2 3
5
```

An application normally starts at `main`. Use `build --entry NAME` to select another function. `--std` brings in the [standard library](../std/core.hellfire). `--with FILE` adds definitions to the same namespace. Use `-` to read source from standard input.

Create a fresh directory for the examples. Keep using the same shell so later commands can find the outputs. Save commands require new paths.

```sh
demo=$(mktemp -d build/examples.XXXXXXXX)
./hellfire run --std examples/calculator.hellfire "6 * 7"
./hellfire build --std examples/calculator.hellfire -o "$demo/calculator"
"$demo/calculator" "84 / 2"
```

Both calculations give `42`. The first runs the source directly. The second runs the native executable you built.

## Read a program

Native functions support recursion, records, local updates with `var` and `set`, and control flow with `if`, `else` and `while`. A binding such as `saved = values` captures an independent value. `List<T>` holds values of one type.

`Int` uses checked signed 64-bit arithmetic. `Bool` is `true` or `false`. `Text` holds Unicode. In native code, `len` counts Unicode scalars in text. `byte_count`, `byte_at` and `slice` use UTF-8 bytes.

`text_find` returns the first matching byte offset or `-1`. `text_find_from` starts at a UTF-8 boundary. Search compares bytes. Normalize and fold both inputs when those distinctions should disappear. `text_filter` returns matching row indexes in order.

## Inspect the API

`./hellfire docs` generates the standard library reference from checked declarations. Give it a source file to inspect that file. Add `--json` for machine-readable signatures and source spans.

```sh
./hellfire docs
./hellfire docs --json
./hellfire docs examples/routes.hellfire
./hellfire docs examples/routes.hellfire --json
./hellfire trace std/core.hellfire clamp --json
```

`docs` uses the same checked outline as `trace FILE --outline`. With no file it reads the standard library embedded in the executable. Relative file arguments use your current directory. Supply a primary source file when adding `--std` or `--with FILE`. For example, `./hellfire docs examples/robot.hellfire --with examples/cube.hellfire` includes the shared definitions.

Use `trace` with a declaration name for static references. For example, `clamp` calls `minimum` and `maximum`. `./hellfire lsp` serves editors over standard input and output.

```console
$ ./hellfire call std/core.hellfire ends_with x longer
false
$ ./hellfire call std/core.hellfire ends_with 東京 京
true
```

Hellfire source has no comments in this release. Use names, types, constraints and executable examples to express intent.

## Limit services and failures

Hellfire follows calls to infer which external services a function can use and which named failures can escape. To make that a promise to callers, put a contract after the return type.

- `pure` allows no services or named failures.
- `uses(clock, filesystem)` allows those two services. `fails(ClockError, FileError)` allows those two failures. Write `uses` before `fails`. Omitting either group from a contract leaves it empty.
- With no contract, callers inherit what the function can actually reach. A redundant permission produces `RedundantEffect`. `--strict` makes that warning block the check.

In [the month example](../examples/effects.hellfire), `require_month` calls `fail(InvalidMonth, "Expected a month from 1 to 12")`. Its caller also declares `fails(InvalidMonth)`. Try a bad input and inspect the path.

```sh
./hellfire docs examples/effects.hellfire
./hellfire check examples/effects.hellfire --json
./hellfire run examples/effects.hellfire 13 --json
```

The last command exits with status 1. `main -> require_month` explains where `InvalidMonth` can come from. A failure type is a name. The message carries the detail. Overflow, bounds checks and similar runtime faults remain possible in a `pure` function.

In [the save example](../examples/providers.hellfire), `stamp` reads a clock. Change its contract to `pure` in a scratch copy. Even if the call moves into a helper, `check` and `docs` show the path to `os_now` and reject the clock and `ClockError`. The analysis includes calls in branches that might never run. JSON includes a path and source spans for each inferred effect. A runtime path marked `"path_kind":"static"` is one possible route through the source.

Hellfire knows the signatures of `os_now`, `os_read` and `os_save`. It trusts declared contracts on other host functions. An unannotated external function or a one-argument `fail(message)` leaves behavior unknown. A contract that depends on that unknown behavior fails verification. In models, functions still obey the existing purity rules. Use steps for state changes.

A contract violation exits with status 1 in both text and JSON. Use `check` or `docs` to see the call path.

### Test a failed save

```sh
./hellfire run examples/providers.hellfire notes --with examples/provider_fakes.hellfire \
    --provide os_now=fixed_clock --provide os_read=stored --provide os_save=decline
```

The [test providers](../examples/provider_fakes.hellfire) return time `42` and the text `original`. The save declines the expected replacement. The application reads again and prints `kept original`. It never opens the real `notes` file. Once a test substitutes a provider, it must cover every reachable host call. Each replacement must match the host signature, reach no external service and introduce no new failure type.

A separate [filesystem test](../tests/providers.sh) forces a real write to fail before replacement. It checks the original bytes and looks for leftover temporary files. `os_save` returns `false` when it cannot publish the file. An invalid path containing a zero byte can raise `FileError`. Atomic replacement alone gives no guarantee that a completed write survives power loss.

## Model a change

[The battery](../examples/battery.hellfire) starts with 100 units and must keep 10 in reserve. `state` holds a value across ticks. `:=` defines a link that reads its dependencies on demand. A step proposes changes with `next`. Its writes and outputs commit together if every invariant holds.

```sh
./hellfire simulate examples/battery.hellfire --inputs 40,51 --save-trace "$demo/battery.gtrace"
./hellfire trace "$demo/battery.gtrace" usable
./hellfire replay "$demo/battery.gtrace" --fork-at 1 --call 'draw(49)' --inspect usable
```

The first command deliberately exits with status `1`. The second draw would leave 9 units, so the committed charge remains 60. The fork tries 49 instead and finishes with 11 units, one usable.

Models use a smaller expression language. Model functions take state and link values as arguments. The checker rejects this direct read with `ImpureRead`.

```hellfire
state x = 1

fn bad() -> Int {
    return x
}
```

```sh
./hellfire verify examples/guarded.hellfire --backend bytecode
./hellfire compare examples/battery.hellfire --without reserve
./hellfire probe examples/shares.hellfire share --arg total=12 --arg people=-4..4
./hellfire trace examples/battery.hellfire --outline
```

The [guarded model](../examples/guarded.hellfire) passes 10,050 assignments. The probe finds division by zero at `people=0` and exits with status `1`. A source trace shows possible dependencies. A recorded model trace can also show which values were read.

Traces contain source and inputs. Packaged models embed the combined source and the filename supplied to the build. Use relative paths and review these files before sharing them.

### Test and time the same scenario

In [the guarded model](../examples/guarded.hellfire), `exact_limit` draws 40 units and then 50. Its expectations check that 10 units remain, none are usable and the initial charge is still 100.

```sh
./hellfire simulate examples/guarded.hellfire --scenario exact_limit
./hellfire verify examples/guarded.hellfire --scenario exact_limit
./hellfire bench examples/guarded.hellfire --scenario exact_limit --samples "$demo/latencies.json"
```

`simulate` shows each step. `verify` checks every assignment in this scenario. There’s just one because the draws are fixed. Run `verify` without `--scenario` to include the model’s other scenarios and their choices.

`bench` measures elapsed time on the machine running Hellfire. After 20 warm-ups, it records 1,000 runs with tracing off. Each run includes initialization, steps, outputs and checks. Compilation and console rendering are excluded. The charge is a simulated quantity. The times in the samples file are measured nanoseconds.

For a regression check, repeat the same command with the same backend, inputs, host and load. Add `--p99-under 1ms` to require the 99th percentile to stay strictly below one millisecond. Choose a budget from your own measurements. `--p99-under 0ms` deliberately fails with exit status 1.

To explore other outcomes, run `./hellfire explore examples/battery.hellfire --depth 2`. The unguarded model’s `requests` plan finds a draw that breaks the reserve invariant and exits with status 1. The result covers the events and bounds in the report. Keep independent checks for OS behavior, generated instructions and performance on each target.

## Search for a solution

[The puzzle](../examples/cube.hellfire) is a 2×2×2 cube with one fixed corner. Moves 0 through 5 mean R, R′, U, U′, F and F′.

```sh
./hellfire solve examples/cube.hellfire --algorithm bfs --prove
./hellfire solve examples/cube.hellfire --depth 6
./hellfire build examples/cube.hellfire --plan solve -o "$demo/cube"
"$demo/cube"
```

The shortest solution is **F′ U R′ F R U′ R′**. The second command finds no solution within six moves and exits with status `1`.

Choose `bfs`, `astar` or `idastar`. A proof covers the model, allowed events, input domains and bounds in the report. An interrupted or sampled search can still return a useful witness. Replay checks that witness without repeating the optimality search.

### Compare trade-offs

Return to the [delivery model](../examples/routes.hellfire) from the [README](../README.md). Save a witness for each point on the frontier, then replay the second delivery.

```sh
./hellfire optimize examples/routes.hellfire --prove --save-witnesses "$demo/routes"
./hellfire replay "$demo/routes/witness-2.gtrace"
```

The second witness takes route 1. It uses 5 units of time and 12 of energy. Use `require` for an endpoint condition and `invariant` for a rule that must hold throughout execution. `minimize moves` counts steps unless the program defines `moves`.

[The robot](../examples/robot.hellfire) reuses the cube’s rules. It queues the turns and chooses one of three motor settings. The costs are illustrative.

```sh
./hellfire optimize --with examples/cube.hellfire examples/robot.hellfire --plan cube --prove --save-witnesses "$demo/motor"
./hellfire replay "$demo/motor/witness-2.gtrace"
```

All three schedules use seven turns. In `(time, energy, mechanical_wear)` order, the frontier is `(35, 14, 7)`, `(21, 21, 14)` and `(14, 49, 35)`.

## Check what a change affects

```sh
./hellfire check examples/add.hellfire --entry add --strict --no-alloc add
./hellfire explain examples/search.hellfire --why main.rename --workloads examples/search.json --save-witnesses "$demo/change"
./hellfire replay "$demo/change/original.gtrace"
./hellfire replay "$demo/change/candidate.gtrace"
```

`check` follows values through calls, branches, record fields and writes. `--strict` blocks proven findings. A clean check can miss equivalent functions. A discarded result can still matter if evaluating it performs a check, produces an effect or changes whether the program terminates.

`explain --why` shows a dependency path and possible allocations. With inputs, it also changes the selected function, binding or field in a temporary copy. Here it replaces reads of `rename` with `false`. The third call, `[256, "東京", true]`, changes the result from `219033562` to `851945223`.

`compare --without HELPER` forwards the one parameter matching the helper’s return type. All arguments still run. Use `--candidate-entry` to compare functions and `--challenge` to try generated inputs. Agreement on sampled inputs leaves other inputs open.

### Keep a change within budget

```sh
./hellfire size --std examples/calculator.hellfire --json
./hellfire build examples/add.hellfire --entry add --strict --no-alloc add --max-bytes 65536 --max-code-bytes 4096 -o "$demo/add"
```

`size` accounts for linked code, constants, resources and other file bytes. `--no-alloc` checks ordinary generated code and its callees for possible Hellfire allocations. Select the same `--target` for `check` and `build`. A failed build limit leaves the previous output intact.

Save a copy before making a change. These commands start with identical files, so the expected growth is zero.

```sh
cp examples/add.hellfire "$demo/before.hellfire"
./hellfire check examples/add.hellfire --entry add --against "$demo/before.hellfire" --no-new-hosts
./hellfire size examples/add.hellfire --entry add --against "$demo/before.hellfire" --max-growth 0
```

`check` flags new proven findings and allocation regressions. `--no-new-hosts` rejects new reachable host dependencies. With an entry point, `check` counts distinct allocation sites and those that may run repeatedly. Use `compare` to measure requests and bytes on concrete inputs.

## Measure alternatives

Ordinary builds use compiler analysis. Optional experiments compare alternatives on the workloads you supply. [Handshakes](../examples/handshakes.hellfire) and [totals](../examples/totals.hellfire) already use checked constant-time formulas in ordinary ARM64 builds.

```sh
./hellfire optimize examples/handshakes.hellfire --plan gathering --arg guests=99991..100000 --inputs 100000 --samples "$demo/speed.json"
./hellfire optimize examples/totals.hellfire --arg count=399991..400000 --inputs 400000 --samples "$demo/memory.json"
./hellfire emit examples/totals.hellfire --variant stream --show-source
./hellfire build examples/totals.hellfire --entry total --variant stream -o "$demo/total"
```

The targets are a 10,000× speedup and half the baseline process memory. Expect `TARGET_UNMET` or `NO_MATCH` when the measured candidates fall short.

```sh
./hellfire optimize examples/search.hellfire --workloads examples/search.json --arg count=0..8 --rounds 3 --save-builds "$demo/searches"
./hellfire emit examples/search.hellfire --variant indexed --show-source >"$demo/indexed.hellfire"
./hellfire compare examples/search.hellfire "$demo/indexed.hellfire" --workloads examples/search.json
./hellfire build examples/search.hellfire --variant indexed -o "$demo/search"
"$demo/search" 256 東京 true
```

Each JSON row supplies one timed call. The extra range adds nine behavior checks. Pass an odd number of rounds from 1 to 9 to vary candidate order. Each round uses 20 warm-ups and 1,000 observations. Tiny calls run in batches. Hellfire uses the median round by mean time per call and the median peak memory across standalone runs.

On each workload, the default selection protects mean time, p99, executable size, combined code and constant bytes, peak process memory, allocation counts and requested bytes, including heap costs. It also protects each stated objective. A gain on one workload cannot cancel a slowdown on another. `--allow-tradeoffs` considers compromises after checking for improvements that preserve all protected metrics.

The report lists losses under `protected_regressions`. `fastest` identifies the best worst-case speedup. `selected` identifies the recommendation. Inspect `"$demo/searches/report.json"` for filenames and SHA-256 hashes of builds on the frontier. Identical executables share a measurement. An incomplete run saves only the report.

Use `./hellfire --help` for variants. Repeat `--candidate FILE` to compare your own implementations. Timing depends on hardware and load. A speedup describes the measured workload.

### Compile a scenario

```sh
./hellfire optimize --with examples/experiments.hellfire examples/guarded.hellfire --plan storage --scenario two_draws --inputs 40,51 --samples "$demo/storage.json"
./hellfire optimize --with examples/experiments.hellfire examples/guarded.hellfire --plan simulation --scenario two_draws --inputs 40,51 --specialize --save-builds "$demo/draws"
```

The first experiment compares the interpreter and bytecode engine with heap and arena allocation. `--specialize` adds a native program. Hellfire checks every assignment against the interpreter before timing. The domain must fit within `--cases`, which defaults to 10,000 for scenarios. Recorded values must be `Int`, `Bool` or `Text`.

Check `"$demo/draws/report.json"` for the saved builds. If the specialized program is on the frontier, try both outcomes.

```sh
if [ -x "$demo/draws/candidate-4" ]; then
    "$demo/draws/candidate-4" 40 51
    "$demo/draws/candidate-4" 40 49
fi
```

The first call declines the second draw and leaves 60 units. The second accepts both draws and leaves 11. Timing includes recording the native results and checking consistency. It excludes JSON formatting. Peak memory covers each timing worker.

## Build for a host

The default target is the machine running Hellfire. `build` writes a native executable. You can copy it to a compatible machine without installing Hellfire there. See the [host requirements](development.md#host-requirements).

| Profile | Output |
| --- | --- |
| `native` | An application for `macos-arm64`, `linux-x64` or `windows-x64`. |
| `bare` | A freestanding ARM64 object or raw ARM64 code for the supported subset. |
| `simulate` | A packaged model with history, replay and search tools. |

```sh
./hellfire build examples/add.hellfire --target macos-arm64 --profile bare --entry add --format flat -o "$demo/add.bin"
./hellfire build examples/guarded.hellfire --profile simulate -o "$demo/battery"
"$demo/battery" verify
./hellfire build examples/add.hellfire --entry add --library -o "$demo/add.o"
```

Bare code traps on checked faults. `--library` exports the chosen function as `g_add` in a Mach-O, ELF or COFF object. Omit `--entry` to export all functions. A caller linking an object must supply any referenced runtime and host functions and follow the target ABI.

### Cross-compile an application

```sh
./hellfire build examples/add.hellfire --entry add --target macos-arm64 -o "$demo/add-mac"
./hellfire build examples/add.hellfire --entry add --target linux-x64 -o "$demo/add-linux"
./hellfire build examples/add.hellfire --entry add --target windows-x64 -o "$demo/add.exe"
```

Each executable accepts two integers. On its target, run it with `19 23` and expect `42`. Cross-compilation checks that Hellfire can produce the file. Executing it on the target also exercises the loader, calling convention and system libraries.

macOS and Linux use the same default output name. Give each target its own `-o` path. Hellfire refuses to replace an executable or object for a different target.

`emit` prints ARM64 assembly or an x64 assembly listing. The x64 listing uses byte directives for encoded instructions and symbolic references for relocations. Ordinary builds encode and link in memory.

## Distribute an application

You choose the license for your own application code. The LLVM exception covers qualifying Hellfire portions embedded in compiled object form. Redistributing Hellfire itself or copying runtime source, including the runtime in emitted C, carries separate obligations under the [license](../LICENSE). Check the terms of any other libraries, SDKs or source files you distribute.
