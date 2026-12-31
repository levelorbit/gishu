#!/usr/bin/env python3
"""Measure native builds and process latency with Python 3.9+ (development only).

Use --baseline DIR for a 0.6 checkout with .hellfire paths and verified build tools.
Use --candidate FILE to measure a standalone executable, alone or in alternating
order with the baseline. --fixtures DIR selects the same sources on other hosts.
Never compare latencies from different machines as a compiler speedup.
"""

import argparse
import hashlib
import json
import math
import os
from pathlib import Path
import platform
import shutil
import subprocess
import sys
import tempfile
import time
import zipfile


# The frozen compiler and its assembly use 1358cd2 sources in bytewise filename order.
COMPILER = "d6c42e1c0d41c6b37ee9a0bbd1974afd12c018707b9258307909110a156f7819"
ASSEMBLY = "308c29f3288061d7f94d6efe045cceea5114325242c124d239536a0ed817d569"
CANDIDATE_ASSEMBLY = "45465ab2c0b34f86d8b593cef4077c7159b31fadec82ec4aaf11090dc078aea2"
EXE = ".exe" if os.name == "nt" else ""
LINUX_METER = None


def digest(data):
    return hashlib.sha256(data).hexdigest()


def describe(path):
    return dict(bytes=path.stat().st_size, sha256=digest(path.read_bytes()))


def distribution(cli, baseline, package):
    result = describe(cli)
    result["installed_bytes"] = result["bytes"]
    if baseline:
        tools = ("hellfirec", "hellfire-engine", "hellfire-asm", "hellfire-plan")
        result["components"] = {name: describe(cli.parent / "build" / name) for name in tools}
        result["installed_bytes"] += sum(info["bytes"] for info in result["components"].values())
        for directory in ("build/runtime-arm64-macos14", "runtime", "std"):
            files = [p for p in (cli.parent / directory).rglob("*") if p.is_file()]
            result["installed_bytes"] += sum(p.stat().st_size for p in files)
        if package:
            with zipfile.ZipFile(package) as archive:
                if digest(archive.read("hellfire/build/hellfirec")) != result["components"]["hellfirec"]["sha256"]:
                    raise ValueError("0.6 archive and reference compiler differ")
                files = [entry for entry in archive.infolist() if not entry.is_dir()]
                result["package"] = dict(**describe(package), files=len(files),
                                         unpacked_bytes=sum(i.file_size for i in files))
    else:
        result["package"] = dict(bytes=result["bytes"], files=1, unpacked_bytes=result["bytes"])
    result["version"] = subprocess.check_output([cli, "--version"], cwd=cli.parent, text=True).strip()
    return result


def windows_usage(proc):
    from ctypes import Structure, WinDLL, byref, c_size_t, c_uint32, c_uint64, c_void_p, sizeof, WinError

    class ProcessMemoryCounters(Structure):
        _fields_ = [("cb", c_uint32), ("faults", c_uint32), ("peak", c_size_t),
                    ("remaining", c_size_t * 7)]

    counters = ProcessMemoryCounters()
    counters.cb = sizeof(counters)
    kernel = WinDLL("kernel32", use_last_error=True)
    handle = c_void_p(int(proc._handle))
    if not kernel.K32GetProcessMemoryInfo(handle, byref(counters), sizeof(counters)):
        raise WinError()
    created, stopped, system, user = (c_uint64() for _ in range(4))
    if not kernel.GetProcessTimes(handle, byref(created), byref(stopped), byref(system), byref(user)):
        raise WinError()
    return counters.peak, (system.value + user.value) * 100


def invoke(argv, stdin=None, cwd=None):
    # wait4 reports the high water mark for one process, not the sum of
    # simultaneous processes. Avoid cumulative RUSAGE_CHILDREN across trials.
    with tempfile.TemporaryFile() as output, tempfile.TemporaryFile() as errors, tempfile.TemporaryFile() as measures:
        if stdin:
            stdin.seek(0)
        command = argv
        extra = {}
        if LINUX_METER:
            command = [LINUX_METER, str(measures.fileno()), *argv]
            extra["pass_fds"] = (measures.fileno(),)
        start = time.perf_counter_ns()
        with subprocess.Popen(command, cwd=cwd or Path(argv[0]).parent, stdin=stdin or subprocess.DEVNULL,
                              stdout=output, stderr=errors, **extra) as proc:
            if LINUX_METER:
                proc.wait()
                if proc.returncode == 0:
                    measures.seek(0)
                    elapsed, cpu, rss = map(int, measures.read().split())
            elif os.name == "nt":
                proc.wait()
                elapsed = time.perf_counter_ns() - start
                rss, cpu = windows_usage(proc)
            else:
                _, status, usage = os.wait4(proc.pid, 0)
                elapsed = time.perf_counter_ns() - start
                proc.returncode = os.waitstatus_to_exitcode(status)
                rss = usage.ru_maxrss * (1 if sys.platform == "darwin" else 1024)
                cpu = round((usage.ru_utime + usage.ru_stime) * 1e9)
        if proc.returncode:
            errors.seek(0)
            output.seek(0)
            detail = errors.read(1200) or output.read(1200)
            raise RuntimeError(f"{argv} exited {proc.returncode} {detail!r}")
        output.seek(0)
        return dict(wall_ns=elapsed, cpu_ns=cpu, peak_bytes=rss), output.read()


def summarize(samples):
    summary = {}
    for key in ("wall_ns", "cpu_ns", "peak_bytes"):
        ordered = sorted(row[key] for row in samples)
        for q in (50, 95, 99):
            if q == 50 or len(samples) >= 100 // (100 - q):
                summary[f"{key}_p{q}"] = ordered[math.ceil(q * len(samples) / 100) - 1]
        summary[f"{key}_max"] = ordered[-1]
    return summary


def sample(results, name, tools, count, trial):
    # Keep the first invocation separate. Alternate order within the pair
    # to avoid always giving one compiler the warmer or busier machine.
    rows = {tag: {"samples": []} for tag in tools}
    for r in range(count + 1):
        for tag in list(tools)[::1 if r % 2 == 0 else -1]:
            row = trial(tag, tools[tag])
            if r:
                rows[tag]["samples"].append(row)
            else:
                rows[tag]["first"] = row
    for data in rows.values():
        data.update(summarize(data["samples"]))
    results[name] = rows
    print(name, *(f"{tag} {d['wall_ns_p50'] / 1e6:.3f} ms  {d['peak_bytes_p50']} B"
                  for tag, d in rows.items()), flush=True)


def compare(report):
    def delta(a, b):
        return round((b / a - 1) * 100, 2)

    changes = {}
    for name, rows in report["metrics"].items():
        if "baseline" in rows and "candidate" in rows:
            changes[name] = {key: delta(value, rows["candidate"][key])
                             for key, value in rows["baseline"].items()
                             if isinstance(value, int) and value > 0}
    for name, data in report["applications"].items():
        sizes = data["executables"]
        if name + ".build" in changes:
            changes[name + ".build"]["output_bytes"] = delta(
                sizes["baseline"]["bytes"], sizes["candidate"]["bytes"])
    if changes:
        tools = report["tools"]
        changes["installed_bytes"] = delta(tools["baseline"]["installed_bytes"],
                                           tools["candidate"]["installed_bytes"])
        if "package" in tools["baseline"]:
            changes["package"] = {key: delta(tools["baseline"]["package"][key],
                                             tools["candidate"]["package"][key])
                                  for key in ("bytes", "unpacked_bytes", "files")}
        report["candidate_change_percent"] = changes


def check_result(out, expected):
    actual = digest(out) if expected in (ASSEMBLY, CANDIDATE_ASSEMBLY) else out.decode().strip()
    if actual != str(expected):
        raise ValueError(f"Expected {expected}, got {actual[:120]!r}")


def builds(report, opts, tools, work, metric, args, filename, artifacts):
    paths = {tag: work / tag / filename for tag in tools}

    def build(tag, cli):
        path = paths[tag]
        path.unlink(missing_ok=True)
        row, _ = invoke([cli, "build", *args, "-o", path])
        built = describe(path)
        if artifacts.setdefault(tag, built) != built:
            raise ValueError(f"{metric} produced non-identical {tag} artifacts")
        return row

    sample(report["metrics"], metric, tools, opts.builds, build)
    return paths


def application(report, opts, tools, work, name, source, entry, args, expected,
                std=False, small=None, feed=False):
    case = dict(source=describe(source), entry=entry, args=args, expected=expected,
                std=std, executables={})
    report["applications"][name] = case
    flags = (["--std"] if std else []) + [source, "--entry", entry]
    paths = builds(report, opts, tools, work, name + ".build", flags,
                   ("hellfirec" if feed else "application") + EXE, case["executables"])
    if feed and "baseline" in tools:
        if case["executables"]["baseline"] != report["tools"]["baseline"]["components"]["hellfirec"]:
            raise ValueError("Rebuilt reference compiler differs from the verified 0.6 seed")
    if opts.controls and name in report["control"]["units"]:
        control = opts.controls / (name + EXE)
        artifact = describe(control)
        unit = report["control"]["units"][name]
        if artifact != unit["image"] or case["source"] != unit["source"]:
            raise ValueError(f"{name} control differs from reference.json")
        paths["control"] = control
        case["executables"]["control"] = artifact
    with source.open("rb") as stream:
        def execute(tag, path):
            row, out = invoke([path, *args], stream if feed else None)
            check_result(out, expected)
            return row

        sample(report["metrics"], name + ".run", paths, opts.runs, execute)
    if small:
        for path in paths.values():
            check_result(invoke([path, str(small[0])])[1], small[1])
        if opts.function_rounds:
            workload = work / "call.json"
            workload.write_text(json.dumps([[small[0]]]), encoding="utf-8")
            rows = {}
            for tag, tool in list(tools.items())[::1 if len(report["applications"]) % 2 else -1]:
                _, data = invoke([tool, "optimize", *flags, "--workloads", workload, "--arg", "n=0..7",
                                  "--rounds", str(opts.function_rounds), "--json"])
                result = json.loads(data)
                native = result["workloads"][0]["candidates"][0]
                if (not result["complete"] or result["regressions_observed"]
                        or native["name"] != "native" or native["samples"] != 1000
                        or native["executable_id"] != "sha256:" + case["executables"][tag]["sha256"]):
                    raise ValueError(f"{name} {tag} measurement and standalone application disagree")
                rows[tag] = result
                print(f"{name}.latency {tag} {native['p50_ns']} ns  p99 {native['p99_ns']} ns", flush=True)
            case["function_trials"] = rows


def cli_tasks(report, tools, fixtures, runs):
    search = fixtures / "examples/search.hellfire"
    battery = fixtures / "examples/battery.hellfire"
    tasks = [
        ("check", [search], lambda data: data["types"]["main"] == "Int"),
        ("docs", [search], lambda data: any(d["title"] == "search" for d in data["outline"])),
        ("simulate", [battery, "--scenario", "two_draws", "--inputs", "10,20"],
         lambda data: data["committed"]["values"]["charge"] == 70),
    ]
    for action, args, correct in tasks:
        def task(tag, cli):
            row, out = invoke([cli, action, *args, "--json"])
            data = json.loads(out)
            if data["status"] != "PASS" or not correct(data):
                raise ValueError(f"Unexpected {tag} {action} response {out[:120]!r}")
            return row

        sample(report["metrics"], action, tools, runs, task)


def breakdown(report, opts, tools, work, compiler):
    # Measure each command end to end. Subtracting these peaks would not
    # isolate linker memory since the CLI processes can overlap or reuse data.
    if "compiler06" in report["applications"]:
        case = report["applications"]["compiler06"]
        case.update(assembly={}, objects={})
        flags = [compiler, "--entry", "main"]

        def emit(tag, cli):
            row, out = invoke([cli, "emit", *flags])
            if sys.platform == "darwin":
                expected = CANDIDATE_ASSEMBLY if tag == "candidate" else ASSEMBLY
                check_result(out.rstrip(b"\n") + b"\n", expected)
            elif b".globl main\n" not in out:
                raise ValueError("Missing x64 entry")
            assembly = dict(bytes=len(out), sha256=digest(out))
            if case["assembly"].setdefault(tag, assembly) != assembly:
                raise ValueError(f"{tag} emitted different assembly")
            return row

        sample(report["metrics"], "compiler06.emit", tools, opts.builds, emit)
        builds(report, opts, tools, work, "compiler06.library", [*flags, "--library"],
               "compiler.obj" if EXE else "compiler.o", case["objects"])

    source = opts.fixtures / "examples/battery.hellfire"
    args = ["run", "--inputs", "10,20", "--json"]
    model = dict(source=describe(source), profile="simulate", args=args, executables={})
    report["applications"]["battery"] = model
    paths = builds(report, opts, tools, work, "battery.build", [source, "--profile", "simulate"],
                   "battery" + EXE, model["executables"])

    def run(tag, path):
        row, out = invoke([path, *args])
        data = json.loads(out)
        if (data["status"] != "PASS" or data["committed"]["values"]["charge"] != 70
                or model.setdefault("output", data) != data):
            raise ValueError(f"Unexpected {tag} model result {out[:120]!r}")
        return row

    sample(report["metrics"], "battery.run", paths, opts.runs, run)


def measure_effects(report, opts, work):
    # Compile an ordinary development driver, without changing any compiler
    # switch. Each process parses once, then repeats one pass on that program.
    inputs = sorted((opts.source / "compiler").glob("*.hellfire"))
    inputs.append(Path(__file__).with_suffix(".hellfire"))
    source = work / "validation.hellfire"
    source.write_bytes(b"\n".join(p.read_bytes() for p in inputs))
    driver = work / ("validation" + EXE)
    invoke([opts.candidate, "build", source, "--entry", "bench_validation", "-o", driver])
    repetitions = 256
    report["effects"] = dict(driver=describe(source), repetitions=repetitions)
    program = work / "graph.hellfire"
    for label, declared in [("inferred", "false"), ("declared", "true")]:
        _, graph = invoke([driver, declared, "0", "0"])
        program.write_bytes(graph.rstrip(b"\r\n") + b"\n")

        def validate(tag, mode):
            row, out = invoke([driver, declared, str(repetitions), str(mode)])
            check_result(out, repetitions * (2 if mode == 2 else 1))
            return row

        sample(report["metrics"], label + ".validation", {"types": 0, "validate": 1, "infer": 2},
               opts.builds, validate)
        application(report, opts, {"candidate": opts.candidate}, work, label, program,
                    "f255", ["42"], 42)
    outputs = report["applications"]
    report["effects"]["identical_executables"] = (
        outputs["declared"]["executables"] == outputs["inferred"]["executables"])


def measure_providers(report, opts, work):
    examples = (opts.source / "examples").resolve()
    source = examples / "providers.hellfire"
    fakes = examples / "provider_fakes.hellfire"
    direct = work / "direct.hellfire"
    # Keep the declarations and contracts identical. Change only calls in the bodies.
    text = source.read_text(encoding="utf-8")
    start = text.index("\nfn ")
    body = text[start:]
    flags = []
    for service, provider in (("os_now", "fixed_clock"), ("os_read", "stored"), ("os_save", "decline")):
        body = body.replace(service + "(", provider + "(")
        flags.extend(["--provide", service + "=" + provider])
    if "os_" in body:
        raise ValueError("Unbound host call in the direct provider control")
    direct.write_bytes((text[:start] + body).encode("utf-8"))
    report["providers"] = dict(source=describe(source), direct=describe(direct), fakes=describe(fakes))

    def run(tag, args):
        row, out = invoke([opts.candidate, "run", "--json", "--with", fakes, *args, "notes"])
        data = json.loads(out)
        if data["status"] != "PASS" or data["result"] != "kept original":
            raise ValueError(f"Incorrect {tag} provider outcome")
        return row

    sample(report["metrics"], "providers.run", {"direct": [direct], "bound": [*flags, source]},
           opts.runs, run)


def rebuild(report, opts, work):
    # A full 0.7 rebuild includes all backends. Its timing is a separate
    # measurement from compiling the identical, frozen 0.6 source above.
    first = work / ("stage1" + EXE)
    second = work / ("stage2" + EXE)

    def build(tag, cli):
        first.unlink(missing_ok=True)
        row, _ = invoke([cli, "rebuild", "-o", first], cwd=opts.source)
        if report.setdefault("stage1", describe(first)) != describe(first):
            raise ValueError("Standalone self-builds differed")
        return row

    sample(report["metrics"], "rebuild", {"candidate": opts.candidate}, opts.rebuilds, build)
    invoke([first, "rebuild", "-o", second], cwd=opts.source)
    report["stage2"] = describe(second)
    if report["stage1"] != report["stage2"]:
        raise ValueError("First and second standalone self-builds differed")
    report["candidate_matches_rebuild"] = digest(opts.candidate.read_bytes()) == report["stage1"]["sha256"]
    app = work / ("rebuilt" + EXE)
    invoke([second, "build", opts.fixtures / "examples/add.hellfire", "--entry", "add", "-o", app])
    check_result(invoke([app, "19", "23"])[1], 42)
    if describe(app) != report["applications"]["add"]["executables"]["candidate"]:
        raise ValueError("Rebuilt compiler produced a different add executable")


def measure(report, opts, work):
    tools = {}
    if opts.controls:
        opts.controls = opts.controls.resolve(strict=True)
        report["control"] = json.loads((opts.controls / "reference.json").read_text(encoding="utf-8"))
    if opts.baseline:
        tools["baseline"] = opts.baseline.resolve() / "hellfire"
    if opts.candidate:
        # A wrapper script would undercount the distribution and could use
        # sidecar files or development tools present only in this checkout.
        with opts.candidate.open("rb") as binary:
            if binary.read(2) == b"#!":
                raise ValueError("--candidate requires the standalone native executable")
        (work / "native").mkdir()
        isolated = work / "native" / ("hellfire" + EXE)
        shutil.copy2(opts.candidate, isolated)
        opts.candidate = isolated
        tools["candidate"] = opts.candidate
    for tag, cli in tools.items():
        (work / tag).mkdir()
        report["tools"][tag] = distribution(cli, tag == "baseline", opts.package)
    f = opts.fixtures
    report["std"] = describe(f / "std/core.hellfire")
    # Share scaled inputs and tools/benchmark.sh's small cases with PowerShell.
    cases = Path(__file__).with_suffix(".json")
    report["cases"] = describe(cases)
    workloads = json.loads(cases.read_text(encoding="utf-8"))
    if opts.controls:
        control = report["control"]
        if control["std"] != report["std"] or control["cases"] != report["cases"]:
            raise ValueError("Reference inputs or standard library changed")
        if set(control["units"]) != {case["name"] for case in workloads}:
            raise ValueError("Expected controls for every application")
    for case in workloads:
        application(report, opts, tools, work, case["name"], f / case["source"],
                    case["entry"], case["args"], case["expected"], case["std"], case["small"])
    cli_tasks(report, tools, f, opts.runs)
    files = sorted((f / "compiler").glob("*.hellfire"))
    compiler = work / "compiler.hellfire"
    compiler.write_bytes(b"".join(p.read_bytes() for p in files))
    if digest(compiler.read_bytes()) == COMPILER:
        application(report, opts, tools, work, "compiler06", compiler, "main",
                    ["-", "main"], ASSEMBLY, feed=True)
    elif opts.baseline:
        raise ValueError("Expected the frozen 0.6 compiler sources in --fixtures")
    else:
        report["skipped"] = ["compiler06 requires 1358cd2 compiler sources"]
    if opts.source:
        measure_effects(report, opts, work)
        measure_providers(report, opts, work)
        rebuild(report, opts, work)
    if opts.breakdown:
        breakdown(report, opts, tools, work, compiler)
    compare(report)


def main():
    global LINUX_METER
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--baseline", type=Path, help="directory with verified build and shell CLI")
    parser.add_argument("--controls", type=Path, help="independent application binaries and reference.json")
    parser.add_argument("--candidate", type=Path, help="single-file native compiler")
    parser.add_argument("--package", type=Path, help="0.6 macOS release zip for distribution totals")
    parser.add_argument("--fixtures", type=Path, help="defaults to --baseline or this source tree")
    parser.add_argument("--source", type=Path, help="0.7 tree to measure effect overhead and self-builds")
    parser.add_argument("--breakdown", action="store_true",
                        help="also measure model builds and frozen compiler emit and library commands")
    parser.add_argument("--linux-meter", type=Path,
                        help="Linux launcher built from tools/linux_meter.c to isolate child RSS")
    parser.add_argument("--builds", type=int, default=11)
    parser.add_argument("--runs", type=int, default=41)
    parser.add_argument("--rebuilds", type=int, default=3)
    parser.add_argument("--function-rounds", type=int, choices=(0, 1, 3, 5, 7, 9), default=0,
                        help="also measure in-process function latency and allocations")
    parser.add_argument("--output", type=Path, required=True, help="new JSON report path")
    opts = parser.parse_args()
    if opts.linux_meter:
        if sys.platform != "linux":
            parser.error("--linux-meter requires Linux")
        LINUX_METER = opts.linux_meter.resolve(strict=True)
    if not opts.baseline and not opts.candidate:
        parser.error("Provide --baseline and/or --candidate")
    if (opts.source and not opts.candidate) or (opts.package and not opts.baseline):
        parser.error("--source needs --candidate and --package needs --baseline")
    if min(opts.builds, opts.runs, opts.rebuilds) < 1:
        parser.error("Trial counts must be positive")
    opts.fixtures = (opts.fixtures or opts.baseline or Path(__file__).parents[1]).resolve()
    if opts.candidate:
        opts.candidate = opts.candidate.resolve()
    os.environ["LC_ALL"] = "C"
    report = dict(os=platform.system(), release=platform.release(), machine=platform.machine(),
                  harness=describe(Path(__file__)), tools={}, metrics={}, applications={},
                  method="Fresh process per trial. First invocation excluded from nearest-rank "
                         "percentiles. Wall and CPU time include process startup and I/O. CPU "
                         "sums user and system time. Peak resident bytes are per-process high "
                         "water marks. Baseline installed bytes include hellfire, build, runtime "
                         "and std. Package bytes count the complete download, excluding OS tools.")
    if sys.platform == "linux":
        if LINUX_METER:
            report["meter"] = describe(LINUX_METER)
            report["method"] += " Linux wall and CPU time and RSS measured by linux_meter via wait4."
        else:
            report["warning"] = "Linux wait4 RSS can inherit the Python launcher's footprint. Use --linux-meter."
    with opts.output.open("x", encoding="utf-8") as output, tempfile.TemporaryDirectory() as tmp:
        try:
            measure(report, opts, Path(tmp))
            report["status"] = "PASS"
        except Exception as error:
            report["status"] = "FAIL"
            report["error"] = str(error)
            raise
        finally:
            json.dump(report, output, ensure_ascii=False, indent=2)
            output.write("\n")


if __name__ == "__main__":
    main()
