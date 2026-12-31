# Developing Hellfire

[Install Hellfire](../README.md#install) to get the compiler for your host and the matching source ZIP. A host runs the compiler. A target runs its output. The same executable can build for all three targets. See the [language guide](guide.md) for examples.

## Host requirements

| Host and target | System requirements |
| --- | --- |
| `macos-arm64` | Apple Silicon, macOS 14 or later, the system loader and `libSystem`. Unicode operations can also load `libicucore`. |
| `linux-x64` | x86-64 Linux, `/lib64/ld-linux-x86-64.so.2`, glibc 2.34 or later, `/proc/self/exe` and `/dev/null`. Non-ASCII case conversion and normalization need `libicuuc.so.NN`. Hellfire searches versions 99 down to 60 and accepts unversioned symbols or symbols with the matching version suffix. |
| `windows-x64` | Windows 11 with x64 execution, `KERNEL32.dll`, `SHELL32.dll` and `msvcrt.dll`. Non-ASCII case folding and normalization need the system `icu.dll`. Uppercase and lowercase conversion can fall back to Windows language services. |

For `run`, `call`, probes and timing, allow child processes and execution in the temporary directory. On Unix, set `TMPDIR` if the default directory is mounted `noexec`. Linux uses `/tmp` unless `TMPDIR` is an absolute path. Live memory checks on Linux read `VmHWM` from `/proc/<pid>/status`. The final peak comes from `wait4`. On Windows, use a writable local temporary directory. Keep source files in UTF-8. The source inventory uses LF line endings.

These are the intended system requirements. See [verification](verification.md) for the machines, versions and limitations actually tested. Linux ARM64, musl and other executable formats are outside this build.

## Use one executable

Verify the executable and any source ZIP before use. On macOS use `shasum -a 256`, on Linux use `sha256sum` and on Windows use `Get-FileHash -Algorithm SHA256`. Match each filename and digest against `SHA256SUMS` and authenticate the digests through a trusted channel. A checksum downloaded alongside a file can detect a mismatch but cannot establish who published it.

On Unix, give the verified file execute permission. In an empty directory with the executable named `hellfire`, disconnect the network and try this example.

```sh
chmod +x ./hellfire
printf '%s\n' 'fn main(a: Int, b: Int) -> Int pure { return a + b }' >add.hellfire
./hellfire build add.hellfire -o add
./add 19 23
./hellfire docs
```

The application prints `42`. On Windows, save the same function in `add.hellfire`, run `.\hellfire.exe build add.hellfire -o add.exe`, then `.\add.exe 19 23`. The shell in the example creates a source file. The compiler itself needs no shell, SDK, compiler, assembler or linker installed.

## Bootstrap

### Start with a verified compiler

Authenticate the source ZIP and check `SOURCE.sha256` after extraction. Follow the [installation steps](../README.md#install) to put the verified executable in `build/hellfire` on macOS or Linux. From the source root, choose fresh output names.

```sh
./build/hellfire rebuild --root . -o stage1
./stage1 rebuild --root . -o stage2
./stage2 rebuild --root . -o stage3
cmp stage1 stage2
cmp stage2 stage3
```

On Windows, start with `.\hellfire.exe`, use `.exe` names and compare the SHA-256 values of all three files. For the same source revision, compare the input compiler too. Investigate every difference before using a new generation as a seed. When changing the compiler itself, the old generator can produce different code from the new one. Record which sections changed and why.

The POSIX `./hellfire` launcher forwards ordinary commands to `build/hellfire`. `./hellfire rebuild` builds twice and replaces the installed file after the two outputs match. The standalone `rebuild` command defaults to `hellfire-stage` or `hellfire-stage.exe` and leaves the running compiler alone.

### Produce the first compilers from 0.6

Start on Apple Silicon. The [0.6.0-unstable release](https://github.com/levelorbit/hellfire/releases/tag/0.6.0-unstable) runs there. Verify the signed tag against an independently trusted key. The tag used for this transition points to `c3eebb10c82b43dbbc7eff6da584106c6e1aae24`. Its Ed25519 fingerprint is `SHA256:TD6p5XoChM2Hg/+talezzYYpjeIdSgVlcgPzhu2VFmE`.

The [seed check](../tools/verified-seed.sh) pins the macOS ZIP to SHA-256 `07b8c85f05b9b9ebc2c93651f84e4f5f5346dedcf70c33529e84ebbe7e96697b` and its `hellfire/build/hellfirec` to `3a5e1c2bb083b1f08344b45fe61cffd8706e10d52801957505679639f719412a`. The tag authenticates source. Check the release asset separately.

```sh
git tag -v 0.6.0-unstable
./hellfire bootstrap /path/to/extracted/hellfire/build/hellfirec
build/hellfire rebuild --target linux-x64 -o build/hellfire-linux-x64 --json
build/hellfire rebuild --target windows-x64 -o build/hellfire-windows-x64.exe --json
```

The [transition](../tools/transition.sh) needs Apple’s Command Line Tools or Xcode. It copies and hashes the seed before execution. The seed compiles the new driver. Apple’s assembler and linker produce a temporary macOS compiler. That compiler builds the first standalone Hellfire. With an empty tool search path, Hellfire builds two further generations. All three must match byte for byte and the last must pass the macOS code-signature check.

The last two commands produce the first Linux and Windows compilers. Record the source inventory, seed identity and output hashes. Repeat the cross-build from a second verified generation. Transfer the matching files to their respective hosts and check each hash there before execution. Repeat the local three-stage build on each host. Cross-build all three targets again and compare each result with the corresponding original file.

### What the checks establish

The [source list](../tools/compiler.sources) fixes compilation order. Hellfire assembles the runtime, includes the standard library and model code, and writes Mach-O, ELF or PE images. The [runtime inventory](../runtime/x64.sha256) covers the x64 assembly and its C reference sources. Rebuilding assembles the checked-in source. It never needs a precompiled runtime object from the seed.

Maintainers can regenerate x64 assembly with [build-runtime.sh](../tools/build-runtime.sh), Clang and Python. Review the assembly and digest changes together. The original regeneration used Apple Clang 21.0.0. A different generator can produce different assembly.

Matching generations demonstrate reproducibility. A faulty seed can reproduce its own fault. Trust still rests on the authenticated source and seed, the initial Apple tools, the provenance of the runtime assembly, the operating system, libraries, hardware and verification tools. External host contracts are promises from their implementers. An ad hoc Mach-O signature lets the loader check the image. It supplies no publisher identity.

## Test the toolchain

```sh
./hellfire test
```

The [offline suite](../tests/offline.sh) copies just the executable to an empty directory. It checks applications, diagnostics, documentation, simulation, self-rebuilds and cross-builds. It then builds the compiler’s internal tests from source. On Windows run `powershell.exe -NoProfile -File tests\offline.ps1 -Candidate .\hellfire.exe` from the source root.

The development suite adds effects, provider isolation, atomic writes, size limits, measurements and object-format checks. Optional reference checks use LLVM, a C compiler and platform tools. For the Apple SDK reference suite, set `HELLFIRE_SEED` to the absolute path of the verified 0.6 compiler. On first use, `./hellfire reference call examples/add.hellfire add 19 23` builds the reference tools in `build/reference` and prints `42`. Run `./hellfire reference rebuild` after changing their source. Check the log for skipped tests.

Exit status `0` means success, `1` means failure or no solution, `2` means invalid input and `3` means incomplete work or an unmet target. Add `--json` to commands that produce structured reports.

## Measure the compiler

Run [benchmark.sh](../tools/benchmark.sh) for process measurements and in-process function trials. It writes raw observations and a CSV summary to a fresh directory. Two scenarios check the workload choices and the exported rows on both simulation backends. They recompute the latency percentiles from measured samples. If a scenario fails or the backends disagree, replay the saved `summary.hellfire` with `hellfire verify`.

### Repeat the comparison

Use a working 0.6.0 checkout at `1358cd2` and the [verified release ZIP](development.md#bootstrap). Set `BASELINE` to the checkout and `PACKAGE` to the ZIP. Run from the 0.7 source root on a physical Mac with no added load. The load flag records a label. It does not generate or measure load.

```sh
for run in 1 2
do
  python3 tools/independence_bench.py --baseline "$BASELINE" --package "$PACKAGE" \
    --candidate ./build/hellfire --source . --checkout --breakdown \
    --execution physical --load idle --builds 24 --runs 501 --emits 24 \
    --rebuilds 12 --function-rounds 3 --function-trials 12 \
    --cross-target linux-x64 --cross-target windows-x64 --output "mac-$run.json"
done
python3 tools/independence_gate.py mac-1.json mac-2.json --output changes.json
```

The [reported runs](verification.md#paired-mac-results) also rotated in an earlier standalone compiler. To include one, add `--checkpoint FILE`, `--checkpoint-source DIR` and `--checkpoint-manifest FILE` to each measurement. The trusted JSON manifest names the `revision` and maps target names to compiler hashes under `sha256`. This adds rebuilds on a shared source tree.

Keep reports from different hosts, execution modes and load conditions separate. The gate uses paired sign tests with a Holm correction. Exit 1 flags a regression or size increase. Exit 2 indicates invalid or incomplete evidence. Inspect individual inputs and tail counts even when the gate passes.

### Compare x64 applications with C

Generate the [eight workloads](../tools/independence_bench.json) on the Mac. The [reference builder](../tools/reference_apps.py) uses 0.6 to emit C and 0.7 to emit objects for independent callers.

```sh
python3 tools/reference_apps.py --baseline "$BASELINE" \
  --candidate ./build/hellfire --output reference
```

Copy `reference` and the source tree to a Linux development machine with GCC and MinGW. Build the controls in fresh directories. The builder repeats each build and checks the hashes.

```sh
python3 tools/reference_apps.py --sources reference --target linux-x64 --output linux
python3 tools/reference_apps.py --sources reference --target windows-x64 --output windows
```

Run the controls on their target. Supply the control directory and frozen checkout to the [Python harness](../tools/independence_bench.py) with `--controls` and `--fixtures`, or to [PowerShell](../tools/independence_bench.ps1) with `-Controls` and `-Fixtures`. For Linux peak RSS, compile [linux_meter.c](../tools/linux_meter.c) and pass its path through `--linux-meter`. These reference tools are optional for users.

## Stage a private build

From a clean checkout or a verified source package, use a compiler built from the same revision. Set `HELLFIRE_SHA256` to its authenticated digest first.

```sh
./tools/package.sh --compiler build/hellfire --compiler-sha256 "$HELLFIRE_SHA256"
```

The [packager](../tools/package.py) checks the source inventory and compiler generations, then stages three executables, a source ZIP and `SHA256SUMS`. Before writing the output directory, it checks the release guidance against the staged files and runs examples from the ZIP. This check runs offline without an SDK or `--evidence`.

`--evidence` adds verification, API and benchmark records. Use `--working-tree` for a private snapshot with uncommitted changes. Inspect its contents before sharing. Staging preserves existing releases and tags. Publication and publisher signing are separate steps.

Hellfire is licensed under [Apache-2.0 WITH LLVM-exception](../LICENSE).
