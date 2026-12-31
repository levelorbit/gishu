.subsections_via_symbols
.globl _gi_argv
.zerofill __DATA,__bss,_gi_argv,16,3
.zerofill __DATA,__bss,_gi_interrupted,8,3

.text
.p2align 2
.globl _g_os_now
_g_os_now:
    mov w0, #6
    b _clock_gettime_nsec_np

.globl _g_os_peak
_g_os_peak:
    stp x29, x30, [sp, #-208]!
    mov x29, sp
    mov w0, #0
    add x1, sp, #16
    bl _getrusage
    ldr x8, [sp, #48]
    cmp w0, #0
    mov x9, #0x7fffffffffffffff
    csel x0, x8, x9, eq
    ldp x29, x30, [sp], #208
    ret

.globl _gi_interrupt
_gi_interrupt:
    adrp x8, _gi_interrupted@PAGE
    mov w9, #1
    str w9, [x8, _gi_interrupted@PAGEOFF]
    ret

.globl _g_os_cancelled
_g_os_cancelled:
    adrp x8, _gi_interrupted@PAGE
    ldr w0, [x8, _gi_interrupted@PAGEOFF]
    ret

.globl _g_os_same
_g_os_same:
    stp x29, x30, [sp, #-32]!
    mov x29, sp
    cmp x0, x1
    cset x8, eq
    stp x1, x8, [sp, #16]
    bl _gi_drop
    ldr x0, [sp, #16]
    bl _gi_drop
    ldr x0, [sp, #24]
    ldp x29, x30, [sp], #32
    ret

.globl _g_os_bucket
_g_os_bucket:
    stp x29, x30, [sp, #-32]!
    mov x29, sp
    cmp x1, #0
    b.gt 1f
    b _gi_bounds
1:
    lsr x8, x0, #4
    eor x8, x8, x8, lsr #13
    udiv x9, x8, x1
    msub x9, x9, x1, x8
    str x9, [sp, #16]
    bl _gi_drop
    ldr x0, [sp, #16]
    ldp x29, x30, [sp], #32
    ret

.globl _g_os_scalar
_g_os_scalar:
    stp x29, x30, [sp, #-32]!
    mov x29, sp
    add x8, sp, #32
    cmp x0, #128
    b.lo Lscalar_final
    cmp x0, #2048
    b.lo Lscalar_pair
    mov x9, #0xd800
    sub x9, x0, x9
    cmp x9, #2048
    b.lo Lscalar_bad
    cmp x0, #16, lsl #12
    b.lo Lscalar_three
    cmp x0, #272, lsl #12
    b.hs Lscalar_bad
    and w9, w0, #63
    orr w9, w9, #128
    strb w9, [x8, #-1]!
    lsr x0, x0, #6
    orr x0, x0, #0x10000
Lscalar_three:
    and w9, w0, #63
    orr w9, w9, #128
    strb w9, [x8, #-1]!
    lsr x0, x0, #6
    orr x0, x0, #0x800
Lscalar_pair:
    and w9, w0, #63
    orr w9, w9, #128
    strb w9, [x8, #-1]!
    lsr x0, x0, #6
    orr x0, x0, #0xc0
Lscalar_final:
    strb w0, [x8, #-1]!
    add x1, sp, #32
    sub x1, x1, x8
    mov x0, x8
    bl _gi_string
    ldp x29, x30, [sp], #32
    ret
Lscalar_bad:
    b _gi_utf8_boundary

.globl _g_os_sha
_g_os_sha:
    stp x29, x30, [sp, #-128]!
    mov x29, sp
    str x0, [sp, #16]
    ldr x1, [x0, #16]
    lsr x8, x1, #32
    cbz x8, 1f
    b _gi_overflow
1:
    add x0, x0, #32
    add x2, sp, #32
    bl _CC_SHA256
    ldr x0, [sp, #16]
    bl _gi_drop
    adrp x8, Lhex@PAGE
    add x8, x8, Lhex@PAGEOFF
    add x9, sp, #32
    add x0, sp, #64
    mov x10, x0
2:
    ldrb w11, [x9], #1
    lsr w12, w11, #4
    and w11, w11, #15
    ldrb w12, [x8, x12]
    ldrb w11, [x8, x11]
    strb w12, [x10], #1
    strb w11, [x10], #1
    cmp x9, x0
    b.ne 2b
    mov x1, #64
    bl _gi_string
    ldp x29, x30, [sp], #128
    ret

.globl _g_os_args
_g_os_args:
    stp x29, x30, [sp, #-48]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    stp x21, x22, [sp, #32]
    adrp x8, _gi_argv@PAGE
    add x8, x8, _gi_argv@PAGEOFF
    ldp x19, x20, [x8]
    bl _gi_empty
    mov x21, x0
    mov x22, #1
1:
    cmp x22, x19
    b.hs 2f
    ldr x0, [x20, x22, lsl #3]
    bl _strlen
    mov x1, x0
    ldr x0, [x20, x22, lsl #3]
    mov x2, #0
    bl _gi_checked_string
    mov x1, x0
    mov x0, x21
    mov x2, #1
    bl _gi_append
    mov x21, x0
    add x22, x22, #1
    b 1b
2:
    mov x0, x21
    ldp x21, x22, [sp, #32]
    ldp x19, x20, [sp, #16]
    ldp x29, x30, [sp], #48
    ret

.globl _g_os_print
_g_os_print:
    stp x29, x30, [sp, #-32]!
    mov x29, sp
    str x1, [sp, #16]
    ldr x2, [x1, #16]
    add x1, x1, #32
    bl _gi_write
    ldr x0, [sp, #16]
    bl _gi_drop
    mov x0, #0
    ldp x29, x30, [sp], #32
    ret

.globl _gi_c_path
_gi_c_path:
    stp x29, x30, [sp, #-32]!
    mov x29, sp
    str x0, [sp, #16]
    ldr x2, [x0, #16]
    add x0, x0, #32
    mov w1, #0
    bl _memchr
    cbnz x0, 1f
    ldr x8, [sp, #16]
    ldr x1, [x8, #16]
    add x0, x8, #32
    bl _strndup
    cbz x0, 1f
    ldp x29, x30, [sp], #32
    ret
1:
    adrp x0, Lfile@PAGE
    add x0, x0, Lfile@PAGEOFF
    mov x1, #Lfile_end-Lfile
    bl _gi_string
    bl _gi_fail
    brk #0

.globl _g_os_read
_g_os_read:
    stp x29, x30, [sp, #-48]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    str x21, [sp, #32]
    mov x19, x0
    ldr x8, [x0, #16]
    cmp x8, #1
    b.ne Lread_file
    ldrb w8, [x0, #32]
    cmp w8, #45
    b.ne Lread_file
    mov x0, #0
    bl _gi_read_text
    mov x21, x0
    b Lread_return
Lread_file:
    bl _gi_c_path
    mov x20, x0
    mov w1, #0
    bl _open
    mov w21, w0
    mov x0, x20
    bl _free
    tbnz w21, #31, Lbad_file
    mov w0, w21
    bl _gi_read_text
    mov x20, x0
    mov w0, w21
    bl _close
    mov x21, x20
Lread_return:
    mov x0, x19
    bl _gi_drop
    mov x0, x21
    ldr x21, [sp, #32]
    ldp x19, x20, [sp, #16]
    ldp x29, x30, [sp], #48
    ret
Lbad_file:
    adrp x0, Lfile@PAGE
    add x0, x0, Lfile@PAGEOFF
    mov x1, #Lfile_end-Lfile
    bl _gi_string
    mov x1, x19
    bl _gi_add_text
    bl _gi_fail
    brk #0

.globl _g_os_mkdir
_g_os_mkdir:
    stp x29, x30, [sp, #-32]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    mov x19, x0
    bl _gi_c_path
    mov x20, x0
    mov x0, x19
    bl _gi_drop
    mov x0, x20
    mov w1, #448
    bl _mkdir
    cmp w0, #0
    cset w19, eq
    mov x0, x20
    bl _free
    mov w0, w19
    ldp x19, x20, [sp, #16]
    ldp x29, x30, [sp], #32
    ret

.globl _g_os_save
_g_os_save:
    // Modes 0/1 are the public create/replace Bool. The driver's binary
    // publisher uses 2/3 for an object/executable, creating or replacing.
    stp x29, x30, [sp, #-256]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    stp x21, x22, [sp, #32]
    stp x23, x24, [sp, #48]
    stp x25, x26, [sp, #64]
    stp x27, x28, [sp, #80]
    mov x19, x0
    mov x20, x1
    mov x21, x2
    bl _gi_c_path
    mov x22, x0
    mov x23, #0
    mov w25, #0
    cbz x21, Lsave_temp
    tbnz x21, #1, Lsave_output
    mov x1, #0
    bl _realpath$DARWIN_EXTSN
    cbz x0, Lsave_return
    mov x24, x0
    mov x0, x22
    bl _free
    mov x22, x24
    mov x0, x22
    add x1, sp, #96
    bl _stat
    cbnz w0, Lsave_return
    b Lsave_regular
Lsave_output:
    // Never follow a symlink or replace a special file with a build.
    add x1, sp, #96
    bl _lstat
    cbz w0, Lsave_regular
    bl ___error
    ldr w8, [x0]
    cmp w8, #2
    b.eq Lsave_temp
    b Lsave_return
Lsave_regular:
    ldrh w8, [sp, #100]
    and w9, w8, #0xf000
    cmp w9, #8, lsl #12
    b.ne Lsave_return
    mov w9, #146
    tst w8, w9
    b.eq Lsave_return
Lsave_temp:
    mov x0, x22
    bl _strlen
    // Keep only the directory prefix so even a NAME_MAX destination
    // can be staged in the same directory.
    mov x24, x0
Lsave_dir:
    cbz x24, Lsave_prefix
    sub x8, x24, #1
    ldrb w9, [x22, x8]
    cmp w9, #47
    b.eq Lsave_prefix
    mov x24, x8
    b Lsave_dir
Lsave_prefix:
    add x0, x24, #17
    bl _malloc
    cbz x0, Lsave_return
    mov x23, x0
    mov x1, x22
    mov x2, x24
    bl _memcpy
    add x0, x23, x24
    adrp x1, Ltemp@PAGE
    add x1, x1, Ltemp@PAGEOFF
    mov x2, #17
    bl _memcpy
    mov x0, x23
    bl _mkstemp
    tbnz w0, #31, Lsave_return
    mov w24, w0
    add x26, x20, #32
    ldr x27, [x20, #16]
Lsave_write:
    cbz x27, Lsave_permissions
    mov x0, x24
    mov x1, x26
    mov x2, x27
    bl _write
    cbz x0, Lsave_abort
    tbnz x0, #63, Lsave_retry
    add x26, x26, x0
    sub x27, x27, x0
    b Lsave_write
Lsave_retry:
    bl ___error
    ldr w8, [x0]
    cmp w8, #4
    b.eq Lsave_write
    b Lsave_abort
Lsave_permissions:
    cbz x21, Lsave_sync
    mov w0, w24
    tbnz x21, #1, Lsave_output_mode
    ldrh w1, [sp, #100]
    and w1, w1, #511
    b Lsave_mode
Lsave_output_mode:
    mov w1, #384
    tbz x21, #0, Lsave_mode
    mov w1, #448
Lsave_mode:
    bl _fchmod
    cbnz w0, Lsave_abort
Lsave_sync:
    mov w0, w24
    bl _fsync
    cbnz w0, Lsave_abort
    mov w0, w24
    bl _close
    cbnz w0, Lsave_cleanup
    mov x0, x23
    mov x1, x22
    cbz x21, Lsave_link
    bl _rename
    cbnz w0, Lsave_cleanup
    mov w25, #1
    b Lsave_return
Lsave_link:
    bl _link
    cmp w0, #0
    cset w25, eq
    b Lsave_cleanup
Lsave_abort:
    mov w0, w24
    bl _close
Lsave_cleanup:
    mov x0, x23
    bl _unlink
Lsave_return:
    mov x0, x23
    bl _free
    mov x0, x22
    bl _free
    mov x0, x19
    bl _gi_drop
    mov x0, x20
    bl _gi_drop
    mov w0, w25
    ldp x27, x28, [sp, #80]
    ldp x25, x26, [sp, #64]
    ldp x23, x24, [sp, #48]
    ldp x21, x22, [sp, #32]
    ldp x19, x20, [sp, #16]
    ldp x29, x30, [sp], #256
    ret

.globl _g_os_line
_g_os_line:
    stp x29, x30, [sp, #-32]!
    mov x29, sp
    str x19, [sp, #16]
    sub sp, sp, #2, lsl #12
    mov x19, #0
1:
    mov w0, #0
    add x1, sp, x19
    mov x2, #1
    bl _read
    cmp x0, #1
    b.ne 2f
    ldrb w8, [sp, x19]
    add x19, x19, #1
    cmp w8, #10
    b.eq 2f
    cmp x19, #2, lsl #12
    b.lo 1b
2:
    mov x0, sp
    mov x1, x19
    mov x2, #0
    bl _gi_checked_string
    mov sp, x29
    ldr x19, [sp, #16]
    ldp x29, x30, [sp], #32
    ret

.globl _g_os_packet
_g_os_packet:
    stp x29, x30, [sp, #-48]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    str x21, [sp, #32]
    mov x19, x0
    mov x8, #0x4000000
    cmp x0, x8
    b.ls 1f
    b _gi_bounds
1:
    bl _malloc
    cbnz x0, 2f
    b _gi_memory
2:
    mov x20, x0
    mov x21, #0
3:
    cmp x21, x19
    b.eq 4f
    mov w0, #0
    add x1, x20, x21
    sub x2, x19, x21
    bl _read
    cmp x0, #0
    b.le 4f
    add x21, x21, x0
    b 3b
4:
    mov x0, x20
    mov x1, x21
    mov x2, #1
    ldr x21, [sp, #32]
    ldp x19, x20, [sp, #16]
    ldp x29, x30, [sp], #48
    b _gi_checked_string

.zerofill __DATA,__bss,_gi_wait_status,8,3
.globl _g_os_child_status
_g_os_child_status:
    adrp x8, _gi_wait_status@PAGE
    ldr w0, [x8, _gi_wait_status@PAGEOFF]
    ret

.globl _g_os_child
_g_os_child:
    stp x29, x30, [sp, #-32]!
    mov x29, sp
    bl _fork
    cmp w0, #0
    b.eq 3f
    b.lt 4f
    str w0, [sp, #16]
    mov w8, #-1
    str w8, [sp, #24]
1:
    ldr w0, [sp, #16]
    add x1, sp, #24
    mov w2, #0
    bl _waitpid
    tbz w0, #31, 2f
    bl ___error
    ldr w8, [x0]
    cmp w8, #4
    b.eq 1b
2:
    ldr w9, [sp, #24]
    adrp x8, _gi_wait_status@PAGE
    str w9, [x8, _gi_wait_status@PAGEOFF]
    mov w0, #0
    b 5f
3:
    mov w0, #1
    b 5f
4:
    b _gi_memory
5:
    ldp x29, x30, [sp], #32
    ret

.globl _g_os_done
_g_os_done:
    b __exit

.section __TEXT,__const
Lhex: .ascii "0123456789abcdef"
Lfile: .ascii "FileError  Cannot read "
Lfile_end:
Ltemp: .asciz ".hellfire.XXXXXX"

.zerofill __DATA,__bss,_gi_current,8,3
.text
.p2align 2
.globl _g_os_context
_g_os_context:
    stp x29, x30, [sp, #-16]!
    mov x29, sp
    adrp x8, _gi_current@PAGE
    ldr x9, [x8, _gi_current@PAGEOFF]
    str x0, [x8, _gi_current@PAGEOFF]
    mov x0, x9
    bl _gi_drop
    mov x0, #0
    ldp x29, x30, [sp], #16
    ret

.globl _g_os_current
_g_os_current:
    adrp x8, _gi_current@PAGE
    ldr x0, [x8, _gi_current@PAGEOFF]
    cbz x0, 1f
    b _gi_retain
1:
    mov x1, #0
    b _gi_string

.text
.p2align 2
.globl _g_os_info
_g_os_info:
    stp x29, x30, [sp, #-288]!
    mov x29, sp
    cbz x0, 1f
    adrp x0, Los_key@PAGE
    add x0, x0, Los_key@PAGEOFF
    b 2f
1:
    adrp x0, Lcpu_key@PAGE
    add x0, x0, Lcpu_key@PAGEOFF
2:
    mov x8, #255
    str x8, [sp, #16]
    add x1, sp, #32
    add x2, sp, #16
    mov x3, #0
    mov x4, #0
    bl _sysctlbyname
    cbnz w0, 3f
    ldr x1, [sp, #16]
    cbz x1, 3f
    sub x1, x1, #1
    add x0, sp, #32
    b 4f
3:
    adrp x0, Lunknown@PAGE
    add x0, x0, Lunknown@PAGEOFF
    mov x1, #7
4:
    bl _gi_string
    ldp x29, x30, [sp], #288
    ret
.section __TEXT,__cstring,cstring_literals
Los_key: .asciz "kern.osproductversion"
Lcpu_key: .asciz "machdep.cpu.brand_string"
Lunknown: .asciz "unknown"

.text
.p2align 2
.globl _g_os_open_input
_g_os_open_input:
    stp x29, x30, [sp, #-48]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    str x21, [sp, #32]
    mov x19, x0
    ldr x8, [x0, #16]
    cmp x8, #1
    b.ne 1f
    ldrb w9, [x0, #32]
    cmp w9, #45
    b.ne 1f
    adrp x8, ___stdinp@GOTPAGE
    ldr x8, [x8, ___stdinp@GOTPAGEOFF]
    ldr x20, [x8]
    b 2f
1:
    bl _gi_c_path
    mov x21, x0
    adrp x1, Lread_mode@PAGE
    add x1, x1, Lread_mode@PAGEOFF
    bl _fopen
    mov x20, x0
    mov x0, x21
    bl _free
    cbnz x20, 2f
    adrp x0, Lfile@PAGE
    add x0, x0, Lfile@PAGEOFF
    mov x1, #Lfile_end-Lfile
    bl _gi_string
    mov x1, x19
    bl _gi_add_text
    bl _gi_fail
    brk #0
2:
    mov x0, x19
    bl _gi_drop
    mov x0, x20
    ldr x21, [sp, #32]
    ldp x19, x20, [sp, #16]
    ldp x29, x30, [sp], #48
    ret

.globl _g_os_next_line
_g_os_next_line:
    stp x29, x30, [sp, #-48]!
    mov x29, sp
    str x0, [sp, #32]
    stp xzr, xzr, [sp, #16]
    mov x2, x0
    add x0, sp, #16
    add x1, sp, #24
    bl _getline
    tbnz x0, #63, 1f
    mov x1, x0
    ldr x0, [sp, #16]
    mov x2, #1
    ldp x29, x30, [sp], #48
    b _gi_checked_string
1:
    ldr x0, [sp, #16]
    bl _free
    ldr x0, [sp, #32]
    bl _ferror
    cbz w0, 2f
    adrp x0, Lstream_failure@PAGE
    add x0, x0, Lstream_failure@PAGEOFF
    mov x1, #Lstream_failure_end-Lstream_failure
    bl _gi_string
    bl _gi_fail
    brk #0
2:
    mov x0, #0
    mov x1, #0
    ldp x29, x30, [sp], #48
    b _gi_string

.globl _g_os_close_input
_g_os_close_input:
    adrp x8, ___stdinp@GOTPAGE
    ldr x8, [x8, ___stdinp@GOTPAGEOFF]
    ldr x8, [x8]
    cmp x0, x8
    b.ne 1f
    mov x0, #0
    ret
1:
    b _fclose
.section __TEXT,__const
Lread_mode: .asciz "r"
Lstream_failure: .ascii "DriverRead  Cannot read driver input."
Lstream_failure_end:

.text
.p2align 2
.globl _g_os_save_bytes
_g_os_save_bytes:
    stp x29, x30, [sp, #-32]!
    mov x29, sp
    str x0, [sp, #16]
    mov x0, x1
    mov x1, #0
    ldr x2, [x0, #16]
    bl _gi_byte_buffer
    mov x1, x0
    ldr x0, [sp, #16]
    mov x2, #0
    ldp x29, x30, [sp], #32
    b _g_os_save

// Consume a List<Int> and pack [start, start + size) into an owned
// byte buffer. This uses the Text header for release, without imposing
// UTF-8 on native code, object data or hash inputs.
.globl _gi_byte_buffer
_gi_byte_buffer:
    mov x3, #0
    b _gi_packed_buffer

// x3 selects unsigned 32-bit words (true) or bytes (false).
// The range is in elements. Only the buffer length is in bytes.
.globl _gi_packed_buffer
_gi_packed_buffer:
    stp x29, x30, [sp, #-80]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    stp x21, x22, [sp, #32]
    stp x23, x24, [sp, #48]
    str x25, [sp, #64]
    lsl x25, x3, #1
    mov x19, x0
    mov x20, x1
    mov x21, x2
    ldr x8, [x19, #16]
    cmp x20, x8
    b.hi Lbytes_invalid
    sub x8, x8, x20
    cmp x21, x8
    b.hi Lbytes_invalid
    cbz x25, 1f
    lsr x8, x21, #30
    cbz x8, 1f
    b _gi_overflow
1:
    lsl x0, x21, x25
    add x0, x0, #32
    bl _malloc
    cbnz x0, 1f
    b _gi_memory
1:
    mov x22, x0
    mov x8, #1
    stp x8, xzr, [x22]
    lsl x8, x21, x25
    stp x8, x8, [x22, #16]
    cbz x21, Lbytes_done
    add x23, x22, #32
    ldr x8, [x19, #8]
    mov x24, #8
    mov x9, #16
    cmp x8, #0
    csel x24, x24, x9, mi
    cmp w8, #2
    b.hs Lbytes_tree
    mov x14, x19
    mov x12, #0
    mov x13, x21
Lbytes_block:
    sub x10, x20, x12
    madd x10, x10, x24, x14
    add x10, x10, #32
    add x20, x20, x13
    sub x21, x21, x13
    cbz x25, Lbytes_flat
Lwords_flat:
    ldr x8, [x10]
    lsr x9, x8, #32
    cbnz x9, Lbytes_invalid
    str w8, [x23], #4
    add x10, x10, x24
    subs x13, x13, #1
    b.ne Lwords_flat
    b Lbytes_next
Lbytes_flat:
    ldr x8, [x10]
    cmp x8, #255
    b.hi Lbytes_invalid
    strb w8, [x23], #1
    add x10, x10, x24
    subs x13, x13, #1
    b.ne Lbytes_flat
Lbytes_next:
    cbz x21, Lbytes_done
Lbytes_tree:
    // Reuse the compiler's checked leaf spans, stopping at pending edits.
    // x12 is the span start, x13 the count and x14 the adjusted leaf base.
    mov x16, x19
    mov x17, x20
    bl _gi_tree_block
    cbz x13, Lbytes_override
    add x13, x13, x12
    sub x13, x13, x20
    cmp x13, x21
    csel x13, x13, x21, lo
    b Lbytes_block
Lbytes_override:
    cbz x25, 1f
    lsr x9, x16, #32
    cbnz x9, Lbytes_invalid
    str w16, [x23], #4
    b 2f
1:
    cmp x16, #255
    b.hi Lbytes_invalid
    strb w16, [x23], #1
2:
    add x20, x20, #1
    sub x21, x21, #1
    b Lbytes_next
Lbytes_invalid:
    b _gi_bounds
Lbytes_done:
    mov x0, x19
    bl _gi_drop
    mov x0, x22
    ldr x25, [sp, #64]
    ldp x23, x24, [sp, #48]
    ldp x21, x22, [sp, #32]
    ldp x19, x20, [sp, #16]
    ldp x29, x30, [sp], #80
    ret
