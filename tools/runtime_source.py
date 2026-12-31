"""Produce reviewable AT&T sources from the freestanding x64 runtime reference."""

from pathlib import Path
import re
import sys


def normalize(path: Path, windows: bool) -> str:
    # Each input section has its own reachability boundary. Keep the sections
    # distinct even for pooled constants and drop debug-only metadata.
    literals = {}
    sections = 0
    out = []
    for line in path.read_text().splitlines():
        words = line.strip().split(None, 1)
        if not words:
            continue
        op, arg = words[0], words[1] if len(words) > 1 else ''
        if op in ('.file', '.size', '.type', '.def', '.scl', '.endef', '.hidden',
                  '.seh_startepilogue', '.seh_endepilogue', '@feat.00', '#APP', '#NO_APP'):
            continue
        if op.startswith('.Lfunc_end'):
            continue
        if op == '.section':
            if arg.strip('"').startswith(('.debug$', '.note.')):
                break
            kind = arg.split(',')[0].split('.')[1].split('$')[0]
            flags = ({'text': 'xr', 'rdata': 'dr', 'bss': 'bw'} if windows else
                     {'text': 'ax', 'rodata': 'a', 'bss': 'aw'})[kind]
            sep = '$' if windows else '.'
            arg = f'.{kind}{sep}{sections:03d},"{flags}"'
            if not windows and kind == 'bss':
                arg += ',@nobits'
            if out:
                out.append('')
            sections += 1
        if op == '.globl' and arg.startswith(('@feat.00', '"', '__xmm@')):
            continue
        if op == '.p2align':
            arg = arg.split(',')[0]
        if op.endswith(':'):
            out.append(op)
            continue
        elif op in ('rex64', 'rep'):
            arg = ' '.join(arg.split())
        out.append('\t' + op + ('\t' + arg if arg else ''))
    # COFF constant names encode literal bytes. Local labels avoid collisions
    # between translation units without relying on COMDAT deduplication.
    def local(match):
        return literals.setdefault(match[0], f'.Lconst{len(literals)}')
    return re.sub(r'"\?\?_[^"\n]*"|__xmm@[0-9a-fA-F]+', local, '\n'.join(out) + '\n')


if __name__ == '__main__':
    source = Path(sys.argv[1])
    target = Path(sys.argv[2])
    target.write_text(normalize(source, target.parent.name == 'windows-x64'))
