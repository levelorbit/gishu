.subsections_via_symbols
.section __TEXT,__const
.p2align 3
values_empty:
    .quad -1, 1, 0, 0

.set Lpacked, 0x8000000000000001
values_scalars:
    .quad -1, Lpacked, 0, 0

.section __TEXT,__text,regular,pure_instructions

.macro values_enter
    stp x29, x30, [sp, #-64]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    stp x21, x22, [sp, #32]
    stp x23, x24, [sp, #48]
.endm

.macro values_return
    ldp x23, x24, [sp, #48]
    ldp x21, x22, [sp, #32]
    ldp x19, x20, [sp, #16]
    ldp x29, x30, [sp], #64
    ret
.endm

.set Lchunk_bits, 7
.set Lchunk_width, 1 << Lchunk_bits
.set Lchunk_bytes, 32 + 16 * Lchunk_width
.set Lscalar_bytes, 32 + 8 * Lchunk_width
.set Lchunk_minimum, 4 * Lchunk_width

.macro values_shift dest, kind
    mov \dest, #Lchunk_bits
    mul \dest, \kind, \dest
    sub \dest, \dest, #Lchunk_bits
.endm

.macro values_stride shift, kind
    mov \shift, #Lpacked
    cmp \kind, \shift
    mov \shift, #3
    cinc \shift, \shift, ne
.endm

.macro values_slots count, kind, scratch
    and \scratch, \kind, #255
    cmp \scratch, #2
    b.lo 90f
    cbz \count, 90f
    values_shift \scratch, \kind
    and \scratch, \scratch, #255
    sub \count, \count, #1
    lsr \count, \count, \scratch
    add \count, \count, #1
90:
.endm

.globl _gi_retain
.p2align 2
_gi_retain:
    cbz x0, L_retained
    ldr x8, [x0]
    cmn x8, #1
    b.eq L_retained
    adds x8, x8, #1
    b.vc 1f
    b _gi_overflow
1:
    str x8, [x0]
L_retained:
    ret

.globl _gi_drop
.p2align 2
_gi_drop:
    cbz x0, L_dropped
    ldr x8, [x0]
    cmn x8, #1
    b.eq L_dropped
    subs x8, x8, #1
    str x8, [x0]
    b.eq L_release_root
L_dropped:
    ret
L_release_root:
    stp x29, x30, [sp, #-32]!
    mov x29, sp
    str x19, [sp, #16]
L_release_node:
    ldp x19, x8, [x0]
    cbz x8, L_release_storage
    mov x10, #Lpacked
    cmp x8, x10
    b.eq L_release_storage
    ldr x9, [x0, #16]
    values_slots x9, x8, x10
    add x10, x0, #32
L_release_entry:
    cbz x9, L_release_storage
    ldp x11, x12, [x10], #16
    sub x9, x9, #1
    cbz x12, L_release_entry
    ldr x13, [x11]
    cmn x13, #1
    b.eq L_release_entry
    subs x13, x13, #1
    csel x13, x13, x19, ne
    str x13, [x11]
    csel x19, x19, x11, ne
    b L_release_entry
L_release_storage:
.ifdef GS_ARENA
    bl _gi_arena_free
.else
    bl _free
.endif
    mov x0, x19
    cbnz x0, L_release_node
    ldr x19, [sp, #16]
    ldp x29, x30, [sp], #32
    ret

.p2align 2
values_allocation_size:
    tbnz x1, #63, L_size_overflow
    cbz x0, L_add_header
    values_stride x8, x0
    lsl x9, x1, x8
    asr x8, x9, x8
    cmp x8, x1
    b.ne L_size_overflow
    mov x1, x9
L_add_header:
    adds x0, x1, #32
    b.vs L_size_overflow
    ret
L_size_overflow:
    b _gi_overflow

.p2align 2
values_allocate:
    values_enter
    mov x19, x0
    mov x20, x1
    mov x21, x2
    mov x1, x2
    bl values_allocation_size
.ifdef GS_ARENA
    bl _gi_arena_alloc
.else
    bl _malloc
.endif
    cbnz x0, 1f
    b _gi_memory
1:
    mov x8, #1
    stp x8, x19, [x0]
    stp x20, x21, [x0, #16]
    values_return

.globl _gi_string
.p2align 2
_gi_string:
    values_enter
    mov x19, x0
    mov x20, x1
    mov x0, #0
    mov x2, x1
    bl values_allocate
    cbz x20, L_string_ready
    mov x1, x19
    mov x2, x20
    add x0, x0, #32
    bl _memcpy
    sub x0, x0, #32
L_string_ready:
    values_return

.globl _gi_pack_scalars
.p2align 2
_gi_pack_scalars:
    mov x9, sp
    values_enter
    mov x19, x0
    add x20, x9, x0, lsl #4
    mov x2, x0
    mov x1, x0
    mov x0, #Lpacked
    bl values_allocate
    add x8, x0, #32
L_pack_next:
    ldr x9, [x20, #-16]!
    str x9, [x8], #8
    subs x19, x19, #1
    b.ne L_pack_next
    values_return

.globl _gi_empty
.p2align 2
_gi_empty:
    adrp x0, values_empty@PAGE
    add x0, x0, values_empty@PAGEOFF
    ret

.p2align 2
values_reserve:
    ldr x8, [x0]
    ldr x9, [x0, #24]
    cmp x8, #1
    b.ne L_reserve_copy
    cmp x9, x1
    b.lo L_reserve_growth
    ret
L_reserve_copy:
    ldp x10, x9, [x0, #8]
    values_slots x9, x10, x11
L_reserve_growth:
    values_enter
    mov x19, x0
    mov x20, x8
    ldp x21, x22, [x0, #8]
    mov x23, x9
    cmp x23, x1
    b.hs L_reserve_allocate
    adds x23, x23, x23
    b.vc 1f
    b _gi_overflow
1:
    cmp x23, x1
    csel x23, x23, x1, hs
    mov x8, #4
    cmp x23, x8
    csel x23, x23, x8, hs
L_reserve_allocate:
    mov x0, x21
    cmp x20, #1
    b.ne L_reserve_clone
    mov x1, x23
    bl values_allocation_size
    mov x1, x0
    mov x0, x19
.ifdef GS_ARENA
    bl _gi_arena_realloc
.else
    bl _realloc
.endif
    cbnz x0, 1f
    b _gi_memory
1:
    str x23, [x0, #24]
    values_return
L_reserve_clone:
    mov x1, x22
    mov x2, x23
    bl values_allocate
    mov x24, x0
    values_slots x22, x21, x8
    cbz x22, L_reserve_release
    add x0, x24, #32
    add x1, x19, #32
    mov x8, #Lpacked
    cmp x21, x8
    b.eq L_reserve_scalars
    lsl x2, x22, #4
    cmp x21, #0
    csel x2, x22, x2, eq
    bl _memcpy
    cbz x21, L_reserve_release
    add x23, x24, #32
L_reserve_retain:
    ldp x0, x8, [x23], #16
    cbz x8, L_reserve_next
    bl _gi_retain
L_reserve_next:
    subs x22, x22, #1
    b.ne L_reserve_retain
    b L_reserve_release
L_reserve_scalars:
    lsl x2, x22, #3
    bl _memcpy
L_reserve_release:
    mov x0, x19
    bl _gi_drop
    mov x0, x24
    values_return

.globl _gi_add_text
.p2align 2
_gi_add_text:
    values_enter
    mov x19, x0
    mov x20, x1
    ldr x21, [x0, #16]
    ldr x22, [x1, #16]
    cbz x22, L_text_added
    cbnz x21, L_text_combine
    mov x19, x1
    mov x20, x0
    b L_text_added
L_text_combine:
    adds x23, x21, x22
    b.vc 1f
    b _gi_overflow
1:
    mov x1, x23
    bl values_reserve
    mov x19, x0
    str x23, [x19, #16]
    add x0, x19, #32
    add x0, x0, x21
    add x1, x20, #32
    mov x2, x22
    bl _memcpy
L_text_added:
    mov x0, x20
    bl _gi_drop
    mov x0, x19
    values_return

.globl _gi_borrow_at
.p2align 2
_gi_borrow_at:
    ldp x8, x9, [x0, #8]
    cmp x1, x9
    b.lo 1f
    b _gi_bounds
1:
    cmp w8, #2
    b.lo L_flat_at
    values_shift w9, w8
L_descend:
    lsr x10, x1, x9
    lsl x11, x10, x9
    sub x1, x1, x11
    add x0, x0, x10, lsl #4
    ldr x0, [x0, #32]
    subs x9, x9, #Lchunk_bits
    b.ne L_descend
L_flat_at:
    tbnz x8, #63, L_scalar_at
    add x9, x0, x1, lsl #4
    ldp x0, x1, [x9, #32]
    ret

L_scalar_at:
    add x9, x0, x1, lsl #3
    ldr x0, [x9, #32]
    mov x1, #0
    ret

.globl _gi_at
.p2align 2
_gi_at:
    values_enter
    mov x19, x0
    bl _gi_borrow_at
    mov x20, x0
    cbz x1, L_at_value
    bl _gi_retain
L_at_value:
    mov x0, x19
    bl _gi_drop
    mov x0, x20
    values_return

.p2align 2
values_promote:
    values_enter
    mov x19, x0
    ldr x20, [x19, #8]
    tbz x20, #63, L_promote_tagged
    ldr x8, [x19, #24]
    lsr x8, x8, #1
    str x8, [x19, #24]
L_promote_tagged:
    mov x24, #Lchunk_width
L_promote_level:
    ldr x21, [x19, #16]
    add x22, x19, #32
    mov x23, x22
L_move_chunk:
.ifdef GS_ARENA
    mov x8, #Lpacked
    cmp x20, x8
    mov x8, #Lscalar_bytes
    mov x0, #Lchunk_bytes
    csel x0, x8, x0, eq
    bl _gi_arena_unpooled
    cbnz x0, 1f
    b _gi_memory
1:
    mov x8, #1
    stp x8, x20, [x0]
    cmp x21, x24
    csel x1, x21, x24, lo
    mov x2, #Lchunk_width
    stp x1, x2, [x0, #16]
.else
    mov x0, x20
    cmp x21, x24
    csel x1, x21, x24, lo
    mov x2, #Lchunk_width
    bl values_allocate
.endif
    ldr x2, [x0, #16]
    sub x21, x21, x2
    values_slots x2, x20, x8
    add x0, x0, #32
    mov x1, x22
    values_stride x8, x20
    lsl x2, x2, x8
    add x22, x22, x2
    bl _memcpy
    sub x0, x0, #32
    mov x8, #1
    stp x0, x8, [x23], #16
    cbnz x21, L_move_chunk
    add x20, x20, #1
    lsl x24, x24, #Lchunk_bits
    sub x8, x23, x19
    cmp x8, #Lchunk_bytes
    b.hi L_promote_level
    str x20, [x19, #8]
    mov x0, x19
    values_return

.p2align 2
values_edit:
    ldp x8, x9, [x0]
    cmp w9, #2
    b.hs L_edit_chunks
    cmp x8, #1
    b.eq L_edit_unique
    b.lt L_edit_copy
    ldr x9, [x0, #16]
    cmp x9, #Lchunk_minimum
    b.hs L_edit_chunks
    b L_edit_copy
L_edit_unique:
    ldr x8, [x0, #24]
    cmp x8, x2
    b.lo L_edit_copy
    str x2, [x0, #16]
    mov x2, x9
L_edit_position:
    tbnz x2, #63, L_edit_scalar
    add x1, x0, x1, lsl #4
    ret
L_edit_scalar:
    add x1, x0, x1, lsl #3
    ret
L_edit_copy:
    values_enter
    mov x19, x1
    mov x20, x2
    mov x1, x2
    bl values_reserve
    str x20, [x0, #16]
    ldr x2, [x0, #8]
    mov x1, x19
    bl L_edit_position
    values_return
L_edit_chunks:
    values_enter
    mov x19, x0
    mov x20, x1
    mov x21, x2
    ldr x22, [x19, #8]
    cmp w22, #2
    b.hs L_edit_root
    bl values_promote
    ldr x22, [x19, #8]
L_edit_root:
    values_shift w23, w22
    lsr x24, x20, x23
    cmp x24, #Lchunk_width
    b.lo L_edit_path
    add x22, x22, #1
    mov x0, x22
    mov x1, x20
    mov x2, #2
    bl values_allocate
    mov x8, #1
    stp x19, x8, [x0, #32]
    mov x19, x0
    add x23, x23, #Lchunk_bits
    mov x24, #1
L_edit_path:
    mov x0, x19
    sub x1, x21, #1
    lsr x1, x1, x23
    add x1, x1, #1
    bl values_reserve
    mov x19, x0
    ldr x8, [x0, #16]
    str x21, [x0, #16]
    lsl x9, x24, x23
    sub x20, x20, x9
    add x24, x19, x24, lsl #4
    cmp x21, x8
    b.eq L_edit_existing
    add x21, x20, #1
    cbnz x20, L_edit_tail
    sub x0, x22, #1
    mov x1, #0
    mov x2, #4
    bl values_allocate
    b L_edit_descend
L_edit_existing:
    ldr x0, [x24, #32]
    ldr x21, [x0, #16]
    b L_edit_descend
L_edit_tail:
    ldr x0, [x24, #32]
L_edit_descend:
    mov x1, x20
    mov x2, x21
    bl values_edit
    mov x8, #1
    stp x0, x8, [x24, #32]
    mov x0, x19
    values_return

.globl _gi_put
.p2align 2
_gi_put:
    ldr x8, [x0, #16]
    cmp x1, x8
    b.lo 1f
    b _gi_bounds
1:
    values_enter
    mov x21, x2
    mov x22, x3
    mov x2, x8
    bl values_edit
    mov x19, x0
    tbnz x2, #63, L_put_scalar
    ldp x0, x8, [x1, #32]
    stp x21, x22, [x1, #32]
    cbz x8, L_put_done
    bl _gi_drop
    b L_put_done
L_put_scalar:
    str x21, [x1, #32]
L_put_done:
    mov x0, x19
    values_return

.globl _gi_append
.p2align 2
_gi_append:
    values_enter
    mov x19, x1
    and x20, x2, #1
    ldr x1, [x0, #16]
    cbnz x1, L_append_ready
    tbz x2, #1, L_append_ready
    adrp x0, values_scalars@PAGE
    add x0, x0, values_scalars@PAGEOFF
L_append_ready:
    adds x2, x1, #1
    b.vc 1f
    b _gi_overflow
1:
    bl values_edit
    tbnz x2, #63, L_append_scalar
    stp x19, x20, [x1, #32]
    b L_appended
L_append_scalar:
    str x19, [x1, #32]
L_appended:
    values_return

.globl _gi_len
.p2align 2
_gi_len:
    stp x29, x30, [sp, #-32]!
    mov x29, sp
    str x0, [sp, #16]
    bl _gi_borrow_len
    ldr x8, [sp, #16]
    str x0, [sp, #16]
    mov x0, x8
    bl _gi_drop
    ldr x0, [sp, #16]
    ldp x29, x30, [sp], #32
    ret

.globl _gi_borrow_len
.p2align 2
_gi_borrow_len:
    ldp x8, x9, [x0, #8]
    cbnz x8, L_length_done
    mov x10, x9
    mov x9, #0
    add x11, x0, #32
    cbz x10, L_length_done
L_scalar:
    ldrb w12, [x11], #1
    and w12, w12, #0xc0
    cmp w12, #0x80
    cinc x9, x9, ne
    subs x10, x10, #1
    b.ne L_scalar
L_length_done:
    mov x0, x9
    ret

.globl _gi_byte_count
.p2align 2
_gi_byte_count:
    ldr x9, [x0, #16]
    b values_number_result

.globl _gi_byte_at
.p2align 2
_gi_byte_at:
    ldr x8, [x0, #16]
    cmp x1, x8
    b.lo 1f
    b _gi_bounds
1:
    add x8, x0, #32
    ldrb w9, [x8, x1]
    b values_number_result

values_number_result:
    stp x29, x30, [sp, #-32]!
    mov x29, sp
    str x9, [sp, #16]
    bl _gi_drop
    ldr x0, [sp, #16]
    ldp x29, x30, [sp], #32
    ret

.globl _gi_slice
.p2align 2
_gi_slice:
    ldr x8, [x0, #16]
    cmp x2, x8
    b.hi L_bounds
    cmp x1, x2
    b.hi L_bounds
    add x9, x0, #32
    cmp x1, x8
    b.eq L_slice_ready
    ldrb w10, [x9, x1]
    and w10, w10, #0xc0
    cmp w10, #0x80
    b.eq L_utf8_boundary
    cmp x2, x8
    b.eq L_slice_ready
    ldrb w10, [x9, x2]
    and w10, w10, #0xc0
    cmp w10, #0x80
    b.eq L_utf8_boundary
L_slice_ready:
    cbnz x1, L_slice_copy
    cmp x2, x8
    b.ne L_slice_copy
    ret
L_slice_copy:
    values_enter
    mov x19, x0
    add x0, x9, x1
    sub x1, x2, x1
    bl _gi_string
    mov x20, x0
    mov x0, x19
    bl _gi_drop
    mov x0, x20
    values_return
L_bounds:
    b _gi_bounds
L_utf8_boundary:
    b _gi_utf8_boundary

.p2align 2
values_pair_bucket:
    lsr x8, x0, #4
    lsr x9, x1, #4
    mov x10, #0x9e37
    madd x8, x9, x10, x8
    eor x8, x8, x8, lsr #13
    eor x8, x8, x8, lsr #26
    sub x9, x3, #1
L_pair_probe:
    and x8, x8, x9
    add x10, x2, x8, lsl #5
    ldr x11, [x10, #16]
    cbz x11, L_pair_located
    sub x11, x11, #1
    add x11, x2, x11, lsl #5
    ldp x12, x13, [x11]
    cmp x12, x0
    ccmp x13, x1, #0, eq
    b.eq L_pair_located
    add x8, x8, #1
    b L_pair_probe
L_pair_located:
    mov x0, x10
    ret

.p2align 2
values_grow_pairs:
    values_enter
    mov x21, x0
    ldp x19, x23, [x21]
    ldr x20, [x21, #16]
    cbnz x23, L_double_pairs
    mov x23, #8
L_double_pairs:
    lsr x8, x23, #57
    cbz x8, 1f
    b _gi_overflow
1:
    lsl x23, x23, #1
    mov x0, x23
    mov x1, #32
.ifdef GS_ARENA
    bl _gi_arena_table
.else
    bl _calloc
.endif
    cbnz x0, 1f
    b _gi_memory
1:
    mov x22, x0
    stp x22, x23, [x21]
    cbz x19, L_grew_pairs
    mov x24, #0
L_rehash_pair:
    cmp x24, x20
    b.hs L_release_pairs
    add x8, x19, x24, lsl #5
    ldp x0, x1, [x8]
    add x8, x22, x24, lsl #5
    stp x0, x1, [x8]
    mov x2, x22
    mov x3, x23
    bl values_pair_bucket
    add x24, x24, #1
    str x24, [x0, #16]
    b L_rehash_pair
L_release_pairs:
    mov x0, x19
    bl _free
L_grew_pairs:
    values_return

.p2align 2
values_compare_pair:
    cmp x0, x1
    b.eq L_pair_same
    ldp x8, x9, [x0, #8]
    ldp x10, x11, [x1, #8]
    cmp x9, x11
    b.ne L_pair_different
    cmp x8, x10
    b.eq L_compare_kind
    cbz x8, L_pair_different
    cbz x10, L_pair_different
    b L_enqueue_pair
L_compare_kind:
    cbz x9, L_pair_same
    cbz x8, L_compare_text
    mov x10, #Lpacked
    cmp x8, x10
    b.eq L_compare_scalars
    values_slots x9, x8, x10
    add x10, x0, #32
    add x11, x1, #32
L_compare_flat:
    ldp x12, x13, [x10], #16
    ldp x14, x15, [x11], #16
    cmp x13, x15
    b.ne L_pair_different
    cmp x12, x14
    b.eq L_compare_flat_next
    cbnz x13, L_enqueue_pair
    b L_pair_different
L_compare_flat_next:
    subs x9, x9, #1
    b.ne L_compare_flat
L_pair_same:
    mov x0, #1
    ret
L_pair_different:
    mov x0, #0
    ret
L_compare_scalars:
    lsl x9, x9, #3
L_compare_text:
    stp x29, x30, [sp, #-16]!
    mov x29, sp
    add x0, x0, #32
    add x1, x1, #32
    mov x2, x9
    bl _memcmp
    cmp w0, #0
    cset x0, eq
    ldp x29, x30, [sp], #16
    ret
L_enqueue_pair:
    values_enter
    mov x19, x0
    mov x20, x1
    mov x21, x2
    ldp x22, x23, [x21]
    ldr x24, [x21, #16]
    cmp x23, x24, lsl #1
    b.hi L_locate_pair
    mov x0, x21
    bl values_grow_pairs
    ldp x22, x23, [x21]
L_locate_pair:
    mov x0, x19
    mov x1, x20
    mov x2, x22
    mov x3, x23
    bl values_pair_bucket
    ldr x8, [x0, #16]
    cbnz x8, L_pair_queued
    add x8, x22, x24, lsl #5
    stp x19, x20, [x8]
    add x24, x24, #1
    str x24, [x0, #16]
    str x24, [x21, #16]
L_pair_queued:
    mov x0, #1
    values_return

.globl _gi_equal
.p2align 2
_gi_equal:
    values_enter
    mov x19, x0
    mov x20, x1
    bl _gi_borrow_equal
    mov x21, x0
    mov x0, x19
    bl _gi_drop
    mov x0, x20
    bl _gi_drop
    mov x0, x21
    values_return

.globl _gi_borrow_equal
.p2align 2
_gi_borrow_equal:
    cmp x0, x1
    b.ne 1f
    mov x0, #1
    ret
1:
    values_enter
    sub sp, sp, #32
    mov x21, #0
    stp xzr, xzr, [sp]
    str xzr, [sp, #16]
    mov x2, sp
    bl values_compare_pair
    cbz x0, L_different
L_compare_queued:
    ldr x8, [sp, #16]
    cmp x21, x8
    b.hs L_equal
    ldr x8, [sp]
    add x8, x8, x21, lsl #5
    ldp x22, x23, [x8]
    add x21, x21, #1
    ldp x8, x24, [x22, #8]
    ldr x9, [x23, #8]
    cmp x8, x9
    b.ne L_compare_mixed
    values_slots x24, x8, x10
    add x22, x22, #32
    add x23, x23, #32
L_compare_members:
    cbz x24, L_compare_queued
    ldp x0, x8, [x22], #16
    ldp x1, x9, [x23], #16
    sub x24, x24, #1
    cmp x8, x9
    b.ne L_different
    cmp x0, x1
    b.eq L_compare_members
    cbz x8, L_different
    mov x2, sp
    bl values_compare_pair
    cbnz x0, L_compare_members
    b L_different
L_compare_mixed:
    cbz x24, L_compare_queued
    sub x24, x24, #1
    mov x0, x22
    mov x1, x24
    bl _gi_borrow_at
    mov x19, x0
    mov x20, x1
    mov x0, x23
    mov x1, x24
    bl _gi_borrow_at
    cmp x20, x1
    b.ne L_different
    cmp x19, x0
    b.eq L_compare_mixed
    cbz x1, L_different
    mov x1, x0
    mov x0, x19
    mov x2, sp
    bl values_compare_pair
    cbnz x0, L_compare_mixed
L_different:
    mov x21, #0
    b L_equal_cleanup
L_equal:
    mov x21, #1
L_equal_cleanup:
    ldr x0, [sp]
    cbz x0, L_equal_finish
    bl _free
L_equal_finish:
    mov x0, x21
    add sp, sp, #32
    values_return
