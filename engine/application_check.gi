record AppDifference {
    inputs: Text,
    expected: AppObservation,
    actual: AppObservation
}

record AppInvocation {
    values: List<Text>,
    expected: AppObservation,
    peaks: List<Int>
}

record AppChecks {
    visits: Int,
    failures: Int,
    checked: List<Int>,
    differences: List<AppDifference>,
    workloads: List<AppInvocation>,
    success: AppInvocation,
    stopped: Text
}

fn app_difference(difference: AppDifference, kind: Text) -> Text {
    if difference.inputs == "" {
        return "null"
    }
    return "{\"inputs\":" + difference.inputs + ",\"expected\":" + app_observed(difference.expected, kind) + ",\"actual\":" + app_observed(difference.actual, kind) + "}"
}

fn app_change(difference: AppDifference, kind: Text) -> Text {
    if difference.inputs == "" {
        return ""
    }
    return "Changed behavior on " + difference.inputs + "   Expected " + app_display(difference.expected, kind) + "   Got " + app_display(difference.actual, kind)
}

fn app_baseline_stop(baseline: AppObservation, comparing: Bool) -> Text {
    if baseline.status < 0 {
        return baseline.diagnostic_text
    }
    if baseline.status >= 128 and not comparing {
        return "baseline terminated by a signal"
    }
    return ""
}

fn app_check_cases(folder: Text, schedule: AppSchedule, limits: Limits, artifacts: List<Text>, comparing: Bool, timed: Int) -> AppChecks {
    count = len(artifacts)
    var checked = check_fill(count, 0)
    missing = AppObservation(-1, "", "")
    var success = AppInvocation([], missing, [])
    var differences: List<AppDifference> = []
    var workloads: List<AppInvocation> = []
    var active: List<Bool> = []
    var i = 0
    while i < count {
        set differences = append(differences, AppDifference("", missing, missing))
        set active = append(active, comparing or exp_duplicate(artifacts, i) < 0)
        set i = i + 1
    }
    var stop = gs_limit(limits, -1, -1)
    var visits = 0
    var failures = 0
    while visits < schedule.count and stop == "" and (not comparing or active[1]) {
        values = app_case(schedule, visits)
        baseline = app_execute(folder, 0, "application", values, limits)
        set stop = app_baseline_stop(baseline, comparing)
        if stop == "" {
            set checked = put(checked, 0, checked[0] + 1)
            var peaks = check_fill(count, 0)
            set peaks = put(peaks, 0, os_trial_peak())
            set i = 1
            while i < count and stop == "" {
                if active[i] {
                    observed = app_execute(folder, i, "application", values, limits)
                    if observed.status < 0 {
                        set stop = observed.diagnostic_text
                    } else {
                        set peaks = put(peaks, i, os_trial_peak())
                        set checked = put(checked, i, checked[i] + 1)
                        if observed != baseline {
                            inputs = app_input_json(schedule.domain, values)
                            set differences = put(differences, i, AppDifference(inputs, baseline, observed))
                            set active = put(active, i, false)
                        } else if baseline.status >= 128 {
                            set stop = "both programs terminated by a signal"
                        }
                    }
                }
                set i = i + 1
            }
            if stop == "" {
                invocation = AppInvocation(values, baseline, peaks)
                if visits < timed {
                    set workloads = append(workloads, invocation)
                }
                if baseline.status != 0 {
                    set failures = failures + 1
                } else if success.expected.status < 0 {
                    set success = invocation
                }
                set visits = visits + 1
            }
        }
    }
    return AppChecks(visits, failures, checked, differences, workloads, success, stop)
}
