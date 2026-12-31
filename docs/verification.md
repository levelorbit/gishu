# Verifying Hellfire 0.7.0-unstable

## What ran

The [offline suites](development.md#test-the-toolchain) put one compiler on an empty tool search path. They build and run applications, check diagnostics, generate documentation, simulate a model and rebuild the compiler locally. Each host also builds all three targets. Compare each generation with the authenticated executable for that target.

| Host | Execution and isolation |
| --- | --- |
| macOS 27 on Apple Silicon | Native ARM64. A fresh guest had no default route. A sandbox blocked network access and installed developer tools. |
| Linux x64 | QEMU emulated an x86-64 kernel built without networking. The guests used glibc 2.34 with ICU 67, glibc 2.41 with ICU 76 and glibc 2.34 without ICU. A separate translated run checked the System V ABI. |
| Windows 11 on Arm | A headless guest ran x64 programs through Windows translation with external networking disabled. |

Physical x64 Linux and Windows hosts and macOS 14 remain untested. See [host requirements and bootstrap](development.md#host-requirements).

## Paired Mac results

The measurements below describe the original 0.7 builds. The revision IDs identify the corresponding source in the current history. To verify the rebuilt Hellfire downloads, use the `SHA256SUMS` file attached to the release.

Both runs used the same physical Apple Silicon Mac with no added load. The 0.6.0 checkout `1358cd2` uses `.hellfire` filenames and matches the released compiler. The 0.7.0 compiler came from `516a01b07a63`. Each cell gives the two run medians in order. The eight-application rows sum the individual medians. [Repeat the comparison](development.md#repeat-the-comparison).

| Measurement | 0.6.0 | 0.7.0 |
| --- | ---: | ---: |
| Build eight applications, ms | 700.87 / 680.01 | 30.26 / 29.23 |
| Run eight applications, ms | 39.93 / 38.41 | 39.89 / 38.47 |
| Build the same 0.6 compiler source, ms | 178.65 / 181.00 | 60.07 / 61.26 |
| Peak RSS for that build, MiB | 36.45 / 36.47 | 14.91 / 14.91 |
| Rebuild each checkout, ms | 1,148 / 1,165 | 668 / 681 |
| Peak RSS for that rebuild, MiB | 68.47 / 68.47 | 50.03 / 50.08 |

The eight executables totaled 268,784 and 268,576 bytes respectively. The offline installation fell from 2,366,527 to 2,034,224 bytes, excluding external tools. The old release ZIP was 1,567,730 bytes. The new download is the raw executable. With identical ZIP settings the offline payload grew from 917,222 to 982,982 bytes.

The [regression check](../tools/independence_gate.py) still flags size growth and one extra 16 KiB page for `orders` and `events`. It confirmed no timing slowdown. Median `orders` calls took 1,000 ns in both versions. Median `events` calls rose by 41 and 83 ns. Tail samples were sparse and the contention study was incomplete. There was no 0.6 x64 host. Comparisons with C are separate controls.

## What the checks cover

The [compiler](../tests/simulation/compiler/coverage.sources), [CLI](../tests/simulation/cli/coverage.sources) and [benchmark](../tests/simulation/bench/coverage.sources) scenarios check observed results on both simulation backends. The [guide](guide.md) shows how to verify and time the same scenario. OS tests still check file replacement and cleanup. Independent tools check instruction bytes, relocations, unwind records, signatures and calling conventions.

[Effect checks](../tests/effects.sh) reject a hidden clock dependency through a helper. [Provider tests](../tests/providers.sh) verify that a failed atomic save preserves the original. On a 256-function graph, explicit contracts added 104 and 103 µs per validation. Both builds produced identical application bytes. Binding providers added 74 and 158 µs per invocation.

Earlier trials rejected wider register use that slowed arithmetic and fixed-size text reservations that increased memory use. Raw measurements stay outside the source tree.
