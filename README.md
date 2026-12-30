# Hellfire

Hellfire is a self-hosted programming language. Start with a function, compile it to a native program or describe how a system changes over time. You can inspect dependencies, test a change against concrete inputs and replay a failing case.

**0.6.0-unstable** implements language draft 0.2. The language, generated code and host interface can change between releases.

## Platform support

Development requires macOS 14 or later on Apple Silicon with Apple’s Command Line Tools or Xcode.

Windows x64 is a cross-compilation target only. The Hellfire development toolchain cannot run on Windows or Linux. Linux is also unsupported as a compilation target.

## Get started

Run the commands below from the repository root or the extracted `hellfire` directory.

The macOS archive includes a working compiler. A Git checkout and the source archive include `bootstrap/hellfirec`, the ARM64 compiler from Hellfire’s 0.3.0-unstable macOS build. Its source is `compiler/hellfire.gi` in the first commit.

```sh
shasum -a 256 -c bootstrap/SHA256SUMS
./hellfire bootstrap
```

The checksum verifies the compiler against the bundled manifest. Verify the origin of the checkout or archive separately. Bootstrap repeats the check before running the compiler and builds Hellfire from local sources. It downloads nothing. Use `./hellfire rebuild` to build with the installed compiler.

[One function](examples/add.gi) is enough to get started.

```hellfire
fn add(a: Int, b: Int) -> Int {
    return a + b
}
```

```console
$ ./hellfire call examples/add.gi add 2 3
5
```

An application normally starts at `main`. Use `build --entry NAME` to select another function. `--std` brings in the [standard library](std/core.gi). `--with FILE` adds definitions to the same namespace.

Create a fresh directory for the examples. Keep using the same shell so later commands can find the outputs. Save commands require new paths.

```sh
demo=$(mktemp -d build/examples.XXXXXXXX)
./hellfire run --std examples/calculator.gi "6 * 7"
./hellfire build --std examples/calculator.gi -o "$demo/calculator"
"$demo/calculator" "84 / 2"
```

Both calculations give `42`.

## Read a program

Native functions support recursion, records, local updates with `var` and `set`, and control flow with `if`, `else` and `while`. A binding such as `saved = values` captures an independent value. `List<T>` holds values of one type.

`Int` uses checked signed 64-bit arithmetic. `Bool` is `true` or `false`. `Text` holds Unicode. In native code, `len` counts Unicode scalars in text. `byte_count`, `byte_at` and `slice` use UTF-8 bytes.

`text_find` returns the first matching byte offset or `-1`. `text_find_from` starts at a UTF-8 boundary. Search compares bytes. Normalize and fold both inputs when those distinctions should disappear. `text_filter` returns matching row indexes in order.

Use `./hellfire docs` to read the standard library API. Give it a source file to inspect that file’s declarations. Add `--json` for machine-readable signatures and source spans.

```sh
./hellfire docs
./hellfire docs --json
./hellfire docs examples/routes.gi
./hellfire docs examples/routes.gi --json
./hellfire trace std/core.gi clamp --json
```

`docs` uses the same checked outline as `trace FILE --outline`. With no file it finds the standard library beside the installed launcher. Relative file arguments use your current directory. For files that use other definitions, pass `--std` or `--with FILE` as you would for `trace`.

Use `trace` with a declaration name for static references. For example, `clamp` calls `minimum` and `maximum`. `./hellfire lsp` serves editors over standard input and output.

```console
$ ./hellfire call std/core.gi ends_with x longer
false
$ ./hellfire call std/core.gi ends_with 東京 京
true
```

Hellfire source has no comments in this release. Use names, types, constraints and executable examples to express intent.

## Model a change

[The battery](examples/battery.gi) starts with 100 units and must keep 10 in reserve. `state` holds a value across ticks. `:=` defines a link that reads its dependencies on demand. A step proposes changes with `next`. Its writes and outputs commit together if every invariant holds.

```sh
./hellfire simulate examples/battery.gi --inputs 40,51 --save-trace "$demo/battery.gtrace"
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
./hellfire verify examples/guarded.gi --backend bytecode
./hellfire compare examples/battery.gi --without reserve
./hellfire probe examples/shares.gi share --arg total=12 --arg people=-4..4
./hellfire trace examples/battery.gi --outline
```

The guarded model passes 10,050 assignments. The probe finds division by zero at `people=0` and exits with status `1`. A source trace shows possible dependencies. A recorded model trace can also show which values were read.

Traces contain source and inputs. Packaged models embed the combined source and the filename supplied to the build. Use relative paths and review these files before sharing them.

## Search for a solution

[The puzzle](examples/cube.gi) is a 2×2×2 cube with one fixed corner. Moves 0 through 5 mean R, R′, U, U′, F and F′.

```sh
./hellfire solve examples/cube.gi --algorithm bfs --prove
./hellfire solve examples/cube.gi --depth 6
./hellfire build examples/cube.gi --plan solve -o "$demo/cube"
"$demo/cube"
```

The shortest solution is **F′ U R′ F R U′ R′**. The second command finds no solution within six moves and exits with status `1`.

Choose `bfs`, `astar` or `idastar`. A proof covers the model, allowed events, input domains and bounds in the report. An interrupted or sampled search can still return a useful witness. Replay checks that witness without repeating the optimality search.

### Compare trade-offs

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
./hellfire optimize examples/routes.gi --prove --save-witnesses "$demo/routes"
./hellfire replay "$demo/routes/witness-2.gtrace"
```

One route exceeds the wear limit. Another loses on both objectives. The remaining `(time, energy)` pairs are `(2, 48)`, `(5, 12)` and `(8, 4)`. Improving either score costs something on the other.

Use `require` for an endpoint condition and `invariant` for a rule that must hold throughout execution. `minimize moves` counts steps unless the program defines `moves`.

[The robot](examples/robot.gi) reuses the cube’s rules. It queues the turns and chooses one of three motor settings. The costs are illustrative.

```sh
./hellfire optimize --with examples/cube.gi examples/robot.gi --plan cube --prove --save-witnesses "$demo/motor"
./hellfire replay "$demo/motor/witness-2.gtrace"
```

All three schedules use seven turns. In `(time, energy, mechanical_wear)` order, the frontier is `(35, 14, 7)`, `(21, 21, 14)` and `(14, 49, 35)`.

## Check what a change affects

```sh
./hellfire check examples/add.gi --entry add --strict --no-alloc add
./hellfire explain examples/search.gi --why main.rename --workloads examples/search.json --save-witnesses "$demo/change"
./hellfire replay "$demo/change/original.gtrace"
./hellfire replay "$demo/change/candidate.gtrace"
```

`check` follows values through calls, branches, record fields and writes. `--strict` blocks proven findings. A clean check can miss equivalent functions. A discarded result can still matter if evaluating it performs a check, produces an effect or changes whether the program terminates.

`explain --why` shows a dependency path and possible allocations. With inputs, it also changes the selected function, binding or field in a temporary copy. Here it replaces reads of `rename` with `false`. The third call, `[256, "東京", true]`, changes the result from `219033562` to `851945223`.

`compare --without HELPER` forwards the one parameter matching the helper’s return type. All arguments still run. Use `--candidate-entry` to compare functions and `--challenge` to try generated inputs. Agreement on sampled inputs leaves other inputs open.

### Keep a change within budget

```sh
./hellfire size --std examples/calculator.gi --json
./hellfire build examples/add.gi --entry add --strict --no-alloc add --max-bytes 65536 --max-code-bytes 4096 -o "$demo/add"
```

`size` accounts for linked code, constants, resources and other file bytes. `--no-alloc` checks ordinary ARM64 code and its callees for possible Hellfire allocations. A failed build limit leaves the previous output intact.

In a Git checkout, compare against a revision. `--against` also accepts a file. Both sides use the current compiler.

```sh
./hellfire check examples/add.gi --entry add --against main --no-new-hosts
./hellfire size examples/add.gi --entry add --against main --max-growth 0
```

`check` flags new proven findings and allocation regressions. `--no-new-hosts` rejects new reachable host dependencies. With an entry point, `check` counts distinct allocation sites and those that may run repeatedly. Use `compare` to measure requests and bytes on concrete inputs.

## Measure alternatives

Ordinary builds use compiler analysis. Optional experiments compare alternatives on the workloads you supply. [Handshakes](examples/handshakes.gi) and [totals](examples/totals.gi) already use checked constant-time formulas in ordinary ARM64 builds.

```sh
./hellfire optimize examples/handshakes.gi --plan gathering --arg guests=99991..100000 --inputs 100000 --samples "$demo/speed.json"
./hellfire optimize examples/totals.gi --arg count=399991..400000 --inputs 400000 --samples "$demo/memory.json"
./hellfire emit examples/totals.gi --variant stream --show-source
./hellfire build examples/totals.gi --entry total --variant stream -o "$demo/total"
```

The targets are a 10,000× speedup and half the baseline process memory. Expect `TARGET_UNMET` or `NO_MATCH` when the measured candidates fall short.

```sh
./hellfire optimize examples/search.gi --workloads examples/search.json --arg count=0..8 --rounds 3 --save-builds "$demo/searches"
./hellfire emit examples/search.gi --variant indexed --show-source >"$demo/indexed.gi"
./hellfire compare examples/search.gi "$demo/indexed.gi" --workloads examples/search.json
./hellfire build examples/search.gi --variant indexed -o "$demo/search"
"$demo/search" 256 東京 true
```

Each JSON row supplies one timed call. The extra range adds nine behavior checks. Pass an odd number of rounds from 1 to 9 to vary candidate order. Each round uses 20 warm-ups and 1,000 observations. Tiny calls run in batches. Hellfire uses the median round by mean time per call and the median peak memory across standalone runs.

On each workload, the default selection protects mean time, p99, executable size, combined code and constant bytes, peak process memory, allocation counts and requested bytes, including heap costs. It also protects each stated objective. A gain on one workload cannot cancel a slowdown on another. `--allow-tradeoffs` considers compromises after checking for improvements that preserve all protected metrics.

The report lists losses under `protected_regressions`. `fastest` identifies the best worst-case speedup. `selected` identifies the recommendation. Inspect `"$demo/searches/report.json"` for filenames and SHA-256 hashes of builds on the frontier. Identical executables share a measurement. An incomplete run saves only the report.

Use `./hellfire --help` for variants. Repeat `--candidate FILE` to compare your own implementations. Timing depends on hardware and load. A speedup describes the measured workload.

### Compile a scenario

```sh
./hellfire optimize --with examples/experiments.gi examples/guarded.gi --plan storage --scenario two_draws --inputs 40,51 --samples "$demo/storage.json"
./hellfire optimize --with examples/experiments.gi examples/guarded.gi --plan simulation --scenario two_draws --inputs 40,51 --specialize --save-builds "$demo/draws"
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

### Measure the compiler

The compiler is an ordinary Hellfire program. Combine its source files in build order.

```sh
export LC_ALL=C
cat compiler/*.gi >"$demo/compiler.gi"
./hellfire optimize "$demo/compiler.gi" --entry main --arg 'source=fn add(a: Int, b: Int) -> Int { return a + b }' --arg entry=add
```

This measures compilation of `add`. To compare two compilers, use `--candidate` with the other compiler’s `.gi` file. Hellfire compares the generated assembly and diagnostics on the chosen input before timing.

## Build for a host

| Profile | Output |
| --- | --- |
| `native` | An ARM64 application with unused functions stripped. |
| `bare` | A freestanding object or raw ARM64 code for the supported subset. |
| `simulate` | A packaged model with history, replay and search tools. |

```sh
./hellfire build examples/add.gi --profile bare --entry add --format flat -o "$demo/add.bin"
./hellfire build examples/guarded.gi --profile simulate -o "$demo/battery"
"$demo/battery" verify
./hellfire build examples/add.gi --entry add --library -o "$demo/add.o"
```

Bare code traps on checked faults. `--library` exports the chosen function as `g_add`. Omit `--entry` to export all functions. On macOS, link the object with the required runtime objects. Standalone macOS builds strip local symbols and suppress exports by default. Set `HELLFIRE_KEEP_SYMBOLS=1` to keep them for debugging.

### Cross-compile for Windows x64

Emitting C requires no Windows SDK.

```sh
./hellfire emit examples/add.gi --target windows-x64 --entry add >"$demo/add.c"
```

For a Windows executable, use Clang and set `HELLFIRE_WINDOWS_SDK` to an existing xwin SDK with `crt/` and `sdk/` directories. Put `lld-link` on `PATH` or set `HELLFIRE_LLD_LINK` to the executable’s full path. `--library` produces a COFF object.

```sh
./hellfire build examples/add.gi --target windows-x64 --entry add -o "$demo/add.exe"
```

## Develop Hellfire

```sh
./hellfire rebuild
./hellfire test
```

The [compiler](compiler/), [ARM64 encoder](engine/assemble.gi) and [model tools](engine/service.gi) are written in Hellfire. Rebuilds compare assembly and executables from stages two and three on the same toolchain. The encoder also reproduces itself.

The suite covers G01–G28 from draft 0.2, both model evaluators, search and replay, native compilation, memory behavior, editor support and examples in this guide.

Commands that support `--json` produce structured reports. Exit status `0` means success, `1` means failure or no solution, `2` means invalid input and `3` means incomplete work or an unmet speedup target.

Run `./tools/benchmark.sh` to measure six workloads and self-compilation. It prints the results directory. Run `./tools/package.sh` from a clean checkout to build the source and macOS archives. Packaging verifies the bundled compiler and builds from the committed sources or a verified release inventory. Add `--evidence` to test and measure the packaged release. Check the files from `dist` with `shasum -a 256 -c SHA256SUMS`.

The public history preserves the earlier development milestones. Their bootstrap paths, license and packaging were prepared for public distribution. Measurements from earlier builds apply only to those builds.

## License

The Hellfire compiler, including the bundled bootstrap compiler, runtime, standard library, tools, examples, tests and documentation are licensed under [Apache-2.0 WITH LLVM-exception](LICENSE).

You choose the license for your own application code. The LLVM exception covers qualifying Hellfire portions embedded in compiled object form. Redistributing Hellfire itself or copying runtime source, including the runtime in emitted C, carries separate obligations under the license. Check the terms of any other libraries, SDKs or source files you distribute.
