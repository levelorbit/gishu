.subsections_via_symbols

.macro diagnostic
    .section __TEXT,__const
$0:
    .byte 1f - 0f
0:
    .ascii $1
    .byte 10
1:
    .text
    adrp x0, $0@PAGE
    add x0, x0, $0@PAGEOFF
    b host_fault
.endm

.text
.p2align 2
.globl _gi_text_int
_gi_text_int:
    stp x29, x30, [sp, #-48]!
    mov x29, sp
    add x1, sp, #48
    bl _gi_decimal_bytes
    bl _gi_string
    ldp x29, x30, [sp], #48
    ret

.globl _gi_decimal_bytes
_gi_decimal_bytes:
    mov x8, x1
    mov x9, #10
    cmp x0, #0
    cneg x10, x0, lt
1:
    udiv x11, x10, x9
    msub x12, x11, x9, x10
    add x12, x12, #48
    strb w12, [x8, #-1]!
    mov x10, x11
    cbnz x10, 1b
    tbz x0, #63, 2f
    mov w9, #45
    strb w9, [x8, #-1]!
2:
    sub x1, x1, x8
    mov x0, x8
    ret

.section __TEXT,__const
.p2align 3
host_bool_text:
    .quad -1, 0, 5, 5
    .ascii "false"
    .p2align 3
    .quad -1, 0, 4, 4
    .ascii "true"
.text
.globl _gi_text_bool
_gi_text_bool:
    adrp x8, host_bool_text@PAGE
    add x8, x8, host_bool_text@PAGEOFF
    add x9, x8, #40
    cmp x0, #0
    csel x0, x8, x9, eq
    ret

.globl _gi_arg_int
_gi_arg_int:
    ldrb w9, [x0]
    cmp w9, #45
    cset x12, eq
    add x8, x0, x12
    mov x0, #0
    mov x9, #10
    mov x13, #0x7fffffffffffffff
    add x13, x13, x12
1:
    ldrb w10, [x8], #1
    sub w10, w10, #48
    cmp w10, #9
    b.hi Lbad_int
    umulh x11, x0, x9
    cbnz x11, Lbad_int
    mul x0, x0, x9
    adds x0, x0, x10
    b.cs Lbad_int
    cmp x0, x13
    b.hi Lbad_int
    ldrb w10, [x8]
    cbnz w10, 1b
    cmp x12, #0
    cneg x0, x0, ne
    ret
Lbad_int:
    diagnostic msg_integer, "Expected Int"

.globl _gi_arg_bool
_gi_arg_bool:
    stp x29, x30, [sp, #-32]!
    mov x29, sp
    str x0, [sp, #16]
    adrp x1, Ltrue@PAGE
    add x1, x1, Ltrue@PAGEOFF
    bl _strcmp
    cbz w0, 1f
    ldr x0, [sp, #16]
    adrp x1, Lfalse@PAGE
    add x1, x1, Lfalse@PAGEOFF
    bl _strcmp
    cbnz w0, Lbad_bool
    mov x0, #0
    b 2f
1:
    mov x0, #1
2:
    ldp x29, x30, [sp], #32
    ret
Lbad_bool:
    diagnostic msg_bool, "Expected Bool"

// A freshly packed, owned binary buffer already has a Text header.
// Validate it in place. Other callers pass 0 to borrow raw bytes, 1
// to consume an allocation, or a file descriptor + 1 in _gi_read_text.
// Bit 32 distinguishes service input (including stdin) from CLI arguments.
.globl _gi_checked_buffer
_gi_checked_buffer:
    ldr x1, [x0, #16]
    add x0, x0, #32
    mov x2, #-1
    b _gi_checked_string

.globl _gi_checked_string
_gi_checked_string:
    stp x29, x30, [sp, #-48]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    stp x21, x22, [sp, #32]
    mov x19, x0
    mov x20, x1
    mov x22, x2
    mov x8, #0
    b host_text

.globl _gi_read_text
_gi_read_text:
    stp x29, x30, [sp, #-48]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    stp x21, x22, [sp, #32]
    add x22, x0, #1
    orr x22, x22, #0x100000000
    mov x8, #1
    b host_text

.globl _gi_arg_text
_gi_arg_text:
    stp x29, x30, [sp, #-48]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    stp x21, x22, [sp, #32]
    mov x19, x0
    bl _strlen
    mov x20, x0
    mov x22, #0
    cmp x0, #1
    b.ne 1f
    ldrb w8, [x19]
    cmp w8, #45
    b.ne 1f
    mov x22, #1
1:
    mov x8, x22
    b host_text
host_text:
    cbz x8, Lvalidate
    mov x20, #0
    mov x21, #16384
    mov x0, x21
    bl _malloc
    cbz x0, Lallocation_failed
    mov x19, x0
Lread:
    sub w0, w22, #1
    add x1, x19, x20
    sub x2, x21, x20
    bl _read
    tbnz x0, #63, Lread_error
    cbz x0, Lvalidate
    add x20, x20, x0
    cmp x20, x21
    b.lo Lread
    tbnz x21, #62, Lallocation_failed
    lsl x21, x21, #1
    mov x0, x19
    mov x1, x21
    bl _realloc
    cbz x0, Lallocation_failed
    mov x19, x0
    b Lread
Lvalidate:
    mov x8, x19
    add x9, x19, x20
Lutf8:
    cmp x8, x9
    b.eq Lvalid
    ldrb w10, [x8], #1
    tbz w10, #7, Lutf8
    cmp w10, #194
    b.lo Linvalid_utf8
    cmp w10, #244
    b.hi Linvalid_utf8
    cmp x8, x9
    b.eq Linvalid_utf8
    ldrb w11, [x8]
    cmp w10, #224
    b.ne 1f
    cmp w11, #160
    b.lo Linvalid_utf8
1:
    cmp w10, #237
    b.ne 2f
    cmp w11, #160
    b.hs Linvalid_utf8
2:
    cmp w10, #240
    b.ne 3f
    cmp w11, #144
    b.lo Linvalid_utf8
3:
    cmp w10, #244
    b.ne 4f
    cmp w11, #144
    b.hs Linvalid_utf8
4:
    mov x12, #1
    cmp w10, #224
    cinc x12, x12, hs
    cmp w10, #240
    cinc x12, x12, hs
5:
    cmp x8, x9
    b.eq Linvalid_utf8
    ldrb w11, [x8], #1
    and w11, w11, #192
    cmp w11, #128
    b.ne Linvalid_utf8
    subs x12, x12, #1
    b.ne 5b
    b Lutf8
Lvalid:
    tbz x22, #63, Lcopy_valid
    sub x0, x19, #32
    b 1f
Lcopy_valid:
    mov x0, x19
    mov x1, x20
    bl _gi_string
    cbz x22, 1f
    mov x20, x0
    mov x0, x19
    bl _free
    mov x0, x20
1:
    ldp x21, x22, [sp, #32]
    ldp x19, x20, [sp, #16]
    ldp x29, x30, [sp], #48
    ret
Lallocation_failed:
    b _gi_memory
Linvalid_utf8:
.ifdef GS_ENGINE
    cbz x22, Lbad_argument_utf8
.else
    tbnz x22, #63, Lbad_argument_utf8
    tbz x22, #32, Lbad_argument_utf8
.endif
    adrp x0, Lfile_encoding@PAGE
    add x0, x0, Lfile_encoding@PAGEOFF
    mov x1, #Lencoding_end-Lfile_encoding
    bl _gi_string
    b _gi_fail
.section __TEXT,__const
Lfile_encoding: .ascii "FileError  stream did not contain valid UTF-8"
Lencoding_end:
.text
Lbad_argument_utf8:
    diagnostic msg_utf8, "InvalidUtf8"
Lread_error:
    bl ___error
    ldr w8, [x0]
    cmp w8, #4
    b.eq Lread
.ifndef GS_ENGINE
    tbz x22, #32, Lbad_argument_read
.endif
    adrp x0, Lfile_read@PAGE
    add x0, x0, Lfile_read@PAGEOFF
    mov x1, #Lread_end-Lfile_read
    bl _gi_string
    b _gi_fail
.section __TEXT,__const
Lfile_read: .ascii "FileError  Cannot read input."
Lread_end:
.text
.ifndef GS_ENGINE
Lbad_argument_read:
    diagnostic msg_read, "ReadError"
.endif

.globl _gi_print_int
_gi_print_int:
    stp x29, x30, [sp, #-48]!
    mov x29, sp
    mov w8, #10
    strb w8, [sp, #47]
    add x1, sp, #47
    bl _gi_decimal_bytes
    add x2, x1, #1
    mov x1, x0
    mov w0, #1
    bl host_write
    ldp x29, x30, [sp], #48
    ret

.globl _gi_print_bool
_gi_print_bool:
    cbz x0, 1f
    adrp x1, Ltrue_line@PAGE
    add x1, x1, Ltrue_line@PAGEOFF
    mov x2, #5
    b 2f
1:
    adrp x1, Lfalse_line@PAGE
    add x1, x1, Lfalse_line@PAGEOFF
    mov x2, #6
2:
    mov w0, #1
    b host_write

.ifndef GS_ENGINE
.globl _gi_fail
_gi_fail:
    mov w1, #2
    bl host_print_text
    mov w0, #1
    bl _exit
    brk #0
.endif

.globl _gi_print_text
_gi_print_text:
    mov w1, #1
    b host_print_text

host_print_text:
    stp x29, x30, [sp, #-32]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    mov x19, x0
    mov x20, x1
    mov x0, x20
    add x1, x19, #32
    ldr x2, [x19, #16]
    bl host_write
    mov x0, x20
    adrp x1, Lnewline@PAGE
    add x1, x1, Lnewline@PAGEOFF
    mov x2, #1
    bl host_write
    mov x0, x19
    bl _gi_drop
    ldp x19, x20, [sp, #16]
    ldp x29, x30, [sp], #32
    mov w0, #0
    ret

.globl _gi_write
_gi_write:
host_write:
    stp x29, x30, [sp, #-48]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    str x21, [sp, #32]
    mov x19, x0
    mov x20, x1
    mov x21, x2
Lwrite_next:
    cbz x21, Lwrite_done
    mov x0, x19
    mov x1, x20
    mov x2, x21
    bl _write
    cbz x0, Lwrite_error
    tbnz x0, #63, Lwrite_retry
    add x20, x20, x0
    sub x21, x21, x0
    b Lwrite_next
Lwrite_retry:
    bl ___error
    ldr w8, [x0]
    cmp w8, #4
    b.eq Lwrite_next
Lwrite_error:
    cmp w19, #2
    b.eq Lwrite_done
    diagnostic msg_write, "WriteError"
Lwrite_done:
    ldr x21, [sp, #32]
    ldp x19, x20, [sp, #16]
    ldp x29, x30, [sp], #48
    mov w0, #0
    ret

.globl _gi_arity
_gi_arity:
    diagnostic msg_arity, "Arity: wrong number of arguments"
.globl _gi_bounds
_gi_bounds:
    diagnostic msg_bounds, "Bounds"
.globl _gi_overflow
_gi_overflow:
    diagnostic msg_overflow, "Overflow"
.globl _gi_divide_zero
_gi_divide_zero:
    diagnostic msg_zero, "DivideByZero"
.globl _gi_utf8_boundary
_gi_utf8_boundary:
    diagnostic msg_boundary, "Utf8Boundary"
.globl _gi_unicode_error
_gi_unicode_error:
    diagnostic msg_unicode, "UnicodeError"
.globl _gi_memory
_gi_memory:
    diagnostic msg_memory, "OutOfMemory"
.globl _gi_stack
_gi_stack:
    diagnostic msg_stack, "StackLimit"

host_fault:
    ldrb w2, [x0]
    add x1, x0, #1
    mov w0, #2
    bl host_write
    mov w0, #1
    bl _exit
    brk #0

.section __TEXT,__cstring,cstring_literals
Ltrue: .asciz "true"
Lfalse: .asciz "false"
Ltrue_line: .asciz "true\n"
Lfalse_line: .asciz "false\n"
Lnewline: .asciz "\n"
