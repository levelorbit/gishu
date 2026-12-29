# Hellfire

Hellfire is a programming language with a compiler written in Hellfire. Start with one function.

```hellfire
fn add(a: Int, b: Int) -> Int {
    return a + b
}
```

```sh
./hellfire call examples/add.gi add 2 3
```

The result is `5`. A file of functions needs no `main`, state, simulation or imports. To run a file as an application, give it a `main` function.

## Build a calculator

```sh
./hellfire run --std examples/calculator.gi "6 * 7"
./hellfire build --std examples/calculator.gi -o calculator
./calculator "84 / 2"
```

Both commands that run the calculator print `42`. `--std` adds the ordinary Hellfire functions in `std/core.gi`. Use `--with FILE` to include another source file in the same namespace. The linker removes unused functions.

## Read the language

`Int` uses checked signed 64-bit arithmetic. `Bool` is `true` or `false`. `Text` holds Unicode. `len` counts characters by Unicode scalar value, while `byte_count`, `byte_at` and `slice` use UTF-8 byte offsets. `List<T>` holds values of one type. A `record` groups named fields.

`name = value` captures a value. `var` and `set` allow local updates. A change to a list leaves existing snapshots intact. Functions can call each other recursively. Use `if`, `else if`, `else` and `while` for control flow.

Hellfire has no source comments. Use names, types and executable examples to show intent. Keep historical decisions in design documents or version control.

## Find a solution

```sh
./hellfire solve examples/cube.gi --prove
./hellfire solve examples/cube.gi --depth 6
./hellfire build examples/cube.gi --plan solve -o cube
./cube
```

The puzzle is a 2×2×2 cube with one fixed corner. Moves 0 through 5 mean R, R′, U, U′, F and F′. The shortest solution is **F′ U R′ F R U′ R′**. The second command finds no solution within six moves and exits with code 1.

`goal` alone asks for a witness. `minimize = steps` asks for a shortest path. Minimize or maximize an integer expression to compare scores among reachable goals. Native search uses breadth-first search over finite inputs. A proof covers the selected events, model and depth. `--max-steps` and `--futures` bound the work. An interrupted optimization can return a candidate with `INCOMPLETE`.

Use `solve --show-source` to inspect the generated Hellfire program. `tools/plan.gi` translates the model. `tools/search.gi` searches it.

## Rebuild the compiler

Hellfire 0.3.0-unstable targets macOS on Apple Silicon. It needs Apple’s assembler, linker and SDK. The compiler emits ARM64 assembly directly. The runtime is in `runtime/host.s` and `runtime/values.s`.

The macOS archive includes a working compiler. A Git checkout and the source archive include `bootstrap/hellfirec`, the ARM64 compiler from Hellfire’s 0.3.0-unstable macOS build. Its source is `compiler/hellfire.gi` in the first commit.

```sh
shasum -a 256 -c bootstrap/SHA256SUMS
./hellfire bootstrap
./hellfire rebuild
./hellfire test
./hellfire emit examples/add.gi
```

The checksum verifies the compiler against the bundled manifest. Verify the origin of the checkout or archive separately. Bootstrap repeats the check before running the compiler and builds Hellfire from local sources. It downloads nothing. Use `./hellfire rebuild` to build with the installed compiler.

Each path builds the compiler three times. Stages two and three must produce identical assembly and native binaries. The new compiler must also build and run `add` before installation.

## License

Hellfire is licensed under [Apache-2.0 WITH LLVM-exception](LICENSE).
