#!/bin/sh
set -eu

driver=$(realpath "$0")
root=$(dirname "$driver")
if [ "${0##*/}" = reference.sh ]; then
    root=$(dirname "$root")
    build="$root/build/reference"
else
    # tests/native.sh installs this script as hellfire in an isolated checkout.
    build="$root/build"
fi
compiler="$build/hellfirec"
bootstrap_compiler="$root/bootstrap/hellfirec"
encoder="$build/hellfire-asm"
planner="$build/hellfire-plan"
source_code=
work=
output_tmp=
version=0.7.0-unstable
engine="$build/hellfire-engine"

finish() {
    if [ -n "$work" ]; then rm -rf "$work"; fi
    if [ -n "$output_tmp" ]; then rm -rf "$output_tmp"; fi
}

trap finish EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
trap 'exit 129' HUP

die() {
    printf 'hellfire  %s\n' "$*" >&2
    exit 2
}

help() {
    cat <<'HELP'
Hellfire   Apple Silicon

  hellfire call FILE FUNCTION [VALUE ...]
  hellfire run FILE [ARG ...]
  hellfire check FILE [--entry NAME] [--strict] [--against REVISION|FILE] [--no-alloc NAME]
  hellfire check FILE --against REVISION|FILE --no-new-hosts [--library]
  hellfire explain FILE --why NAME [--entry NAME]
  hellfire explain FILE --why NAME [--challenge | --workloads FILE | --arg NAME=VALUE] [--save-witnesses DIR]
  hellfire fmt FILE [--check | --stdout]
  hellfire build FILE [--profile bare|native|simulate] [-o OUTPUT] [--max-bytes N]
  hellfire build FILE [--strict] [--no-alloc NAME] [--against REVISION|FILE] [--max-growth N]
  hellfire size FILE [--target macos-arm64|windows-x64] [--entry NAME] [--max-bytes N] [--max-code-bytes N] [--json]
  hellfire size FILE --against BASELINE [--max-growth N]
  hellfire emit FILE [FUNCTION] [--profile bare|native|simulate]
  hellfire emit FILE --target windows-x64 [--entry NAME] [--library]
  hellfire build FILE --target windows-x64 [--entry NAME] [--library] [-o OUTPUT]
  hellfire build FILE --library [--entry NAME] [--max-bytes N] [-o OUTPUT.o]
  hellfire check FILE --library [--entry NAME] [--strict]
  hellfire emit FILE --variant series|stream|memo|adaptive|lookup|indexed|postings|unpack|fused|specialize|capacity|compact|snapshots --show-source
  hellfire verify FILE [--scenario NAME]
  hellfire simulate FILE [--scenario NAME] [--inputs VALUES] [--call CALL]
  hellfire explore FILE [--plan NAME]
  hellfire solve FILE [--plan NAME] [--algorithm bfs|astar|idastar] [--prove]
  hellfire optimize FILE [--plan NAME] [--prove]
  hellfire optimize FILE [--plan NAME] --scenario NAME [--inputs VALUES]
  hellfire optimize FILE [--entry NAME] [--arg NAME=VALUE] [--candidate FILE] [--workloads FILE] [--rounds N] [--allow-tradeoffs]
  hellfire replay TRACE [--source FILE] [--at TICK]
  hellfire shrink TRACE [--save-reduced PATH]
  hellfire compare FILE CANDIDATE
  hellfire compare FILE [CANDIDATE] --entry NAME --candidate-entry NAME [--challenge]
  hellfire compare FILE --against REVISION|FILE [--entry NAME] [--expect-difference]
  hellfire compare BASE CANDIDATE --workloads FILE [--max-slowdown-percent N]
  hellfire compare FILE [CANDIDATE | --without HELPER] --entry NAME [--workloads FILE]
  hellfire compare FILE --without HELPER --entry NAME --challenge
  hellfire compare FILE --without INVARIANT
  hellfire probe FILE FUNCTION [--arg NAME=VALUE]
  hellfire docs [FILE] [--json]          Show the standard library API or a file’s declarations
  hellfire trace FILE NAME
  hellfire trace FILE --outline
  hellfire report FILE
  hellfire bench FILE [--scenario NAME]
  hellfire lsp
  hellfire bootstrap
  hellfire rebuild
  hellfire test

Use --json for machine-readable results and --backend interpreter|bytecode
for model execution. Use --std or --with PATH before a native source file.
Use .hellfire for source files and - for standard input.
To save a run, use --save-trace PATH.
For a failure, use --save-failure PATH. For a solution, use --save-solution PATH.
Use build --profile bare FILE --entry NAME --format flat to write raw ARM64.
Native variants include register, inline, reuse, chunks64, chunks512, series, stream, memo, adaptive, lookup, indexed, postings, unpack, fused, specialize, capacity, compact and snapshots.
Use --strict to block proven source findings. With --against, only new findings
block the build. Repeat --no-alloc NAME for ordinary ARM64 allocation checks.
Build limits are checked before replacing a previous output.

For models, --save-witnesses DIR saves the trade-offs. A proof covers only
the stated model and bounds. For native experiments, repeat --candidate FILE
to compare algorithms.
Use --arg n=1..100 to check a range. Add --inputs 90 to time a specific case.
Use --workloads FILE for a JSON array of argument lists, one per timed call.
Use --rounds 3 to rotate native candidates and select the median timing block.
Rounds must be odd from 1 through 9. The default is one.
Use --cases N to bound behavior checks and --samples PATH to keep the
observations. Timing cannot prove equivalence.
Hellfire favors faster, smaller builds without increasing mean time, p99, size,
peak memory or allocation counts and bytes on any workload. Use --allow-tradeoffs
to consider compromises when no such improvement qualifies.
Use --save-builds DIR to keep the native programs on the measured frontier.
The new directory contains those executables and report.json with their
file names and SHA-256 hashes. Incomplete runs save only the report.

Use --specialize to include a native build of a finite scalar scenario.
Every input must pass, and the full domain must fit within --cases.
If the build is on the frontier, --save-builds DIR also keeps its Hellfire source.

HELP
}

workspace() {
    work=$(mktemp -d "${TMPDIR:-/tmp}/hellfire.XXXXXXXX")
}

toolchain() {
    [ "$(uname -s)/$(uname -m)" = Darwin/arm64 ] ||
        die "This target needs macOS on Apple Silicon."
    export MACOSX_DEPLOYMENT_TARGET=14.0
    sdk=$(xcrun --sdk macosx --show-sdk-path)
    assembler=
    linker=$(xcrun --find ld)
    # Only executables are closed. Library exports still belong to their callers.
    link_symbols="-x -no_exported_symbols"
    if [ "${HELLFIRE_KEEP_SYMBOLS:-0}" = 1 ]; then link_symbols=""; fi
}

assemble() {
    if [ -z "$assembler" ]; then assembler=$(xcrun --find as); fi
    "$assembler" -arch arm64 "$1" -o "$2"
}

assemble_program() {
    if [ -x "$encoder" ]; then
        case "$1" in
            "$work/stage1/hellfirec.s"|"$work/assembler.s")
                # The installed encoder can predate the new instruction set.
                if ! "$encoder" "$1" "$2" hosted >/dev/null 2>"$work/old-encoder.log"; then
                    assemble "$1" "$2"
                fi ;;
            *) "$encoder" "$1" "$2" hosted >/dev/null ;;
        esac
    else
        assemble "$1" "$2"
    fi
}

assemble_values() {
    {
        if [ -n "$2" ]; then printf '.set Lchunk_bits, %s\n' "$2"; fi
        if [ "${3-}" = pooled ]; then printf '.set GS_ARENA, 1\n'; fi
        cat "$rt/values.s" "$rt/filter.s"
    } | assemble - "$1"
}

runtime_manifest() (
    cd "$rt" && shasum -a 256 host.s values.s filter.s service.s darwin.s arena.s trial.s measure.s account.s clock.s engine.s "$@"
)

runtime() {
    rt="$work/runtime"
    [ ! -d "$rt" ] || return 0
    mkdir "$rt"
    cp "$root/runtime/"*.s "$rt/"
    cache="$build/runtime-arm64-macos14"
    set -- host.o values.o service.o darwin.o arena.o trial.o measure.o account.o clock.o io.o pooled.o gs_tool.o gs_embedded.o
    if [ -x "$encoder" ] && [ ! -L "$cache" ] && [ -f "$cache/SHA256SUMS" ] &&
        (cd "$cache" || exit 1
            for obj do [ -f "$obj" ] && [ ! -L "$obj" ] || exit 1; done
            cp "$@" "$rt/"
        ) 2>/dev/null &&
        runtime_manifest "$@" >"$rt/SHA256SUMS" 2>/dev/null &&
        cmp -s "$rt/SHA256SUMS" "$cache/SHA256SUMS"; then
        return 0
    fi
    (cd "$rt" && rm -f "$@")
    for component in host service darwin arena trial measure account clock; do
        assemble "$rt/$component.s" "$rt/$component.o"
    done
    assemble_values "$rt/values.o" ""
    { printf '.set GS_ENGINE, 1\n'; cat "$rt/host.s"; } | assemble - "$rt/io.o"
    assemble_values "$rt/pooled.o" "" pooled
    sed 's/_g_gs_tool/_g_gs_reference_tool/g' "$rt/engine.s" | assemble - "$rt/gs_tool.o"
    sed 's/_g_gs_tool/_g_gs_embedded/g' "$rt/engine.s" | assemble - "$rt/gs_embedded.o"
    runtime_manifest "$@" >"$rt/SHA256SUMS"
    if [ ! -L "$cache" ] && mkdir -p "$cache" 2>/dev/null && publish=$(mktemp -d "$cache/.publish.XXXXXXXX" 2>/dev/null); then
        cp "$rt/"*.o "$rt/SHA256SUMS" "$publish/"
        mv -f "$publish/"*.o "$publish/SHA256SUMS" "$cache/"
        rmdir "$publish"
    fi
}

link_libraries() {
    libraries_ld=-lSystem
    if LC_ALL=C grep -Eq '^(bl|b) _gi_text_(lower|upper|fold|nfk?[cd])$' "$1"; then
        libraries_ld="$libraries_ld -licucore"
    fi
}

link() {
    values_obj=$rt/values.o
    count_values_obj=$rt/pooled.o
    case "$variant" in
        chunks64|chunks512)
            if [ "$variant" = chunks64 ]; then bits=6; else bits=9; fi
            values_obj=$rt/$variant.o
            assemble_values "$values_obj" "$bits"
            if [ "$action" = optimize ]; then
                count_values_obj=$rt/$variant-pooled.o
                assemble_values "$count_values_obj" "$bits" pooled
            fi ;;
    esac
    link_object=${4:-$2.o}
    if [ -z "${4-}" ]; then assemble_program "$1" "$link_object"; fi
    link_libraries "$1"
    link_target=$2
    if [ -n "${3-}" ]; then set -- -map "$3"; else set --; fi
    "$linker" -arch arm64 -syslibroot "$sdk" -platform_version macos 14.0 14.0 \
        -dead_strip $link_symbols $libraries_ld "$@" -o "$link_target" "$link_object" "$rt/host.o" "$values_obj"
}

engine_link() {
    assemble_program "$1" "$work/engine.o"
    link_libraries "$1"
    link_target=$2
    link_runtime=$3
    if [ -n "${4-}" ]; then set -- -map "$4"; else set --; fi
    "$linker" -arch arm64 -syslibroot "$sdk" -platform_version macos 14.0 14.0 \
        -dead_strip $link_symbols $libraries_ld "$@" -o "$link_target" "$work/engine.o" "$rt/io.o" "$rt/pooled.o" "$rt/arena.o" "$rt/measure.o" "$rt/trial.o" "$rt/service.o" "$rt/darwin.o" "$rt/$link_runtime.o"
}

compiler_sources() (
    export LC_ALL=C
    cat "$root"/compiler/*.hellfire
)

engine_sources() (
    export LC_ALL=C
    compiler_sources
    cat "$root"/engine/*.hellfire "$@"
)

build_assembler() {
    engine_sources >"$work/engine.hellfire"
    "$1" - @gs_assemble <"$work/engine.hellfire" >"$work/assembler.s"
    assemble_program "$work/assembler.s" "$work/assembler.o"
    link_libraries "$work/assembler.s"
    mkdir "$work/direct"
    for pass in assembler direct; do
        if [ "$pass" = direct ]; then
            "$work/hellfire-asm" "$work/assembler.s" "$work/direct.o" hosted >/dev/null
            encoder="$work/direct/hellfire-asm"
        else
            encoder="$work/hellfire-asm"
        fi
        "$linker" -arch arm64 -syslibroot "$sdk" -platform_version macos 14.0 14.0 \
            -dead_strip $link_symbols $libraries_ld -o "$encoder" "$work/$pass.o" "$rt/host.o" "$rt/values.o" "$rt/service.o"
    done
    cmp -s "$work/hellfire-asm" "$work/direct/hellfire-asm" ||
        die "The ARM64 encoder did not reproduce its executable. Kept the previous toolchain."
}

build_engine() {
    "$1" - '@!gs_reference_tool,gs_error' <"$work/engine.hellfire" >"$work/engine.s"
    engine_link "$work/engine.s" "$work/hellfire-engine" gs_tool
    [ "$("$work/hellfire-engine" call "$root/examples/add.hellfire" add 2 3)" = 5 ] ||
        die "The model engine failed its function test."
    "$work/hellfire-engine" run "$root/examples/swap.hellfire" --call 'swap()' --backend bytecode --json |
        grep -Fq '"outputs":[1]' || die "The model engine failed its state test."
}

require_engine() {
    if [ ! -x "$engine" ]; then
        if [ -x "$compiler" ]; then "$driver" rebuild >&2; else "$driver" bootstrap >&2; fi
    fi
}

use_engine() {
    require_engine
    if [ -n "$work" ]; then
        if [ "$profile" = bare ] || [ "$profile" = native ]; then
            "$engine" @profile "$profile" "$@"
        else
            "$engine" "$@"
        fi
        exit 0
    fi
    if [ "$profile" = bare ] || [ "$profile" = native ]; then
        exec "$engine" @profile "$profile" "$@"
    fi
    exec "$engine" "$@"
}

require_source_path() {
    case "$1" in
        *.hellfire|-) ;;
        *) die "Expected a .hellfire source file or - for standard input." ;;
    esac
}

resolve_baseline() {
    export GIT_NO_LAZY_FETCH=1
    baseline=$1
    revision=
    require_source_path "$2"
    if [ -f "$baseline" ] || [ "$baseline" = - ]; then
        require_source_path "$baseline"
        return
    fi
    [ "$2" != - ] && [ -f "$2" ] || die "A Git baseline needs a source file."
    dir=$(dirname "$(realpath "$2")")
    file=$(basename "$(realpath "$2")")
    revision=$(git -C "$dir" rev-parse --verify --end-of-options "$baseline^{commit}" 2>/dev/null) ||
        die "Cannot read file or Git revision $baseline"
    baseline_root=$(git -C "$dir" rev-parse --show-toplevel)
    prefix=$(git -C "$dir" rev-parse --show-prefix)
    if [ -z "$work" ]; then workspace; fi
    git -C "$dir" cat-file blob "$revision:$prefix$file" >"$work/baseline.hellfire" 2>/dev/null ||
        die "Cannot read $prefix$file at $baseline"
    baseline=$work/baseline.hellfire
}

baseline_library() {
    [ "$1" != - ] && [ -f "$1" ] && [ -r "$1" ] || die "A baseline needs readable library files."
    old_library=$1
    [ -n "$revision" ] || return 0
    location=$(realpath "$1")
    old_library=$baseline.with.$2.hellfire
    case "$location" in
        "$baseline_root"/*)
            relative=${location#"$baseline_root"/}
            git -C "$baseline_root" cat-file blob "$revision:$relative" >"$old_library" 2>/dev/null ||
                die "Cannot read $relative at $against" ;;
        *) cp "$location" "$old_library" ;;
    esac
}

validate_bytes() {
    magnitude=$(printf '%s\n' "$2" | sed 's/^0*//')
    if [ "${#magnitude}" -gt 19 ] || { [ "${#magnitude}" -eq 19 ] && [ "$magnitude" \> 9223372036854775807 ]; }; then
        die "InvalidLimit  Expected a byte count within the signed 64-bit range for $1."
    fi
}

size_report() (
    require_engine
    old=
    if [ -n "$against" ]; then
        if [ "$against" = - ] && [ "$shown" = "<stdin>" ]; then die "Each baseline needs its own source."; fi
        if [ "$shown" = "<stdin>" ] && [ ! -f "$against" ]; then die "A Git baseline needs a source file."; fi
        resolve_baseline "$against" "$input"
        set -- size
        old_std=$root/std/core.hellfire
        part=0
        while [ "$part" -lt "$libraries" ]; do
            current_library=$(cat "$work/path.$part")
            baseline_library "$current_library" "$part"
            if [ "$current_library" = "$root/std/core.hellfire" ]; then old_std=$old_library; fi
            set -- "$@" --with "$old_library"
            part=$((part + 1))
        done
        set -- "$@" "$baseline" --json
        if [ -n "$platform" ]; then set -- "$@" --target "$platform"; fi
        if [ "$named_entry" = yes ]; then set -- "$@" --entry "$entry"; fi
        if [ -n "$variant" ]; then set -- "$@" --variant "$variant"; fi
        if [ "$profile" != auto ]; then set -- "$@" --profile "$profile"; fi
        if [ -n "$plan" ]; then set -- "$@" --plan "$plan"; fi
        if [ "$horizon" != -1 ]; then set -- "$@" --depth "$horizon"; fi
        if [ "$budget" != -1 ]; then set -- "$@" --futures "$budget"; fi
        if [ "$attempts" != -1 ]; then set -- "$@" --max-steps "$attempts"; fi
        if [ -n "$algorithm" ]; then set -- "$@" --algorithm "$algorithm"; fi
        if [ "$prove" = yes ]; then set -- "$@" --prove; fi
        old=$work/before.json
        # ld embeds the output basename in its ad hoc signature.
        HELLFIRE_SIZE_STD=$old_std HELLFIRE_SIZE_NAME=${target##*/} "$driver" "$@" >"$old" || { cat "$old" >&2; die "Cannot measure $against."; }
    fi
    bytes=$(stat -f '%z' "$target")
    set -- @size "$map_file" "$bytes" "$max_bytes" "$max_code" "$max_growth" "$old" "$json" "$shown" "$against" \
        "${platform:-macos-arm64}" "$mode" "$variant" "$input" "${HELLFIRE_SIZE_STD:-$root/std/core.hellfire}"
    part=0
    while [ "$part" -lt "$libraries" ]; do
        set -- "$@" "$(cat "$work/path.$part")"
        part=$((part + 1))
    done
    if [ "$action" = build ]; then
        "$engine" "$@" >"$work/size.txt" || { status=$?; cat "$work/size.txt" >&2; exit "$status"; }
        cat "$work/size.txt"
    else
        "$engine" "$@"
    fi
)

check_route() {
    reading=
    file_path=
    against=
    for argument do
        if [ -n "$reading" ]; then
            if [ "$reading" = --against ]; then against=$argument; fi
            reading=
            continue
        fi
        case "$argument" in
            check) ;;
            --with|--against|--entry|--no-alloc) reading=$argument ;;
            --against=*) against=${argument#--against=} ;;
            --*) ;;
            *) file_path=$argument ;;
        esac
    done
    if [ -n "$against" ]; then
        resolve_baseline "$against" "$file_path"
        if [ "$baseline" != "$against" ]; then
            part=0
            reading=
            for argument do
                if [ "$reading" = --with ]; then
                    baseline_library "$argument" "$part"
                    part=$((part + 1))
                    reading=
                elif [ "$argument" = --with ]; then
                    reading=--with
                else
                    case "$argument" in
                        --with=*) baseline_library "${argument#--with=}" "$part"; part=$((part + 1)) ;;
                    esac
                fi
            done
            require_engine
            "$engine" @baseline "$baseline" "$profile" "$@"
            exit 0
        fi
    fi
    use_engine "$@"
}

bootstrap() {
    mkdir -p "$build"
    work=$(mktemp -d "$build/boot.XXXXXXXX")
    if [ "$1" = bootstrap ] && [ "${0##*/}" = reference.sh ]; then
        previous="$work/seed"
        (
            cd "$root"
            . ./tools/verified-seed.sh
            verified_seed "$previous" "${HELLFIRE_SEED:-}"
        )
        encoder=""
        printf 'Seed     Hellfire 0.6.0-unstable\n'
    elif [ "$1" = bootstrap ]; then
        previous=$bootstrap_compiler
        [ -f "$previous" ] && [ -x "$previous" ] && [ ! -L "$previous" ] ||
            die "Missing or non-executable bootstrap/hellfirec."
        checksum=$(cd "$root" && shasum -a 256 bootstrap/hellfirec) && [ -n "$checksum" ] &&
            printf '%s\n' "$checksum" | cmp -s - "$root/bootstrap/SHA256SUMS" ||
            die "Cannot verify bootstrap/hellfirec. Restore the bootstrap directory."
        encoder=""
        printf 'Seed     Hellfire 0.3.0-unstable\n'
    else
        if [ ! -x "$compiler" ] && [ "${0##*/}" = reference.sh ]; then
            die "Run ./hellfire reference bootstrap to build the SDK reference tools."
        fi
        [ -x "$compiler" ] || die "Run hellfire bootstrap once to build the first compiler."
        previous=$compiler
        printf 'Seed     Installed Hellfire compiler\n'
    fi
    toolchain
    runtime
    for stage in 1 2 3; do mkdir "$work/stage$stage"; done
    source_code="$work/compiler.hellfire"
    compiler_sources >"$source_code"
    for stage in 1 2 3; do
        current="$work/stage$stage/hellfirec"
        "$previous" - main <"$source_code" >"$current.s"
        link "$current.s" "$current"
        printf 'Stage %s  %s\n' "$stage" "$(shasum -a 256 "$current" | cut -d ' ' -f 1)"
        if [ "$stage" = 1 ]; then build_assembler "$current"; fi
        previous=$current
    done
    cmp -s "$work/stage2/hellfirec.s" "$work/stage3/hellfirec.s" ||
        die "Assembly differs between stages 2 and 3. Kept the previous compiler."
    cmp -s "$work/stage2/hellfirec" "$work/stage3/hellfirec" ||
        die "Native compiler binaries differ. Kept the previous compiler."
    "$previous" - add <"$root/examples/add.hellfire" >"$work/add.s"
    link "$work/add.s" "$work/add"
    [ "$("$work/add" 2 3)" = 5 ] || die "The newly compiled add function returned an incorrect result."
    build_engine "$previous"
    if [ -f "$root/tools/plan.hellfire" ]; then
        build_planner "$previous"
        mv -f "$work/hellfire-plan" "$planner"
    fi
    mv -f "$previous" "$compiler"
    mv -f "$encoder" "$build/hellfire-asm"
    mv -f "$work/hellfire-engine" "$engine"
    printf 'PASS     Identical assembly and native binaries at stages 2 and 3. add(2, 3) = 5.\n'
}

build_planner() {
    { compiler_sources; cat "$root/tools/plan.hellfire"; } >"$work/planner.hellfire"
    "$1" - compile_query <"$work/planner.hellfire" >"$work/planner.s"
    link "$work/planner.s" "$work/hellfire-plan"
}

prepare_plan() {
    [ -f "$root/tools/search.hellfire" ] || die "Native search needs tools/search.hellfire."
    stale=no
    for source in "$root"/compiler/*.hellfire "$root/tools/plan.hellfire"; do
        if [ "$source" -nt "$planner" ]; then stale=yes; fi
    done
    if [ ! -x "$planner" ] || [ "$stale" = yes ]; then
        toolchain
        runtime
        build_planner "$compiler"
        planner="$work/hellfire-plan"
    fi
    if ! "$planner" - "$plan" "$horizon" "$budget" "$attempts" <"$unit" >"$work/model.hellfire" 2>"$work/diagnostic"; then
        report_error >&2
        exit 2
    fi
    cat "$root/tools/search.hellfire" >>"$work/model.hellfire"
    if [ "$show_source" = yes ]; then
        cat "$work/model.hellfire"
        exit 0
    fi
    if ! "$compiler" - _gs_solve <"$work/model.hellfire" >"$work/unit.s" 2>"$work/diagnostic"; then
        printf '%s  Error in the generated model. Inspect with solve --show-source.\n' "$shown" >&2
        cat "$work/diagnostic" >&2
        exit 2
    fi
}

include_file() {
    require_source_path "$1"
    [ -f "$1" ] && [ -r "$1" ] || die "Cannot read $1"
    printf '%s\n' "$1" >"$work/path.$libraries"
    libraries=$((libraries + 1))
}

source_lines() {
    LC_ALL=C awk '{
        sub(/\r$/, "")
        gsub(/\r|\302\205|\342\200\250|\342\200\251/, "\n")
        print
    }' <"$1"
}

report_error() {
    line=$(sed -n '1s/^\([0-9][0-9]*\):[0-9][0-9]* .*/\1/p' "$work/diagnostic")
    if [ -z "$line" ]; then
        printf '%s  ' "$shown"
        cat "$work/diagnostic"
        return
    fi
    part=0
    origin=$input
    while [ "$part" -lt "$libraries" ]; do
        rows=$(source_lines "$origin" | awk 'END { print NR + 1 }')
        if [ -s "$origin" ] && [ -n "$(tail -c 1 <"$origin")" ]; then rows=$((rows - 1)); fi
        if [ "$line" -le "$rows" ]; then break; fi
        line=$((line - rows))
        origin=$(cat "$work/path.$part")
        shown=$origin
        part=$((part + 1))
    done
    printf '%s:%s:' "$shown" "$line"
    cut -d : -f 2- <"$work/diagnostic"
    column=$(sed -n '1s/^[0-9][0-9]*:\([0-9][0-9]*\) .*/\1/p' "$work/diagnostic")
    source_lines "$origin" | awk -v n="$line" -v col="$column" 'NR == n {
        print "  " $0
        prefix = substr($0, 1, col - 1)
        gsub(/[^\t]/, " ", prefix)
        print "  " prefix "^"
    }'
}

check_build() {
    set -- check "$input"
    if [ "$strict" = yes ]; then set -- "$@" --strict; fi
    if [ "$no_new_hosts" = yes ]; then set -- "$@" --no-new-hosts; fi
    if [ "$as_library" = yes ]; then set -- "$@" --library; fi
    if [ "$named_entry" = yes ]; then set -- "$@" --entry "$entry"; fi
    if [ -n "$against" ]; then
        if [ "$against" = - ]; then
            [ "$shown" != "<stdin>" ] || die "Each baseline needs its own source."
            cat >"$work/before.hellfire"
            against="$work/before.hellfire"
        fi
        set -- "$@" --against "$against"
    fi
    part=0
    while [ "$part" -lt "$libraries" ]; do
        set -- "$@" --with "$(cat "$work/path.$part")"
        part=$((part + 1))
    done
    if [ -f "$work/no-alloc" ]; then
        while IFS= read -r name; do set -- "$@" --no-alloc "$name"; done <"$work/no-alloc"
    fi
    "$driver" "$@" >"$work/check.txt" || { status=$?; cat "$work/check.txt" >&2; exit "$status"; }
}

compile_source() {
    if [ "$input" = - ]; then
        cat >"$work/stdin.hellfire"
        input="$work/stdin.hellfire"
        shown="<stdin>"
    else
        shown=$input
    fi
    [ -f "$input" ] && [ -r "$input" ] || die "Cannot read $shown"
    if [ "$action" = build ] && { [ "$strict" = yes ] || [ "$no_new_hosts" = yes ] || [ -f "$work/no-alloc" ]; }; then
        check_build
    fi
    unit=$input
    if [ "$libraries" -gt 0 ]; then
        unit="$work/unit.hellfire"
        cat <"$input" >"$unit"
        part=0
        while [ "$part" -lt "$libraries" ]; do
            printf '\n' >>"$unit"
            cat <"$(cat "$work/path.$part")" >>"$unit"
            part=$((part + 1))
        done
    fi
    if [ "$source_variant" = yes ] && { [ "$as_library" = yes ] || [ "$platform" = windows-x64 ] || [ "$show_source" = yes ]; }; then
        require_engine
        exported='!'
        if [ "$as_library" = yes ]; then exported=$entry; fi
        if [ "$show_source" = yes ]; then
            "$engine" @rewrite "$unit" "$variant" "$shown" "$exported"
            exit 0
        fi
        "$engine" @rewrite "$unit" "$variant" "$shown" "$exported" >"$work/variant.hellfire"
        unit="$work/variant.hellfire"
    fi
    if [ "$platform" = windows-x64 ]; then
        require_engine
        set -- @portable "$unit" "$shown" "$entry" "$root/runtime/portable.c"
        if [ "$as_library" = yes ]; then set -- "$@" library; fi
        if [ "$action" = emit ]; then
            "$engine" "$@"
            exit 0
        fi
        "$engine" "$@" >"$work/unit.c"
        return
    fi
    if [ "$wire" = yes ]; then
        require_engine
        "$engine" @function --json "$profile" "$action" "$unit" "$shown" "$entry" "$work" "$@"
        if [ ! -f "$work/unit.s" ]; then exit 0; fi
        return
    fi
    if [ "$mode" = package ] && [ -z "$plan" ] && [ "$profile" = simulate ]; then
        require_engine
        if [ "$libraries" -gt 0 ] || [ "$named_entry" = yes ] || "$engine" @native "$unit"; then
            mode=$action
        fi
    fi
    if [ "$mode" != package ] && [ "$mode" != solve ] && { [ -n "$variant" ] || LC_ALL=C grep -Eq '(^|[^A-Za-z0-9_])optimize([^A-Za-z0-9_]|$)' <"$unit"; }; then
        require_engine
        code=0
        ordinary_profile=$profile
        ordinary_variant=$variant
        if [ "$as_library" = yes ]; then
            ordinary_profile=library
            if [ "$source_variant" = yes ]; then ordinary_variant=""; fi
        fi
        "$engine" @ordinary "$unit" "$entry" "$ordinary_profile" "$work/unit.s" "$ordinary_variant" "$implicit" "$shown" || code=$?
        if [ "$code" = 0 ]; then
            [ -e "$work/unit.s" ] || exit 0
            if [ "$profile" = bare ] && { [ "$action" = run ] || [ "$action" = call ]; }; then
                "$engine" @ordinary "$unit" "$entry" native "$work/driver.s" "" no "$shown"
                mv -f "$work/driver.s" "$work/unit.s"
            fi
            return
        fi
        if [ "$code" != 4 ]; then exit "$code"; fi
        [ -z "$ordinary_variant" ] || die "The selected variant requires a native function."
    fi
    if [ "$as_library" = yes ]; then
        if ! "$compiler" - "@+$entry" <"$unit" >"$work/unit.s" 2>"$work/diagnostic"; then
            report_error >&2
            exit 2
        fi
    elif [ "$mode" = package ]; then
        return
    elif [ "$mode" = solve ]; then
        prepare_plan
    elif [ "$profile" = bare ]; then
        if ! "$compiler" - "#$entry" <"$unit" >"$work/unit.s" 2>"$work/diagnostic"; then
            report_error >&2
            exit 2
        fi
        if [ "$action" = run ] || [ "$action" = call ]; then
            "$compiler" - "$entry" <"$unit" >"$work/unit.s"
        fi
    elif ! "$compiler" - "$entry" <"$unit" >"$work/unit.s" 2>"$work/diagnostic"; then
        if [ "$implicit" = yes ] && [ "$#" = 0 ] && grep -Fq 'MissingEntry' "$work/diagnostic"; then
            require_engine
            "$engine" @unit "$unit" report "$shown"
            exit 0
        fi
        if { [ "$profile" = auto ] || [ "$profile" = simulate ]; } && grep -Eq 'ExpectedDeclaration|EntryType' "$work/diagnostic"; then
            if [ "$action" = build ] || [ "$action" = size ] || [ "$action" = emit ]; then
                mode=package
                return
            fi
            require_engine
            if [ "$action" = call ]; then
                "$engine" @unit "$unit" call "$shown" "$entry" "$@"
            elif [ "$implicit" = yes ]; then
                "$engine" @unit "$unit" report "$shown" "$@"
            else
                "$engine" @unit "$unit" "$action" "$shown" "$@"
            fi
            exit 0
        fi
        report_error >&2
        exit 2
    fi
}

windows_build() (
    sdk=${HELLFIRE_WINDOWS_SDK:-}
    [ -n "$sdk" ] && [ -d "$sdk/crt/include" ] && [ -d "$sdk/sdk/include/um" ] ||
        die "Set HELLFIRE_WINDOWS_SDK to an existing xwin SDK, or use emit --target windows-x64 to write C."
    export INCLUDE="$sdk/crt/include;$sdk/sdk/include/ucrt;$sdk/sdk/include/shared;$sdk/sdk/include/um;$sdk/sdk/include/winrt"
    export LIB="$sdk/crt/lib/x86_64;$sdk/sdk/lib/ucrt/x86_64;$sdk/sdk/lib/um/x86_64"
    clang=${HELLFIRE_CLANG:-$(xcrun --find clang)}
    "$clang" --driver-mode=cl --target=x86_64-pc-windows-msvc /nologo /std:c17 /utf-8 /MT /O2 /Gy /Gw \
        /D_CRT_SECURE_NO_WARNINGS /c "/Fo$work/unit.obj" -- "$work/unit.c"
    if [ "$as_library" = yes ]; then
        cp "$work/unit.obj" "$1"
    else
        lld=${HELLFIRE_LLD_LINK:-$(command -v lld-link || true)}
        if [ -z "$lld" ] && [ -x /opt/homebrew/opt/lld/bin/lld-link ]; then lld=/opt/homebrew/opt/lld/bin/lld-link; fi
        [ -x "$lld" ] || die "Set HELLFIRE_LLD_LINK to an existing lld-link executable."
        set -- /subsystem:console /opt:ref,icf /Brepro "/out:$1" "$work/unit.obj" kernel32.lib shell32.lib
        if [ -n "$map_file" ]; then set -- "$@" "/lldmap:$map_file"; fi
        "$lld" "$@"
    fi
)

package() {
    [ "$named_entry" = no ] || die "Use --plan to select a model. An entry point requires a native function."
    require_engine
    set -- "$unit" "$shown"
    if [ -n "$plan" ]; then set -- "$@" --plan "$plan"; fi
    if [ "$horizon" != -1 ]; then set -- "$@" --depth "$horizon"; fi
    if [ "$budget" != -1 ]; then set -- "$@" --futures "$budget"; fi
    if [ "$attempts" != -1 ]; then set -- "$@" --max-steps "$attempts"; fi
    if [ "$algorithm" != "" ]; then set -- "$@" --algorithm "$algorithm"; fi
    if [ "$prove" = yes ]; then set -- "$@" --prove; fi
    "$engine" @pack "$@" >"$work/program.hellfire"
    engine_sources "$work/program.hellfire" >"$work/combined.hellfire"
    "$compiler" - '@!gs_embedded,gs_error' <"$work/combined.hellfire" >"$work/unit.s"
}

evidence() {
    workspace
    require_engine
    "$engine" @evidence "$work" "$profile" "$@"
    [ -s "$work/subject.s" ] || return 0
    toolchain
    runtime
    mkdir "$work/0"
    link "$work/subject.s" "$work/0/application"
    "$engine" @observe "$work" "$profile" "$@"
}

compare_against() {
    shift
    against=
    changed_source=
    libraries=0
    reading=
    options=yes
    for argument do
        shift
        if [ -n "$reading" ]; then
            case "$reading" in
                --with) include_file "$argument" ;;
                --against) [ -n "$argument" ] || die "Expected a baseline."; against=$argument ;;
                *) set -- "$@" "$argument" ;;
            esac
            reading=
        elif [ "$options" = yes ] && [ "${argument#--}" != "$argument" ]; then
            case "$argument" in
                --) options=no ;;
                --without|--without=*) die "Choose either --against or --without." ;;
                --with) reading=$argument ;;
                --with=*) include_file "${argument#--with=}" ;;
                --against|--against=*)
                    [ -z "$against" ] || die "Duplicate --against option."
                    if [ "$argument" = --against ]; then reading=$argument; else
                        against=${argument#--against=}
                        [ -n "$against" ] || die "Expected a baseline."
                    fi ;;
                --json|--challenge|--expect-difference|--*=*) set -- "$@" "$argument" ;;
                *) reading=$argument; set -- "$@" "$argument" ;;
            esac
        else
            [ -z "$changed_source" ] || die "Use one source file with --against."
            changed_source=$argument
        fi
    done
    [ -z "$reading" ] || die "Expected a value after $reading."
    [ -n "$changed_source" ] && [ -n "$against" ] || die "Use compare FILE --against REVISION or FILE."
    [ "$against" != - ] || [ "$changed_source" != - ] || die "Each baseline needs its own source."
    resolve_baseline "$against" "$changed_source"
    if [ "$changed_source" = - ]; then
        cat >"$work/current.hellfire"
        changed_source=$work/current.hellfire
    fi
    if [ "$baseline" = - ]; then
        cat >"$work/baseline.hellfire"
        baseline=$work/baseline.hellfire
    fi
    [ -f "$changed_source" ] && [ -r "$changed_source" ] || die "Cannot read $changed_source"
    if [ "$libraries" -gt 0 ]; then
        cat <"$baseline" >"$work/old-unit.hellfire"
        cat <"$changed_source" >"$work/new-unit.hellfire"
        part=0
        while [ "$part" -lt "$libraries" ]; do
            current_library=$(cat "$work/path.$part")
            baseline_library "$current_library" "$part"
            { printf '\n'; cat <"$old_library"; } >>"$work/old-unit.hellfire"
            { printf '\n'; cat <"$current_library"; } >>"$work/new-unit.hellfire"
            part=$((part + 1))
        done
        baseline=$work/old-unit.hellfire
        changed_source=$work/new-unit.hellfire
    fi
    run_experiment compare "$@" -- "$baseline" "$changed_source"
}

experiment() {
    workspace
    require_engine
    if [ "$action" = compare ]; then
        for argument do
            case "$argument" in
                --) break ;;
                --against|--against=*) compare_against "$@"; return ;;
            esac
        done
    fi
    run_experiment "$@"
}

run_experiment() {
    "$engine" @prepare "$work" "$profile" "$@"
    [ -s "$work/count" ] || return 0
    toolchain
    runtime
    count=$(cat "$work/count")
    initial_count=$count
    index=0
    while [ "$index" -lt "$count" ]; do
        prefix=$work/$index
        mkdir "$prefix"
        map_file=
        if [ "$action" = optimize ]; then map_file=$prefix.map; fi
        # Runtime-only trials link the three native objects produced at index 0.
        source_prefix=$prefix
        variant=
        if [ ! -f "$prefix.s" ]; then
            variant=$(cat "$prefix.name")
            case "$variant" in chunks64|chunks512) ;; *) die "Missing program." ;; esac
            source_prefix=$work/0
            link "$source_prefix.s" "$prefix/application" "$map_file" "$source_prefix/application.o"
        else
            link "$prefix.s" "$prefix/application" "$map_file"
        fi
        if [ -s "$prefix.batch.s" ]; then link "$prefix.batch.s" "$prefix/batch"; fi
        stat -f '%z' "$prefix/application" >"$prefix.size"
        shasum -a 256 "$prefix/application" | cut -d ' ' -f 1 >"$prefix.digest"
        if [ "$action" = optimize ] || [ -f "$work/compare-clock" ]; then
            entry=$(cat "$prefix.entry")
            if [ "$prefix" = "$source_prefix" ]; then assemble_program "$prefix.clock.s" "$prefix.clock.o"; fi
            link_libraries "$source_prefix.clock.s"
            "$linker" -arch arm64 -syslibroot "$sdk" -platform_version macos 14.0 14.0 \
                -dead_strip $libraries_ld -alias "_g_$entry" _gi_clock_trial -o "$prefix/timed" "$source_prefix.clock.o" "$rt/clock.o" "$rt/host.o" "$values_obj"
        fi
        if [ "$prefix" = "$source_prefix" ]; then assemble_program "$prefix.count.s" "$prefix.count.o"; fi
        link_libraries "$source_prefix.count.s"
        "$linker" -arch arm64 -syslibroot "$sdk" -platform_version macos 14.0 14.0 \
            -dead_strip $libraries_ld -o "$prefix/counted" "$source_prefix.count.o" "$rt/account.o" "$rt/host.o" "$count_values_obj" "$rt/arena.o"
        index=$((index + 1))
        if [ "$index" -eq "$initial_count" ] && [ -f "$work/refine" ]; then
            "$engine" @refine "$work"
            mv -f "$work/refined" "$work/count"
            count=$(cat "$work/count")
        fi
    done
    "$engine" @collect "$work" "$profile" "$@"
}

[ "$#" -gt 0 ] || { help; exit 0; }
requested=
variant=""
platform=
as_library=no
reading_target=no
reading_variant=no
profile=auto
routing=no
json=no
wire=no
implicit=no
named_entry=no
show_source=no
reading_profile=no
read_flags=yes
for argument do
    shift
    if [ "$reading_target" = yes ]; then
        [ -n "$argument" ] || die "Expected a target."
        platform=$argument
        reading_target=no
    elif [ "$reading_profile" = yes ]; then
        profile=$argument
        reading_profile=no
    elif [ "$reading_variant" = yes ]; then
        [ -n "$argument" ] || die "Expected a native variant."
        variant=$argument
        reading_variant=no
    elif [ "$read_flags" = no ]; then
        set -- "$@" "$argument"
    else
        if [ -z "$requested" ]; then
            case "$argument" in --*) ;; *) requested=$argument ;; esac
        fi
        case "$argument" in
            --target|--target=*)
                [ -z "$platform" ] || die "Duplicate --target option."
                if [ "$argument" = --target ]; then reading_target=yes; else platform=${argument#--target=}; [ -n "$platform" ] || die "Expected a target."; fi ;;
            --library)
                case "$requested" in
                    check|explain) set -- "$@" "$argument" ;;
                    *) [ "$as_library" = no ] || die "Duplicate --library option."; as_library=yes ;;
                esac ;;
            --std)
                case "$requested" in
                    docs|trace|optimize|compare|report|probe|replay|explain|check) set -- "$@" --with "$root/std/core.hellfire" ;;
                    *) set -- "$@" "$argument" ;;
                esac ;;
            --variant) [ -z "$variant" ] || die "Duplicate --variant option."; reading_variant=yes ;;
            --variant=*) [ -z "$variant" ] || die "Duplicate --variant option."; variant=${argument#--variant=}; [ -n "$variant" ] || die "Expected a native variant." ;;
            --profile|--profile=*)
                [ "$profile" = auto ] || die "Duplicate --profile option."
                if [ "$argument" = --profile ]; then reading_profile=yes; else profile=${argument#--profile=}; fi ;;
            --) read_flags=no; set -- "$@" "$argument" ;;
            --show-source) [ "$show_source" = no ] || die "Duplicate --show-source option."; show_source=yes; set -- "$@" "$argument" ;;
            --json) json=yes; set -- "$@" "$argument" ;;
            --help|-h) help; exit 0 ;;
            --backend|--engine|--backend=*|--engine=*|--call|--call=*|--driver|--driver=*|--inputs|--inputs=*|--scenario|--scenario=*|--inspect|--inspect=*|--save-trace|--save-trace=*|--save-failure|--save-failure=*)
                routing=yes; set -- "$@" "$argument" ;;
            *) set -- "$@" "$argument" ;;
        esac
    fi
done
[ "$reading_profile" = no ] || die "Expected a compilation profile."
[ "$reading_target" = no ] || die "Expected a target."
if [ -n "$platform" ]; then
    { [ "$requested" = emit ] || [ "$requested" = build ] || [ "$requested" = size ]; } || die "Use --target with emit, build or size."
    case "$platform" in
        windows-x64)
            [ "$profile" != bare ] && [ "$profile" != simulate ] || die "Use windows-x64 with native source." ;;
        macos-arm64) ;;
        *) die "Use --target macos-arm64 or windows-x64." ;;
    esac
fi
if [ "$as_library" = yes ]; then
    { [ "$requested" = build ] || [ "$requested" = emit ]; } && [ "$profile" != bare ] && [ "$profile" != simulate ] ||
        die "Use --library to build or emit a native object."
fi
if [ "$as_library" = yes ] || [ "$platform" = windows-x64 ]; then
    case "$variant" in register|inline) die "Use --variant $variant with a standalone ARM64 function." ;; esac
fi
[ "$reading_variant" = no ] || die "Expected a native variant."
case "$variant" in
    ""|register|inline) source_variant=no ;;
    reuse)
        [ "$platform" != windows-x64 ] || die "Use --variant reuse with a native ARM64 entry."
        source_variant=no ;;
    chunks64|chunks512)
        [ "$as_library" = no ] && [ "$platform" != windows-x64 ] && [ "$profile" != bare ] &&
            [ "$show_source" = no ] && [ "$requested" != emit ] ||
            die "--variant $variant changes only the runtime linked into an ARM64 executable."
        source_variant=no ;;
    series|stream|memo|adaptive|lookup|indexed|postings|unpack|fused|specialize|capacity|compact|snapshots|*+*) source_variant=yes ;;
    *) die "Use --variant register, inline, reuse, chunks64, chunks512, series, stream, memo, adaptive, lookup, indexed, postings, unpack, fused, specialize, capacity, compact or snapshots." ;;
esac
if [ -n "$variant" ]; then
    case "$requested" in run|call|build|emit|size|*.hellfire) ;; *) die "Choose a native command to select a variant." ;; esac
    [ "$profile" != bare ] && [ "$profile" != simulate ] && [ "$routing" = no ] && { [ "$json" = no ] || [ "$requested" = size ]; } || die "Use --variant with a native function."
fi
case "$profile" in auto|bare|native|simulate) ;; *) die "Use bare, native or simulate." ;; esac
[ "$#" -gt 0 ] || die "Choose a command. Run hellfire --help."
if [ "$1" = --json ] && [ "$#" -gt 1 ] && [ "${2#--}" = "$2" ]; then
    shift
    command_name=$1
    shift
    set -- "$command_name" --json "$@"
fi
action=$1
if [ "$show_source" = yes ] && [ "$action" != solve ] && { [ "$action" != emit ] || [ "$source_variant" != yes ]; }; then
    die "Use --show-source with solve or emit --variant series, stream, memo, adaptive, lookup, indexed, postings, unpack, fused, specialize, capacity, compact or snapshots."
fi
case "$action" in
    --version|-V|version) printf 'hellfire %s  arm64-apple-macos\n' "$version"; exit 0 ;;
    help) help; exit 0 ;;
    bootstrap|rebuild)
        [ "$#" -eq 1 ] || die "Usage  hellfire $action"
        bootstrap "$action"
        exit 0
        ;;
    test)
        [ "$#" -eq 1 ] || die "Usage  hellfire test"
        exec /bin/sh "$root/tests/native.sh"
        ;;
    docs)
        shift
        if [ "$#" -eq 0 ] || { [ "$#" -eq 1 ] && [ "$1" = --json ]; }; then
            cd "$root"
            set -- std/core.hellfire "$@"
        fi
        use_engine trace --outline "$@"
        ;;
    explain)
        for argument do
            case "$argument" in
                --) break ;;
                --challenge|--inputs|--inputs=*|--workloads|--workloads=*|--arg|--arg=*)
                    [ "$profile" != bare ] || die "Use the native profile for experiments."
                    experiment "$@"
                    exit 0 ;;
            esac
        done
        use_engine "$@"
        ;;
    optimize|compare)
        [ "$profile" != bare ] || die "Use $action with native or simulate."
        experiment "$@"
        exit 0
        ;;
    probe|replay)
        if [ "$profile" = bare ]; then use_engine "$@"; fi
        evidence "$@"
        exit 0
        ;;
    solve)
        if [ "$show_source" = no ]; then use_engine "$@"; fi
        case "$profile" in bare|native) die "Use the simulate profile for solve." ;; esac
        ;;
    check) check_route "$@" ;;
    run|call|*.hellfire)
        if [ "$routing" = yes ]; then use_engine "$@"; fi
        if [ "$json" = yes ]; then
            case "$action" in *.hellfire) use_engine "$@" ;; esac
            read_flags=yes
            for argument do
                shift
                if [ "$read_flags" = yes ] && [ "$argument" = --json ]; then
                    [ "$wire" = no ] || die "Duplicate --json option."
                    wire=yes
                else
                    if [ "$argument" = -- ]; then read_flags=no; fi
                    set -- "$@" "$argument"
                fi
            done
        fi
        ;;
    size)
        [ "$profile" != bare ] || die "Size reports require a linked executable."
        for argument do
            shift
            if [ "$argument" != --json ]; then set -- "$@" "$argument"; fi
        done
        ;;
    build|emit) ;;
    --json|--engine|--backend|--engine=*|--backend=*|fmt|verify|simulate|explore|shrink|trace|bench|report|lsp)
        use_engine "$@"
        ;;
    *) die "Unknown command '$action'. Run hellfire --help." ;;
esac
shift
case "$action" in *.hellfire) set -- "$action" "$@"; action=run; implicit=yes ;; esac
workspace
libraries=0
while [ "$#" -gt 0 ]; do
    case "$1" in
        --std) include_file "$root/std/core.hellfire"; shift ;;
        --with) [ "$#" -gt 1 ] || die "Expected a path after --with."; include_file "$2"; shift 2 ;;
        *) break ;;
    esac
done
[ "$#" -ge 1 ] || die "Expected a source file. Run hellfire --help."
input=$1
require_source_path "$input"
shift
mode=$action
entry=main
plan=""
horizon=-1
budget=-1
attempts=-1
algorithm=""
prove=no
output=""
format=""
max_bytes=-1
max_code=-1
max_growth=-1
against=""
map_file=""
strict=no
no_new_hosts=no
if [ "$action" = size ]; then map_file="$work/link.map"; fi
case "$action" in
    call)
        [ "$#" -ge 1 ] && [ -n "$1" ] && [ "$1" != - ] || die "Usage  hellfire call FILE FUNCTION [VALUE ...]"
        entry=$1
        shift
        ;;
    emit|build|size|solve)
        if [ "$action" = emit ] || [ "$profile" = bare ] || [ "$as_library" = yes ]; then entry=""; fi
        if [ "$profile" = simulate ]; then mode=package; fi
        seen=" "
        while [ "$#" -gt 0 ]; do
            case "$1" in
                --plan|--depth|--futures|--max-steps|--algorithm|--entry|--format|-o|--prove|--max-bytes|--max-code-bytes|--max-growth|--against|--report-size|--strict|--no-new-hosts)
                    case "$seen" in *" $1 "*) die "Duplicate $1 option." ;; esac
                    seen="$seen$1 " ;;
            esac
            case "$1" in
                --std) include_file "$root/std/core.hellfire"; shift ;;
                --with) [ "$#" -gt 1 ] || die "Expected a path after --with."; include_file "$2"; shift 2 ;;
                --plan|--depth|--futures|--max-steps|--algorithm|--entry|--format|-o|--max-bytes|--max-code-bytes|--max-growth|--against)
                    [ "$#" -ge 2 ] && [ -n "$2" ] || die "Expected a value after $1."
                    case "$1" in
                        --depth|--futures|--max-steps|--max-bytes|--max-code-bytes|--max-growth)
                            case "$2" in *[!0-9]*) die "InvalidLimit  Expected a nonnegative integer for $1." ;; esac ;;
                    esac
                    case "$1" in
                        --max-bytes|--max-code-bytes|--max-growth|--against)
                            { [ "$action" = size ] || [ "$action" = build ]; } && [ "$profile" != bare ] || die "Use $1 with size or a linked build."
                            if [ "$1" != --against ]; then validate_bytes "$1" "$2"; fi
                            map_file="$work/link.map"
                            case "$1" in
                                --max-bytes) max_bytes=$2 ;;
                                --max-code-bytes) max_code=$2 ;;
                                --max-growth) max_growth=$2 ;;
                                --against) against=$2 ;;
                            esac ;;
                        --plan) plan=$2; mode=package ;;
                        --depth) horizon=$2 ;;
                        --futures) budget=$2 ;;
                        --max-steps) attempts=$2 ;;
                        --algorithm) algorithm=$2 ;;
                        --entry) [ "$named_entry" = no ] || die "Choose one entry point."; entry=$2; named_entry=yes ;;
                        --format) format=$2 ;;
                        -o) [ "$action" = build ] || die "Use -o with build."; output=$2 ;;
                    esac
                    shift 2 ;;
                --prove) prove=yes; shift ;;
                --strict)
                    [ "$action" = build ] && [ "$profile" != bare ] || die "Use --strict with check or a hosted build."
                    strict=yes
                    shift ;;
                --no-new-hosts)
                    [ "$action" = build ] && [ "$profile" != bare ] && [ "$profile" != simulate ] || die "Use --no-new-hosts with check or a native build."
                    no_new_hosts=yes
                    shift ;;
                --no-alloc)
                    [ "$action" = build ] && [ -z "$variant" ] && [ "$platform" != windows-x64 ] &&
                        [ "$profile" != bare ] && [ "$profile" != simulate ] || die "Use --no-alloc with an ordinary ARM64 build."
                    [ "$#" -ge 2 ] || die "Expected a function after --no-alloc."
                    case "$2" in ""|*[!A-Za-z0-9_]*) die "Expected a function after --no-alloc." ;; esac
                    printf '%s\n' "$2" >>"$work/no-alloc"
                    shift 2 ;;
                --report-size)
                    [ "$action" = build ] && [ "$profile" != bare ] || die "Use --report-size with a linked build."
                    map_file="$work/link.map"
                    shift ;;
                --show-source) shift ;;
                -*) die "Unknown option '$1'." ;;
                *) [ "$action" = emit ] && [ -z "$entry" ] || die "Unexpected argument '$1'."; entry=$1; named_entry=yes; shift ;;
            esac
        done
        if [ "$max_growth" != -1 ] && [ -z "$against" ]; then die "Use --max-growth with --against."; fi
        if [ "$no_new_hosts" = yes ] && [ -z "$against" ]; then die "Use --no-new-hosts with --against."; fi
        if [ "$show_source" = yes ]; then
            [ "$named_entry" = no ] || [ "$as_library" = yes ] || die "A source listing includes every function. Remove --entry."
            [ "$prove" = no ] || die "Remove --show-source to run a proof."
        fi
        if [ "$action" = solve ]; then
            mode=solve
            [ "$attempts" != -1 ] || attempts=1000000
            [ "$algorithm" = "" ] || [ "$algorithm" = bfs ] || die "The optional source listing supports finite BFS plans."
        elif [ "$mode" = package ] && { [ "$profile" = bare ] || [ "$profile" = native ]; }; then
            die "Use --profile simulate to build a plan."
        elif [ "$named_entry" = yes ] && [ -n "$plan" ]; then
            die "Choose either --entry or --plan."
        elif [ -n "$variant" ] && [ "$mode" = package ]; then
            die "Use --variant with a native function."
        elif [ -z "$plan" ] && { [ "$horizon" != -1 ] || [ "$budget" != -1 ] || [ "$attempts" != -1 ] || [ -n "$algorithm" ] || [ "$prove" = yes ]; }; then
            die "Use --plan NAME to set search options."
        fi
        if [ -n "$format" ] && [ "$action" != build ]; then die "Use --format with build."; fi
        if [ "$action" = build ]; then
            if [ "$as_library" = yes ]; then
                [ -z "$against" ] || [ "$strict" = yes ] || [ "$no_new_hosts" = yes ] || [ -f "$work/no-alloc" ] || die "Size changes require a linked executable."
                [ "$max_code" = -1 ] && [ "$max_growth" = -1 ] || die "Objects accept --max-bytes only. Other size limits require a linked executable."
                case "$seen" in *" --report-size "*) die "Size reports require a linked executable." ;; esac
                map_file=""
            fi
            case "$format" in
                "") ;;
                flat|object) [ "$profile" = bare ] || die "Use --format $format with --profile bare." ;;
                *) die "Use --format flat or object for a bare build." ;;
            esac
            if [ -z "$output" ]; then
                [ "$input" != - ] || die "Specify an executable with -o FILE."
                output=${input%.hellfire}
                [ -n "$output" ] || die "Specify an executable with -o FILE."
                if [ "$platform" = windows-x64 ]; then
                    if [ "$as_library" = yes ]; then output=$output.obj; else output=$output.exe; fi
                elif [ "$as_library" = yes ]; then output=$output.o
                elif [ "$format" = flat ]; then output=$output.bin
                elif [ "$profile" = bare ]; then output=$output.o
                fi
            fi
            case "$output" in /*) ;; *) output="$PWD/$output" ;; esac
            [ ! -L "$output" ] && [ ! -d "$output" ] || die "Refusing to overwrite $output"
            if [ -e "$output" ]; then
                [ "$output" -ef "$input" ] && die "Output would overwrite the source."
                [ "$output" -ef "$root/build/hellfire" ] && die "Refusing to overwrite the standalone compiler."
                [ "$output" -ef "$compiler" ] && die "Use hellfire rebuild to replace the compiler."
                [ "$output" -ef "$root/build/hellfirec" ] && die "Refusing to overwrite the installed compiler."
                [ "$output" -ef "$bootstrap_compiler" ] && die "Refusing to overwrite the bootstrap compiler."
                [ "$output" -ef "$engine" ] && die "Use hellfire rebuild to replace the engine."
                [ "$output" -ef "$planner" ] && die "Use hellfire rebuild to replace the planner."
                [ "$output" -ef "$encoder" ] && die "Use hellfire rebuild to replace the encoder."
                if [ "$platform" = windows-x64 ]; then
                    file -b "$output" | grep -Eq '^(PE32\+ executable .*x86-64|Intel amd64 COFF object)' || die "Output already exists at $output"
                else
                    file -b "$output" | grep -Eq '^Mach-O 64-bit (executable|object) arm64' || die "Output already exists at $output"
                fi
            fi
        fi
        ;;
esac
case "$entry" in @*|'#'*|'!'*) die "Expected a function name." ;; esac
if [ "$variant" = reuse ] && [ -z "$entry" ]; then
    [ "$as_library" = no ] || die "Use --variant reuse with a single --library --entry NAME."
    entry=main
fi
if { [ "$platform" = windows-x64 ] || [ "$as_library" = yes ]; } && [ -n "$plan" ]; then die "This target needs native source."; fi
if [ "$#" -gt 0 ] && [ "$1" = -- ]; then shift; fi
[ -x "$compiler" ] || { "$driver" bootstrap >&2; }
compile_source "$@"
if [ "$mode" = package ]; then package; fi
case "$action" in
    emit) cat "$work/unit.s" ;;
    build|size)
        if [ "$action" = size ]; then
            size_name=${HELLFIRE_SIZE_NAME:-program}
            case "$size_name" in .|..|*/*) die "Invalid executable name." ;; esac
            mkdir "$work/measured"
            target="$work/measured/$size_name"
        else
            output_tmp=$(mktemp -d "$(dirname "$output")/.hellfire.XXXXXXXX")
            target="$output_tmp/$(basename "$output")"
        fi
        if [ "$platform" = windows-x64 ]; then
            windows_build "$target"
        elif [ "$as_library" = yes ]; then
            toolchain
            runtime
            assemble_program "$work/unit.s" "$target"
        elif [ "$profile" = bare ]; then
            if [ ! -x "$encoder" ]; then "$driver" rebuild >&2; fi
            "$encoder" "$work/unit.s" "$target" "${format:-object}" >/dev/null
        else
            toolchain
            runtime
            if [ "$mode" = package ]; then
                engine_link "$work/unit.s" "$target" gs_embedded "$map_file"
            else
                link "$work/unit.s" "$target" "$map_file"
            fi
        fi
        if [ -n "$map_file" ]; then
            size_report
            if [ "$action" = size ]; then exit 0; fi
        elif [ "$max_bytes" != -1 ]; then
            bytes=$(stat -f '%z' "$target")
            if [ "$bytes" -gt "$max_bytes" ]; then
                printf 'SizeLimit  Expected at most %s bytes, got %s.\n' "$max_bytes" "$bytes" >&2
                exit 1
            fi
        fi
        mv -f "$target" "$output"
        printf 'Built  %s\n' "$output"
        ;;
    run|call)
        toolchain
        runtime
        link "$work/unit.s" "$work/program"
        if [ "$wire" = yes ]; then
            status=0
            if [ ! -f "$work/input" ]; then : >"$work/input"; fi
            "$work/program" "$@" <"$work/input" >"$work/result" 2>"$work/diagnostic" || status=$?
            "$engine" @result --json "$work" "$status"
        else
            "$work/program" "$@"
        fi
        ;;
esac
