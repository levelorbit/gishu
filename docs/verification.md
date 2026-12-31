# Verifying Hellfire 0.7.0-unstable

A successful cross-build checks what a compiler can produce. A host test runs the compiler, its output and the next compiler generation on that operating system. The [development guide](development.md) lists the requirements and bootstrap procedure.

## Host coverage

| Environment | Isolation and coverage |
| --- | --- |
| macOS 27.0 on Apple Silicon | A fresh guest had no default route. A sandbox denied network access, reads of the installed developer tools and execution of external build tools. |
| Linux 6.12.117 x86-64 under QEMU | A kernel built without networking booted temporary filesystems with glibc 2.34 and ICU 67, then glibc 2.41 and ICU 76. Neither had development tools. The CPU was emulated. |
| Linux x64 userspace under translation | A second run used a read-only filesystem, a writable temporary directory and loopback only. This environment also ran the Linux benchmarks. |
| Windows 11 build 26200 on Arm | A fresh guest ran x64 executables under Windows translation. The management connection remained available with external networking disabled. |

The offline suites clear the compiler’s tool search path. They build and execute an application, check diagnostics, generate documentation, simulate a model and rebuild the compiler from source. They also build all three targets and run the compiler’s internal tests. The suites use shell or PowerShell for orchestration.

A separate Linux run used glibc 2.34 without ICU. Compilation, ASCII case folding, documentation, simulation and self-rebuilds worked. A non-ASCII conversion reported `UnicodeError` and identified the missing library.

Physical x64 Linux and Windows machines remain untested. So does macOS 14. The macOS guest still had developer tools installed behind the sandbox. Translated timings describe these environments only.

## Simulation coverage

Run `./hellfire test` from the source checkout. The offline suite collects results from the compiler, CLI and native applications. It passes those observations to `hellfire verify` and compares the interpreter and bytecode reports. The [compiler](../tests/simulation/compiler/coverage.sources), [CLI](../tests/simulation/cli/coverage.sources) and [benchmark](../tests/simulation/bench/coverage.sources) lists connect scenarios to the original checks and record how many assignments must pass. The model files need the observations supplied by the suite.

The benchmark check runs `exact_limit` from [guarded.hellfire](../examples/guarded.hellfire). It checks the simulated state, compares the measured samples with their export, checks the reported percentile ranks and requires a zero-millisecond budget to fail. The [guide](guide.md) shows how to run this scenario directly.

The original checks still cover OS behavior such as hard links and cleanup after a failed write. Independent tools check generated code and binary formats. Timing, CPU use and peak memory require measurements on each host. A passing scenario alone cannot establish performance or complete coverage.

## Independent checks

Apple’s assembler and linker, LLVM, GNU tools and independent C callers supplied reference results during development. The checks cover instruction bytes, relocations, object contents, calling conventions, Windows unwind information, macOS code signatures and application results. The [runtime comparison](../tests/x64_assembly.py) checks all eight x64 runtime objects against LLVM.

The checks found a missing 16-bit operand prefix, a short-branch layout difference and a Linux library binding that broke successful saves. Each failure was reproduced and corrected. A coarse emulated timer also produced zero-length intervals. The measurement loop now estimates clock resolution before choosing a batch size and rejects invalid intervals.

The [effect tests](../tests/effects.sh) follow a clock dependency through a helper into a pure function. The [provider tests](../tests/providers.sh) exercise deterministic replacements and failed atomic saves. Static call paths explain possible dependencies. A path alone does not establish which route an execution took. Automatic exploration remains outside this milestone.

## How to repeat the comparison

Use the [eight workloads](../tools/independence_bench.json) and a verified 0.6 checkout at `1358cd2`. This revision uses `.hellfire` filenames. Its compiler matches the one in the published macOS archive. Set `BASELINE` to that checkout and `PACKAGE` to the archive.

On macOS, run these commands from the 0.7 source root. This example assumes a physical, idle Mac. The load flag records the condition you maintain during the run. It does not create or measure contention.

```sh
for run in 1 2
do
  python3 tools/independence_bench.py --baseline "$BASELINE" --package "$PACKAGE" \
    --candidate ./build/hellfire --source . --checkout --breakdown \
    --execution physical --load idle --builds 24 --runs 501 --rebuilds 12 \
    --function-rounds 3 --function-trials 12 --output "mac-$run.json"
done
python3 tools/independence_gate.py mac-1.json mac-2.json --output changes.json

python3 tools/reference_apps.py --baseline "$BASELINE" \
  --candidate ./build/hellfire --output reference
```

To include an earlier standalone compiler, add `--checkpoint FILE`, `--checkpoint-source DIR` and `--checkpoint-manifest FILE` to each measurement. The trusted JSON manifest names the `revision` and maps target names to compiler hashes under `sha256`. The harness compares both compilers on the same checkpoint source as well as on their own sources.

Review all planned runs together for each machine, execution mode and load. The comparison checks the raw observations and reports changes for each input. It uses paired sign tests with a Holm correction across the comparisons in that group. A pass can still include increases, especially in the tails where few samples may distinguish the runs. Use `--strict` to reject those increases too. Exit 1 indicates a failed comparison and exit 2 indicates invalid or incomplete evidence.

There was no 0.6 x64 development host. For application comparisons, `reference_apps.py` emits C with 0.6 and saves 0.7 objects for independent callers. Copy `reference` to a Linux development machine with this source tree. Build the controls in fresh directories.

```sh
python3 tools/reference_apps.py --sources reference --target linux-x64 --output linux
python3 tools/reference_apps.py --sources reference --target windows-x64 --output windows
```

The controls used GCC 14.2 and MinGW GCC 14 with `-O2`, section collection and stripped images. The [builder](../tools/reference_apps.py) compiles each twice and checks the hashes. Run each set on its target. Pass the control directory and frozen checkout to the Python harness with `--controls` and `--fixtures`, or to [PowerShell](../tools/independence_bench.ps1) with `-Controls` and `-Fixtures`. Use the same sample counts. For Linux peak memory, compile [linux_meter.c](../tools/linux_meter.c) and pass its path through `--linux-meter` to isolate the child from Python’s memory footprint.

For direct x64 comparisons, run each `NAME-calls` executable with the two values in its workload’s `small` field. For example, run `./linux/orders-calls 2048 304302`. The [caller](../tools/reference_calls.c) checks every result. After 20 warmups, it alternates the order of the implementations over 101 pairs of 128 calls. Divide elapsed ticks by the reported frequency and by 128 to get seconds per call.

## Builds and application runs

The tables below describe the initial 0.7 checkpoint. They are historical measurements and do not track later changes automatically.

We ran the comparison twice, before and after the final `docs` argument checks. The tables report the second run. All 33 combinations of workload and host, including the additional compiler, model and effect cases, produced byte-identical applications across the two runs.

The table sums the eight main workloads’ median wall times. Each build had 21 measured trials and each run had 101. The harness excluded the first invocation and alternated paired trials. Run time includes startup, work and output. Peak memory is the median across workloads of each workload’s median process high-water mark. It excludes other processes running at the same time.

| Environment | Build ms | Run ms | Build peak MiB | Run peak MiB | Eight executables, bytes |
| --- | ---: | ---: | ---: | ---: | ---: |
| Mac 0.6 | 697.86 | 37.08 | 35.33 | 1.73 | 268,784 |
| Mac 0.7 | 63.42 | 37.20 | 10.27 | 1.72 | 268,576 |
| Linux GCC controls | — | 88.70 | — | 2.65 | 128,408 |
| Linux 0.7 | 171.34 | 87.27 | 10.48 | 2.48 | 50,576 |
| Windows MinGW controls | — | 271.29 | — | 13.47 | 140,800 |
| Windows 0.7 | 300.76 | 271.45 | 19.39 | 13.40 | 58,368 |

Mac builds took 90.9% less time. Median runs changed by +0.32% in aggregate. The Linux `labels` median rose 7.7% in the first run and 7.2% in the second. On Windows, the `ledger` median rose about 3% both times. Its 99th percentile varied more. It rose from 51.08 to 65.72 ms in the first run and fell from 78.08 to 54.98 ms in the second.

The x64 controls only compare applications. There is no matching 0.6 compiler time or distribution size for either host.

### Larger builds and interactive commands

On the Mac, `check`, `docs` and `simulate` fell from 9.19, 8.97 and 9.07 ms to 2.49, 2.25 and 2.26 ms. Larger builds traded memory for speed.

| Mac task | 0.6 ms | 0.7 ms | 0.6 peak MiB | 0.7 peak MiB |
| --- | ---: | ---: | ---: | ---: |
| Build the frozen 0.6 compiler | 179.23 | 75.68 | 36.50 | 42.63 |
| Emit its library object | 146.81 | 65.35 | 23.17 | 37.31 |
| Package the battery model | 231.04 | 99.51 | 37.66 | 57.58 |
| Run the checkout’s `./hellfire rebuild` | 1,138.52 | 760.85 | 68.47 | 156.95 |

The frozen compiler’s assembly and library object matched byte for byte. Its executable was 936 bytes smaller with Hellfire’s linker. The size difference came from Mach-O link metadata, including the function-start table emitted by Apple’s linker. Both executables compiled their own source to identical assembly.

The checkout commands do different work. The old command builds several tools, checks three compiler generations and runs smoke tests. The new one builds the combined compiler twice and compares the files before installation.

### Rebuilds and downloads

These are medians of seven standalone `rebuild` calls. Each generates one compiler. Every tested host reproduced the same file for each target.

| Target | Rebuild ms | Peak MiB | Single download, bytes |
| --- | ---: | ---: | ---: |
| macOS ARM64 | 313.54 | 157.00 | 2,182,832 |
| Linux x64 | 418.26 | 113.40 | 2,655,600 |
| Windows x64 | 755.28 | 121.30 | 2,720,256 |

The Mac executable is 39.2% larger than the previous 1,567,730-byte ZIP. That archive contained 4,801,607 bytes of files after extraction. Counting only the launcher, tools, runtime and standard library gives a 0.6 installation of 2,359,259 bytes. The new installation is 7.5% smaller. These totals exclude operating system components and optional developer tools.

## Function latency

These medians are in microseconds per call. Compare columns within a host. The Mac columns use the median of five repeated Hellfire trials with 1,000 samples per selected round. The x64 columns use the independent caller described above. Translation and timing methods differ across hosts.

| Workload | Mac 0.6 | Mac 0.7 | Linux GCC | Linux 0.7 | Windows MinGW | Windows 0.7 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Arithmetic | 20.38 | 20.38 | 25.18 | 23.67 | 26.39 | 28.07 |
| Labels | 12.88 | 12.46 | 17.50 | 20.02 | 29.48 | 33.65 |
| Ledger | 7.63 | 7.29 | 14.83 | 17.30 | 18.51 | 22.31 |
| Events | 1.04 | 1.08 | 1.09 | 2.31 | 1.13 | 2.00 |
| Revisions | 4.92 | 4.79 | 9.63 | 11.26 | 6.25 | 18.33 |
| Orders | 1.00 | 1.04 | 1.28 | 3.39 | 1.79 | 3.47 |

The Mac workloads had identical assembly, instruction bytes and object relocations. The `orders` median rose 4.1% in both runs. The `events` median fell 3.8% in the first run and rose 3.9% in the second. Treat small changes cautiously.

The x64 backends remove the external toolchain dependency. They have substantial performance gaps. Five Linux functions and all six Windows functions were slower than the C controls. Windows `revisions` took 2.93 times as long, with p99 rising from 7.70 to 19.53 µs. Linux `orders` took 2.64 times as long. Process startup can hide these differences.

## Cost of effect checking

The [validation driver](../tools/independence_bench.hellfire) parses a graph of 256 functions and one host declaration, then repeats one operation 256 times. The table shows median microseconds per operation over 21 processes, including amortized startup and parsing. Each row uses the same graph with explicit contracts throughout.

| Host | Types alone | Types and contracts | Inference alone |
| --- | ---: | ---: | ---: |
| Mac | 135.49 | 235.22 | 103.61 |
| Linux | 416.87 | 639.58 | 247.51 |
| Windows | 740.15 | 1,210.44 | 546.77 |

Without contracts the validation path can skip inference. Its median stayed within 0.3% of type checking alone on all three hosts in the second run. Commands that display effects still infer them. Adding contracts changed median end-to-end build time from 10.43 to 10.76 ms on Mac, 25.24 to 26.19 ms on Linux and 48.47 to 46.32 ms on Windows. The Windows change reversed direction between runs. The two versions produced identical executables on each platform.

The provider comparison alternated 101 pairs of `run` commands. One version called deterministic functions directly. The other bound those functions with `--provide`. Both had to report `kept original`. The median paired change was +0.07 ms on Mac, +0.21 ms on Linux and +0.10 ms on Windows. The middle half of the differences spanned zero on Mac and Windows.

## Experiments that changed the implementation

- Keeping more x64 values in registers slowed the arithmetic test from 27.69 to 29.64 µs. We dropped that allocation strategy.
- Giving every short text allocation 32 bytes of capacity raised requested memory for retained names from 21,152 to 28,832 bytes. Reserving space only for eligible concatenation chains kept that workload at 21,152 bytes and cut allocations in a path-building test from 860 to 320.
- Separating checked edits of uniquely owned integer lists from general copy-on-write updates, together with a shorter append path, reduced `revisions` from 15.80 to 10.94 µs in an interleaved Linux experiment. Rebuilding the compiler fell from 422 to 408 ms. A smaller CLI build rose from 24.35 to 24.90 ms. Shared lists, reference elements and invalid indices still go through their ownership or bounds checks.

These experiments compare intermediate revisions on translated Linux. They use the same transformations for all programs.
