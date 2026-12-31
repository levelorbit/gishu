.subsections_via_symbols
.text
.p2align 2
.globl _main
_main:
    stp x29, x30, [sp, #-32]!
    mov x29, sp
    str x28, [sp, #16]
    sub x28, sp, #1536, lsl #12
    adrp x8, _gi_argv@PAGE
    add x8, x8, _gi_argv@PAGEOFF
    mov w0, w0
    stp x0, x1, [x8]
    mov w0, #2
    adrp x1, _gi_interrupt@PAGE
    add x1, x1, _gi_interrupt@PAGEOFF
    bl _signal
    bl _g_gs_tool
    ldr x28, [sp, #16]
    ldp x29, x30, [sp], #32
    ret

.globl _gi_fail
_gi_fail:
    bl _g_gs_error
    // Let the driver release any outstanding temporary files.
    bl _exit
    brk #0
