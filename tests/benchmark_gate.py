"""Run with python3 -B tests/benchmark_gate.py. All measurements here are synthetic."""

import contextlib
import io
import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

TOOLS = Path(__file__).resolve().parents[1] / "tools"
sys.path.insert(0, str(TOOLS))
import independence_bench as bench
import independence_gate as gate


def sample(wall=10000):
    return dict(wall_ns=wall, user_ns=700, system_ns=300, cpu_ns=1000, peak_bytes=4096)


def fixture(number):
    cases = TOOLS / "independence_bench.json"
    tools = {name: dict(sha256=name, bytes=10, compiler_bytes=10, installed_bytes=10,
                        package=dict(bytes=10, unpacked_bytes=10, files=1))
             for name in ("checkpoint", "candidate")}
    plan = dict(function_rounds=1, function_trials=9, builds=9, emits=2, rebuilds=9, runs=100,
                control_calls=False, checkout=False, breakdown=False)
    report = dict(status="PASS", run_id=str(number), os="Darwin", target="macos-arm64",
                  execution="physical", load="idle", accounting="synthetic", timer_ns=42, tools=tools, cases=bench.describe(cases),
                  metrics={}, applications={}, plan=plan, cross={}, rebuilds={},
                  checkpoint=dict(revision="test", sha256={"macos-arm64": "checkpoint"}))

    def timed(name, count):
        with contextlib.redirect_stdout(io.StringIO()):
            bench.sample(report["metrics"], name, tools, count,
                         lambda *_: sample(10000 + number))

    for name in ("check", "simulate", "docs"):
        timed(name, plan["runs"])
    frozen = dict(name="compiler06", small=None, source=dict(sha256=bench.COMPILER), expected=bench.ASSEMBLY)
    for case in [*json.loads(cases.read_text()), frozen]:
        name = case["name"]
        timed(name + ".build", plan["builds"])
        timed(name + ".run", plan["runs"])
        app = report["applications"][name] = dict(case, executables=tools)
        if case["small"]:
            samples = app["function_samples"] = {}
            for pos, tag in enumerate(tools):
                samples[tag] = [dict(round=i+1, position=(i+pos) % 2, name="native", batch_size=2,
                                     raw_ns=[2000+10*number+i, 2000-10*number-i] + [2000] * 998, samples=1000,
                                     total_ns=2000000, optimizer=sample(),
                                     mean_ns=1000, p50_ns=1000, p95_ns=1000, p99_ns=1000,
                                     peak_process_bytes=4096, allocations=1, requested_bytes=8,
                                     heap_allocations=1, heap_requested_bytes=8, executable_id="sha256:" + tag)
                                for i in range(plan["function_trials"])]
            app["function_trials"] = {
                tag: dict(function=case["entry"], complete=True, regressions_observed=0,
                          workloads=[dict(candidates=[series[0]], inputs=[case["small"][0]], requested_rounds=1,
                                          complete=True, regressions_observed=0)])
                for tag, series in samples.items()}
    for name in ("rebuild", "rebuild.shared"):
        timed(name, plan["rebuilds"])
        images = report["rebuilds"][name] = {}
        for tag in tools:
            images[tag] = dict(bytes=10, sha256=tag, first_add=42, next_add=42,
                               next_sha256=tag if name == "rebuild" else "checkpoint")
    return report


class PairTests(unittest.TestCase):
    def test_positions(self):
        self.assertEqual(["".join(bench.order("ab", i)) for i in range(4)], ["ab", "ba", "ab", "ba"])
        self.assertEqual(len({"".join(bench.order("abc", i)) for i in range(6)}), 6)

    def test_exact_signs_and_holm(self):
        self.assertEqual(gate.sign_test(0, 0), 1)
        self.assertEqual(gate.sign_test(1, 3), 15/16)
        self.assertEqual(gate.sign_test(5, 0), 1/32)
        rows = [dict(p=n, status="UNCHANGED") for n in (0.03, 0.001, 0.04)]
        gate.adjust(rows)
        self.assertEqual([r["holm_p"] for r in rows], [.06, .003, .06])

    def test_sign_power_and_sparse_tails(self):
        self.assertEqual(gate.sign_power(4, 1), (None, 0))
        self.assertEqual(gate.sign_power(5, 1), (5, .75**5))
        self.assertEqual(gate.sign_power(6, 500), (None, 0))
        self.assertEqual(gate.sign_power(10, 1), (9, .75**10 + 10 * .75**9 * .25))
        pairs = [(2*i, 2*i+1, i % 2 == 0) for i in range(101)]
        row = gate.paired([pairs, pairs], 99, 0)
        gate.adjust([row])
        self.assertTrue(row["few_signs"])
        self.assertEqual(row["initial_power_75"], 0)

    def test_median_block_and_memory_not_best_of(self):
        def block(ns, batch, peak):
            return dict(raw_ns=[ns*batch] * 1000, total_ns=ns*batch*1000, samples=1000, batch_size=batch,
                        mean_ns=ns, p50_ns=ns, p95_ns=ns, p99_ns=ns, peak_process_bytes=peak)

        blocks = [block(20, 7, 40), block(40, 4, 80), block(30, 1, 120)]
        trial = dict(blocks[2], rounds=blocks, representative_round=2, executable_id="sha256:test",
                     name="native", peak_process_bytes=80, allocations=0, requested_bytes=0,
                     heap_allocations=0, heap_requested_bytes=0, optimizer=sample())
        gate.verify_function(trial, "test", 3)
        with self.assertRaisesRegex(ValueError, "median"):
            gate.verify_function(dict(trial, representative_round=0), "test", 3)
        with self.assertRaisesRegex(ValueError, "median"):
            gate.verify_function(dict(trial, peak_process_bytes=40), "test", 3)
        with self.assertRaisesRegex(ValueError, "Missing optimizer blocks"):
            gate.verify_function(dict(trial, rounds=[]), "test", 3)

    def test_replication_clock_and_order(self):
        def classify(groups, tick=0):
            item = gate.paired(groups, 50, tick)
            gate.adjust([item])
            return item["status"]

        slow = [(100, 120, i % 2 == 0) for i in range(21)]
        reversed_shift = [(y, x, f) for x, y, f in slow]
        one_position = [(x, y if f else x, f) for x, y, f in slow]
        self.assertEqual(classify([slow]), "SIGNAL")
        self.assertEqual(classify([slow, slow]), "CONFIRMED")
        self.assertEqual(classify([slow, slow], 42), "TIMER_LIMITED")
        self.assertEqual(classify([slow, reversed_shift]), "MIXED")
        self.assertEqual(classify([one_position, one_position]), "ORDER_SENSITIVE")
        split = [(100, 120, True), (200, 200, False)] * 30
        self.assertEqual(classify([split, [(x, y, not f) for x, y, f in split]]), "ORDER_SENSITIVE")
        tail = gate.paired([slow, slow], 99, 0)
        self.assertEqual(tail["p"], 2**-42)
        sparse = gate.paired([[(i, i + 1, i % 2 == 0) for i in range(101)]] * 2, 99, 0)
        gate.adjust([sparse])
        self.assertTrue(sparse["few_signs"])
        self.assertEqual(sparse["status"], "INCREASE")

    def test_normalized_payload(self):
        with tempfile.TemporaryDirectory() as temp:
            path = Path(temp)
            a, b = path / "seed", path / "compiler.hellfire"
            a.write_bytes(b"native")
            b.write_bytes(b"source")
            info = bench.payload({"hellfire": a, "compiler/test.hellfire": b})
            self.assertEqual(info["unpacked_bytes"], 12)
            self.assertEqual(info["files"], 2)
            a.touch()
            self.assertEqual(info, bench.payload({"compiler/test.hellfire": b, "hellfire": a}))
            b.write_bytes(b"edited")
            self.assertNotEqual(info, bench.payload({"hellfire": a, "compiler/test.hellfire": b}))

    def test_driver_listing_is_pinned_by_target_and_role(self):
        bench.check_emit("macos-arm64", "baseline", dict(sha256=bench.ASSEMBLY))
        bench.check_emit("macos-arm64", "checkpoint", dict(sha256=bench.ASSEMBLY))
        with self.assertRaisesRegex(ValueError, "compiler06.emit"):
            bench.check_emit("macos-arm64", "candidate", dict(sha256=bench.ASSEMBLY))
        for target in bench.TARGETS.values():
            for tag in ("checkpoint", "candidate"):
                sha = bench.EMIT[target][tag]
                bench.check_emit(target, tag, dict(sha256=sha))
                if target == "windows-x64":
                    self.assertIn(f"{tag} = '{sha}'", (TOOLS / "independence_bench.ps1").read_text())
                with self.assertRaisesRegex(ValueError, "compiler06.emit"):
                    bench.check_emit(target, tag, dict(sha256="changed"))

    def test_stale_independent_caller(self):
        with tempfile.TemporaryDirectory() as temp:
            path = Path(temp)
            caller = path / ("orders-calls" + bench.EXE)
            caller.write_bytes(b"stale")
            report = dict(target="linux-x64", control={"units": {"orders": {"calls": {}}}})
            with patch.object(bench, "invoke") as invoke:
                with self.assertRaisesRegex(ValueError, "Changed independent caller"):
                    bench.control_calls(report, type("Options", (), {"controls": path}), path, "orders", [], [])
                invoke.assert_not_called()


class ReportTests(unittest.TestCase):
    def setUp(self):
        self.a, self.b = fixture(1), fixture(2)

    def test_same_speed_and_smoke(self):
        self.assertEqual(gate.review([self.a, self.b])["status"], "PASS")
        self.assertEqual(gate.review([self.a])["status"], "INCOMPLETE")
        for report in (self.a, self.b):
            report["plan"]["function_trials"] = 2
            for app in report["applications"].values():
                for values in app.get("function_samples", {}).values():
                    del values[2:]
        self.assertEqual(gate.review([self.a, self.b])["status"], "INCOMPLETE")

    def test_paired_increase_when_arm_medians_decrease(self):
        for report in (self.a, self.b):
            rows = report["metrics"]["add.run"]
            for tag, series in rows.items():
                for i, observation in enumerate(series["samples"]):
                    # 99 of 100 pairs rise by 400 ns. One large decrease
                    # moves every unpaired percentile down by 100 ns.
                    offset = i*500 if tag == "checkpoint" else (i+1)%100*500 - 100
                    observation["wall_ns"] += offset
                series.update(bench.summarize(series["samples"]))
        result = gate.review([self.a, self.b])
        self.assertEqual(result["status"], "FAIL")
        row = next(r for r in result["findings"] if r["task"] == "add.run" and r["metric"] == "wall_ns_p50")
        self.assertEqual((row["change"], row["marginal_status"]), ([-100, -100], "DECREASE"))
        self.assertEqual((row["paired_median_change"], row["paired_median_status"]), ([400, 400], "CONFIRMED"))
        self.assertEqual(row["status"], "CONFIRMED")
        self.assertNotIn("paired_median_change", next(r for r in result["findings"] if r["metric"] == "wall_ns_p95"))

    def test_missing_frozen_worker_is_a_gap(self):
        for report in (self.a, self.b):
            del report["applications"]["compiler06"]
            for op in ("build", "run"):
                del report["metrics"]["compiler06." + op]
        result = gate.review([self.a, self.b])
        self.assertEqual(result["status"], "INCOMPLETE")
        self.assertIn("compiler06", " ".join(result["gaps"]))
        for report in (self.a, self.b):
            report["plan"]["breakdown"] = True
            report["skipped"] = ["compiler06 requires 1358cd2 compiler sources"]
            for op in ("build", "run"):
                report["metrics"]["battery." + op] = report["metrics"]["add." + op]
        result = gate.review([self.a, self.b])
        self.assertEqual(result["status"], "INCOMPLETE")
        self.assertEqual(result["gaps"], self.a["skipped"])

    def test_incomplete_coverage_keeps_known_failures(self):
        self.a["tools"]["candidate"]["package"]["bytes"] += 1
        result = gate.review([self.a])
        self.assertEqual(result["status"], "FAIL")
        self.assertTrue(result["gaps"])
        self.assertEqual(next(r["status"] for r in result["groups"] if r["area"] == "size"), "FAIL")

    def test_growth_cannot_hide_behind_faster_apps(self):
        for report in (self.a, self.b):
            for name in report["applications"]:
                row = report["metrics"][name + ".run"]["candidate"]
                for sample in row["samples"]:
                    sample.update(wall_ns=9000, peak_bytes=8192 if name == "events" else 2048)
                row.update(bench.summarize(row["samples"]))
        result = gate.review([self.a, self.b])
        self.assertEqual(result["status"], "FAIL")
        failed = [r for r in result["findings"] if r["status"] == "CONFIRMED"]
        self.assertEqual([(r["task"], r["metric"]) for r in failed], [("events.run", "peak_bytes_p50")])

    def test_size_and_allocation_growth_are_exact(self):
        for report in (self.a, self.b):
            report["tools"]["candidate"]["package"]["bytes"] += 1
            for sample in report["applications"]["labels"]["function_samples"]["candidate"]:
                sample["allocations"] += 1
        result = gate.review([self.a, self.b])
        self.assertEqual(result["status"], "FAIL")
        self.assertEqual(result["counts"]["SIZE_GROWTH"], 1)
        self.assertEqual(result["counts"]["ALLOCATION_GROWTH"], 1)
        statuses = {row["area"]: row["status"] for row in result["groups"]}
        self.assertEqual(statuses, dict(size="FAIL", allocations="FAIL", time="PASS", memory="PASS"))

    def test_unconfirmed_growth_is_visible(self):
        for report in (self.a, self.b):
            row = report["metrics"]["add.run"]["candidate"]
            for sample in row["samples"]:
                sample["wall_ns"] += 1
            row.update(bench.summarize(row["samples"]))
        result = gate.review([self.a, self.b])
        self.assertEqual(result["status"], "PASS")
        self.assertGreater(result["counts"]["TIMER_LIMITED"], 0)
        self.assertEqual(gate.review([self.a, self.b], strict=True)["status"], "FAIL")

    def test_control_and_version_findings_stay_separate(self):
        for report in (self.a, self.b):
            units = {}
            report["control"] = dict(target=report["target"], units=units)
            report["plan"]["control_calls"] = True
            for name, app in report["applications"].items():
                if name == "compiler06":
                    continue
                image = dict(bytes=9, sha256="C")
                units[name] = dict(image=image, source=app["source"])
                app["executables"] = dict(report["tools"], control=image)
                with contextlib.redirect_stdout(io.StringIO()):
                    bench.sample(report["metrics"], name + ".run", app["executables"], 100,
                                 lambda tag, _: sample((9000 if tag == "control" else 10000) + int(report["run_id"])))
                if app["small"]:
                    app["control_calls"] = dict(frequency=1000000000, batch=128,
                                                control=[1280+int(report["run_id"])] + [1280] * 100,
                                                candidate=[2560] * 101)
        result = gate.review([self.a, self.b])
        rows = {(r["reference"], r["area"]): r["status"] for r in result["groups"]}
        self.assertEqual(rows["checkpoint", "time"], "PASS")
        self.assertEqual(rows["control", "time"], "FAIL")
        self.assertEqual(rows["checkpoint", "size"], "PASS")
        self.assertEqual(rows["control", "size"], "FAIL")
        rates = next(r["throughput_per_s"] for r in result["findings"]
                     if r["task"] == "labels.direct" and r["metric"] == "mean_ns")
        self.assertEqual(rates["after"], [50000000, 50000000])
        first = self.a["applications"]["ledger"]["control_calls"]
        second = self.b["applications"]["ledger"]["control_calls"]
        self.b["applications"]["ledger"]["control_calls"] = first
        with self.assertRaisesRegex(ValueError, "Duplicate measurements for ledger direct"):
            gate.review([self.a, self.b])
        self.b["applications"]["ledger"]["control_calls"] = second
        second["frequency"] += 1
        with self.assertRaisesRegex(ValueError, "Host"):
            gate.review([self.a, self.b])
        second["frequency"] -= 1
        # A fresh C control cannot establish an independent version comparison.
        for tag in ("checkpoint", "candidate"):
            self.b["metrics"]["add.run"][tag] = self.a["metrics"]["add.run"][tag]
        with self.assertRaisesRegex(ValueError, "Duplicate measurements for macos-arm64 add.run checkpoint"):
            gate.review([self.a, self.b])
        self.a["control"]["units"]["ledger"]["image"] = dict(bytes=9, sha256="changed")
        with self.assertRaisesRegex(ValueError, "Mismatched C control"):
            gate.review([self.a])

    def test_mixed_hosts_or_duplicate_evidence(self):
        with self.assertRaisesRegex(ValueError, "Duplicate run"):
            gate.review([self.a, self.a])
        self.b["execution"] = "translated"
        with self.assertRaisesRegex(ValueError, "Host"):
            gate.review([self.a, self.b])
        self.a["cross"]["macos-arm64"] = dict(target="macos-arm64")
        with self.assertRaisesRegex(ValueError, "Cross run"):
            gate.review([self.a])

    def test_partial_duplicate_measurements(self):
        self.b["applications"]["orders"] = self.a["applications"]["orders"]
        with self.assertRaisesRegex(ValueError, "Duplicate measurements for orders function"):
            gate.review([self.a, self.b])

    def test_repeated_optimizer_invocation(self):
        rows = self.a["applications"]["labels"]["function_samples"]
        for trials in rows.values():
            trials[1]["raw_ns"] = trials[0]["raw_ns"]
        with self.assertRaisesRegex(ValueError, "Duplicate measurements for labels function"):
            gate.review([self.a])

    def test_copied_cross_build_measurements(self):
        source = self.a["metrics"]
        rows = {name: series for name, series in source.items() if name.endswith(".build") or "rebuild" in name}
        for report in (self.a, self.b):
            report["checkpoint"]["sha256"]["linux-x64"] = "checkpoint"
            images = {name: app["executables"] for name, app in report["applications"].items()}
            report["cross"]["linux-x64"] = dict(target="linux-x64", metrics=rows,
                                                 applications=images, rebuilds=report["rebuilds"])
        with self.assertRaisesRegex(ValueError, "Duplicate measurements for linux-x64"):
            gate.review([self.a, self.b])

    def test_calibration_and_blocked_order(self):
        duplicate = fixture(1)
        duplicate["run_id"] = "other-id"
        duplicate["metrics"]["add.run"]["candidate"]["first"]["wall_ns"] += 1
        with self.assertRaisesRegex(ValueError, "Duplicate measurements"):
            gate.review([self.a, duplicate])
        self.a["metrics"]["events.run"]["candidate"]["first"]["position"] = 0
        with self.assertRaisesRegex(ValueError, "Invalid first order"):
            gate.review([self.a])
        for tag, series in self.b["metrics"]["events.run"].items():
            for i, row in enumerate(series["samples"]):
                row["position"] = int((tag == "candidate") == (i < 50))
        with self.assertRaisesRegex(ValueError, "Invalid paired order"):
            gate.review([self.b])

    def test_load_and_cpu_accounting(self):
        self.b["load"] = "heavy"
        with self.assertRaisesRegex(ValueError, "Host"):
            gate.review([self.a, self.b])
        self.b["metrics"]["add.run"]["candidate"]["samples"][0]["system_ns"] += 1
        with self.assertRaisesRegex(ValueError, "Invalid time"):
            gate.review([self.b])

    def test_batch_calibration_mismatch_is_incomplete(self):
        for report in (self.a, self.b):
            for block in report["applications"]["labels"]["function_samples"]["candidate"]:
                block.update(batch_size=1, mean_ns=2000, p50_ns=2000, p95_ns=2000, p99_ns=2000)
        result = gate.review([self.a, self.b])
        self.assertEqual(result["status"], "INCOMPLETE")
        self.assertIn("Different calibrated batch sizes", " ".join(result["gaps"]))
        self.assertEqual(result["counts"]["UNMATCHED_BATCH"], 4)

    def test_cpu_tails_and_aggregate_throughput(self):
        self.assertEqual(bench.summarize([sample(1000), sample(3000)])["throughput_per_s"], 500000)
        for report in (self.a, self.b):
            series = report["metrics"]["labels.run"]["candidate"]
            for item in series["samples"]:
                item.update(cpu_ns=3000, user_ns=2700, wall_ns=20000)
            series.update(bench.summarize(series["samples"]))
        result = gate.review([self.a, self.b])
        rows = {r["metric"]: r for r in result["findings"] if r["task"] == "labels.run"}
        self.assertEqual(rows["wall_ns_mean"]["throughput_per_s"]["after"], [50000, 50000])
        for q in (50, 95, 99):
            self.assertEqual(rows[f"cpu_ns_p{q}"]["status"], "CONFIRMED")

    def test_function_rate_uses_unrounded_batch_times(self):
        for report in (self.a, self.b):
            report.update(os="Linux", target="linux-x64", timer_ns=1, meter={})
            report["checkpoint"]["sha256"]["linux-x64"] = "checkpoint"
            for block in report["applications"]["labels"]["function_samples"]["candidate"]:
                block.update(raw_ns=[2005] * 1000, total_ns=2005000, mean_ns=1003, p50_ns=1003,
                             p95_ns=1003, p99_ns=1003, paths_per_second=10**9 * 2 // 2005,
                             median_paths_per_second=10**9 * 2 // 2005)
        result = gate.review([self.a, self.b], clock_floor_ns=42)
        self.assertIn("before exec", " ".join(result["limitations"]))
        timing = [row for row in result["findings"]
                  if row["task"] == "labels.function" and row["metric"].endswith("_ns")]
        self.assertEqual(len(timing), 4)
        for row in timing:
            self.assertEqual(row["throughput_per_s"]["after"], [round(1e9 / 1002.5, 6)] * 2)
            self.assertEqual(row["status"], "TIMER_LIMITED")
        block["paths_per_second"] += 1
        with self.assertRaisesRegex(ValueError, "Function throughput"):
            gate.review([self.a, self.b])

    def test_incomplete_pairs_or_bad_summary(self):
        self.a["metrics"]["add.run"]["candidate"]["samples"].pop()
        with self.assertRaisesRegex(ValueError, "Incomplete pairs"):
            gate.review([self.a])
        self.b["metrics"]["events.build"]["checkpoint"]["peak_bytes_p50"] += 1
        with self.assertRaisesRegex(ValueError, "Raw data"):
            gate.review([self.b])

    def test_first_native_matches_export_even_when_another_candidate_is_selected(self):
        app = self.a["applications"]["labels"]
        trial = app["function_trials"]["candidate"]
        trial["selected"] = 1
        workload, = trial["workloads"]
        rows = workload["candidates"]
        rows.append(dict(name="selected"))
        first = app["function_samples"]["candidate"][0]
        # PowerShell writes the annotations on both records.
        rows[0] = dict(first)
        self.assertEqual(gate.first_function_trial(app, "candidate"), (trial, workload))
        rows[0]["position"] += 1
        with self.assertRaisesRegex(ValueError, "Conflicting first native"):
            gate.first_function_trial(app, "candidate")
        # Python keeps the raw optimizer response without driver annotations.
        rows[0] = {k: v for k, v in first.items() if k not in ("round", "position", "optimizer")}
        self.assertEqual(gate.first_function_trial(app, "candidate"), (trial, workload))
        # A conflicting series can have the same valid totals and percentiles.
        rows[0]["raw_ns"] = [1999, 2001] + first["raw_ns"][2:]
        gate.verify_block(rows[0])
        with self.assertRaisesRegex(ValueError, "Conflicting first native"):
            gate.review([self.a])

    def test_missing_first_reference_trial(self):
        del self.a["applications"]["orders"]["function_trials"]["checkpoint"]
        with self.assertRaisesRegex(ValueError, "Missing first function trial for checkpoint"):
            gate.review([self.a])

    def test_changed_optimizer_request(self):
        trial = self.a["applications"]["orders"]["function_trials"]["candidate"]
        trial["workloads"][0]["requested_rounds"] = 3
        with self.assertRaisesRegex(ValueError, "Wrong optimizer request"):
            gate.review([self.a])
        workload = trial["workloads"][0]
        workload.update(requested_rounds=1, complete=False)
        with self.assertRaisesRegex(ValueError, "Wrong optimizer request"):
            gate.review([self.a])
        workload.update(complete=True, regressions_observed=1)
        with self.assertRaisesRegex(ValueError, "Wrong optimizer request"):
            gate.review([self.a])

    def test_wrong_seed_or_changed_function(self):
        self.a["rebuilds"]["rebuild.shared"]["candidate"]["next_sha256"] = "different"
        with self.assertRaisesRegex(ValueError, "Unexplained compiler difference"):
            gate.review([self.a])
        self.b["applications"]["ledger"]["function_samples"]["candidate"][0]["raw_ns"][0] += 1
        with self.assertRaisesRegex(ValueError, "Function summary"):
            gate.review([self.b])

    def test_application_required_even_when_seed_reproduced(self):
        image = self.a["rebuilds"]["rebuild.shared"]["candidate"]
        image["sha256"] = "different generator"
        for key in ("first_add", "next_add"):
            del image[key]
            with self.assertRaisesRegex(ValueError, "add.*candidate rebuild.shared"):
                gate.review([self.a])
            image[key] = 42
        self.a["plan"]["checkout"] = True
        self.a["metrics"]["checkout.rebuild"] = self.a["metrics"]["rebuild"]
        self.a["checkout_add"] = {"checkpoint": 42, "candidate": 41}
        with self.assertRaisesRegex(ValueError, "checkout add"):
            gate.review([self.a])
        self.a["checkout_add"]["candidate"] = 42
        self.assertEqual(gate.review([self.a])["status"], "INCOMPLETE")

    def test_frozen_worker_is_independent_of_cli_emit(self):
        report = self.a
        plan = report["plan"]
        plan["breakdown"] = True
        with contextlib.redirect_stdout(io.StringIO()):
            for task in ("compiler06.build", "compiler06.run", "compiler06.emit", "compiler06.library",
                         "battery.build", "battery.run"):
                count = plan["runs"] if task.endswith(".run") else plan["emits" if task.endswith(".emit") else "builds"]
                bench.sample(report["metrics"], task, report["tools"], count,
                             lambda *_: sample())
        assembly = {tag: dict(sha256=bench.EMIT[report["target"]][tag]) for tag in report["tools"]}
        worker = report["applications"]["compiler06"] = dict(
            source=dict(sha256=bench.COMPILER), executables=report["tools"], expected=bench.ASSEMBLY,
            assembly=assembly)
        result = gate.review([report])
        self.assertIn("compiler06.emit has 2 pairs per run", " ".join(result["limitations"]))
        worker["expected"] = assembly["candidate"]["sha256"]
        with self.assertRaisesRegex(ValueError, "Changed frozen compiler"):
            gate.review([report])
        worker["expected"] = bench.ASSEMBLY
        assembly["checkpoint"] = assembly["candidate"]
        with self.assertRaisesRegex(ValueError, "checkpoint compiler06.emit"):
            gate.review([report])


if __name__ == "__main__":
    unittest.main()
