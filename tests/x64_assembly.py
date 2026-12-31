"""Compare Hellfire's embedded runtime objects with LLVM assembly of each source."""

import os
import re
import shutil
import struct
import subprocess
import sys
import tempfile
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]


def string(table, pos):
    return table[pos:table.index(b'\0', pos)].decode()


class Object:
    def __init__(self):
        self.data = {name: bytearray() for name in ('code', 'constants', 'bss', 'unwind')}
        self.bases = {0: ('external', 0)}
        self.symbols = {}
        self.exports = {}
        self.relocations = {}

    def add(self, section, name, data):
        if not data:
            return
        if name.startswith('.text'):
            kind = 'code'
        elif name.startswith(('.rodata', '.rdata', '.xdata')):
            kind = 'constants'
        elif name.startswith('.bss'):
            kind = 'bss'
        elif name == '.pdata':
            kind = 'unwind'
        else:
            raise AssertionError(f'Unexpected runtime section {name}')
        dest = self.data[kind]
        if kind != 'unwind':
            dest.extend(bytes(-len(dest) % 16))
        self.bases[section] = kind, len(dest)
        dest.extend(data)

    def symbol(self, index, section, offset, name, public):
        if section not in self.bases:
            return
        kind, base = self.bases[section]
        address = (name if not section else kind, base + offset)
        self.symbols[index] = address
        if public:
            self.exports[name] = address

    def fix(self, section, offset, symbol, kind, addend):
        src, start = self.bases[section]
        target, base = self.symbols[symbol]
        key = src, start + offset
        assert key not in self.relocations
        self.relocations[key] = kind, target, base + addend


def elf(raw):
    obj = Object()
    pos = struct.unpack_from('<Q', raw, 40)[0]
    count, strings = struct.unpack_from('<HH', raw, 60)
    sections = [struct.unpack_from('<IIQQQQIIQQ', raw, pos + i * 64) for i in range(count)]

    def payload(i):
        _, kind, _, _, offset, size, *_ = sections[i]
        return bytes(size) if kind == 8 else raw[offset:offset + size]

    names = payload(strings)
    for i, (name, kind, flags, _, _, _, link, info, *_) in enumerate(sections):
        if flags & 2:
            obj.add(i, string(names, name), payload(i))
        if kind == 2:
            table = link
            records = payload(i)
    for index, (name, info, _, sec, offset, _) in enumerate(struct.iter_unpack('<IBBHQQ', records)):
        obj.symbol(index, sec, offset, string(payload(table), name), info >> 4 == 1)
    for i, (_, kind, _, _, _, _, _, info, *_) in enumerate(sections):
        if kind == 4:
            for offset, tag, addend in struct.iter_unpack('<QQq', payload(i)):
                code = {2: 'pc', 4: 'pc', 9: 'got', 41: 'got', 42: 'got'}[tag & 0xFFFFFFFF]
                obj.fix(info, offset, tag >> 32, code, addend)
    return obj


def coff(raw):
    obj = Object()
    count, _, symbols, size = struct.unpack_from('<HIII', raw, 2)
    strings = raw[symbols + size * 18:]
    fixes = []
    for i in range(1, count + 1):
        field, length, offset, table, n, flags = struct.unpack_from('<8s8xIII4xH2xI', raw, 20 + 40 * (i - 1))
        if field.startswith(b'/'):
            name = string(strings, int(field[1:].rstrip(b'\0')))
        else:
            name = field.rstrip(b'\0').decode()
        part = bytearray(length) if flags & 128 else bytearray(raw[offset:offset + length])
        for j in range(n):
            pos, sym, kind = struct.unpack_from('<IIH', raw, table + 10 * j)
            addend = struct.unpack_from('<i', part, pos)[0]
            part[pos:pos + 4] = bytes(4)
            assert 3 <= kind <= 9
            fixes.append((i, pos, sym, 'rva' if kind == 3 else 'pc', addend if kind == 3 else addend - kind))
        obj.add(i, name, part)
    index = 0
    while index < size:
        field, offset, section, storage, skip = struct.unpack_from('<8sIH2xBB', raw, symbols + index * 18)
        if field[:4] == bytes(4):
            name = string(strings, struct.unpack_from('<I', field, 4)[0])
        else:
            name = field.rstrip(b'\0').decode()
        obj.symbol(index, section, offset, name, storage == 2)
        index += 1 + skip
    for args in fixes:
        obj.fix(*args)
    return obj


def compare(name, got, ref):
    for kind, a in got.data.items():
        b = ref.data[kind]
        if a != b:
            pos = next((i for i, (x, y) in enumerate(zip(a, b)) if x != y), min(len(a), len(b)))
            raise AssertionError(f'{name} {kind} at {pos:#x}, {a[pos:pos+12].hex()} vs {b[pos:pos+12].hex()}')
    for kind in ('exports', 'relocations'):
        a, b = getattr(got, kind), getattr(ref, kind)
        if a != b:
            key = next(k for k in sorted(a.keys() | b.keys()) if a.get(k) != b.get(k))
            raise AssertionError(f'{name} {kind} at {key}, {a.get(key)} vs {b.get(key)}')
    print(f'PASS  {name}  {len(got.data["code"])} code bytes  {len(got.relocations)} relocations')


def unpack_block(data):
    size, = struct.unpack_from('<I', data)
    out = bytearray()
    pos = 4

    def length(n):
        nonlocal pos
        if n == 15:
            while True:
                add = data[pos]
                pos += 1
                n += add
                if add < 255:
                    break
        return n

    while pos < len(data):
        token = data[pos]
        pos += 1
        n = length(token >> 4)
        out.extend(data[pos:pos+n])
        pos += n
        if pos == len(data):
            assert len(out) == size
            return bytes(out)
        distance, = struct.unpack_from('<H', data, pos)
        pos += 2
        assert 0 < distance <= len(out)
        for _ in range(4 + length(token & 15)):
            out.append(out[-distance])
    raise AssertionError("Truncated LZ4 block")


def resources(path):
    image = path.read_bytes()
    start = image.index(b'GS7\x01')
    limit = start + struct.unpack_from('<Q', image, start - 8)[0]
    pos = start + 4
    result = {}
    while pos < limit:
        n, size = struct.unpack_from('<BI', image, pos)
        pos += 5
        name = image[pos:pos+n].decode()
        pos += n
        raw = image[pos:pos+size]
        if name.endswith('.lz4'):
            name = name[:-4]
            raw = unpack_block(raw)
        assert name not in result
        result[name] = raw
        pos += size
    assert pos == limit
    return result


def arm_variants(llvm, folder, original, packed):
    asm = folder / 'arm.s'
    obj = folder / 'arm.o'

    def assemble(prefix, source):
        asm.write_bytes(prefix + source)
        subprocess.run([llvm, '-triple=arm64-apple-darwin', '-filetype=obj', asm, '-o', obj], check=True)
        return obj.read_bytes()

    for pool in (b'', b'.set GS_ARENA, 1\n'):
        for width in (b'', b'.set Lchunk_bits, 6\n', b'.set Lchunk_bits, 9\n'):
            prefix = pool + width
            assert assemble(prefix, original) == assemble(prefix, packed), prefix
    print('PASS  All six ARM64 variant sources match the original LLVM objects')


def test(path, folder):
    bundle = resources(path)
    names = ('values.s', 'filter.s')
    original = b'\n'.join((ROOT / 'runtime' / name).read_bytes() for name in names)
    packed = b'\n'.join(bundle[name] for name in names)
    stripped = re.sub(rb'("(?:\\.|[^"\\])*")|//.*', rb'\1', original)
    assert packed == b'\n'.join(line.strip() for line in stripped.split(b'\n'))
    llvm = shutil.which('llvm-mc', path=os.getenv('LLVM_BIN'))
    if not llvm:
        print('SKIP  Runtime reference assembly requires llvm-mc')
        return
    if re.search(rb'^\s*(arm64|aarch64)\s+-', subprocess.check_output([llvm, '--version']), re.M):
        arm_variants(llvm, folder, original, packed)
    else:
        print('SKIP  LLVM lacks an ARM64 target')
    for target, triple, read in [('linux-x64', 'x86_64-linux-gnu', elf), ('windows-x64', 'x86_64-pc-windows-msvc', coff)]:
        for unit in ('x64', 'xhost', 'xmeasure', 'xmain'):
            name = f'{target}-{unit}.o'
            asm = ROOT / 'runtime' / target / (unit + '.s')
            output = folder / name
            subprocess.run([llvm, '-triple=' + triple, '-filetype=obj', asm, '-o', output], check=True)
            compare(name, read(bundle[name]), read(output.read_bytes()))


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as work:
        test(Path(sys.argv[1]), Path(work))
