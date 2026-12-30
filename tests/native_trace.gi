fn nt_assert(ok: Bool, label: Text) -> Bool {
    if not ok {
        fail("NativeTraceRegression  " + label)
    }
    return true
}

fn nt_report(source: Text, query: Text) -> Text {
    args = gs_arguments(["trace", "cells.gi", query, "--json"])
    result = gs_native_trace(source, args)
    if result.status != 0 {
        fail("NativeTraceRegression  " + result.body)
    }
    return result.body
}

fn nt_excerpt(source: Text, span: Text) -> Text {
    return slice(source, j_num(j_get(span, "start")), j_num(j_get(span, "end")))
}

fn gs_native_trace_tests() -> Text {
    var source = "record Cell { value: Int }\nrecord Label { value: Text }\nrecord Row { cells: List<Cell> }\n"
    set source = source + "fn triple(n: Int) -> Int { return n * 3 }\n"
    set source = source + "fn sum(row: Row, other: Label) -> Int {\n    if other.value == \"λ\" { fail(\"Static trace ran a function\") }\n"
    set source = source + "    var total: Int = 0\n    var i = 0\n    while i < len(row.cells) {\n"
    set source = source + "        set total = total + triple(row.cells[i].value)\n        unrelated = other.value\n        set i = i + 1\n    }\n    return total\n}\n"
    set source = source + "fn main() -> Int { return sum(Row([Cell(3)]), Label(\"λ\")) }\n"
    document = nt_report(source, "--outline")
    identified = nt_assert(j_str(j_get(document, "compiler_version")) == gs_version() and j_str(j_get(document, "program_id")) == gs_id(source), "outline provenance")
    outline = j_array(j_get(document, "outline"))
    fields = j_array(j_get(outline[2], "fields"))
    record_type = nt_assert(j_str(j_get(fields[0], "name")) == "cells" and j_str(j_get(j_get(fields[0], "type"), "List")) == "Cell", "record fields in declaration order")
    params = j_array(j_get(outline[4], "parameters"))
    signature = nt_assert(len(params) == 2 and j_str(j_get(params[0], "name")) == "row" and j_str(j_get(params[1], "type")) == "Label" and j_str(j_get(outline[4], "result")) == "Int", "checked function signature")
    listing = gs_native_trace(source, gs_arguments(["trace", "cells.gi", "--outline"]))
    readable = nt_assert(gs_find(listing.body, "sum(row: Row, other: Label) -> Int") >= 0, "readable function signature")
    ordered = nt_assert(len(outline) == 6 and j_str(j_get(outline[0], "kind")) == "record" and j_str(j_get(outline[5], "title")) == "main", "declaration order")
    spans = nt_assert(nt_excerpt(source, j_get(outline[4], "span")) == "sum" and gs_ends(nt_excerpt(source, j_get(outline[4], "extent")), "return total\n}"), "UTF-8 declaration range")
    fn_info = nt_report(source, "sum")
    callers = j_array(j_get(fn_info, "dependents"))
    calls = nt_assert(len(callers) == 1 and j_str(j_get(callers[0], "owner")) == "main" and j_str(j_get(callers[0], "kind")) == "Call", "function caller")
    static_only = nt_assert(j_get(fn_info, "fork_tick") == "null" and j_get(fn_info, "timeline") == "[]" and len(j_array(j_get(fn_info, "targets"))) == 2, "static assignments without execution")
    cell_info = nt_report(source, "Cell.value")
    reads = j_array(j_get(cell_info, "dependents"))
    field = nt_assert(len(reads) == 1 and j_str(j_get(reads[0], "name")) == "Cell.value" and nt_excerpt(source, j_get(reads[0], "span")) == "value", "distinct record fields")
    nested = nt_report(source, "Row.cells")
    schema = nt_assert(j_str(j_get(j_get(nested, "ty"), "List")) == "Cell" and len(j_array(j_get(nested, "dependencies"))) == 1, "record field type")
    variable = nt_report(source, "sum.total")
    deps = j_array(j_get(variable, "dependencies"))
    writers = j_array(j_get(variable, "writers"))
    assignment = nt_assert(j_str(j_get(variable, "kind")) == "var" and len(writers) == 1 and nt_excerpt(source, j_get(writers[0], "span")) == "total", "mutable write")
    operands = nt_assert(len(deps) == 6 and j_str(j_get(deps[1], "name")) == "triple" and j_str(j_get(deps[2], "name")) == "sum.row" and j_str(j_get(deps[5], "name")) == "Cell.value", "assignment expression boundaries")
    local = nt_report(source, "sum.unrelated")
    param = nt_report(source, "sum.row")
    binding = nt_assert(j_str(j_get(local, "kind")) == "local" and j_str(j_get(local, "ty")) == "Text" and j_str(j_get(param, "kind")) == "parameter", "loop scope and parameter metadata")
    rendered = gs_native_trace(source, gs_arguments(["trace", "cells.gi", "sum.total"]))
    refs = nt_assert(gs_find(rendered.body, "depends on  Cell.value") >= 0 and gs_find(rendered.body, "cells.gi:10:") >= 0 and gs_find(rendered.body, "Timeline") < 0, "source locations")
    typed = nt_report("record Cell {value:Int} fn make() -> Cell { var result: Cell = Cell(1) set result = Cell(2) return result }", "Cell")
    uses = j_array(j_get(typed, "dependents"))
    annotation = nt_assert(len(uses) == 4 and j_str(j_get(uses[1], "kind")) == "Type" and j_str(j_get(uses[2], "kind")) == "Call", "record type annotation preserves constructor lookup")
    denied = gs_native_trace(source, gs_arguments(["trace", "cells.gi", "main", "--call", "main()", "--json"]))
    invalid = nt_assert(denied.status == 2 and j_str(j_get(j_get(denied.body, "diagnostic"), "code")) == "StaticTraceOnly", "runtime evidence rejected")
    return "PASS  Native outlines, static references, assignments and qualified record fields"
}
