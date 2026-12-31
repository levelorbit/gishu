#!/usr/bin/env python3
"""Use LLVM to compare Windows x64 unwind records with the linked instructions."""

import re
import subprocess
import sys


def instructions(path, *bounds):
    output = subprocess.check_output(["llvm-objdump", "-d", *bounds, path], text=True)
    code = {}
    for line in output.splitlines():
        match = re.match(r"\s*([0-9a-f]+):\s+((?:[0-9a-f]{2}\s+)+)(.*)", line)
        if match:
            pc = int(match[1], 16)
            instruction = " ".join(match[3].split("#")[0].split())
            code[pc] = (pc + len(match[2].split()), instruction)
    return code


def operation(instruction):
    push = re.fullmatch(r"pushq %(\w+)", instruction)
    if push:
        return "push_nonvol reg=" + push[1]
    allocation = re.fullmatch(r"subq \$(\w+), %rsp", instruction)
    if allocation:
        size = int(allocation[1], 0)
        kind = "large" if size > 128 else "small"
        return f"alloc_{kind} size={size}"
    save = re.fullmatch(r"mov(?:dqa|aps) %(xmm\d+), (\w+)?\(%rsp\)", instruction)
    if save:
        offset = int(save[2] or "0", 0)
        return f"save_xmm128 reg={save[1]}, offset={offset:#x}"
    if instruction.endswith(", %rsp") or instruction.startswith(("push", "pop", "<unknown>")):
        raise SystemExit(f"Unexpected stack operation {instruction}")
    return None


def verify(path):
    table = subprocess.check_output(["llvm-readobj", "--unwind", path], text=True)
    rows = table.split("RuntimeFunction {")[1:]
    if not rows:
        raise SystemExit(f"{path} has no x64 unwind records")
    code = instructions(path)
    previous_end = 0
    for row in rows:
        start, end, info = [int(v, 16) for v in re.findall(r"Address: \((0x\w+)\)", row)]
        stop = start + int(re.search(r"PrologSize: (\d+)", row)[1])
        if start < previous_end or start >= end or stop > end or info % 4:
            raise SystemExit(f"{path} has an invalid function range at {start:#x}")
        previous_end = end
        if start not in code:
            # A linear disassembly can decode alignment padding together with the first instruction.
            code.update(instructions(path, f"--start-address={start}", f"--stop-address={stop}"))
        pc = start
        expected = []
        while pc < stop:
            pc, instruction = code[pc]
            op = operation(instruction)
            if op:
                expected.append((pc - start, op))
        actual = [(int(off, 16), op.lower()) for off, op in re.findall(r"\b(0x\w+): (.*)", row)]
        if pc != stop or actual != expected[::-1]:
            raise SystemExit(f"{path} unwind mismatch at {start:#x}\n{actual}\nExpected {expected[::-1]}")
    print(f"PASS     {path} has {len(rows)} unwind records matching the x64 prologues")


if __name__ == "__main__":
    if len(sys.argv) < 2:
        raise SystemExit("Pass one or more Windows x64 executable paths.")
    for image in sys.argv[1:]:
        verify(image)
