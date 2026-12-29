.subsections_via_symbols
.zerofill __DATA,__bss,measure_page,8,3
.set Lmeasure_size, 65536
.set Lmeasure_total, 262144

.section __TEXT,__cstring,cstring_literals
Lmeasure_sink: .asciz "/dev/null"

.text
.p2align 2
.globl _g_os_precise
_g_os_precise:
    mov w0, #4
    b _clock_gettime_nsec_np

.globl _g_os_executable_bytes
_g_os_executable_bytes:
    stp x29, x30, [sp, #-64]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    str x21, [sp, #32]
    mov x19, #-1
    str wzr, [sp, #48]
    mov x0, #0
    add x1, sp, #48
    bl __NSGetExecutablePath
    ldr w0, [sp, #48]
    cbz x0, Lsize_done
    bl _malloc
    cbz x0, Lsize_done
    mov x20, x0
    add x1, sp, #48
    bl __NSGetExecutablePath
    cbnz w0, Lsize_free
    mov x0, x20
    mov w1, #0
    bl _open
    tbnz w0, #31, Lsize_free
    mov w21, w0
    mov x1, #0
    mov w2, #2
    bl _lseek
    mov x19, x0
    mov w0, w21
    bl _close
Lsize_free:
    mov x0, x20
    bl _free
Lsize_done:
    mov x0, x19
    ldr x21, [sp, #32]
    ldp x19, x20, [sp, #16]
    ldp x29, x30, [sp], #64
    ret

.globl _g_os_measure_open
_g_os_measure_open:
    adrp x8, measure_page@PAGE
    ldr x9, [x8, measure_page@PAGEOFF]
    cbnz x9, Lopen_failed
    stp x29, x30, [sp, #-16]!
    mov x29, sp
    mov x0, #0
    mov x1, #Lmeasure_total
    mov w2, #3
    mov w3, #0x1001
    mov w4, #-1
    mov x5, #0
    bl _mmap
    ldp x29, x30, [sp], #16
    cmn x0, #1
    b.eq Lopen_failed
    adrp x8, measure_page@PAGE
    str x0, [x8, measure_page@PAGEOFF]
    mov x0, #1
    ret
Lopen_failed:
    mov x0, #0
    ret

.globl _g_os_measure_quiet
_g_os_measure_quiet:
    stp x29, x30, [sp, #-32]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    adrp x0, Lmeasure_sink@PAGE
    add x0, x0, Lmeasure_sink@PAGEOFF
    mov w1, #1
    bl _open
    mov w20, #0
    tbnz w0, #31, Lquiet_done
    mov w19, w0
    mov w1, #1
    bl _dup2
    tbnz w0, #31, Lquiet_close
    mov w0, w19
    mov w1, #2
    bl _dup2
    tbnz w0, #31, Lquiet_close
    mov w20, #1
Lquiet_close:
    cmp w19, #2
    b.ls Lquiet_done
    mov w0, w19
    bl _close
Lquiet_done:
    mov w0, w20
    ldp x19, x20, [sp, #16]
    ldp x29, x30, [sp], #32
    ret

.globl _g_os_measure_post
_g_os_measure_post:
    stp x29, x30, [sp, #-48]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    str x21, [sp, #32]
    mov x19, x1
    mov x20, #0
    cmp x0, #3
    b.hi Lsend_done
    adrp x8, measure_page@PAGE
    ldr x21, [x8, measure_page@PAGEOFF]
    cbz x21, Lsend_done
    add x21, x21, x0, lsl #16
    ldr x2, [x19, #16]
    mov x9, #Lmeasure_size
    sub x9, x9, #8
    cmp x2, x9
    b.hi Lsend_done
    add x0, x21, #8
    add x1, x19, #32
    bl _memcpy
    ldr x8, [x19, #16]
    str x8, [x21]
    mov x20, #1
Lsend_done:
    mov x0, x19
    bl _gi_drop
    mov x0, x20
    ldr x21, [sp, #32]
    ldp x19, x20, [sp, #16]
    ldp x29, x30, [sp], #48
    ret

.globl _g_os_measure_close
_g_os_measure_close:
    adrp x8, measure_page@PAGE
    ldr x0, [x8, measure_page@PAGEOFF]
    cbz x0, Lmeasure_closed
    str xzr, [x8, measure_page@PAGEOFF]
    mov x1, #Lmeasure_total
    b _munmap
Lmeasure_closed:
    ret

.globl _g_os_measure_result
_g_os_measure_result:
    mov x2, x0
    mov x0, #0
    mov x1, #0
    cmp x2, #3
    b.hi Lreceive_copy
    adrp x8, measure_page@PAGE
    ldr x0, [x8, measure_page@PAGEOFF]
    cbz x0, Lreceive_copy
    add x0, x0, x2, lsl #16
    ldr x1, [x0], #8
    mov x9, #Lmeasure_size
    sub x9, x9, #8
    cmp x1, x9
    csel x1, x1, xzr, ls
Lreceive_copy:
    b _gi_string
