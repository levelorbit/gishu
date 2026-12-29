fn opt_witness(point: OptPoint) -> SolWitness {
    return sol_witness(point.node, opt_score(point))
}

fn opt_json(unit: Unit, run: OptRun) -> Text {
    var body = "\"frontier_size\":" + text(len(run.points)) + ",\"frontier\":["
    var i = 0
    while i < len(run.points) {
        if i > 0 {
            set body = body + ","
        }
        set body = body + sol_json_witness(unit, opt_witness(run.points[i]))
        set i = i + 1
    }
    return gs_extend(sol_json(unit, run.summary), body + "]")
}

fn opt_describe(unit: Unit, run: OptRun) -> Text {
    result = run.summary
    var out = sol_header(unit, result)
    if result.error.code != "" {
        return out
    }
    if len(run.points) == 0 {
        if result.complete {
            set out = out + "\n\nNo feasible endpoint within the stated bounds and model."
        } else {
            set out = out + "\n\nNo feasible endpoint observed. Feasibility remains unknown."
        }
    } else if sol_feasibility(result.settings.query) {
        witness = result.witness
        set out = out + "\n\nFeasible endpoint   tick " + ex_number(witness.tick) + "   " + ex_show_history(witness.inputs)
        set out = out + "\nThe goal and all requirements hold."
        if len(witness.outputs) > 0 {
            set out = out + "\n  outputs   " + ev_show(ev_list(witness.outputs))
        }
    } else {
        set out = out + "\n\nPareto frontier   " + ex_count(len(run.points), "point")
        if result.complete {
            set out = out + "\nComplete within the stated bounds and model."
        } else {
            set out = out + "\nBest observed so far. The frontier is unproven."
        }
        var i = 0
        while i < len(run.points) {
            witness = opt_witness(run.points[i])
            set out = out + "\n  " + text(i + 1) + "   " + ev_show(witness.score) + "   tick " + ex_number(witness.tick)
            set out = out + "   " + ex_show_history(witness.inputs)
            if len(witness.outputs) > 0 {
                set out = out + "\n      outputs   " + ev_show(ev_list(witness.outputs))
            }
            set i = i + 1
        }
    }
    return out + sol_statistics(result)
}

fn opt_trace(unit: Unit, result: Solution, witness: SolWitness) -> Text {
    goal = sol_json_goal(unit, result, witness)
    raw = gs_event_trace(unit, result.settings, witness.inputs, goal, "null")
    verified = gs_replay_record(unit, raw)
    return raw
}

fn opt_save_all(unit: Unit, run: OptRun, folder: Text, report: Text) -> Text {
    if not os_mkdir(folder) {
        fail("FileError  Choose a new directory for the frontier. " + folder)
    }
    var names: List<Text> = []
    var i = 0
    while i < len(run.points) {
        name = "witness-" + text(i + 1) + ".gtrace"
        raw = opt_trace(unit, run.summary, opt_witness(run.points[i]))
        saved = gs_save(cp_filename(folder, name), raw)
        set names = append(names, name)
        set i = i + 1
    }
    files = gs_strings(names)
    manifest = gs_save(cp_filename(folder, "report.json"), gs_extend(report, "\"traces\":" + files))
    return files
}

fn gs_pareto(unit: Unit, args: GsArgs, prove: Bool) -> GsOutput {
    folder = gs_opt(args, "save-witnesses")
    run = opt_search(unit, gs_options(args), gs_option(args, "algorithm", "bfs"), prove, args.json or folder != "")
    result = run.summary
    if result.error.code != "" {
        fail(gs_fault(unit.file, result.error))
    }
    var save = ""
    if len(run.points) > 0 and gs_flag(args, "save-solution") {
        set save = gs_opt(args, "save-solution")
        saved = gs_save(save, opt_trace(unit, result, result.witness))
    }
    var raw = ""
    if args.json or folder != "" {
        set raw = opt_json(unit, run)
    }
    var files = ""
    if folder != "" {
        set files = opt_save_all(unit, run, folder, raw)
    }
    var out = ""
    if args.json {
        set out = gs_extend(raw, "\"trace\":" + gs_optional(save))
        if folder != "" {
            set out = gs_extend(out, "\"directory\":" + j_quote(folder) + ",\"traces\":" + files)
        }
    } else {
        set out = opt_describe(unit, run)
        if save != "" {
            set out = out + "\nSolution trace saved to " + save
        }
        if folder != "" {
            set out = out + "\nFrontier and replayable witnesses saved to " + cp_filename(folder, "report.json")
        }
    }
    if result.status == "FOUND" and prove and not result.proven {
        return GsOutput(3, out)
    }
    return GsOutput(gs_exit(result.status), out)
}
