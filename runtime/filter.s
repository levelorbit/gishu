// Keep the first block of matches on the stack. A miss returns the shared
// empty list, and a short result needs just one exact-size allocation.
.section __TEXT,__text,regular,pure_instructions
.globl _gi_borrow_filter
.p2align 2
_gi_borrow_filter:
    mov x2, #0
    mov x9, #128
    b values_filter

// Zero capacity counts hits in x23 without staging or allocating rows.
.globl _gi_borrow_filter_count
.p2align 2
_gi_borrow_filter_count:
    mov x9, #0
    b values_filter

// x2 is a borrowed list of row indices. Keep duplicates and the caller's
// order, and check each index even for an empty query.
.globl _gi_borrow_filter_rows
.p2align 2
_gi_borrow_filter_rows:
    mov x9, #128
    b values_filter

values_filter:
    cmp x2, #0
    csel x8, x0, x2, eq
    ldr x8, [x8, #16]
    cbnz x8, 1f
    cbnz x9, 2f
    mov x0, #0
    ret
2:
    b _gi_empty
1:
    values_enter
    stp x25, x26, [sp, #-16]!
    sub sp, sp, #1040
    str x27, [sp, #1032]
    mov x27, x2
    mov x19, x0
    mov x20, x1
    mov x21, #0
    mov x22, x8
    mov x23, #0
    mov x24, sp
    mov x25, x9
    ldr x26, [x1, #16]
    cbz x27, 1f
    cbz x26, L_filter_subset
    cmp x26, #8
    b.hi L_filter_subset
    ldr x8, [x27, #8]
    mov x9, #Lpacked
    cmp x8, x9
    b.ne L_filter_subset
    ldr w8, [x19, #8]
    cmp w8, #2
    b.hs L_filter_subset
    b L_filter_letters
1:
    cbz x26, L_filter_all
    ldr w8, [x19, #8]
    cmp w8, #2
    b.hs L_filter_tree
    cmp x26, #8
    b.hi L_filter_many
// Each lane is a candidate start. The last vector can overlap the one
// before it and never reads past the end of the string.
L_filter_letters:
    ldrb w12, [x20, #32]
    dup v0.16b, w12
    cmp x26, #1
    b.eq L_filter_loaded
    sub x3, x26, #1
    add x8, x20, #32
    ldrb w13, [x8, x3]
    dup v1.16b, w13
L_filter_loaded:
    cbnz x23, L_filter_store
L_filter_flat:
    mov x8, x21
    cbz x27, 1f
    add x8, x27, x21, lsl #3
    ldr x8, [x8, #32]
    ldr x9, [x19, #16]
    cmp x8, x9
    b.hs L_filter_bounds
    str x8, [sp, #1024]
1:
    add x8, x19, x8, lsl #4
    ldr x8, [x8, #32]
    ldr x9, [x8, #16]
    add x8, x8, #32
    cmp x26, #1
    b.ne L_filter_word
    cmp x9, #32
    b.lo L_filter_double
    add x10, x8, x9
    sub x10, x10, #32
L_filter_stride:
    ldp q1, q2, [x8]
    add x9, x8, #32
    cmp x9, x10
    csel x9, x9, x10, lo
    ldp q3, q4, [x9]
    cmeq v1.16b, v0.16b, v1.16b
    cmeq v2.16b, v0.16b, v2.16b
    cmeq v3.16b, v0.16b, v3.16b
    cmeq v4.16b, v0.16b, v4.16b
    orr v1.16b, v1.16b, v2.16b
    orr v3.16b, v3.16b, v4.16b
    orr v1.16b, v1.16b, v3.16b
    shrn v1.8b, v1.8h, #4
    fmov x11, d1
    cbnz x11, L_filter_hit
    cmp x9, x10
    b.eq L_filter_next
    add x8, x9, #32
    cmp x8, x10
    csel x8, x8, x10, lo
    b L_filter_stride
L_filter_double:
    cmp x9, #16
    b.lo L_filter_short
    add x10, x8, x9
    sub x10, x10, #16
    ldr q1, [x8]
    ldr q2, [x10]
    cmeq v1.16b, v0.16b, v1.16b
    cmeq v2.16b, v0.16b, v2.16b
    orr v1.16b, v1.16b, v2.16b
    shrn v1.8b, v1.8h, #4
    fmov x11, d1
    cbnz x11, L_filter_hit
    b L_filter_next
L_filter_short:
    cbz x9, L_filter_next
    values_short_match x8, x9
    cbnz x11, L_filter_hit
    b L_filter_next
L_filter_word:
    subs x9, x9, x26
    b.lo L_filter_next
    add x10, x8, x9
    cmp x9, #31
    b.lo L_filter_half
    sub x6, x10, #31
// x6 is the last safe start for a group of 32. Match both ends of
// the query in each lane before spending any loads on interior bytes.
L_filter_pair:
    add x7, x8, x3
    ldp q2, q3, [x8]
    ldp q6, q7, [x7]
    add x16, x8, #16
L_filter_ends:
    cmeq v2.16b, v0.16b, v2.16b
    cmeq v3.16b, v0.16b, v3.16b
    cmeq v6.16b, v1.16b, v6.16b
    cmeq v7.16b, v1.16b, v7.16b
    and v2.16b, v2.16b, v6.16b
    and v3.16b, v3.16b, v7.16b
L_filter_merge:
    orr v6.16b, v2.16b, v3.16b
    shrn v6.8b, v6.8h, #4
    fmov x11, d6
    cbnz x11, L_filter_found
L_filter_word_miss:
    cmp x8, x6
    b.eq L_filter_next
    add x8, x8, #32
    cmp x8, x6
    csel x8, x8, x6, lo
    b L_filter_pair
L_filter_found:
    cmp x26, #2
    b.eq L_filter_hit
    mov x7, #1
    add x5, x20, #32
L_filter_middle:
    ldrb w4, [x5, x7]
    ldr q6, [x8, x7]
    ldr q7, [x16, x7]
    dup v4.16b, w4
    add x7, x7, #1
    cmeq v6.16b, v4.16b, v6.16b
    cmeq v7.16b, v4.16b, v7.16b
    and v2.16b, v2.16b, v6.16b
    and v3.16b, v3.16b, v7.16b
    cmp x7, x3
    b.lo L_filter_middle
    orr v2.16b, v2.16b, v3.16b
    shrn v2.8b, v2.8h, #4
    fmov x11, d2
    cbnz x11, L_filter_hit
    b L_filter_word_miss
// For 16 to 31 candidate starts, overlap the two vectors. The first
// group is also the last, so a miss goes straight to the next row.
L_filter_half:
    cmp x9, #15
    b.lo L_filter_word_tail
    sub x16, x10, #15
    mov x6, x8
    ldr q2, [x8]
    ldr q3, [x16]
    ldr q6, [x8, x3]
    ldr q7, [x16, x3]
    b L_filter_ends
// One partial vector. The first 15 - x9 lanes start before the payload,
// inside the text header. Exclude these from the first/last-byte mask.
// For x9 in 0..14, xor 15 is 15 - x9. Each byte pair contributes bits
// 4..11 to shrn. Expand the valid nibbles back into those positions
// before the shared interior check, with the second vector masked out.
L_filter_word_tail:
    sub x8, x10, #15
    mov x16, x8
    mov x6, x8
    ldr q2, [x8]
    ldr q6, [x8, x3]
    eor x9, x9, #15
    lsl x9, x9, #2
    mov x7, #-1
    lsl x7, x7, x9
    fmov d4, x7
    ushll v4.8h, v4.8b, #4
    cmeq v2.16b, v0.16b, v2.16b
    cmeq v6.16b, v1.16b, v6.16b
    and v2.16b, v2.16b, v6.16b
    and v2.16b, v2.16b, v4.16b
    movi v3.16b, #0
    b L_filter_merge
L_filter_tree:
    mov x26, #0
    mov x0, x19
    mov x1, x21
    bl _gi_borrow_at
    b L_filter_test
L_filter_subset:
    mov x26, #-1
    ldr x8, [x27, #8]
    mov x9, #Lpacked
    cmp x8, x9
    b.ne L_filter_lookup_row
    add x8, x27, x21, lsl #3
    ldr x1, [x8, #32]
    b L_filter_lookup_key
L_filter_lookup_row:
    mov x0, x27
    mov x1, x21
    bl _gi_borrow_at
    mov x1, x0
L_filter_lookup_key:
    str x1, [sp, #1024]
    ldp x8, x9, [x19, #8]
    cmp x1, x9
    b.lo 1f
L_filter_bounds:
    b _gi_bounds
1:
    cmp w8, #2
    b.hs L_filter_lookup_tree
    add x8, x19, x1, lsl #4
    ldr x0, [x8, #32]
    b L_filter_test
L_filter_lookup_tree:
    mov x0, x19
    bl _gi_borrow_at
    b L_filter_test
L_filter_many:
    add x8, x19, x21, lsl #4
    ldr x0, [x8, #32]
L_filter_test:
    mov x1, x20
    bl _gi_borrow_contains
    cbz x0, L_filter_next
L_filter_hit:
    cbz x25, L_filter_increment
    cmp x23, x25
    b.eq L_filter_grow
L_filter_store:
    mov x8, x21
    cbz x27, 1f
    ldr x8, [sp, #1024]
1:
    str x8, [x24, x23, lsl #3]
L_filter_increment:
    add x23, x23, #1
L_filter_next:
    add x21, x21, #1
    cmp x21, x22
    b.eq L_filter_done
    cbz x26, L_filter_tree
    cmp x26, #8
    b.ls L_filter_flat
    cbnz x27, L_filter_subset
    b L_filter_many

L_filter_grow:
    cmp sp, x24
    b.ne L_filter_expand
    mov x0, #Lpacked
    mov x1, x23
    mov x2, #256
    cmp x2, x22
    csel x2, x2, x22, lo
    bl values_allocate
    add x0, x0, #32
    mov x1, sp
    mov x2, #1024
    bl _memcpy
    mov x24, x0
    b L_filter_capacity
L_filter_expand:
    sub x0, x24, #32
    str x23, [x0, #16]
    add x1, x23, #1
    bl values_reserve
    add x24, x0, #32
L_filter_capacity:
    ldur x25, [x24, #-8]
    cbz x26, L_filter_store
    cmp x26, #8
    b.ls L_filter_letters
    b L_filter_store
L_filter_done:
    cbz x25, L_filter_count
    cbz x23, L_filter_empty
    cmp sp, x24
    b.ne L_filter_ready
    mov x0, #Lpacked
    mov x1, x23
    mov x2, x23
    bl values_allocate
    add x0, x0, #32
    mov x1, sp
    lsl x2, x23, #3
    bl _memcpy
    mov x24, x0
L_filter_ready:
    sub x0, x24, #32
    str x23, [x0, #16]
    b L_filter_return
L_filter_empty:
    bl _gi_empty
    b L_filter_return
L_filter_all:
    cbnz x25, 1f
    mov x23, x22
L_filter_count:
    mov x0, x23
    b L_filter_return
1:
    mov x0, #Lpacked
    mov x1, x22
    mov x2, x22
    bl values_allocate
    add x8, x0, #32
L_filter_range:
    str x21, [x8, x21, lsl #3]
    add x21, x21, #1
    cmp x21, x22
    b.lo L_filter_range
L_filter_return:
    ldr x27, [sp, #1032]
    add sp, sp, #1040
    ldp x25, x26, [sp], #16
    values_return

values_find _gi_text_filter, _gi_borrow_filter
