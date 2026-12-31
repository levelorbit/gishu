"""Reproduce the optional 0.6 C application controls for the x64 benchmarks."""

import argparse
import json
from pathlib import Path
import subprocess
import sys

from independence_bench import COMPILER, describe, digest


CASES = Path(__file__).with_name("independence_bench.json")
CALLER = Path(__file__).with_name("reference_calls.c")
TARGETS = {
    "linux-x64": ("gcc", ["-licuuc", "-pthread"], ""),
    "windows-x64": ("x86_64-w64-mingw32-gcc-win32", ["-Wl,--no-insert-timestamp", "-lshell32"], ".exe"),
}


def emit(root, dest, cases):
    sources = sorted((root / "compiler").glob("*.hellfire"))
    if digest(b"".join(p.read_bytes() for p in sources)) != COMPILER:
        raise ValueError("Expected the frozen 1358cd2 compiler sources")
    meta = dict(cases=describe(CASES), std=describe(root / "std/core.hellfire"),
                emitter=describe(root / "build/hellfire-engine"), runtime=describe(root / "runtime/portable.c"),
                units={})
    for case in cases:
        source = root / case["source"]
        cmd = [root / "hellfire", "emit", source, "--target", "windows-x64", "--entry", case["entry"]]
        if case["std"]:
            cmd.append("--std")
        # 0.6 calls this target windows-x64. Its C runtime also has a POSIX branch.
        data = subprocess.check_output(cmd)
        if data != subprocess.check_output(cmd) or not data.startswith(b"/* Hellfire 0.6.0-unstable "):
            raise ValueError(f"Unstable or unexpected C output for {source}")
        file = dest / (case["name"] + ".c")
        file.write_bytes(data)
        meta["units"][case["name"]] = dict(source=describe(source), c=describe(file))
    return meta


def emit_calls(root, dest, cases, compiler, meta):
    # Use the same embedded runtime as standalone programs, including its ABI.
    sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tests"))
    from x64_assembly import resources

    objects = resources(compiler)
    meta["calls"] = dict(compiler=describe(compiler), caller=describe(CALLER), objects={})
    for target in TARGETS:
        folder = dest / target
        folder.mkdir()
        runtime = folder / "runtime.o"
        runtime.write_bytes(objects[target + "-x64.o"])
        files = {"runtime": describe(runtime)}
        for case in cases:
            if case["small"]:
                path = folder / (case["name"] + ".o")
                args = [compiler, "build", "--library", "--entry", case["entry"], "--target", target]
                if case["std"]:
                    args.append("--std")
                subprocess.run([*args, root / case["source"], "-o", path], check=True)
                files[case["name"]] = describe(path)
        meta["calls"]["objects"][target] = files


def compile_twice(command, image, libraries, wrapper=None):
    first = None
    for _ in range(2):
        image.unlink(missing_ok=True)
        subprocess.run([*command, "-o", image, *libraries], input=wrapper, check=True)
        result = describe(image)
        if first and first != result:
            raise ValueError(f"Unstable reference image for {image.name}")
        first = result
    return first


def build(root, dest, cases, target):
    meta = json.loads((root / "reference.json").read_text(encoding="utf-8"))
    if meta["cases"] != describe(CASES):
        raise ValueError("Workload manifest changed")
    compiler, libs, suffix = TARGETS[target]
    flags = ["-std=c17", "-O2", "-ffunction-sections", "-fdata-sections", "-Wl,--gc-sections", "-s"]
    version = subprocess.check_output([compiler, "--version"], text=True).splitlines()[0]
    meta.update(target=target, compiler=version, flags=flags + libs)
    if "calls" in meta:
        expected = meta["calls"]["objects"][target]
        runtime = root / target / "runtime.o"
        if describe(runtime) != expected["runtime"] or describe(CALLER) != meta["calls"]["caller"]:
            raise ValueError("Runtime or reference caller changed")
    for case in cases:
        name = case["name"]
        unit = meta["units"][name]
        source = root / (name + ".c")
        if unit["c"] != describe(source):
            raise ValueError(f"C source changed for {name}")
        image = dest / (name + suffix)
        unit["image"] = compile_twice([compiler, *flags, source], image, libs)
        if "calls" in meta and case["small"]:
            library = root / target / (name + ".o")
            if describe(library) != expected[name]:
                raise ValueError(f"Library changed for {name}")
            entry = "g_" + case["entry"]
            wrapper = (f'#define main control_application\n#include "{source.name}"\n#undef main\n'
                       f'GiWord previous(GiWord n) {{ return {entry}(n); }}\n').encode()
            command = [compiler, *flags, "-fno-lto", "-DENTRY=" + entry, "-I", root,
                       "-x", "c", "-", "-x", "none", CALLER, library, runtime]
            output = dest / (name + "-calls" + suffix)
            unit["calls"] = compile_twice(command, output, libs + (["-ldl"] if not suffix else []), wrapper)
    return meta


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--baseline", type=Path, help="emit C from the verified 0.6 checkout on macOS")
    mode.add_argument("--sources", type=Path, help="compile a previously emitted directory on Linux")
    parser.add_argument("--candidate", type=Path, help="also export 0.7 libraries for paired function calls")
    parser.add_argument("--target", choices=TARGETS)
    parser.add_argument("--output", type=Path, required=True, help="new directory")
    args = parser.parse_args()
    if bool(args.sources) != bool(args.target):
        parser.error("Use --target with --sources only")
    if args.candidate and not args.baseline:
        parser.error("Use --candidate with --baseline")
    workload = json.loads(CASES.read_text(encoding="utf-8"))
    args.output.mkdir()
    if args.baseline:
        report = emit(args.baseline.resolve(), args.output, workload)
        if args.candidate:
            emit_calls(args.baseline.resolve(), args.output, workload, args.candidate.resolve(), report)
    else:
        report = build(args.sources, args.output, workload, args.target)
    (args.output / "reference.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
