# Hellfire

Hellfire is a self-hosted programming language for native applications, simulation and verification. You can describe how a system changes and ask Hellfire to search for outcomes that meet your constraints.

## Install

Download the [**0.7.0-unstable** prerelease](https://github.com/levelorbit/hellfire/releases/tag/0.7.0-unstable) for your host. One executable builds for all three targets offline without a developer SDK. Check the [system requirements](docs/development.md#host-requirements).

- macOS on Apple Silicon — [hellfire-0.7.0-unstable-macos-arm64](https://github.com/levelorbit/hellfire/releases/download/0.7.0-unstable/hellfire-0.7.0-unstable-macos-arm64)
- Linux x64 — [hellfire-0.7.0-unstable-linux-x64](https://github.com/levelorbit/hellfire/releases/download/0.7.0-unstable/hellfire-0.7.0-unstable-linux-x64)
- Windows x64 — [hellfire-0.7.0-unstable-windows-x64.exe](https://github.com/levelorbit/hellfire/releases/download/0.7.0-unstable/hellfire-0.7.0-unstable-windows-x64.exe)
- Source and examples — [hellfire-0.7.0-unstable-source.zip](https://github.com/levelorbit/hellfire/releases/download/0.7.0-unstable/hellfire-0.7.0-unstable-source.zip)
- Checksums — [SHA256SUMS](https://github.com/levelorbit/hellfire/releases/download/0.7.0-unstable/SHA256SUMS)

[Verify the downloads](docs/development.md#use-one-executable) before use. To try the examples, extract the source ZIP and open its `hellfire` directory. The file `hellfire` inside it is a shell launcher. Keep it in place.

On macOS or Linux, save the verified executable as `hellfire-bin` beside the extracted directory. From inside the directory, run these commands.

```sh
mkdir -p build
cp ../hellfire-bin build/hellfire
chmod +x ./hellfire build/hellfire
./hellfire --version
```

On Windows, put the verified executable in the extracted directory as `hellfire.exe`. Use `.\hellfire.exe` in PowerShell wherever the examples use `./hellfire`.

## Try a delivery model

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

Run the complete model from the source root.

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

## Documentation

Start with the [guide](docs/guide.md) to write a function, build an application and explore a model. The [development guide](docs/development.md) covers the compiler, tests, benchmarks and packaging.

Run `./hellfire docs` for the standard library API or `./hellfire docs FILE` for a source file. Function entries show which services they use, which failures can escape and how each is reached. Add `--json` for machine-readable results.

Open the [Hellfire bundle](editors/Hellfire.tmbundle) in TextMate to install syntax highlighting for `.hellfire` files. The [grammar](editors/Hellfire.tmbundle/Syntaxes/Hellfire.tmLanguage) uses the `source.hellfire` scope.

## License

Hellfire is licensed under [Apache-2.0 WITH LLVM-exception](LICENSE). You choose the license for your own application code. See [distributing an application](docs/guide.md#distribute-an-application) for details.
