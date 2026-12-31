#!/usr/bin/env python3
"""Measure native builds and process latency with Python 3.9+ (development only).

Use --baseline DIR for a 0.6 checkout with .hellfire paths and verified build tools.
Use --candidate FILE alone, with --baseline or with --checkpoint FILE.
Record --execution and --load on the actual host. Review repeated JSON reports from
that same machine with tools/independence_gate.py. Cross-target builds have
their own metrics and never imply successful execution on the target.
"""

import argparse
import hashlib
import io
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
import uuid
import zipfile
import zlib


# The frozen compiler and its assembly use 1358cd2 sources in bytewise filename order.
COMPILER = "d6c42e1c0d41c6b37ee9a0bbd1974afd12c018707b9258307909110a156f7819"
ASSEMBLY = "308c29f3288061d7f94d6efe045cceea5114325242c124d239536a0ed817d569"
# The frozen worker always prints ASSEMBLY. Each CLI emits its own target
# listing for the same source. Pin exact stdout, including line endings.
EMIT = {
    "macos-arm64": {
        "baseline": ASSEMBLY,
        "checkpoint": ASSEMBLY,
        "candidate": "45465ab2c0b34f86d8b593cef4077c7159b31fadec82ec4aaf11090dc078aea2",
    },
    "linux-x64": {
        "checkpoint": "ae177eebdbe5cc413676753b3409bdaeee937912b3bfcf2619a0cd6b727d71ed",
        "candidate": "24410fe4d96e781365fc560de87c6440561f55f7f4ac13fd5c04ea35155b076c",
    },
    "windows-x64": {
        "checkpoint": "0688ab6097b02b9728cb0111e2da7cfed5083de0775f77f7564f74f75bd796a0",
        "candidate": "8dfd973dc72da503b00f40f248bab72def9322b3e16ebdb7e23ce1c96a176c15",
    },
}
EXE = ".exe" if os.name == "nt" else ""
LINUX_METER = None
TARGETS = {"Darwin": "macos-arm64", "Linux": "linux-x64", "Windows": "windows-x64"}


def digest(data):
    return hashlib.sha256(data).hexdigest()


def describe(path):
    return dict(bytes=path.stat().st_size, sha256=digest(path.read_bytes()))


def timer_tick():
    # perf_counter advertises integer nanoseconds on macOS, although an
    # individual clock tick may span several tens of nanoseconds.
    if sys.platform == "darwin":
        import ctypes
        scale = (ctypes.c_uint32 * 2)()
        if ctypes.CDLL(None).mach_timebase_info(scale):
            raise RuntimeError("Cannot read the mach timebase")
        return math.ceil(scale[0] / scale[1])
    return math.ceil(time.get_clock_info("perf_counter").resolution * 1e9)


def source_files(root):
    files = [root / "tools/compiler.sources", root / "std/core.hellfire"]
    files += [root / name for name in files[0].read_text(encoding="utf-8").splitlines()]
    files += sorted(p for p in (root / "runtime").rglob("*") if p.is_file())
    return files


def source_id(root):
    return digest("".join(f"{digest(p.read_bytes())}  {p.relative_to(root).as_posix()}\n"
                          for p in source_files(root)).encode())


def payload(files):
    # Compare identical archive settings independently of release packaging.
    # Include file names, modes and ZIP headers, excluding checkout timestamps.
    data = io.BytesIO()
    with zipfile.ZipFile(data, "w") as archive:
        for name, path in sorted(files.items()):
            info = zipfile.ZipInfo("hellfire/" + name)
            info.create_system = 3
            executable = name in ("hellfire", "hellfire.exe") or name.startswith("build/hellfire")
            info.external_attr = (0o100755 if executable else 0o100644) << 16
            archive.writestr(info, path.read_bytes(), compress_type=zipfile.ZIP_DEFLATED, compresslevel=9)
    with zipfile.ZipFile(data) as archive:
        if archive.testzip():
            raise ValueError("Invalid normalized ZIP")
    return dict(files=len(files), unpacked_bytes=sum(p.stat().st_size for p in files.values()),
                zip_bytes=len(data.getvalue()), zip_sha256=digest(data.getvalue()), zlib=zlib.ZLIB_RUNTIME_VERSION)


def distribution(cli, baseline, package, root):
    result = describe(cli)
    files = {cli.name: cli}
    sources = []
    if baseline:
        root = cli.parent
        tools = ("hellfirec", "hellfire-engine", "hellfire-asm", "hellfire-plan")
        files.update({"build/" + name: root / "build" / name for name in tools})
        result["components"] = {name: describe(files["build/" + name]) for name in tools}
        result["compiler_bytes"] = result["components"]["hellfirec"]["bytes"]
        for directory in ("build/runtime-arm64-macos14", "runtime", "std"):
            files.update({p.relative_to(root).as_posix(): p for p in (root / directory).rglob("*") if p.is_file()})
        sources = [p for d in ("compiler", "engine") for p in (root / d).glob("*.hellfire")]
        sources.extend(root / name for name in ("tools/plan.hellfire", "examples/add.hellfire", "examples/swap.hellfire"))
        if package:
            with zipfile.ZipFile(package) as archive:
                if digest(archive.read("hellfire/build/hellfirec")) != result["components"]["hellfirec"]["sha256"]:
                    raise ValueError("0.6 archive and reference compiler differ")
                entries = [entry for entry in archive.infolist() if not entry.is_dir()]
                result["package"] = dict(**describe(package), format="release ZIP", files=len(entries),
                                         unpacked_bytes=sum(i.file_size for i in entries))
    else:
        result["compiler_bytes"] = result["bytes"]
        result["package"] = dict(**describe(cli), format="raw executable", files=1, unpacked_bytes=result["bytes"])
        if root:
            sources = source_files(root)
    # Retain the historical build installation count. The complete CLI also
    # uses a source template at run time for the legacy native solver.
    result["installed_bytes"] = sum(p.stat().st_size for p in files.values())
    if baseline:
        files["tools/search.hellfire"] = root / "tools/search.hellfire"
    result["offline"] = payload(files)
    if sources:
        files.update({p.relative_to(root).as_posix(): p for p in sources})
        result["development"] = payload(files)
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
    return counters.peak, user.value * 100, system.value * 100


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
                    values = list(map(int, measures.read().split()))
                    if len(values) != 4:
                        raise ValueError("Recompile tools/linux_meter.c for separate user and system CPU times")
                    elapsed, user, system, rss = values
            elif os.name == "nt":
                proc.wait()
                elapsed = time.perf_counter_ns() - start
                rss, user, system = windows_usage(proc)
            else:
                _, status, usage = os.wait4(proc.pid, 0)
                elapsed = time.perf_counter_ns() - start
                proc.returncode = os.waitstatus_to_exitcode(status)
                rss = usage.ru_maxrss * (1 if sys.platform == "darwin" else 1024)
                user, system = round(usage.ru_utime * 1e9), round(usage.ru_stime * 1e9)
        if proc.returncode:
            errors.seek(0)
            output.seek(0)
            detail = errors.read(1200) or output.read(1200)
            raise RuntimeError(f"{argv} exited {proc.returncode} {detail!r}")
        output.seek(0)
        return dict(wall_ns=elapsed, user_ns=user, system_ns=system, cpu_ns=user + system, peak_bytes=rss), output.read()


def summarize(samples):
    summary = dict(throughput_per_s=round(1e9 * len(samples) / sum(s["wall_ns"] for s in samples), 6))
    for key in ("wall_ns", "user_ns", "system_ns", "cpu_ns", "peak_bytes"):
        ordered = sorted(row[key] for row in samples)
        for q in (50, 95, 99):
            if q == 50 or len(samples) >= 100 // (100 - q):
                summary[f"{key}_p{q}"] = ordered[math.ceil(q * len(samples) / 100) - 1]
        summary[f"{key}_max"] = ordered[-1]
    return summary


def order(tools, index):
    # AB/BA for two. Rotate as well as reverse for three or more, so no
    # participant (including the C control) is permanently in the middle.
    names = list(tools)
    if len(names) > 2:
        shift = index // 2 % len(names)
        names = names[shift:] + names[:shift]
    return names[::-1] if index % 2 else names


def sample(results, name, tools, count, trial, cross_target=None):
    rows = {tag: {"samples": []} for tag in tools}
    results[name] = rows
    for r in range(count + 1):
        for position, tag in enumerate(order(tools, max(0, r - 1))):
            row = trial(tag, tools[tag])
            row.update(round=r, position=position)
            if r:
                rows[tag]["samples"].append(row)
            else:
                rows[tag]["first"] = row
    for data in rows.values():
        data.update(summarize(data["samples"]))
    label = f"cross {cross_target} {name}" if cross_target else name
    print(label, *(f"{tag} {d['wall_ns_p50'] / 1e6:.3f} ms  {d['peak_bytes_p50']} B"
                  for tag, d in rows.items()), flush=True)


def compare(report, reference="baseline"):
    def delta(a, b):
        return round((b / a - 1) * 100, 2)

    changes = {}
    for name, rows in report["metrics"].items():
        if reference in rows and "candidate" in rows:
            changes[name] = {key: delta(value, rows["candidate"][key])
                             for key, value in rows[reference].items()
                             if isinstance(value, int) and value > 0}
    for name, data in report["applications"].items():
        sizes = data["executables"]
        if name + ".build" in changes:
            changes[name + ".build"]["output_bytes"] = delta(
                sizes[reference]["bytes"], sizes["candidate"]["bytes"])
    if changes:
        tools = report["tools"]
        changes["installed_bytes"] = delta(tools[reference]["installed_bytes"],
                                           tools["candidate"]["installed_bytes"])
        if "package" in tools[reference]:
            changes["package"] = {key: delta(tools[reference]["package"][key],
                                             tools["candidate"]["package"][key])
                                  for key in ("bytes", "unpacked_bytes", "files")}
        key = "candidate_change_percent" if reference == "baseline" else "change_from_checkpoint_percent"
        report[key] = changes


def check_result(out, expected):
    actual = digest(out) if expected == ASSEMBLY else out.decode().strip()
    if actual != str(expected):
        raise ValueError(f"Expected {expected}, got {actual[:120]!r}")


def check_emit(target, tag, artifact):
    expected = EMIT[target][tag]
    if artifact["sha256"] != expected:
        raise ValueError(f"{target} {tag} compiler06.emit expected {expected}, got {artifact['sha256']}")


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

    sample(report["metrics"], metric, tools, opts.builds, build, report.get("cross_target"))
    return paths


def cross_builds(report, opts, tools, work, name, args):
    standalone = {k: v for k, v in tools.items() if k != "baseline"}
    for target, cross in report["cross"].items():
        artifacts = cross["applications"][name] = {}
        paths = builds(cross, opts, standalone, work, name + ".build", [*args, "--target", target],
                       "application-" + target + (".exe" if target == "windows-x64" else ""), artifacts)
        for path in paths.values():
            check_image(path, target)


def check_image(path, target):
    image = path.read_bytes()
    if target == "linux-x64":
        valid = image[:6] == b"\x7fELF\x02\x01" and image[18:20] == b"\x3e\x00"
    elif target == "windows-x64":
        pe = int.from_bytes(image[60:64], "little")
        valid = image[:2] == b"MZ" and image[pe:pe+6] == b"PE\0\0\x64\x86"
    else:
        valid = image[:8] == b"\xcf\xfa\xed\xfe\x0c\x00\x00\x01"
    if not valid:
        raise ValueError(f"{path.name} is not a {target} image")


def function_samples(case, opts, tools, work, flags, small):
    workload = work / "call.json"
    workload.write_text(json.dumps([[small[0]]]), encoding="utf-8")
    # Keep the first full optimizer response for the existing CSV exporter.
    # Only the native implementation is the subject of version comparisons.
    case["function_trials"] = {}
    samples = case["function_samples"] = {tag: [] for tag in tools}
    for r in range(opts.function_trials):
        for position, tag in enumerate(order(tools, r)):
            optimizer, data = invoke([tools[tag], "optimize", *flags, "--workloads", workload,
                                      "--arg", "n=0..7", "--rounds", str(opts.function_rounds), "--json"])
            result = json.loads(data)
            measured = result["workloads"][0]
            native = measured["candidates"][0]
            if (not result["complete"] or result["regressions_observed"]
                    or measured["inputs"] != [small[0]] or measured["requested_rounds"] != opts.function_rounds
                    or native["name"] != "native" or native["samples"] != 1000
                    or len(native["raw_ns"]) != 1000 or min(native["raw_ns"]) <= 0
                    or native["executable_id"] != "sha256:" + case["executables"][tag]["sha256"]):
                raise ValueError(f"{case['entry']} {tag} trial differs from the standalone application")
            case["function_trials"].setdefault(tag, result)
            samples[tag].append(dict(native, round=r+1, position=position, optimizer=optimizer))
            print(f"{case['entry']}.latency {tag} {native['p50_ns']} ns  p99 {native['p99_ns']} ns", flush=True)


def control_calls(report, opts, work, name, flags, small):
    # The independent caller statically linked a Hellfire library and runtime.
    # Reject stale callers even when the stand-alone *C* image is unchanged.
    target = report["target"]
    control = report["control"]
    caller = opts.controls / (name + "-calls" + EXE)
    if describe(caller) != control["units"][name]["calls"]:
        raise ValueError(f"Changed independent caller for {name}")
    expected = control["calls"]["objects"][target]
    obj = work / (name + (".obj" if EXE else ".o"))
    invoke([opts.candidate, "build", "--library", *flags, "-o", obj])
    if describe(obj) != expected[name]:
        raise ValueError(f"Rebuild independent caller with the current {name} library")
    _, raw = invoke([caller, *map(str, small)])
    data = json.loads(raw)
    if (data["frequency"] <= 0 or data["batch"] != 128
            or any(len(data[k]) != 101 or min(data[k]) <= 0 for k in ("control", "candidate"))):
        raise ValueError(f"Invalid direct call timings for {name}")
    report["applications"][name]["control_calls"] = data


def application(report, opts, tools, work, name, source, entry, args, expected,
                std=False, small=None, feed=False):
    case = dict(source=describe(source), entry=entry, args=args, expected=expected,
                std=std, small=small, executables={})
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
            function_samples(case, opts, tools, work, flags, small)
        if opts.control_calls:
            control_calls(report, opts, work, name, flags, small)
    cross_builds(report, opts, tools, work, name, flags)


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
            assembly = dict(bytes=len(out), sha256=digest(out))
            check_emit(report["target"], tag, assembly)
            case["assembly"][tag] = assembly
            return row

        sample(report["metrics"], "compiler06.emit", tools, opts.emits, emit)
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
    cross_builds(report, opts, tools, work, "battery", [source, "--profile", "simulate"])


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
        tools = {"candidate": opts.candidate}
        if opts.checkpoint:
            tools["checkpoint"] = opts.checkpoint
        application(report, opts, tools, work, label, program,
                    "f255", ["42"], 42)
    outputs = report["applications"]
    report["effects"]["identical_executables"] = (
        outputs["declared"]["executables"] == outputs["inferred"]["executables"])
    if not report["effects"]["identical_executables"]:
        raise ValueError("Contracts changed the executable")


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


def checkout(root, dest, tool=None):
    # The checkout launcher installs rebuilt tools in place. Never point it
    # at the caller's working checkout or the standalone benchmark compiler.
    dest.mkdir()
    shutil.copy2(root / "hellfire", dest)
    for name in ("compiler", "engine", "examples", "runtime", "std", "tools"):
        shutil.copytree(root / name, dest / name)
    folder = dest / "build"
    folder.mkdir()
    if tool:
        shutil.copy2(tool, folder / "hellfire")
    else:
        for name in ("hellfirec", "hellfire-engine", "hellfire-asm", "hellfire-plan"):
            shutil.copy2(root / "build" / name, folder)
        cache = "runtime-arm64-macos14"
        shutil.copytree(root / "build" / cache, folder / cache)
    return dest / "hellfire"


def smoke_rebuilt(cli, fixtures, output):
    # Outside sample(): reproducing the seed can succeed even when a stage
    # cannot load its bundled runtime to link an ordinary application.
    invoke([cli, "build", fixtures / "examples/add.hellfire", "--entry", "add", "-o", output])
    _, result = invoke([output, "20", "22"])
    check_result(result, 42)
    return int(result)


def rebuild(report, opts, tools, work):
    roots = {"candidate": opts.source}
    if opts.checkpoint:
        roots["checkpoint"] = opts.checkpoint_source
    standalone = {tag: tools[tag] for tag in roots}
    for scope in (report, *report["cross"].values()):
        target = scope["target"]
        extra = [] if scope is report else ["--target", target]
        ext = ".exe" if target == "windows-x64" else ""
        for metric in (["rebuild", "rebuild.shared"] if opts.checkpoint else ["rebuild"]):
            shared = metric == "rebuild.shared"
            output = scope.setdefault("rebuilds", {})[metric] = {}

            def stage(tag, cli):
                root = roots["checkpoint"] if shared else roots[tag]
                path = work / tag / (metric + ext)
                path.unlink(missing_ok=True)
                row, _ = invoke([cli, "rebuild", "--root", root, *extra, "-o", path])
                check_image(path, target)
                image = describe(path)
                if output.setdefault(tag, image) != image:
                    raise ValueError(f"{target} {tag} {metric} changed bytes between trials")
                return row

            sample(scope["metrics"], metric, standalone, opts.rebuilds, stage, scope.get("cross_target"))
            if extra:
                if opts.checkpoint_manifest and output["checkpoint"]["sha256"] != report["checkpoint"]["sha256"][target]:
                    raise ValueError(f"Cross-built {target} differs from checkpoint")
                continue
            for tag in roots:
                # A new code generator can emit different bytes from the old
                # source. The resulting compiler must reproduce the old seed.
                expected = "checkpoint" if shared else tag
                seed = report["tools"][expected]["sha256"]
                first = work / tag / (metric + ext)
                second = work / tag / (metric + "-next" + ext)
                output[tag]["first_add"] = smoke_rebuilt(first, opts.fixtures, work / tag / (metric + "-add" + ext))
                invoke([first, "rebuild", "--root", roots[expected], "-o", second])
                output[tag]["next_sha256"] = describe(second)["sha256"]
                if output[tag]["next_sha256"] != seed or (not shared and output[tag]["sha256"] != seed):
                    raise ValueError(f"{tag} {metric} failed to reproduce {expected}")
                output[tag]["next_add"] = smoke_rebuilt(second, opts.fixtures, work / tag / (metric + "-next-add" + ext))
                if not shared and tag == "candidate":
                    report.update(stage1=describe(first), stage2=describe(second), candidate_matches_rebuild=True)

    if opts.checkout:
        commands = {tag: checkout(root, work / ("checkout-" + tag), tools[tag]) for tag, root in roots.items()}
        if "baseline" in tools:
            commands["baseline"] = tools["baseline"]

        def launch(tag, command):
            row, _ = invoke([command, "rebuild"])
            tool = report["tools"][tag]
            files = tool["components"] if tag == "baseline" else {"hellfire": tool}
            for name, info in files.items():
                if describe(command.parent / "build" / name)["sha256"] != info["sha256"]:
                    raise ValueError(f"Checkout rebuild changed {tag} {name}")
            return row

        sample(report["metrics"], "checkout.rebuild", commands, opts.rebuilds, launch)
        report["checkout_add"] = {tag: smoke_rebuilt(command, opts.fixtures, work / ("checkout-add-" + tag))
                                  for tag, command in commands.items()}


def measure(report, opts, work):
    tools = {}
    if opts.controls:
        opts.controls = opts.controls.resolve(strict=True)
        report["control"] = json.loads((opts.controls / "reference.json").read_text(encoding="utf-8"))
    if opts.baseline:
        tools["baseline"] = checkout(opts.baseline.resolve(), work / "reference")
    for tag in ("checkpoint", "candidate"):
        source = getattr(opts, tag)
        if not source:
            continue
        # Isolate single-file compilers from sidecar files in the checkout.
        isolated = work / ("native-" + tag) / ("hellfire" + EXE)
        isolated.parent.mkdir()
        shutil.copy2(source, isolated)
        check_image(isolated, report["target"])
        if tag == "checkpoint" and opts.checkpoint_manifest:
            identity = json.loads(opts.checkpoint_manifest.read_text(encoding="utf-8"))
            if not identity["revision"] or describe(isolated)["sha256"] != identity["sha256"][report["target"]]:
                raise ValueError("Checkpoint does not match the supplied manifest")
            report["checkpoint"] = identity
        setattr(opts, tag, isolated)
        tools[tag] = isolated
    f = opts.fixtures
    report["std"] = describe(f / "std/core.hellfire")
    roots = {"checkpoint": opts.checkpoint_source, "candidate": opts.source}
    for tag, cli in tools.items():
        (work / tag).mkdir()
        tool = report["tools"][tag] = distribution(cli, tag == "baseline", opts.package, roots.get(tag))
        if tag != "baseline" and tool["version"].split()[-1] != report["target"]:
            raise ValueError(f"{tag} does not match the host target")
        if roots.get(tag):
            tool["source_sha256"] = source_id(roots[tag])
        library = roots.get(tag) or cli.parent
        if (library / "std/core.hellfire").is_file() and describe(library / "std/core.hellfire") != report["std"]:
            raise ValueError(f"{tag} uses a different standard library")
    # Share scaled inputs and tools/benchmark.sh's small cases with PowerShell.
    cases = Path(__file__).with_suffix(".json")
    report["cases"] = describe(cases)
    workloads = json.loads(cases.read_text(encoding="utf-8"))
    if opts.controls:
        control = report["control"]
        if control["target"] != report["target"]:
            raise ValueError("C control target differs from the host")
        if control["std"] != report["std"] or control["cases"] != report["cases"]:
            raise ValueError("Reference inputs or standard library changed")
        if set(control["units"]) != {case["name"] for case in workloads}:
            raise ValueError("Expected controls for every application")
        if opts.control_calls:
            sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tests"))
            from x64_assembly import resources
            runtime = resources(opts.candidate)[report["target"] + "-x64.o"]
            calls = control["calls"]
            if (calls["caller"] != describe(Path(__file__).with_name("reference_calls.c"))
                    or digest(runtime) != calls["objects"][report["target"]]["runtime"]["sha256"]):
                raise ValueError("Rebuild independent callers with the current runtime and reference_calls.c")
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
        rebuild(report, opts, tools, work)
    if opts.breakdown:
        breakdown(report, opts, tools, work, compiler)
    for tag, root in roots.items():
        if root and source_id(root) != report["tools"][tag]["source_sha256"]:
            raise ValueError(f"{tag} source changed during measurement")
    compare(report)
    compare(report, "checkpoint")


def main():
    global LINUX_METER
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--baseline", type=Path, help="directory with verified build and shell CLI")
    parser.add_argument("--checkpoint", type=Path, help="prior standalone compiler for paired comparisons")
    parser.add_argument("--checkpoint-source", type=Path, help="its checkout, also used for identical-source rebuilds")
    parser.add_argument("--checkpoint-manifest", type=Path, help="trusted JSON with revision and sha256 by target")
    parser.add_argument("--controls", type=Path, help="independent application binaries and reference.json")
    parser.add_argument("--control-calls", action="store_true", help="also verify and run the paired x64 C callers")
    parser.add_argument("--candidate", type=Path, help="single-file native compiler")
    parser.add_argument("--package", type=Path, help="0.6 macOS release zip for distribution totals")
    parser.add_argument("--fixtures", type=Path, help="defaults to --baseline or this source tree")
    parser.add_argument("--source", type=Path, help="0.7 tree to measure effect overhead and self-builds")
    parser.add_argument("--checkout", action="store_true", help="also time ./hellfire rebuild in private checkout copies")
    parser.add_argument("--execution", choices=("physical", "virtualized", "translated", "emulated"),
                        default="unspecified", help="processor execution mode for this host")
    parser.add_argument("--load", choices=("idle", "moderate", "heavy"), default="unspecified",
                        help="label the externally maintained load for this run")
    parser.add_argument("--cross-target", action="append", choices=TARGETS.values(), default=[],
                        help="also measure builds for another target, without executing them")
    parser.add_argument("--breakdown", action="store_true",
                        help="also measure model builds and frozen compiler emit and library commands")
    parser.add_argument("--linux-meter", type=Path,
                        help="Linux launcher built from tools/linux_meter.c to isolate child RSS")
    parser.add_argument("--builds", type=int, default=11)
    parser.add_argument("--emits", type=int, help="compiler06.emit trials with --breakdown (defaults to --builds)")
    parser.add_argument("--runs", type=int, default=41)
    parser.add_argument("--rebuilds", type=int, default=3)
    parser.add_argument("--function-rounds", type=int, choices=(0, 1, 3, 5, 7, 9), default=0,
                        help="also measure in-process function latency and allocations")
    parser.add_argument("--function-trials", type=int, default=1, help="paired optimizer invocations per input")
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
    if opts.checkpoint and not opts.candidate:
        parser.error("--checkpoint needs --candidate")
    if (opts.checkpoint_manifest or opts.checkpoint_source) and not opts.checkpoint:
        parser.error("Provide --checkpoint with its manifest or source")
    if opts.checkpoint and opts.source and not opts.checkpoint_source:
        parser.error("--checkpoint-source is required for paired self-rebuilds")
    if opts.control_calls and not (opts.controls and opts.candidate):
        parser.error("--control-calls requires --controls and --candidate")
    if opts.checkout and (os.name == "nt" or not opts.source):
        parser.error("--checkout requires the POSIX launcher and --source")
    if opts.emits is not None and not opts.breakdown:
        parser.error("--emits requires --breakdown")
    if opts.emits is None:
        opts.emits = opts.builds
    if min(opts.builds, opts.emits, opts.runs, opts.rebuilds, opts.function_trials) < 1:
        parser.error("Trial counts must be positive")
    if opts.function_trials > 1 and not opts.function_rounds:
        parser.error("--function-trials needs --function-rounds")
    if platform.system() not in TARGETS:
        parser.error("Use a supported Hellfire host")
    target = TARGETS[platform.system()]
    if opts.cross_target and (target in opts.cross_target or not opts.candidate):
        parser.error("Cross measurements require a candidate and a different target")
    opts.fixtures = (opts.fixtures or opts.baseline or Path(__file__).parents[1]).resolve()
    if opts.source:
        opts.source = opts.source.resolve()
    if opts.checkpoint_source:
        opts.checkpoint_source = opts.checkpoint_source.resolve()
    os.environ["LC_ALL"] = "C"
    report = dict(os=platform.system(), release=platform.release(), machine=platform.machine(),
                  run_id=uuid.uuid4().hex, execution=opts.execution, load=opts.load, target=target, timer_ns=timer_tick(),
                  plan={k: getattr(opts, k) for k in ("runs", "builds", "emits", "rebuilds", "function_rounds",
                                                    "function_trials", "checkout", "breakdown", "control_calls")},
                  cross={t: dict(target=t, cross_target=t, metrics={}, applications={}) for t in opts.cross_target},
                  harness=describe(Path(__file__)), tools={}, metrics={}, applications={},
                  method="Fresh process per trial. First invocation excluded from nearest-rank "
                         "percentiles. Wall and CPU time include process startup and I/O. CPU "
                         "sums user and system time. Throughput is commands per second of measured wall time. "
                         "Function trial optimizer data covers the entire command, separate from call timing. "
                         "Baseline installed bytes include hellfire, build, runtime "
                         "and std. Package bytes compare the released ZIP with raw standalone images. "
                         "Offline adds the legacy solver template. Development adds local rebuild inputs. "
                         "Both use matched checkouts with uncompressed files and normalized ZIP DEFLATE 9. "
                         "System libraries, Apple developer tools required by 0.6, and benchmark tools excluded.")
    if os.name == "nt":
        report["accounting"] = "Direct process CPU and peak working set. Excludes children of providers.run and optimize."
    else:
        report["accounting"] = "wait4 CPU includes waited children. Peak RSS is the largest process, not a sum."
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
