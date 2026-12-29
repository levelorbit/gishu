.subsections_via_symbols
.section __TEXT,__cstring,cstring_literals
Lclock_disagrees: .asciz "ClockMismatch  Result changed during measurement\n"
Lclock_failure: .asciz "ClockError  Timing or memory unavailable\n"

.text
.p2align 2
.macro clock_entry key, pairs, pointer
.globl _gi_clock_\key\()_\pointer
_gi_clock_\key\()_\pointer:
    mov x19, sp
    stp x29, x30, [sp, #-16]!
    mov x29, sp
    sub sp, sp, #2, lsl #12
    sub sp, sp, #256
    mov x20, sp
    stp x0, x1, [x20]
    stp x2, x3, [x20, #16]
    stp x4, x5, [x20, #32]
    stp x6, x7, [x20, #48]
.if \pairs > 4
    mov x26, x8
    add x8, x8, #15
    and x8, x8, #-16
    sub sp, sp, x8
.else
    add x26, x20, #256
.endif
    mov x22, #-20
    mov x24, #1
Lclock_sample\@:
    cmp x22, #0
    b.ge Lclock_start\@
    tst x22, #3
    b.ne Lclock_begin\@
Lclock_start\@:
    mov w0, #4
    bl _clock_gettime_nsec_np
    mov x23, x0
Lclock_begin\@:
    cmp x22, #0
    csinc x25, x24, xzr, ge
Lclock_trial\@:
.if \pairs > 4
    mov x8, #0
Lclock_copy\@:
    ldr x9, [x19, x8]
    str x9, [sp, x8]
    add x8, x8, #8
    cmp x8, x26
    b.lo Lclock_copy\@
.endif
.if \pairs > 0
    ldp x0, x1, [x20]
.endif
.if \pairs > 1
    ldp x2, x3, [x20, #16]
.endif
.if \pairs > 2
    ldp x4, x5, [x20, #32]
.endif
.if \pairs > 3
    ldp x6, x7, [x20, #48]
.endif
    bl _gi_clock_trial
    cmn x22, #20
    b.eq Lclock_first\@
.if \pointer
    mov x27, x0
    mov x1, x21
    bl _gi_borrow_equal
    cbz x0, Lclock_bad\@
    mov x0, x27
    bl _gi_drop
.else
    cmp x0, x21
    b.ne Lclock_bad\@
.endif
    subs x25, x25, #1
    b.ne Lclock_trial\@
    cmp x22, #0
    b.ge Lclock_elapsed\@
    add x8, x22, #1
    tst x8, #3
    b.ne Lclock_next\@
    mov w0, #4
    bl _clock_gettime_nsec_np
    subs x0, x0, x23
    csinc x0, x0, xzr, hi
    cmp x0, #2000
    b.hs Lclock_next\@
    mov x8, #64000
    udiv x9, x8, x0
    add x9, x9, #1
    mov x8, #4096
    cmp x9, x8
    csel x9, x9, x8, ls
    cmp x24, x9
    csel x24, x24, x9, hs
    b Lclock_next\@
Lclock_first\@:
    mov x21, x0
    b Lclock_next\@
Lclock_elapsed\@:
    mov w0, #4
    bl _clock_gettime_nsec_np
    subs x0, x0, x23
    b.le Lclock_error\@
.if \pairs > 4
    add x8, x20, #256
    str x0, [x8, x22, lsl #3]
.else
    str x0, [x26, x22, lsl #3]
.endif
Lclock_next\@:
    add x22, x22, #1
    cmp x22, #1000
    b.lt Lclock_sample\@
.if \pointer
    mov x0, x21
    bl _gi_drop
.endif
    mov w0, #0
    add x1, x20, #64
    bl _getrusage
    cbnz w0, Lclock_error\@
    ldr x21, [x20, #96]
    cmp x21, #0
    b.le Lclock_error\@
    mov x0, x24
    bl _gi_print_int
    mov x0, x21
    bl _gi_print_int
    mov x22, #0
.if \pairs > 4
    add x26, x20, #256
.endif
Lclock_print\@:
    ldr x0, [x26, x22, lsl #3]
    bl _gi_print_int
    add x22, x22, #1
    cmp x22, #1000
    b.lt Lclock_print\@
    mov w0, #0
    bl _exit
    brk #0
Lclock_bad\@:
    adrp x19, Lclock_disagrees@PAGE
    add x19, x19, Lclock_disagrees@PAGEOFF
    b Lclock_message\@
Lclock_error\@:
    adrp x19, Lclock_failure@PAGE
    add x19, x19, Lclock_failure@PAGEOFF
Lclock_message\@:
    mov x0, x19
    bl _strlen
    mov x2, x0
    mov x1, x19
    mov w0, #2
    bl _gi_write
    mov w0, #1
    bl _exit
    brk #0
.endm

.irp pairs,0,1,2,3,4
    clock_entry \pairs, \pairs, 0
    clock_entry \pairs, \pairs, 1
.endr
clock_entry stack, 5, 0
clock_entry stack, 5, 1
