fn qa_arm_bytes(name: Text, assembly: Text, expected: List<Int>) -> Bool {
    actual = arm_encode(assembly)
    if len(actual) != len(expected) {
        fail("EncoderFailed  " + name + " emitted " + text(len(actual)) + " bytes, expected " + text(len(expected)))
    }
    var i = 0
    while i < len(actual) {
        if actual[i] != expected[i] {
            fail("EncoderFailed  " + name + " byte " + text(i) + " was " + text(actual[i]) + ", expected " + text(expected[i]))
        }
        set i = i + 1
    }
    return true
}

fn qa_arm_u32(bytes: List<Int>, offset: Int) -> Int {
    return bytes[offset] + bytes[offset + 1] * 256 + bytes[offset + 2] * 65536 + bytes[offset + 3] * 16777216
}

fn qa_arm_object() -> Bool {
    first = ".subsections_via_symbols\n.text\n.globl _g_start\n_g_start:\nbl _g_end\nb _gi_overflow\n"
    last = ".globl _g_end\n_g_end:\nbl _g_start\nret\n_gi_overflow:\nbrk #1\n"
    bytes = arm_object(first + last)
    if qa_arm_u32(bytes, 0) != 4277009103 or qa_arm_u32(bytes, 4) != 16777228 or qa_arm_u32(bytes, 12) != 1 or qa_arm_u32(bytes, 24) != 8192 {
        fail("EncoderFailed  Expected a 64-bit ARM Mach-O object with removable functions")
    }
    code = qa_arm_u32(bytes, 152)
    relocations = qa_arm_u32(bytes, 160)
    symbols = qa_arm_u32(bytes, 216)
    if qa_arm_u32(bytes, 164) != 3 or qa_arm_u32(bytes, code) != 2483027968 or qa_arm_u32(bytes, code + 4) != 335544320 {
        fail("EncoderFailed  Cross-function branches must be relocated by the linker")
    }
    expected = [8, 754974721, 4, 754974720, 0, 754974722]
    var i = 0
    while i < len(expected) {
        if qa_arm_u32(bytes, relocations + i * 4) != expected[i] {
            fail("EncoderFailed  Branch relocation word " + text(i))
        }
        set i = i + 1
    }
    if bytes[symbols + 4] != 14 or bytes[symbols + 20] != 15 or bytes[symbols + 36] != 15 or qa_arm_u32(bytes, symbols + 8) != 16 {
        fail("EncoderFailed  A private trap and two exported functions must be distinct symbols")
    }
    return true
}

fn qa_arm_hosted() -> Bool {
    program = analyze(scan("fn main() -> Text { return \"🌱\" }"))
    bytes = arm_native_object(compile_native(program, "main"))
    data = qa_arm_u32(bytes, 232)
    if qa_arm_u32(bytes, 96) != 2 or qa_arm_u32(bytes, 224) != 36 or data % 8 != 0 {
        fail("EncoderFailed  Expected a separate aligned literal section")
    }
    if qa_arm_u32(bytes, data + 16) != 4 or bytes[data + 32] != 240 or bytes[data + 33] != 159 or bytes[data + 34] != 140 or bytes[data + 35] != 177 {
        fail("EncoderFailed  Unicode literal metadata or bytes changed")
    }
    var pc = qa_arm_u32(bytes, 160)
    end = pc + qa_arm_u32(bytes, 164) * 8
    var page = 0
    var pageoff = 0
    while pc < end {
        kind = bytes[pc + 7]
        if kind == 61 {
            set page = page + 1
        } else if kind == 76 {
            set pageoff = pageoff + 1
        } else if kind != 45 {
            fail("EncoderFailed  Unexpected hosted relocation kind")
        }
        set pc = pc + 8
    }
    if page != 1 or pageoff != 1 or qa_arm_u32(bytes, 340) == 0 {
        fail("EncoderFailed  Missing text address relocations or runtime imports")
    }
    key = ".subsections_via_symbols\n.text\n.globl _g_read\n_g_read:\n"
    address_load = native_address(native_table_bytes([255, 17, 93], 0), 11)
    raw = arm_native_object(key + address_load + "ldrb w0, [x11, x0]\nret\n")
    offset = qa_arm_u32(raw, 232)
    if qa_arm_u32(raw, 224) != 3 or offset % 8 != 0 or raw[offset] != 255 or raw[offset + 1] != 17 or raw[offset + 2] != 93 {
        fail("EncoderFailed  Private tables must contain only their indexed bytes")
    }
    start = qa_arm_u32(raw, 152)
    if qa_arm_u32(raw, start) != 2415919115 or qa_arm_u32(raw, start + 4) != 2432696683 {
        fail("EncoderFailed  Literal relocations must preserve the destination register")
    }
    return true
}

fn gs_encoder_tests() -> Text {
    sum = bare_assembly(analyze(scan("fn main(x: Int, y: Int) -> Int { return x + y }")), "main")
    addition = qa_arm_bytes("checked addition", sum, [
        0, 0, 1, 171, 71, 0, 0, 84, 2, 0, 0, 20, 192, 3, 95, 214, 32, 0, 32, 212
    ])
    rem = bare_assembly(analyze(scan("fn main(x: Int, y: Int) -> Int { return x % y }")), "main")
    remainder = qa_arm_bytes("signed remainder and traps", rem, [
        65, 0, 0, 181, 10, 0, 0, 20, 63, 4, 0, 177, 129, 0, 0, 84,
        233, 3, 0, 235, 71, 0, 0, 84, 4, 0, 0, 20, 9, 12, 193, 154,
        32, 129, 1, 155, 192, 3, 95, 214, 32, 0, 32, 212, 64, 0, 32, 212
    ])
    numeric = "_g_entry:\n1:\nb.eq 1b\nb.ne 2f\n1:\ncbz x4, 1b\ncbnz x3, 1f\n2:\nb 2b\n1:\n"
    calls = "bl _g_forward\nret\n.p2align 2\n.globl _g_forward\n_g_forward:\nbl _g_entry\nret\n"
    branches = qa_arm_bytes("local labels and calls", numeric + calls, [
        0, 0, 0, 84, 97, 0, 0, 84, 4, 0, 0, 180, 67, 0, 0, 181,
        0, 0, 0, 20, 2, 0, 0, 148, 192, 3, 95, 214, 249, 255, 255, 151,
        192, 3, 95, 214
    ])
    frame = "stp x29, x30, [sp, #-16]!\nmov x29, sp\ncmp x0, #3\nb.lo 1f\nb _gi_bounds\n1:\n"
    address = "sub x9, x29, #16\nmov x1, #16\nmul x0, x0, x1\nsub x9, x9, x0\nldr x0, [x9]\n"
    leave = "mov sp, x29\nldp x29, x30, [sp], #16\nret\n_gi_bounds:\nbrk #3\n"
    indexed = qa_arm_bytes("checked stack addressing", frame + address + leave, [
        253, 123, 191, 169, 253, 3, 0, 145, 31, 12, 0, 241, 67, 0, 0, 84,
        9, 0, 0, 20, 169, 67, 0, 209, 1, 2, 128, 210, 0, 124, 1, 155,
        41, 1, 0, 203, 32, 1, 64, 249, 191, 3, 0, 145, 253, 123, 193, 168,
        192, 3, 95, 214, 96, 0, 32, 212
    ])
    loads = qa_arm_bytes("indexed table loads", "ldrb w0, [x1, x2]\nldrsb x3, [x4, x5]\nldrh w6, [x7, x8, lsl #1]\nldrsh x9, [x10, x11, lsl #1]\nldr w12, [x13, x14, lsl #2]\nldrsw x15, [x16, x17, lsl #2]\nldr x0, [x1, x2, lsl #3]\n", [
        32, 104, 98, 56, 131, 104, 165, 56, 230, 120, 104, 120, 73, 121, 171, 120,
        172, 121, 110, 184, 15, 122, 177, 184, 32, 120, 98, 248
    ])
    staging = qa_arm_bytes("pre-indexed stack stores", "stp x0, x7, [sp, #-32]!\nstp x3, x23, [sp, #-512]!\nstr x20, [sp, #-256]!\nstr x3, [sp, #-48]!\n", [
        224, 31, 190, 169, 227, 95, 160, 169, 244, 15, 16, 248, 227, 15, 29, 248
    ])
    restoring = qa_arm_bytes("post-indexed stack loads", "ldp x19, x20, [sp], #16\nldp x21, x22, [sp], #496\nldp x1, x28, [sp], #504\nldp x0, x7, [sp], #-512\n", [
        243, 83, 193, 168, 245, 91, 223, 168, 225, 243, 223, 168, 224, 31, 224, 168
    ])
    compact = IrAllocation([], 80, true)
    limit = IrAllocation([], 81, true)
    wide = IrAllocation([], 83, true)
    if not native_has(ir_frame(compact, false), "ldr x27, [sp, #64]\nldp x19, x20, [sp], #496\nldp x29, x30, [sp], #16") {
        fail("EncoderFailed  Restore saved registers before releasing the frame")
    }
    if not native_has(ir_frame(limit, true), "stp x19, x20, [sp, #-512]!") or not native_has(ir_frame(limit, false), "add sp, sp, #512") or not native_has(ir_frame(wide, true), "sub sp, sp, #528") {
        fail("EncoderFailed  The negative and positive pair offsets have different limits")
    }
    checked_stack = qa_arm_bytes("compare stack pointer", "cmp sp, x28\ncmp sp, x0\n", [255, 99, 60, 235, 255, 99, 32, 235])
    counted = qa_arm_bytes("conditional increments", "cinc x0, x9, ne\ncinc x14, x19, gt\n", [32, 5, 137, 154, 110, 214, 147, 154])
    shifted = qa_arm_bytes("scaled table steps", "sub x0, x1, x0, lsl #4\nadd x2, x10, x12, lsl #33\n", [32, 16, 0, 203, 66, 133, 12, 139])
    divide = qa_arm_bytes("constant division", "umulh x9, x3, x9\nasr x9, x9, #62\nadd x4, x9, x15, lsr #63\n", [105, 124, 201, 155, 41, 253, 126, 147, 36, 253, 79, 139])
    object = qa_arm_object()
    hosted = qa_arm_hosted()
    return "PASS  ARM64 scalar operations, traps, branches, calls, stack addressing and Mach-O objects"
}
