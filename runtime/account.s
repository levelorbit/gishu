.subsections_via_symbols
.text
.p2align 2
.globl _gi_count_start
_gi_count_start:
    stp x29, x30, [sp, #-80]!
    mov x29, sp
    stp x0, x1, [sp, #16]
    stp x2, x3, [sp, #32]
    stp x4, x5, [sp, #48]
    stp x6, x7, [sp, #64]
    bl _g_os_meter_start
    cbnz x0, 1f
    b meter_failed
1:
    ldp x0, x1, [sp, #16]
    ldp x2, x3, [sp, #32]
    ldp x4, x5, [sp, #48]
    ldp x6, x7, [sp, #64]
    ldp x29, x30, [sp], #80
    ret

.globl _gi_count_stop
_gi_count_stop:
    stp x29, x30, [sp, #-32]!
    mov x29, sp
    str x0, [sp, #16]
    bl _g_os_meter_stop
    tbz x0, #63, 1f
    b meter_failed
1:
    bl _gi_print_int
    bl _g_os_meter_bytes
    bl _gi_print_int
    bl _g_os_meter_heap
    bl _gi_print_int
    bl _g_os_meter_heap_bytes
    bl _gi_print_int
    ldr x0, [sp, #16]
    ldp x29, x30, [sp], #32
    ret
meter_failed:
    mov w0, #1
    bl _exit
    brk #0
