"""Optional Darwin checks of the runtime assembler against independent tools."""

import hashlib
import os
import platform
import struct
import subprocess
import sys
import tempfile
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
SEED = "3a5e1c2bb083b1f08344b45fe61cffd8706e10d52801957505679639f719412a"
KINDS = {2: "call26", 3: "page21", 4: "pageoff12", 5: "gotpage21", 6: "gotpageoff12"}
FUNCTIONS = ("_g_", "_go_", "_gb_")


def reference(path, generated):
    """Normalize Mach-O sections, local labels and paired ADDEND relocations."""
    image = path.read_bytes()
    sections = {}
    numbering = {}
    bss = 0
    pos = 32
    for _ in range(struct.unpack_from("<I", image, 16)[0]):
        command, size = struct.unpack_from("<II", image, pos)
        if command == 25:  # LC_SEGMENT_64
            for index in range(struct.unpack_from("<I", image, pos + 64)[0]):
                item = pos + 72 + 80 * index
                name = image[item:item + 16].rstrip(b"\0").decode()
                address, length, offset, _, relocs, count = struct.unpack_from("<QQIIII", image, item + 32)
                numbering[index + 1] = (name, address)
                if name == "__bss":
                    bss = length
                else:
                    sections[name] = image[offset:offset + length]
                if name == "__text":
                    table = range(relocs, relocs + count * 8, 8)
                else:
                    assert count == 0
        if command == 2:  # LC_SYMTAB
            symbols, nsyms, strings = struct.unpack_from("<III", image, pos + 8)
        pos += size

    code = bytearray(sections["__text"])
    data = sections.get("__const", b"")
    bases = {"__text": (1, 0), "__const": (2, 0), "__cstring": (2, len(data)), "__bss": (4, 0)}
    data += sections.get("__cstring", b"")
    if generated:
        data += bytes(-len(data) % 8)
    external = {}
    targets = []
    for index in range(nsyms):
        string, flags, section, _, address = struct.unpack_from("<IBBHQ", image, symbols + index * 16)
        name = image[strings + string:image.index(0, strings + string)].decode()
        if section:
            segment, origin = numbering[section]
            number, base = bases[segment]
            target = (number, base + address - origin)
        else:
            target = (0, name)
        targets.append(target)
        if flags & 1 or name.startswith(FUNCTIONS):
            external[name] = (target, bool(flags & 1))

    fixes = {}
    addend = 0
    for pos in table:
        offset, bits = struct.unpack_from("<II", image, pos)
        kind, index = bits >> 28, bits & 0xFFFFFF
        if kind == 10:
            addend = (index ^ 0x800000) - 0x800000
            continue
        assert (bits >> 25) & 7 == 6 and (bits >> 24) & 1 == (kind in (2, 3, 5))
        section, dest = targets[index]
        if section:
            dest += addend
        else:
            assert addend == 0
        addend = 0
        if generated and kind == 2 and section == 1:
            # Final links can resolve branches within the generated code now.
            instruction, = struct.unpack_from("<I", code, offset)
            assert instruction in (0x14000000, 0x94000000) and (dest - offset) % 4 == 0
            struct.pack_into("<I", code, offset, instruction | ((dest - offset) // 4 & 0x3FFFFFF))
        else:
            assert offset not in fixes
            fixes[offset] = (KINDS[kind], section, dest)
    assert addend == 0
    return bytes(code), data, bss, external, fixes


def actual(work, name, generated):
    lines = subprocess.check_output(
        [work / "encode", name + ".s", name, str(generated).lower()], cwd=work, text=True
    ).splitlines()
    symbols, external, fixes = {}, {}, {}
    for line in lines:
        tag, *parts = line.split()
        if tag == "bss":
            size = int(parts[0])
        elif tag == "symbol":
            label, section, offset, public = parts
            assert label not in symbols
            symbols[label] = (int(section), int(offset) if int(section) else label)
            if public == "true" or label.startswith(FUNCTIONS):
                external[label] = (symbols[label], public == "true")
        else:
            assert tag == "fix"
            offset, kind, label, addend = parts
            section, dest = symbols[label]
            assert addend == "0" and int(offset) not in fixes
            fixes[int(offset)] = (kind, section, dest)
    return (work / (name + ".code")).read_bytes(), (work / (name + ".data")).read_bytes(), size, external, fixes


def compare(name, got, expected):
    for category, a, b in zip(("text", "data", "BSS", "symbols", "relocations"), got, expected):
        if a != b:
            if isinstance(a, bytes):
                pos = next((i for i, pair in enumerate(zip(a, b)) if pair[0] != pair[1]), min(len(a), len(b)))
                detail = f"at {pos:#x}, {a[pos:pos + 8].hex()} vs {b[pos:pos + 8].hex()}"
            elif isinstance(a, dict):
                key = next(k for k in a.keys() | b.keys() if a.get(k) != b.get(k))
                detail = f"{key}, {a.get(key)} vs {b.get(key)}"
            else:
                detail = f"{a} vs {b}"
            raise AssertionError(f"{name} {category} {detail}")
    print(f"PASS  {name}  {len(got[0]) // 4} instructions  {len(got[-1])} relocations")


def check(work, name, generated=False):
    apple = work / (name + ".o")
    compare(name, actual(work, name, generated), reference(apple, generated))
    if generated:
        native = work / (name + ".native.o")
        compare(native.name, reference(native, False), reference(apple, False))


def logical_masks():
    """Every 32- and 64-bit AArch64 logical immediate, including wraps."""
    rows = []
    for reg, width in (("x", 64), ("w", 32)):
        for period in (2, 4, 8, 16, 32, 64):
            if period > width:
                break
            block = (1 << period) - 1
            for ones in range(1, period):
                bits = (1 << ones) - 1
                for shift in range(period):
                    mask = ((bits << shift) | (bits >> (period - shift))) & block
                    mask *= ((1 << width) - 1) // block
                    rows.append(f"and {reg}7, {reg}8, #{mask:#x}\n")
                    rows.append(f"mov {reg}7, #{mask:#x}\n")
        # A negative spelling can encode as either MOVN or MOVZ at 32 bits.
        rows.append(f"mov {reg}7, #-65536\n")
    return "".join(rows).encode()


def test(work, seed):
    if not seed.is_file() or hashlib.sha256(seed.read_bytes()).hexdigest() != SEED:
        raise SystemExit("Expected the verified 0.6.0 macOS ARM64 hellfirec seed.")
    runtime = {p.stem: p.read_bytes() for p in (ROOT / "runtime").glob("*.s")}
    runtime["values"] += runtime.pop("filter")
    runtime["pooled"] = b".set GS_ARENA, 1\n" + runtime["values"]
    runtime["io"] = b".set GS_ENGINE, 1\n" + runtime["host"]
    runtime["masks"] = logical_masks()
    # Cached imports may repeat. Local calls with identical spellings need different displacements.
    runtime["rows"] = (
        b"\n  .subsections_via_symbols\n.text\n.globl _g_entry\n_g_entry:\n"
        b"  bl _gi_drop\n\n  bl _g_next\r\n"
        b"  .section __TEXT,__const\n.p2align 3\nliteral_table_a:\n.byte 5,6,7\n.text\n"
        b"adrp x12, literal_table_a@PAGE\nadd x12, x12, literal_table_a@PAGEOFF\n"
        b"bl _gi_drop\nbl _g_next\n  1:  \n  b.eq 1b\n_g_next:\nbl _g_next\nret"
    )
    for bits in (6, 9):
        for variant in ("values", "pooled"):
            runtime[f"{variant}-{bits}"] = f".set Lchunk_bits, {bits}\n".encode() + runtime[variant]

    sources = (ROOT / "tools" / "compiler.sources").read_text().splitlines()
    program = b"".join((ROOT / path).read_bytes() for path in sources)
    probe = program + (ROOT / "tests" / "arm_runtime.hellfire").read_bytes()
    runtime["encode"] = subprocess.check_output([seed, "-", "@qa_arm_runtime"], input=probe)
    runtime["gs_tool"] = subprocess.check_output([seed, "-", "@!gs_tool,gs_error"], input=program)
    for name, source in runtime.items():
        (work / (name + ".s")).write_bytes(source)
        subprocess.run(["xcrun", "as", "-arch", "arm64", name + ".s", "-o", name + ".o"], cwd=work, check=True)
    sdk = subprocess.check_output(["xcrun", "--show-sdk-path"], text=True).strip()
    subprocess.run(["xcrun", "ld", "-arch", "arm64", "-syslibroot", sdk, "-platform_version", "macos",
                    "14.0", "14.0", "-dead_strip", "-lSystem", "encode.o", "host.o", "values.o", "service.o",
                    "-o", "encode"], cwd=work, check=True)
    for name in sorted(runtime):
        check(work, name, name in ("encode", "gs_tool", "rows"))
    for bad in ("b missing", "ldr w0, [x1, x2, lsl #3]", "mov w4, #4294967296",
                "ldp x0, x0, [x1]", "ldp x0, x1, [x1], #8", "ldr x1, [x1], #8", "str w0, [x0, #4]!",
                "mov xzr, #0x3333333333333333", "and xzr, x3, #255", "orr xzr, x3, #255", "eor xzr, x3, #255",
                "and x3, x1, #5", ".if 1\nret", "ldp x9, x10, [sp, #4]", "tbz w7, #32, 1f\n1: ret"):
        (work / "bad.s").write_text(bad + "\n")
        result = subprocess.run([work / "encode", "bad.s", "bad", "false"], cwd=work, capture_output=True)
        assert result.returncode and b"UnsupportedInstruction" in result.stderr, (bad, result)
    prefix = runtime["rows"] + b"\n\n  "
    (work / "bad.s").write_bytes(prefix + b"b missing \r\n")
    result = subprocess.run([work / "encode", "bad.s", "bad", "true"], cwd=work, capture_output=True)
    row = prefix.count(b"\n") + 1
    expected = f"UnsupportedInstruction  ARM64 line {row}  Unresolved branch target 'missing'  b missing"
    assert result.returncode and result.stderr.decode().strip() == expected, result
    print("PASS  malformed ARM64 inputs rejected with original row numbers")


if __name__ == "__main__":
    if platform.system() != "Darwin" or platform.machine() != "arm64":
        sys.exit(77)
    if not __debug__:
        sys.exit("Run this check with Python assertions enabled.")
    if len(sys.argv) > 2:
        sys.exit("Usage  python3 tests/arm_runtime.py [path/to/0.6.0/hellfirec]")
    os.environ["MACOSX_DEPLOYMENT_TARGET"] = "14.0"
    seed = ROOT / "build" / "independence" / "seed"
    if len(sys.argv) == 2:
        seed = Path(sys.argv[1]).resolve()
    elif not seed.exists():
        seed = ROOT / "build" / "hellfirec"
    with tempfile.TemporaryDirectory(prefix="arm-runtime-") as directory:
        test(Path(directory), seed)
