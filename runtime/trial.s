.subsections_via_symbols
.zerofill __DATA,__bss,trial_peak,8,3
.text
.set Lcopy_stat_data, (1 << 1) | (1 << 3)
.set Lcopy_exclusive, (1 << 17) | (1 << 18) | (1 << 19)
.globl _g_os_copy_build
.p2align 2
_g_os_copy_build:
    stp x29, x30, [sp, #-48]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    stp x21, x22, [sp, #32]
    mov x19, x0
    mov x20, x1
    bl _gi_c_path
    mov x21, x0
    mov x0, x20
    bl _gi_c_path
    mov x22, x0
    mov x0, x19
    bl _gi_drop
    mov x0, x20
    bl _gi_drop
    mov x0, x21
    mov x1, x22
    mov x2, #0
    movz w3, #Lcopy_stat_data
    movk w3, #(Lcopy_exclusive >> 16), lsl #16
    bl _copyfile
    cmp w0, #0
    cset w19, eq
    mov x0, x21
    bl _free
    mov x0, x22
    bl _free
    mov x0, x19
    ldp x19, x20, [sp, #16]
    ldp x21, x22, [sp, #32]
    ldp x29, x30, [sp], #48
    ret

.p2align 2
.globl _g_os_trial_peak
_g_os_trial_peak:
    adrp x8, trial_peak@PAGE
    ldr x0, [x8, trial_peak@PAGEOFF]
    ret

.globl _g_os_trial
_g_os_trial:
    stp x29, x30, [sp, #-288]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    stp x21, x22, [sp, #32]
    stp x23, x24, [sp, #48]
    stp x25, x26, [sp, #64]
    mov x19, x0
    mov x20, x1
    mov x21, x2
    mov x22, x3
    mov x23, x4
    str x5, [sp, #88]
    mov x24, #-1
    adrp x8, trial_peak@PAGE
    str xzr, [x8, trial_peak@PAGEOFF]
    ldr x25, [x20, #16]
    cmp x25, #255
    b.hi Ltrial_finish
    bl _fork
    cbz w0, Ltrial_child
    tbnz w0, #31, Ltrial_finish
    mov w25, w0
    bl _g_os_precise
    mov x26, x0
Ltrial_wait:
    mov w0, w25
    add x1, sp, #80
    mov w2, #1
    add x3, sp, #96
    bl _wait4
    tbnz w0, #31, Ltrial_retry
    cbnz w0, Ltrial_result
    bl _g_os_cancelled
    cbnz x0, Ltrial_expired
    bl _g_os_precise
    sub x9, x0, x26
    cmp x9, x23
    b.hs Ltrial_expired
    ldr x8, [sp, #88]
    tbnz x8, #63, Ltrial_delay
    mov w0, w25
    mov w1, #0
    add x2, sp, #96
    bl _proc_pid_rusage
    cbnz w0, Ltrial_delay
    ldr x8, [sp, #160]
    ldr x9, [sp, #88]
    cmp x8, x9
    b.hs Ltrial_memory
Ltrial_delay:
    mov w0, #250
    bl _usleep
    b Ltrial_wait
Ltrial_retry:
    bl ___error
    ldr w8, [x0]
    cmp w8, #4
    b.eq Ltrial_wait
    b Ltrial_finish
Ltrial_expired:
    mov x24, #-2
    b Ltrial_terminate
Ltrial_memory:
    mov x24, #-3
Ltrial_terminate:
    mov w0, w25
    mov w1, #9
    bl _kill
Ltrial_reap:
    mov w0, w25
    add x1, sp, #80
    mov w2, #0
    bl _waitpid
    tbz w0, #31, Ltrial_finish
    bl ___error
    ldr w8, [x0]
    cmp w8, #4
    b.eq Ltrial_reap
    b Ltrial_finish
Ltrial_result:
    ldr x10, [sp, #128]
    adrp x8, trial_peak@PAGE
    str x10, [x8, trial_peak@PAGEOFF]
    ldr x9, [sp, #88]
    cmp x10, x9
    mov x24, #-3
    b.hs Ltrial_finish
    ldr w8, [sp, #80]
    and w9, w8, #127
    ubfx w10, w8, #8, #8
    add w8, w9, #128
    cmp w9, #0
    csel w24, w10, w8, eq
Ltrial_finish:
    mov x0, x19
    bl _gi_drop
    mov x0, x20
    bl _gi_drop
    mov x0, x21
    bl _gi_drop
    mov x0, x22
    bl _gi_drop
    mov x0, x24
    ldp x19, x20, [sp, #16]
    ldp x21, x22, [sp, #32]
    ldp x23, x24, [sp, #48]
    ldp x25, x26, [sp, #64]
    ldp x29, x30, [sp], #288
    ret
Ltrial_child:
    adrp x0, Ltrial_null@PAGE
    add x0, x0, Ltrial_null@PAGEOFF
    mov w1, #0
    bl _open
    mov w1, #0
    bl Ltrial_redirect
    mov x0, x21
    bl Ltrial_output
    mov w1, #1
    bl Ltrial_redirect
    mov x0, x22
    bl Ltrial_output
    mov w1, #2
    bl Ltrial_redirect
    sub sp, sp, #2064
    mov x0, x19
    bl _gi_c_path
    str x0, [sp]
    mov x26, #0
Ltrial_args:
    cmp x26, x25
    b.hs Ltrial_exec
    mov x0, x20
    mov x1, x26
    bl _gi_borrow_at
    bl _gi_c_path
    add x26, x26, #1
    str x0, [sp, x26, lsl #3]
    b Ltrial_args
Ltrial_exec:
    add x26, x26, #1
    str xzr, [sp, x26, lsl #3]
    ldr x0, [sp]
    mov x1, sp
    bl _execv
Ltrial_failed:
    mov w0, #127
    bl __exit
    brk #0
Ltrial_output:
    stp x29, x30, [sp, #-16]!
    mov x29, sp
    bl _gi_c_path
    mov w1, #0x701
    mov x8, #384
    str x8, [sp, #-16]!
    bl _open
    add sp, sp, #16
    ldp x29, x30, [sp], #16
    ret
Ltrial_redirect:
    tbnz w0, #31, Ltrial_failed
    cmp w0, w1
    b.eq Ltrial_ready
    stp x29, x30, [sp, #-32]!
    mov x29, sp
    str w0, [sp, #16]
    bl _dup2
    tbnz w0, #31, Ltrial_failed
    ldr w0, [sp, #16]
    bl _close
    ldp x29, x30, [sp], #32
Ltrial_ready:
    ret
.section __TEXT,__cstring,cstring_literals
Ltrial_null: .asciz "/dev/null"
