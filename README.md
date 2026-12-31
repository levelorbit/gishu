# Hellfire

Hellfire is a self-hosted programming language for native applications, simulation and verification. You can describe how a system changes and ask Hellfire to search for outcomes that meet your constraints.

[Five delivery routes](examples/routes.hellfire) take different amounts of time and energy. A delivery must finish in one step and keep wear at or below 6. Which routes are worth considering?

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

Run the complete model from the repository root.

```sh
./hellfire optimize examples/routes.hellfire --prove
```

Hellfire tries all five routes. Route 4 exceeds the wear limit. Route 3 takes longer and uses more energy than route 1. The report shows the remaining choices as `[time, energy]` pairs.

```text
Pareto frontier   3 points
Complete within the stated bounds and model.
  1   [2, 48]   tick 1   deliver(0)
  2   [5, 12]   tick 1   deliver(1)
  3   [8, 4]   tick 1   deliver(2)
```

This is the Pareto frontier. A faster delivery costs more energy. `--prove` checks that the search covered the possibilities within the model and its bounds.

## What else can you check?

- [Simulate a battery](docs/guide.md#model-a-change), replay a failed draw and try a different input from the same state.
- [Solve a puzzle](docs/guide.md#search-for-a-solution) and prove that no shorter sequence of moves works.
- [Trace a change](docs/guide.md#check-what-a-change-affects) from a binding to a different result on a concrete input.
- [Compare native builds](docs/guide.md#measure-alternatives) on your own workloads, including time, memory and executable size.

## Platform support

**0.7.0-unstable** is in development. It builds native applications for Apple Silicon macOS, Linux x64 and Windows x64. The compiler includes its assembler, linkers, runtime and standard library. An ordinary build runs offline without a developer SDK.

See the [development guide](docs/development.md) for host requirements, verification results and remaining limitations.

## Install

[**0.6.0-unstable**](https://github.com/levelorbit/hellfire/releases/tag/0.6.0-unstable) is the first public prerelease. It implements language draft 0.2. The language, generated code and host interface can change.

### Published downloads

Extract `hellfire-0.6.0-unstable-macos-arm64.zip` and open the `hellfire` directory. The published archives use `.gi`. Run the delivery example there with its original filename.

```sh
./hellfire optimize examples/routes.gi --prove
```

### Current checkout

[Bootstrap from a verified compiler](docs/development.md#bootstrap). Use `.hellfire` for source files in this checkout. Rename older files and update paths in scripts before using them here.

## Documentation

Start with the [guide](docs/guide.md) to write a function, build an application and explore a model. The [development guide](docs/development.md) covers the compiler, tests, benchmarks and packaging.

Run `./hellfire docs` for the standard library API or `./hellfire docs FILE` for a source file. Function entries show which services they use, which failures can escape and how each is reached. Add `--json` for machine-readable results.

Open the [Hellfire bundle](editors/Hellfire.tmbundle) in TextMate to install syntax highlighting for `.hellfire` files. The [grammar](editors/Hellfire.tmbundle/Syntaxes/Hellfire.tmLanguage) uses the `source.hellfire` scope.

## License

Hellfire is licensed under [Apache-2.0 WITH LLVM-exception](LICENSE). You choose the license for your own application code. See [distributing an application](docs/guide.md#distribute-an-application) for details.
