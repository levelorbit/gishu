#!/usr/bin/env python3
"""Check raw independence benchmark reports from repeated runs on one machine.

Run once per machine, execution mode and load, passing all planned runs. No retries,
outlier trimming or best-of selection. Exit 1 for confirmed regressions or
deterministic growth, 2 for incomplete or invalid evidence. --strict also
rejects unconfirmed increases. The output retains every per-input change.
"""

import argparse
from collections import Counter
from fractions import Fraction
from functools import lru_cache
import json
import math
from pathlib import Path
from statistics import median
import sys

from independence_bench import ASSEMBLY, COMPILER, TARGETS, check_emit, describe, digest, order, summarize


def require(condition, message):
    if not condition:
        raise ValueError(message)


def rank(values, q=50):
    return sorted(values)[math.ceil(len(values) * q / 100) - 1]


def sign_test(up, down):
    # One-sided exact paired sign test. Equal observations carry no sign.
    n = up + down
    if not n:
        return 1.0
    if up <= down:
        return 1 - sign_test(down + 1, up - 1) if up else 1.0
    return sum(math.comb(n, k) for k in range(down + 1)) / (1 << n)


@lru_cache(maxsize=256)
def sign_power(n, family):
    # At the first Holm threshold, how many positive signs are required?
    # Compare exact Binomial(n, 1/2) and Binomial(n, 3/4) upper tails.
    null = alternative = 0
    for misses in range(n + 1):
        ways = math.comb(n, misses)
        null += ways
        if null * 20 * family > 1 << n:
            break
        alternative += ways * 3 ** (n - misses)
    return (n - misses + 1 if misses else None), alternative / (4 ** n)


def classify(row, status, within_tick):
    if status != "INCREASE" or row["holm_p"] > .05:
        return status
    if row.get("unmatched_batches"):
        return "UNMATCHED_BATCH"
    if within_tick:
        return "TIMER_LIMITED"
    if any(min(net) <= 0 for net in row["order_net_up_by_run"]):
        return "ORDER_SENSITIVE"
    return "CONFIRMED" if len(row["change"]) >= 2 else "SIGNAL"


def adjust(tests):
    # Holm step-down correction across all references, inputs, targets and
    # tested metrics in this invocation, including unchanged and faster ones.
    high = 0.0
    for remaining, row in zip(range(len(tests), 0, -1), sorted(tests, key=lambda x: x["p"])):
        high = max(high, min(1.0, remaining * row["p"]))
        row["holm_p"] = high
        if "pairs" in row:
            n = row["pairs"] - row["ties"]
            row["few_signs"] = n < math.ceil(math.log2(remaining / .05))
            row["initial_critical_up"], row["initial_power_75"] = sign_power(n, len(tests))
        row["status"] = classify(row, row["status"], row.get("within_tick"))
        if "paired_median_change" in row:
            row["marginal_status"] = row["status"]
            row["paired_median_status"] = classify(row, direction(row["paired_median_change"]),
                                                    row["paired_median_within_tick"])
            priority = ("CONFIRMED", "SIGNAL", "ORDER_SENSITIVE", "TIMER_LIMITED", "UNMATCHED_BATCH",
                        "INCREASE", "MIXED", "UNCHANGED", "DECREASE")
            row["status"] = min(row["marginal_status"], row["paired_median_status"], key=priority.index)


def direction(change):
    if min(change) > 0:
        return "INCREASE"
    if max(change) > 0:
        return "MIXED"
    return "DECREASE" if min(change) < 0 else "UNCHANGED"


def finding(old, new):
    change = [b - a for a, b in zip(old, new)]
    percent = [round(100 * d / a, 4) if a else None for a, d in zip(old, change)]
    return dict(status=direction(change), before=old, after=new, change=change, percent=percent)


def paired(groups, q, tick):
    # Each tuple is one measured pair (reference, candidate, candidate first).
    # At p95/p99 assess excess high-latency events at or above the label-blind
    # pooled percentile in each run, not the signs of individual latencies.
    old, new, first, last, balances = [], [], [], [], []
    for group in groups:
        a, b, _ = zip(*group)
        net = [0, 0]
        old.append(rank(a, q))
        new.append(rank(b, q))
        threshold = rank(a + b, q) if q > 50 else None
        for x, y, early in group:
            delta = y - x if threshold is None else int(y >= threshold) - int(x >= threshold)
            (first if early else last).append(delta)
            net[0 if early else 1] += (delta > 0) - (delta < 0)
        balances.append(net)
    row = finding(old, new)
    if q == 50:
        # A median of paired differences need not match a difference of medians.
        # Both estimates use the same signs, so count the test once.
        shifts = [median(y - x for x, y, _ in group) for group in groups]
        row.update(paired_median_change=shifts,
                   paired_median_within_tick=bool(tick and any(abs(d) <= tick for d in shifts)))
    for name, changes in (("candidate_first", first), ("candidate_last", last)):
        row[name + "_up"] = sum(d > 0 for d in changes)
        row[name + "_down"] = sum(d < 0 for d in changes)
    changes = first + last
    row.update(p=sign_test(sum(d > 0 for d in changes), sum(d < 0 for d in changes)),
               pairs=len(changes), ties=changes.count(0), order_net_up_by_run=balances,
               tick=tick, within_tick=bool(tick and any(abs(d) <= tick for d in row["change"])))
    return row


def verify_order(rows, count, name, warmup=None):
    require(count > 0 and all(len(series) == count for series in rows.values()), f"Incomplete pairs for {name}")
    start = warmup or {tag: samples[0] for tag, samples in rows.items()}
    require(sorted(s["position"] for s in start.values()) == list(range(len(rows))), f"Invalid first order for {name}")
    names = sorted(rows, key=lambda tag: start[tag]["position"])
    for i in range(count):
        for pos, tag in enumerate(order(names, i)):
            sample = rows[tag][i]
            require(sample["round"] == i + 1 and sample["position"] == pos, f"Invalid paired order for {name}")


def verify_block(trial):
    raw = sorted(trial["raw_ns"])
    batch = trial["batch_size"]
    require(len(raw) == trial["samples"] == 1000 and min(raw) > 0 and batch > 0 and trial["peak_process_bytes"] > 0,
            "Unmatched native function measurement")
    require(trial["total_ns"] == sum(raw) and trial["mean_ns"] == math.ceil(sum(raw) / (1000 * batch))
            and all(trial[f"p{q}_ns"] == math.ceil(raw[10*q - 1] / batch) for q in (50, 95, 99)),
            "Function summary differs from raw timings")
    if "paths_per_second" in trial:
        require(trial["paths_per_second"] == 10**12 * batch // sum(raw)
                and trial["median_paths_per_second"] == 10**9 * batch // raw[499],
                "Function throughput differs from raw timings")


def first_function_trial(app, tag):
    """Match the CSV export's first native result to the paired measurements."""
    trial = app.get("function_trials", {}).get(tag)
    samples = app.get("function_samples", {}).get(tag)
    require(trial and samples, f"Missing first function trial for {tag}")
    workload, = trial["workloads"]
    native = workload["candidates"][0]
    first = samples[0]
    # PowerShell annotates both copies. Python annotates only the paired sample.
    require(native == first or native == {k: v for k, v in first.items()
                                          if k not in ("round", "position", "optimizer")},
            f"Conflicting first native measurements for {tag}")
    return trial, workload


def verify_function(trial, executable, rounds):
    require(trial["executable_id"] == "sha256:" + executable and trial["name"] == "native",
            "Unmatched native function measurement")
    verify_block(trial)
    require(rounds in (1, 3, 5, 7, 9) and (rounds > 1 or not trial.get("rounds")),
            "Unexpected optimizer round count")
    if rounds > 1:
        blocks = trial.get("rounds", [])
        require(len(blocks) == rounds, "Missing optimizer blocks")
        for block in blocks:
            verify_block(block)
        ranked = sorted(range(rounds), key=lambda i: Fraction(blocks[i]["total_ns"], blocks[i]["batch_size"]))
        median = ranked[rounds // 2]
        require(trial["representative_round"] == median and trial["raw_ns"] == blocks[median]["raw_ns"]
                and trial["batch_size"] == blocks[median]["batch_size"]
                and trial["peak_process_bytes"] == rank([b["peak_process_bytes"] for b in blocks]),
                "Optimizer did not preserve the median time and memory measurements")
    require(min(trial[k] for k in (
        "allocations", "requested_bytes", "heap_allocations", "heap_requested_bytes")) >= 0,
        "Invalid per-input memory measurements")
    verify_process(trial["optimizer"], "optimizer")


def verify_process(row, task):
    require(row["wall_ns"] > 0 and row["peak_bytes"] > 0 and min(row["user_ns"], row["system_ns"]) >= 0
            and row["cpu_ns"] == row["user_ns"] + row["system_ns"], f"Invalid time or memory for {task}")


def check_run(report, cases):
    require(report["status"] == "PASS", report.get("error", "Incomplete measurements"))
    plan, apps, tools = report["plan"], report["applications"], report["tools"]
    require("candidate" in tools and ("control" in report or len(tools) > 1), "Missing comparator")
    require(report["target"] == TARGETS[report["os"]], "Host target and operating system disagree")
    require(report["execution"] in ("unspecified", "physical", "virtualized", "translated", "emulated"),
            "Unknown execution mode")
    require(report["load"] in ("unspecified", "idle", "moderate", "heavy"), "Unknown load label")
    require(report["timer_ns"] > 0, "Invalid timer resolution")
    expected = set(tools)
    for name in ("check", "simulate", "docs"):
        require(set(report["metrics"][name]) == expected, f"Missing {name} comparison")
    if "control" in report:
        require(report["control"]["target"] == report["target"], "Unexpected C target")
    if "checkpoint" in report:
        pinned = report["checkpoint"]["sha256"][report["target"]]
        require(tools["checkpoint"]["sha256"] == pinned, "Wrong checkpoint binary")
    if plan["checkout"]:
        require(set(report["metrics"]["checkout.rebuild"]) == expected, "Missing checkout rebuild")
        require(report.get("checkout_add") == {tag: 42 for tag in expected}, "Missing or failed checkout add(20, 22)")
    if "compiler06" in apps:
        require(apps["compiler06"]["source"]["sha256"] == COMPILER and apps["compiler06"]["expected"] == ASSEMBLY,
                "Changed frozen compiler benchmark")
        for task in ("compiler06.build", "compiler06.run"):
            require(set(report["metrics"][task]) == expected, f"Missing {task}")
    if plan["breakdown"]:
        for task in ("battery.build", "battery.run"):
            require(set(report["metrics"][task]) == expected, f"Missing {task}")
    if plan["breakdown"] and "compiler06" in apps:
        for task in ("compiler06.emit", "compiler06.library"):
            require(set(report["metrics"][task]) == expected, f"Missing {task}")
        assembly = apps["compiler06"]["assembly"]
        require(set(assembly) == expected, "Missing compiler06.emit outputs")
        for tag, artifact in assembly.items():
            check_emit(report["target"], tag, artifact)
    if "rebuilds" in report:
        require("rebuild" in report["rebuilds"] and
                ("checkpoint" not in tools or "rebuild.shared" in report["rebuilds"]), "Missing rebuild task")
        for name, outputs in report["rebuilds"].items():
            require(set(outputs) == set(report["metrics"][name]) == expected - {"baseline"}, "Missing compiler")
            for tag, app in outputs.items():
                seed = tools["checkpoint" if name == "rebuild.shared" else tag]["sha256"]
                different_source = name == "rebuild.shared" and tag == "candidate"
                require(app["next_sha256"] == seed and (different_source or app["sha256"] == seed),
                        f"Unexplained compiler difference in {tag} {name}")
                require(app.get("first_add") == app.get("next_add") == 42,
                        f"Missing or failed add(20, 22) in {tag} {name}")
    for case in cases:
        name = case["name"]
        app = apps[name]
        require(all(app[k] == case[k] for k in ("args", "entry", "expected", "small", "std")),
                f"Input changed for {name}")
        tags = set(tools) | ({"control"} if "control" in report else set())
        require(set(app["executables"]) == tags and set(report["metrics"][name + ".build"]) == set(tools)
                and set(report["metrics"][name + ".run"]) == tags, f"Missing measurement for {name}")
        if "control" in report:
            unit = report["control"]["units"][name]
            require(unit["image"] == app["executables"]["control"] and unit["source"] == app["source"],
                    f"Mismatched C control for {name}")
        if case["small"] and plan["function_rounds"]:
            rows = app["function_samples"]
            require(set(rows) == set(tools), f"Missing function for {name}")
            verify_order(rows, plan["function_trials"], name)
            for tag, trials in rows.items():
                for trial in trials:
                    verify_function(trial, app["executables"][tag]["sha256"], plan["function_rounds"])
                result, workload = first_function_trial(app, tag)
                require(result["function"] == case["entry"] and workload["inputs"] == [case["small"][0]]
                        and workload["requested_rounds"] == plan["function_rounds"]
                        and all(x["complete"] and not x["regressions_observed"] for x in (result, workload)),
                        f"Wrong optimizer request or outcome for {name} {tag}")
        if case["small"] and plan["control_calls"]:
            direct = app["control_calls"]
            require(direct["frequency"] > 0 and direct["batch"] == 128 and all(
                len(direct[k]) == 101 and min(direct[k]) > 0 for k in ("candidate", "control")),
                f"Invalid C caller samples for {name}")
    for target, scope in report["cross"].items():
        require(scope["target"] == target != report["target"], "Cross run labeled as a host test")
        for case in cases:
            name = case["name"]
            require(set(scope["applications"][name]) == set(scope["metrics"][name + ".build"])
                    == expected - {"baseline"}, "Missing cross build")
        require(not any(k.endswith(".run") for k in scope["metrics"]), "Unexpected cross execution")
        if "rebuilds" in report:
            require(set(scope["rebuilds"]) == set(report["rebuilds"]), "Missing cross rebuilds")
            for name, outputs in scope["rebuilds"].items():
                require(set(outputs) == set(scope["metrics"][name]) == expected - {"baseline"}, "Missing cross compiler")
                if "checkpoint" in report:
                    require(outputs["checkpoint"]["sha256"] == report["checkpoint"]["sha256"][target],
                            f"Unexplained checkpoint difference for {target}")
    for scope in [report, *report["cross"].values()]:
        for name, rows in scope["metrics"].items():
            count = plan["rebuilds"] if "rebuild" in name else plan[
                "runs" if name.endswith(".run") or name in ("check", "simulate", "docs") else "builds"]
            if name == "compiler06.emit":
                count = plan["emits"]
            verify_order({k: r["samples"] for k, r in rows.items()}, count, name,
                         {k: r["first"] for k, r in rows.items()})
            for series in rows.values():
                require(series["first"]["round"] == 0, f"Missing warmup record for {name}")
                verify_process(series["first"], name)
                samples = series["samples"]
                for sample in samples:
                    verify_process(sample, name)
                for key, value in summarize(samples).items():
                    same = abs(series[key] - value) <= 1e-6 if key == "throughput_per_s" else series[key] == value
                    require(same, f"Raw data disagrees with {name} {key}")


def identity(r):
    # A repeated observation must use the same inputs, outputs, tools,
    # environment, sample plan and code. Execution mode is operator supplied.
    keys = ("os", "release", "machine", "execution", "load", "accounting", "target", "timer_ns", "tools",
            "harness", "cases", "plan", "std", "control", "checkpoint", "meter", "rebuilds", "effects", "providers",
            "skipped")
    info = {key: r.get(key) for key in keys}
    info["apps"] = {name: {k: a.get(k) for k in ("source", "executables", "objects", "assembly")}
                    for name, a in r["applications"].items()}
    info["call_clocks"] = {name: a["control_calls"]["frequency"] for name, a in r["applications"].items()
                           if "control_calls" in a}
    info["cross"] = {t: (s["applications"], s.get("rebuilds")) for t, s in r["cross"].items()}
    info["measured"] = {name: sorted(rows) for name, rows in r["metrics"].items()}
    return info


def comparisons(reports, clock_floor_ns=0):
    base = reports[0]
    rows = []
    tick = max(base["timer_ns"], clock_floor_ns)
    # Windows process CPU accounting can be much coarser than its nominal
    # 100 ns units. Preserve the observed granularity across all processes.
    cpu_tick = math.gcd(*(sample["cpu_ns"] for report in reports for tags in report["metrics"].values()
                          for data in tags.values() for sample in data["samples"]))
    for ref in ("baseline", "checkpoint", "control"):
        if ref not in base["tools"] and not (ref == "control" and "control" in base):
            continue

        def add(task, metric, row, target=base["target"]):
            scope = "host" if target == base["target"] else "cross"
            if metric.startswith("wall_ns_") or metric.endswith("_ns"):
                before, after = row["before"], row["after"]
                row["throughput_per_s"] = dict(before=[round(1e9 / t, 6) for t in before],
                    after=[round(1e9 / t, 6) for t in after],
                    percent=[round(100 * (a / b - 1), 4) for a, b in zip(before, after)])
            rows.append(dict(reference=ref, scope=scope, target=target, task=task, metric=metric, **row))

        def size(task, metric, objects, target=base["target"]):
            if ref in objects:
                a, b = [objects[k][metric] for k in (ref, "candidate")]
                item = finding([a], [b])
                if task == "download":
                    item["formats"] = [objects[k].get("format") for k in (ref, "candidate")]
                if b > a:
                    item["status"] = "SIZE_GROWTH"
                add(task, metric, item, target)

        if ref != "control":
            size("compiler", "compiler_bytes", base["tools"])
            size("installed", "installed_bytes", base["tools"])
            for part in ("package", "offline", "development"):
                packages = {tag: item[part] for tag, item in base["tools"].items() if part in item}
                if ref in packages and "candidate" in packages:
                    for key in ("unpacked_bytes", "bytes", "zip_bytes"):
                        if key in packages[ref]:
                            size("download" if part == "package" else part, key, packages)

        for target in [base["target"], *base["cross"]]:
            scopes = [r if target == r["target"] else r["cross"][target] for r in reports]
            scope = scopes[0]
            for name, tags in scope["metrics"].items():
                if ref not in tags or "candidate" not in tags:
                    continue
                for field in ("wall_ns", "cpu_ns", "peak_bytes"):
                    groups = [pairs(r["metrics"][name], ref, field) for r in scopes]
                    for q in ((50, 95, 99) if field != "peak_bytes" else (50,)):
                        if len(groups[0]) >= 100 // (100 - q) or q == 50:
                            unit = {"wall_ns": tick, "cpu_ns": cpu_tick, "peak_bytes": 0}[field]
                            add(name, field + "_p" + str(q), paired(groups, q, unit), target)
                    if field == "wall_ns":
                        means = [[sum(p[i] for p in g) / len(g) for g in groups] for i in range(2)]
                        add(name, "wall_ns_mean", finding(*means), target)
                    if field == "peak_bytes":
                        maxima = [[max(pair[i] for pair in g) for g in groups] for i in range(2)]
                        add(name, "peak_bytes_max", finding(*maxima), target)
            if scope is not base:
                for name, images in scope["applications"].items():
                    size(name, "bytes", images, target)
                for name, images in scope.get("rebuilds", {}).items():
                    size(name, "bytes", images, target)

        for name, app in base["applications"].items():
            size(name, "bytes", app["executables"])
            if "objects" in app:
                size(name + ".library", "bytes", app["objects"])
            if ref in app.get("function_samples", {}):
                trials = [r["applications"][name]["function_samples"] for r in reports]
                widths = [(x["batch_size"], y["batch_size"]) for run in trials
                          for x, y in zip(run[ref], run["candidate"])]
                batch = min(min(pair) for pair in widths)
                for key in ("mean_ns", "p50_ns", "p95_ns", "p99_ns", "peak_process_bytes",
                            "allocations", "requested_bytes", "heap_allocations", "heap_requested_bytes"):
                    groups = [pairs(samples, ref, key, True) for samples in trials]
                    item = paired(groups, 50, max(1, tick / batch) if key.endswith("_ns") else 0)
                    if key.endswith("_ns"):
                        item["batch_sizes"] = sorted({size for pair in widths for size in pair})
                        item["unmatched_batches"] = sum(x != y for x, y in widths)
                    if key != "peak_process_bytes" and not key.endswith("_ns"):
                        if all(len({pair[i] for group in groups for pair in group}) == 1 for i in range(2)):
                            item.pop("p")
                            if item["status"] == "INCREASE":
                                item["status"] = "ALLOCATION_GROWTH"
                    add(name + ".function", key, item)
            if ref == "control" and "control_calls" in app:
                groups = []
                for r in reports:
                    direct = r["applications"][name]["control_calls"]
                    unit = 1e9 / direct["frequency"] / direct["batch"]
                    groups.append([(a * unit, b * unit, i % 2 == 1)
                                   for i, (a, b) in enumerate(zip(direct["control"], direct["candidate"]))])
                for q in (50, 95, 99):
                    add(name + ".direct", f"p{q}_ns", paired(groups, q, max(tick / direct["batch"], unit)))
                means = [[sum(p[i] for p in g) / len(g) for g in groups] for i in range(2)]
                add(name + ".direct", "mean_ns", finding(*means))
    adjust([r for r in rows if "p" in r])
    return rows


def pairs(rows, ref, metric, function=False):
    a, b = rows[ref], rows["candidate"]
    if not function:
        a, b = a["samples"], b["samples"]

    def value(sample):
        # Hellfire rounds latency up to whole ns for display. Derive timing and
        # rates from the measured totals before rounding, as the worker does.
        if function and metric == "mean_ns":
            return sample["total_ns"] / (sample["samples"] * sample["batch_size"])
        if function and metric in ("p50_ns", "p95_ns", "p99_ns") and sample["batch_size"] > 1:
            return rank(sample["raw_ns"], int(metric[1:3])) / sample["batch_size"]
        return sample[metric]

    return [(value(x), value(y), y["position"] < x["position"]) for x, y in zip(a, b)]


def area(metric):
    if metric.startswith("peak_"):
        return "memory"
    if metric.endswith(("allocations", "requested_bytes")):
        return "allocations"
    return "size" if metric.endswith("bytes") else "time"


def comparison_series(key, series):
    # A fresh third arm does not replicate a copied pair.
    if "candidate" in series and len(series) > 2:
        for ref in series:
            if ref != "candidate":
                yield (*key, ref), (series[ref], series["candidate"])
    else:
        yield key, series


def timed_series(report):
    # A new run ID, a changed warmup or fresh host measurements cannot
    # establish replication of reused function, caller or cross-build data.
    for target, scope in [(report["target"], report), *report["cross"].items()]:
        for name, rows in scope["metrics"].items():
            raw = {tag: [(s["wall_ns"], s["user_ns"], s["system_ns"], s["peak_bytes"])
                         for s in series["samples"]] for tag, series in rows.items()}
            yield from comparison_series((target, name), raw)
    for name, app in report["applications"].items():
        if "function_samples" in app:
            # Every optimizer invocation is a replicate. Its individual calls are not.
            rows = app["function_samples"]
            for i in range(len(rows["candidate"])):
                yield from comparison_series((name, "function"), {tag: s[i]["raw_ns"] for tag, s in rows.items()})
        if "control_calls" in app:
            yield (name, "direct"), [app["control_calls"][tag] for tag in ("control", "candidate")]


def review(reports, strict=False, clock_floor_ns=0):
    manifest = Path(__file__).with_name("independence_bench.json")
    cases = json.loads(manifest.read_text(encoding="utf-8"))
    base = reports[0]
    require(len({r["run_id"] for r in reports}) == len(reports), "Duplicate run")
    seen = set()
    for run in reports:
        require(run["cases"] == describe(manifest), "Workload manifest differs")
        check_run(run, cases)
        require(identity(run) == identity(base), "Host, build, inputs, output bytes or plan changed across runs")
        for key, raw in timed_series(run):
            batch = key, digest(json.dumps(raw, sort_keys=True).encode())
            require(batch not in seen, f"Duplicate measurements for {' '.join(key)}")
            seen.add(batch)
    require(clock_floor_ns >= 0, "Negative clock floor")
    rows = comparisons(reports, clock_floor_ns)
    tests = sum("p" in row for row in rows)
    minimum = math.ceil(math.log2(tests / .05))
    gaps = list(base.get("skipped", []))
    if "compiler06" not in base["applications"] and not any("compiler06" in s for s in gaps):
        gaps.append("Missing frozen compiler06 build and run")
    if len(reports) < 2:
        gaps.append("Need a second independent run for replication")
    if base["execution"] == "unspecified":
        gaps.append("Execution mode unspecified")
    if base["load"] == "unspecified":
        gaps.append("Load unspecified")
    if base["os"] == "Linux" and "meter" not in base:
        gaps.append("Linux RSS needs --linux-meter")
    if "checkpoint" in base["tools"] and "checkpoint" not in base:
        gaps.append("Checkpoint not pinned by a supplied manifest")
    if "rebuilds" not in base:
        gaps.append("Missing self-rebuilds")
    if "baseline" in base["tools"] and "package" not in base["tools"]["baseline"]:
        gaps.append("Missing 0.6 package")
    plan = base["plan"]
    if plan["runs"] < 100 or min(plan["builds"], plan["rebuilds"]) < 2:
        gaps.append("Need repeated builds and at least 100 launches for p99")
    if not plan["function_rounds"] or plan["function_trials"] < 2:
        gaps.append("Missing paired function replicates")
    if len(reports) * min(plan["function_trials"], plan["rebuilds"], plan["builds"]) < minimum:
        gaps.append(f"Need at least {minimum} total pairs per primary task for the initial Holm threshold")
    for row in rows:
        if row["metric"] == "mean_ns" and row.get("unmatched_batches"):
            gaps.append(f"Different calibrated batch sizes for {row['reference']} and candidate on {row['task']}")
    limitations = []
    if base["os"] == "Linux" and plan["function_rounds"]:
        limitations.append("Optimizer child peak_process_bytes may include the compiler footprint before exec. "
                           "Use the metered .run rows for standalone process RSS.")
    tails = [row for row in rows if row["metric"].endswith(("_p95", "_p99")) or
             row["task"].endswith(".direct") and row["metric"] in ("p95_ns", "p99_ns")]
    sparse = sum(row["initial_critical_up"] is None for row in tails)
    if sparse:
        limitations.append(f"{sparse} of {len(tails)} process/direct tails have too few discordant pairs for the initial Holm threshold")
    if plan["breakdown"] and "compiler06" in base["applications"] and plan["emits"] * len(reports) < minimum:
        limitations.append(f"compiler06.emit has {plan['emits']} pairs per run, below the initial Holm threshold in total")
    if "control" in base and not plan["control_calls"]:
        gaps.append("Independent caller measurements missing")
    failed = {"CONFIRMED", "SIZE_GROWTH", "ALLOCATION_GROWTH"}
    if strict:
        failed.update(("INCREASE", "MIXED", "SIGNAL", "ORDER_SENSITIVE", "TIMER_LIMITED"))
    def outcome(counts):
        return "FAIL" if failed.intersection(counts) else "INCOMPLETE" if gaps else "PASS"

    counts = Counter(r["status"] for r in rows)
    groups = {}
    for row in rows:
        key = (row["reference"], row["scope"], row["target"], area(row["metric"]))
        groups.setdefault(key, Counter())[row["status"]] += 1
    summary = [dict(reference=ref, scope=scope, target=target, area=kind, status=outcome(group), counts=group)
               for (ref, scope, target, kind), group in groups.items()]
    status = outcome(counts)
    return dict(status=status, gaps=gaps, limitations=limitations, strict=strict,
                reported_timer_ns=base["timer_ns"], clock_floor_ns=clock_floor_ns,
                execution=base["execution"], load=base["load"], accounting=base["accounting"],
                target=base["target"], plan=plan,
                checkpoint=base.get("checkpoint"), compiler_hashes={k: v["sha256"] for k, v in base["tools"].items()},
                method="One-sided paired sign tests assume independent, exchangeable signs. "
                       "Holm 5% family-wise for this host and operator-labeled load only. "
                       "Confirmation requires increases beyond a clock tick and net positive signs in both "
                       "orders for each run (order_net_up_by_run lists candidate-first, then candidate-last). "
                       "For median comparisons, change and within_tick describe differences between arm medians. "
                       "paired_median_change is the median candidate minus reference difference within each run. "
                       "Both use one sign test. Status retains the stronger of marginal_status and paired_median_status. "
                       "Process/direct p95 and p99 test excess events at or above each run's pooled quantile. "
                       "Function comparisons use independent optimizer invocations. Quantiles describe elapsed "
                       "time per batch divided by batch size before rounding. Different paired widths prevent confirmation. "
                       "Few signs means too few non-ties to reach that Holm step even if all were increases. "
                       "initial_critical_up counts signs needed at the first Holm step. initial_power_75 gives "
                       "conditional rejection probability there if 75% of non-ties favor the reference, "
                       "before the order, clock and replication checks. "
                       "Absence of confirmation does not establish equivalence. "
                       "Process/direct means and RSS maxima are descriptive. Rates are reciprocal latencies. "
                       "Mean time gives aggregate rate per run for processes and direct calls. Function mean_ns "
                       "uses the median of optimizer block means. Sizes and stable allocation counts are exact.",
                tests=tests, minimum_pairs=minimum, counts=counts, groups=summary, findings=rows)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("reports", type=Path, nargs="+")
    parser.add_argument("--strict", action="store_true", help="reject any observed increase")
    parser.add_argument("--clock-floor-ns", type=int, default=0,
                        help="raise the clock tick used for confirmation to a separately measured floor in ns")
    parser.add_argument("--output", type=Path, required=True, help="new JSON report path")
    args = parser.parse_args()
    with args.output.open("x", encoding="utf-8") as out:
        try:
            result = review([json.loads(p.read_text(encoding="utf-8-sig")) for p in args.reports],
                            args.strict, args.clock_floor_ns)
        except (ValueError, KeyError, TypeError, IndexError, OSError) as exc:
            result = dict(status="INVALID", error=str(exc))
        result["reports"] = [describe(p) for p in args.reports if p.is_file()]
        json.dump(result, out, indent=2, allow_nan=False)
        out.write("\n")
    print(result["status"], result.get("counts", result.get("error")),
          *result.get("gaps", []), *result.get("limitations", []))
    return {"PASS": 0, "FAIL": 1}.get(result["status"], 2)


if __name__ == "__main__":
    sys.exit(main())
