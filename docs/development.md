# Developing Hellfire

Use macOS 14 or later on Apple Silicon with Apple’s Command Line Tools or Xcode. Run these commands from the repository root or the extracted `hellfire` directory. See the [guide](guide.md) for language examples.

## Bootstrap

A checkout and the source archive include `bootstrap/hellfirec`, the ARM64 compiler from Hellfire’s 0.3.0-unstable macOS build. Its [source in the first commit](https://github.com/levelorbit/hellfire/blob/097dc3e040463c55098fef3582b0375ba2ef67ff/compiler/hellfire.gi) uses the original `.gi` extension.

Verify the origin of the checkout or archive separately. The following check compares the executable with the [bundled manifest](../bootstrap/SHA256SUMS).

```sh
shasum -a 256 -c bootstrap/SHA256SUMS
./hellfire bootstrap
```

Bootstrap repeats the check before running the compiler. It builds from local sources and downloads nothing. The macOS archive already includes a working compiler.

## Work on the compiler

The [compiler](../compiler/), [ARM64 encoder](../engine/assemble.hellfire) and [model tools](../engine/service.hellfire) are written in Hellfire. Source files use `.hellfire`. If you have a build from before the rename, rebuild it before running the new examples.

```sh
./hellfire rebuild
```

Rebuild starts with the installed compiler. Each stage compiles the next one from the same sources. Stages two and three must produce identical assembly and executables on the same toolchain. The ARM64 encoder also reproduces its own executable.

`--against` accepts a file or a Git revision. A revision must contain the same paths for the source and any shared definitions in the repository. To compare across a rename, save the earlier source as a `.hellfire` file and pass that path. Both sides use the current compiler.

## Test the toolchain

```sh
./hellfire test
```

The suite covers G01–G28 from language draft 0.2, both model evaluators, search and replay, native compilation, memory behavior, editor support and documentation examples.

[Documentation tests](../tests/docs.sh) compare the README plan and frontier with the delivery model, run the guide’s console examples and check the expected `ImpureRead` diagnostic. Keep the API reference in `./hellfire docs`. It shares the compiler’s checked outline with `trace` and supports `--json`.

Commands that support `--json` produce structured reports. Exit status `0` means success, `1` means failure or no solution, `2` means invalid input and `3` means incomplete work or an unmet speedup target.

## Measure the compiler

The compiler is an ordinary Hellfire program. Combine its source files in build order.

```sh
export LC_ALL=C
demo=$(mktemp -d build/compiler.XXXXXXXX)
cat compiler/*.hellfire >"$demo/compiler.hellfire"
./hellfire optimize "$demo/compiler.hellfire" --entry main --arg 'source=fn add(a: Int, b: Int) -> Int { return a + b }' --arg entry=add
```

This measures compilation of `add`. To compare two compilers, use `--candidate` with the other compiler’s combined source. Hellfire compares the generated assembly and diagnostics on the chosen input before timing.

Run the [benchmark script](../tools/benchmark.sh) to measure six workloads and self-compilation. It prints the results directory.

```sh
./tools/benchmark.sh
```

## Package a release

Use a clean checkout or an extracted Hellfire release with a verified `SOURCE.sha256` inventory. [Packaging](../tools/package.sh) stages those sources, checks the documentation and license, and bootstraps the compiler. The source and macOS archives both include the README and both guides.

Keep published downloads in a separate directory. Packaging writes to `dist/`, and `--evidence` replaces archives and checksums for the same version.

```sh
./tools/package.sh
```

To test and measure the packaged build, include evidence. This also records the generated standard library reference in text and JSON.

```sh
./tools/package.sh --evidence
(cd dist && shasum -a 256 -c SHA256SUMS)
```

The public history preserves the earlier development milestones. Their bootstrap paths, license and packaging were prepared for public distribution. Measurements from earlier builds apply only to those builds.

The Hellfire compiler, including the bundled bootstrap compiler, runtime, standard library, tools, examples, tests and documentation are licensed under [Apache-2.0 WITH LLVM-exception](../LICENSE).
