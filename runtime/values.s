.subsections_via_symbols
.section __TEXT,__const
.p2align 3
values_empty:
    .quad -1, 1, 0, 0
values_empty_text:
    .quad -1, 0, 0, 0

.set Lpacked, 0x8000000000000001
// Compact records store one word per field and a pointer bitmap at offset 24.
// The low word stays 1 so the ordinary flat bounds check still applies.
.set Lrecord, 0x4000000000000001
// Bit 61 selects shared or scoped final release. Only bit 60 indicates
// a group pointer in the bitmap field.
.set Llocal, 0x6000000000000001
.set Lgrouped, 0x7000000000000001

// For records made by a list builder, offset 24 points at the group.
// The header holds the live-record count, common bitmap, cursor and limit.
.macro values_mask mask, object, kind
    ldr \mask, [\object, #24]
    tbz \kind, #60, 89f
    ldr \mask, [\mask, #8]
89:
.endm
values_scalars:
    .quad -1, Lpacked, 0, 0

.section __TEXT,__text,regular,pure_instructions

.macro values_enter size=64
    stp x29, x30, [sp, #-\size]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    stp x21, x22, [sp, #32]
    stp x23, x24, [sp, #48]
.endm

.macro values_leave size=64
    ldp x23, x24, [sp, #48]
    ldp x21, x22, [sp, #32]
    ldp x19, x20, [sp, #16]
    ldp x29, x30, [sp], #\size
.endm

.macro values_return size=64
    values_leave \size
    ret
.endm

.ifndef Lchunk_bits
.set Lchunk_bits, 7
.endif
.set Lchunk_width, 1 << Lchunk_bits
.set Lchunk_bytes, 32 + 16 * Lchunk_width
.set Lscalar_bytes, 32 + 8 * Lchunk_width
// A full, shared leaf must copy on a second edit, never promote again.
.if Lchunk_width >= 512
.set Lchunk_minimum, Lchunk_width + 1
.else
.set Lchunk_minimum, 512
.endif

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
    tst \kind, #0xfe
    b.eq 90f
    // Variable shifts use only the low six bits of the shift count.
    values_shift \scratch, \kind
    subs \count, \count, #1
    lsr \count, \count, \scratch
    csinc \count, xzr, \count, lo
90:
.endm

.macro values_retain value, counter, done
    cbz \value, \done
    ldr \counter, [\value]
    adds \counter, \counter, #1
    b.vc 89f
    b _gi_overflow
89:
    // Immortal objects start at -1. Never write into read-only storage.
    cbz \counter, \done
    str \counter, [\value]
.endm

.globl _gi_retain
.p2align 2
_gi_retain:
    values_retain x0, x8, L_retained
L_retained:
    ret

.globl _gi_drop
.p2align 2
_gi_drop:
    cbz x0, L_dropped
    ldr x8, [x0]
    tbnz x8, #63, L_dropped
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
    tbnz x8, #62, L_release_record
    ldp x9, x10, [x0, #16]
    tbnz x10, #63, L_release_pair
    values_slots x9, x8, x10
    add x10, x0, #32
L_release_entry:
    cbz x9, L_release_storage
    ldp x11, x12, [x10], #16
    sub x9, x9, #1
    cbz x12, L_release_entry
    ldr x13, [x11]
    tbnz x13, #63, L_release_entry
    b L_release_child
// The last live copy inherits all the unchanged children. Both headers
// are still live here even if both are on the pending release stack.
L_release_pair:
    neg x10, x10
    ldp x11, x12, [x10]
    ldp x13, x14, [x10, #16]
    str x13, [x11, #24]
    ldr x15, [x12, #16]
    add x15, x15, #2
    str x15, [x12, #24]
    // An append has no displaced child in the shorter list.
    cmp x14, x9
    b.eq L_release_storage
    add x10, x0, x14, lsl #4
    add x10, x10, #32
    mov x9, #1
    b L_release_entry
L_release_record:
    values_mask x9, x0, x8
    add x10, x0, #32
L_release_bit:
    cbz x9, L_release_storage
    rbit x11, x9
    clz x11, x11
    sub x12, x9, #1
    and x9, x9, x12
    ldr x11, [x10, x11, lsl #3]
    ldr x13, [x11]
    tbnz x13, #63, L_release_bit
L_release_child:
    subs x13, x13, #1
    csel x13, x13, x19, ne
    str x13, [x11]
    csel x19, x19, x11, ne
    tbnz x8, #62, L_release_bit
    b L_release_entry
L_release_storage:
    tbz x8, #61, L_release_single
    tbz x8, #60, L_release_local
    ldr x0, [x0, #24]
    ldr x8, [x0]
    subs x8, x8, #1
    str x8, [x0]
    b.ne L_release_next
L_release_single:
.ifdef GS_ARENA
    bl _gi_arena_free
.else
    bl _free
.endif
L_release_next:
    mov x0, x19
    cbnz x0, L_release_node
    ldr x19, [sp, #16]
    ldp x29, x30, [sp], #32
    ret

// Children have all been released. Only the empty cell can be reused.
L_release_local:
    add x9, x28, #1536, lsl #12
    ldr x10, [x0, #16]
    ldr x8, [x9, x10, lsl #3]
    cbnz x8, L_release_single
    str x0, [x9, x10, lsl #3]
    b L_release_next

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
    stp x29, x30, [sp, #-48]!
    mov x29, sp
    stp x0, x1, [sp, #16]
    str x2, [sp, #32]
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
    ldp x9, x10, [sp, #16]
    ldr x11, [sp, #32]
    stp x8, x9, [x0]
    stp x10, x11, [x0, #16]
    ldp x29, x30, [sp], #48
    ret

// Exact-length strings need no storage when the result is empty.
// Growable buffers and ICU scratch areas still get writable memory.
.p2align 2
values_text:
    cbz x1, L_text_empty
    mov x0, #0
    mov x2, x1
    b values_allocate
L_text_empty:
    adrp x0, values_empty_text@PAGE
    add x0, x0, values_empty_text@PAGEOFF
    ret

.globl _gi_string
.p2align 2
_gi_string:
    cbnz x1, 1f
    b values_text
1:
    stp x29, x30, [sp, #-32]!
    mov x29, sp
    stp x0, x1, [sp, #16]
    mov x0, #0
    mov x2, x1
    bl values_allocate
    ldp x1, x2, [sp, #16]
    add x0, x0, #32
    bl _memcpy
    sub x0, x0, #32
    ldp x29, x30, [sp], #32
    ret

.globl _gi_tagged
.p2align 2
_gi_tagged:
    mov x2, x0
    mov x1, #0
    mov x0, #1
    b values_allocate

// Compact records use one machine word per field. Their checked layouts
// have at most 63 fields. Store the pointer mask directly in the header.
.p2align 2
values_record:
    stp x29, x30, [sp, #-32]!
    mov x29, sp
    stp x0, x1, [sp, #16]
    add x0, x0, #4
    lsl x0, x0, #3
.ifdef GS_ARENA
    bl _gi_arena_alloc
.else
    bl _malloc
.endif
    cbnz x0, 1f
    b _gi_memory
1:
    ldp x10, x9, [sp, #16]
    stp x10, x9, [x0, #16]
    mov x8, #1
    mov x9, #1
    movk x9, #(Lrecord >> 48), lsl #48
    stp x8, x9, [x0]
    ldp x29, x30, [sp], #32
    ret

// x28 is the invocation's stack guard. Seven exact-width slots live at
// the upper end of its stack range. Only a scoped root can reach this
// helper. A retained alias prevents the last drop from filling its slot.
.globl _gi_local_record
_gi_local_record:
    sub x9, x0, #1
    cmp x9, #7
    b.hs L_local_heap
    stp x29, x30, [sp, #-16]!
    mov x29, sp
    add x9, x28, #1536, lsl #12
    ldr x8, [x9, x0, lsl #3]
    cbz x8, L_local_new
    str xzr, [x9, x0, lsl #3]
    mov x10, x0
    mov x0, x8
    mov x9, #1
    str x9, [x0]
    str x1, [x0, #24]
.ifdef GS_ARENA
    add x1, x10, #4
    lsl x1, x1, #3
    bl _gi_arena_reused
.endif
    b values_words
L_local_new:
    bl values_record
.ifdef GS_ARENA
    bl _gi_arena_cacheable
    cbz x1, L_local_not_heap
.endif
    mov x9, #1
    movk x9, #(Llocal >> 48), lsl #48
    str x9, [x0, #8]
L_local_not_heap:
    b values_words
L_local_heap:
    b _gi_pack_record8

.globl _gi_end_records
_gi_end_records:
    values_enter
    mov x19, x0
    add x20, x28, #1536, lsl #12
    mov x21, #7
L_records_next:
    ldr x0, [x20, x21, lsl #3]
    cbz x0, L_records_skip
    bl _free
L_records_skip:
    subs x21, x21, #1
    b.ne L_records_next
    mov x0, x19
    values_return

// New constructors stage one word per field, in order. The frame is
// rounded up to 16 bytes, so an odd tail has one readable padding word.
// Only real fields are copied to the exactly sized allocation.
.globl _gi_pack_record8
_gi_pack_record8:
    stp x29, x30, [sp, #-16]!
    mov x29, sp
    bl values_record
    b values_words

.globl _gi_pack_scalars8
_gi_pack_scalars8:
    stp x29, x30, [sp, #-16]!
    mov x29, sp
    mov x2, x0
    mov x1, x0
    mov x0, #Lpacked
    bl values_allocate
    b values_words

values_words:
    add x11, x0, #32
    add x8, sp, #16
1:
    ldp x9, x12, [x8], #16
    subs x10, x10, #2
    b.mi 2f
    stp x9, x12, [x11], #16
    b.ne 1b
    b 3f
2:
    str x9, [x11]
3:
    ldp x29, x30, [sp], #16
    ret

// Earlier bootstrap compilers pushed fields in reverse 16-byte slots.
.globl _gi_pack_record
.p2align 2
_gi_pack_record:
    stp x29, x30, [sp, #-16]!
    mov x29, sp
    bl values_record
    b values_fill
values_fill:
    add x9, sp, #16
    bl values_legacy_fields
    ldp x29, x30, [sp], #16
    ret
values_legacy_fields:
    add x11, x0, #32
    mov x8, x10
    add x10, x9, x8, lsl #4
L_pack_field:
    ldr x9, [x10, #-16]!
    str x9, [x11], #8
    subs x8, x8, #1
    b.ne L_pack_field
    ret

.globl _gi_append_record
_gi_append_record:
    stp x29, x30, [sp, #-32]!
    mov x29, sp
    str x0, [sp, #16]
    mov x0, x1
    mov x1, x2
    bl values_record
    add x9, sp, #32
    bl values_legacy_fields
    mov x1, x0
    ldr x0, [sp, #16]
    mov x2, #1
    ldp x29, x30, [sp], #32
    b _gi_append

// A caller can surrender the previous record at its last use. Source
// fields are evaluated and retained before these helpers check uniqueness.
// This also protects an old record captured inside its own replacement.
.p2align 2
.globl _gi_unique_record
_gi_unique_record:
    ldr x8, [x0]
    cmp x8, #1
    b.ne L_clone_record
    ret
L_clone_record:
    values_enter
    mov x19, x0
    ldp x8, x20, [x19, #8]
    values_mask x21, x19, x8
    mov x0, x20
    mov x1, x21
    bl values_record
    mov x22, x0
    add x23, x19, #32
    add x24, x22, #32
L_clone_field:
    ldr x0, [x23], #8
    str x0, [x24], #8
    tbz x21, #0, L_clone_next
    bl _gi_retain
L_clone_next:
    lsr x21, x21, #1
    subs x20, x20, #1
    b.ne L_clone_field
    mov x0, x19
    bl _gi_drop
    mov x0, x22
    values_return

.globl _gi_take_member
.p2align 2
_gi_take_member:
    mov x9, x0
    ldr x8, [x9]
    ldr x0, [x9, x1]
    cmp x8, #1
    b.eq 1f
    b _gi_retain
1:
    adrp x8, values_empty@PAGE
    add x8, x8, values_empty@PAGEOFF
    str x8, [x9, x1]
    ret

.globl _gi_set_member
.p2align 2
_gi_set_member:
    ldr x8, [x0]
    cmp x8, #1
    b.ne L_set_copy
    cbnz x3, L_set_pointer
    str x2, [x0, x1]
    ret
L_set_copy:
    values_enter
    mov x19, x1
    mov x20, x2
    mov x21, x3
    bl _gi_unique_record
    mov x1, x19
    mov x2, x20
    mov x3, x21
    cbnz x3, L_set_release
    str x2, [x0, x1]
    values_return
L_set_pointer:
    values_enter
L_set_release:
    mov x19, x0
    ldr x0, [x19, x1]
    str x2, [x19, x1]
    bl _gi_drop
    mov x0, x19
    values_return

// Keep linkage with an installed bootstrap compiler that stages fields
// in reverse 16-byte slots. Unused entry points are stripped at link time.
.macro values_update member, record, replace, legacy
.globl \member
.p2align 2
\member:
    mov x9, sp
    values_enter
    mov x19, x1
    mov x20, x9
    bl _gi_unique_record
    mov x21, x0
    ldr x0, [x21, x19]
    mov x1, x20
    bl \replace
    str x0, [x21, x19]
    mov x0, x21
    values_return

.globl \record
.p2align 2
\record:
    mov x1, sp
.alt_entry \replace
\replace:
    values_enter
    ldp x8, x20, [x0, #8]
    values_mask x21, x0, x8
    .if \legacy
    add x22, x1, x20, lsl #4
    .else
    mov x22, x1
    .endif
    ldr x8, [x0]
    cmp x8, #1
    b.eq 1f
    // A shared record stays live after this release. The replacement
    // already owns all of its inputs on the caller's stack.
    bl _gi_drop
    mov x0, x20
    mov x1, x21
    bl values_record
    mov x21, #0
1:
    mov x19, x0
    add x23, x19, #32
2:
    tbz x21, #0, 3f
    ldr x0, [x23]
    bl _gi_drop
3:
    .if \legacy
    ldr x8, [x22, #-16]!
    .else
    ldr x8, [x22], #8
    .endif
    str x8, [x23], #8
    lsr x21, x21, #1
    subs x20, x20, #1
    b.ne 2b
    mov x0, x19
    values_return
.endm

values_update _gi_update_member, _gi_update_record, values_replace_record, 1
values_update _gi_update_member8, _gi_update_record8, values_replace_record8, 0

// Append a compact constructor in one call. Small lists pay no group
// overhead. Each record keeps its own reference count and can outlive
// every list, including any earlier snapshot of the builder.
.globl _gi_append_record8
.p2align 2
_gi_append_record8:
    values_enter
    mov x19, x0
    mov x20, x1
    mov x21, x2
    ldp x8, x23, [x19, #8]
    cmp x23, #4
    ccmp x8, #1, #0, hs
    b.ne L_append_single
    // Search only the last four rows of this flat list. A retained row
    // can interrupt construction or point to another list's full group.
    add x11, x19, x23, lsl #4
    mov x23, #4
L_group_tail:
    ldr x9, [x11, #16]
    ldp x12, x10, [x9]
    tbz x10, #60, L_group_skip
    ldr x24, [x9, #24]
    ldp x8, x13, [x24, #16]
    ldr x10, [x24]
    cmp x8, x13
    b.hs L_group_full
    add x9, x10, #1
    str x9, [x24]
    b L_group_place
L_group_full:
    // Only the last row allocated in a group can justify growing it.
    // Earlier rows might have been moved from a different builder.
    add x9, x9, x20, lsl #3
    add x9, x9, #32
    cmp x9, x8
    ccmp x12, #1, #0, eq
    b.eq L_group_grow
L_group_skip:
    sub x11, x11, #16
    subs x23, x23, #1
    b.ne L_group_tail
    mov x10, #2
L_group_grow:
    // Start at four rows or double the last group's live count, capped
    // at 64 rows and 8 KiB. Total list length includes unrelated rows.
    lsl x23, x10, #1
    add x8, x20, #4
    lsl x8, x8, #3
    mov x9, #8192
    udiv x9, x9, x8
    cmp x9, #64
    mov x10, #64
    csel x9, x9, x10, lo
    cmp x23, x9
    csel x9, x23, x9, lo
    mul x23, x8, x9
    mov x0, #0
    mov x1, #0
    mov x2, x23
    bl values_allocate
    mov x24, x0
    str x21, [x24, #8]
    add x8, x24, #32
    add x9, x8, x23
    str x9, [x24, #24]
L_group_place:
    add x9, x8, x20, lsl #3
    add x9, x9, #32
    str x9, [x24, #16]
    mov x9, #1
    mov x10, #1
    movk x10, #(Lgrouped >> 48), lsl #48
    stp x9, x10, [x8]
    stp x20, x24, [x8, #16]
    mov x1, x8
    b L_append_fields
L_append_single:
    mov x0, x20
    mov x1, x21
    bl values_record
    mov x1, x0
L_append_fields:
    add x22, sp, #64
    add x8, x1, #32
L_append_field:
    ldp x9, x10, [x22], #16
    subs x20, x20, #2
    b.mi L_append_odd
    stp x9, x10, [x8], #16
    b.ne L_append_field
    b L_append_list
L_append_odd:
    str x9, [x8]
L_append_list:
    mov x0, x19
    mov x2, #1
    values_leave
    b _gi_append

.globl _gi_pack_scalars
.p2align 2
_gi_pack_scalars:
    stp x29, x30, [sp, #-16]!
    mov x29, sp
    mov x2, x0
    mov x1, x0
    mov x0, #Lpacked
    bl values_allocate
    b values_fill

.macro values_tagged refs, fields, legacy
.globl \refs
.p2align 2
\refs:
    mov x1, #-1
    b \fields

// Keep tagged fields at the host boundary. A record supplies its pointer
// bitmap. A list of references uses the sign-extended all-ones bitmap.
.globl \fields
.p2align 2
\fields:
    mov x9, sp
    values_enter
    mov x19, x0
    mov x21, x1
    .if \legacy
    add x20, x9, x0, lsl #4
    .else
    mov x20, x9
    .endif
    mov x2, x0
    mov x1, x0
    mov x0, #1
    bl values_allocate
    add x8, x0, #32
1:
    and x10, x21, #1
    asr x21, x21, #1
    .if \legacy
    ldr x9, [x20, #-16]!
    .else
    ldr x9, [x20], #8
    .endif
    stp x9, x10, [x8], #16
    subs x19, x19, #1
    b.ne 1b
    values_return
.endm

values_tagged _gi_pack_refs, _gi_pack_fields, 1
values_tagged _gi_pack_refs8, _gi_pack_fields8, 0

.globl _gi_empty
.p2align 2
_gi_empty:
    adrp x0, values_empty@PAGE
    add x0, x0, values_empty@PAGEOFF
    ret

// A fresh scalar list filled with one invariant value.
.globl _gi_fill
.p2align 2
_gi_fill:
    cmp x0, #0
    b.gt 1f
    b _gi_empty
1:
    stp x29, x30, [sp, #-32]!
    mov x29, sp
    str x1, [sp, #16]
    mov x1, x0
    mov x2, x0
    mov x0, #Lpacked
    bl values_allocate
    ldr x8, [x0, #16]
    ldr x9, [sp, #16]
    add x10, x0, #32
    tbz x8, #0, L_fill_pairs
    str x9, [x10], #8
L_fill_pairs:
    tbz x8, #1, L_fill_vectors
    stp x9, x9, [x10], #16
L_fill_vectors:
    lsr x8, x8, #2
    cbz x8, L_fill_done
    dup v0.2d, x9
L_fill_next:
    stp q0, q0, [x10], #32
    subs x8, x8, #1
    b.ne L_fill_next
L_fill_done:
    ldp x29, x30, [sp], #32
    ret

// A reservation immediately filled with its requested range. Retain the
// capacity check and the minimum growth of reserve on the empty sentinel.
.globl _gi_reserved_range
.p2align 2
_gi_reserved_range:
    cmp x0, #0
    b.gt 1f
    b.eq 2f
    b _gi_bounds
2:
    b _gi_empty
1:
    stp x29, x30, [sp, #-16]!
    mov x29, sp
    mov x1, x0
    mov x2, #4
    cmp x1, x2
    csel x2, x1, x2, hs
    b values_range_allocate

// The source loop executes zero times at nonpositive bounds.
.globl _gi_range
.p2align 2
_gi_range:
    cmp x0, #0
    b.gt 1f
    b _gi_empty
1:
    stp x29, x30, [sp, #-16]!
    mov x29, sp
    mov x1, x0
    mov x2, x0
.alt_entry values_range_allocate
values_range_allocate:
    mov x0, #Lpacked
    bl values_allocate
    ldr x8, [x0, #16]
    add x9, x0, #32
    mov x10, #0
    mov x11, #1
    cmp x8, #4
    b.lo L_range_tail
L_range_four:
    stp x10, x11, [x9], #16
    add x10, x10, #2
    add x11, x11, #2
    stp x10, x11, [x9], #16
    add x10, x10, #2
    add x11, x11, #2
    sub x8, x8, #4
    cmp x8, #4
    b.hs L_range_four
L_range_tail:
    cbz x8, L_range_done
    str x10, [x9], #8
    add x10, x10, #1
    sub x8, x8, #1
    b L_range_tail
L_range_done:
    ldp x29, x30, [sp], #16
    ret

.globl _gi_reserve
.p2align 2
_gi_reserve:
    tbnz x1, #63, L_negative_capacity
    ldp x8, x9, [x0, #8]
    cmp x1, x9
    b.ls L_capacity_ready
    // A chunked list grows one leaf at a time. Never interpret a count of
    // elements as a count of tree branches.
    cmp w8, #2
    b.hs L_capacity_ready
    cbnz x9, L_reserve_flat
    tbz x2, #1, L_reserve_flat
    tbnz x8, #63, L_reserve_flat
    // Only the immortal empty sentinel has no owned reference to transfer.
    ldr x8, [x0]
    cmn x8, #1
    b.ne L_reserve_flat
    adrp x0, values_scalars@PAGE
    add x0, x0, values_scalars@PAGEOFF
L_reserve_flat:
    b values_reserve
L_negative_capacity:
    b _gi_bounds
L_capacity_ready:
    ret

// Requests are nonnegative. Negative paired capacities and shared
// values compare below the request as signed, but not unsigned.
.macro values_has_space
    ldr x8, [x0]
    cmp x8, #1
    ccmp x9, x1, #10, eq
.endm

.macro values_extend
    values_has_space
    b.ge 97f
    bl values_reserve_slow
97:
.endm

.p2align 2
values_reserve:
    ldr x9, [x0, #24]
    values_has_space
    b.lt L_reserve_needed
    ret
L_reserve_needed:
    b values_reserve_slow
values_reserve_slow:
    b.lo L_reserve_growth
    ldp x10, x9, [x0, #8]
    values_slots x9, x10, x11
    // A copy needs the original slot count after growing the capacity.
    // Its complement distinguishes even an empty copy from a unique cell.
    mvn x8, x9
L_reserve_growth:
    values_enter
    mov x19, x0
    mov x20, x8
    ldp x21, x22, [x0, #8]
    mov x23, x9
    cmp x23, x1
    b.hs L_reserve_allocate
    // Doubling a nonnegative capacity cannot wrap unsigned. A set sign bit
    // survives both unsigned maxima and is rejected by values_allocation_size.
    lsl x23, x23, #1
    cmp x23, x1
    csel x23, x23, x1, hs
    mov x8, #4
    cmp x23, x8
    csel x23, x23, x8, hs
L_reserve_allocate:
    mov x0, x21
    tbnz x20, #63, L_reserve_clone
.ifndef GS_ARENA
    // When growing past the first aligned text block, copy the short
    // payload directly. Arena allocations can grow in place.
    mvn x20, x22
    cmp x23, #16
    ccmp x22, #16, #2, hi
    ccmp x0, #0, #0, ls
    b.eq L_reserve_clone
.endif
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
    b L_reserve_done
L_reserve_clone:
    mov x1, x22
    mov x2, x23
    bl values_allocate
    mov x24, x0
    mvn x2, x20
    cbz x2, L_reserve_release
    add x0, x24, #32
    add x1, x19, #32
    cbz x21, L_reserve_copy_bytes
    mov x8, #Lpacked
    cmp x21, x8
    b.eq L_reserve_scalars
    // Copy tagged slots and retain their references in the same pass.
L_reserve_retain:
    ldp x8, x9, [x1], #16
    stp x8, x9, [x0], #16
    cbz x9, L_reserve_next
    values_retain x8, x10, L_reserve_next
L_reserve_next:
    subs x2, x2, #1
    b.ne L_reserve_retain
    b L_reserve_release
L_reserve_scalars:
    lsl x2, x2, #3
L_reserve_copy_bytes:
    bl _memcpy
L_reserve_release:
    mov x0, x19
    bl _gi_drop
    mov x0, x24
L_reserve_done:
    values_return

// Stack slots are in source order from high to low addresses. The first
// mask identifies owned operands. The second marks unboxed integers. Use
// each unused half-slot to remember the corresponding exact byte count.
// The compiler emits at most 63 operands. A sign bit in the integer mask
// opts into a caller-owned 256-byte buffer above the argument slots. Sign
// extension preserves that flag while the low bits select each operand.
.globl _gi_concat_local
.p2align 2
_gi_concat_local:
    orr x2, x2, #0x8000000000000000
    b _gi_concat

.globl _gi_concat
.p2align 2
_gi_concat:
    mov x8, sp
    values_enter
    mov x22, x8
    add x19, x22, x0, lsl #4
    mov x20, x1
    mov x21, x2
    mov x23, #0
    mov x24, x19
L_concat_length:
    ldr x0, [x24, #-16]!
    tbz x21, #0, L_concat_text
    mov x1, sp
    sub sp, sp, #32
    bl _gi_decimal_bytes
    sub x0, x0, #32
    str x0, [x24]
    b L_concat_total
L_concat_text:
    ldr x1, [x0, #16]
L_concat_total:
    str x1, [x24, #8]
    adds x23, x23, x1
    b.vs L_concat_overflow
    asr x21, x21, #1
    cmp x24, x22
    b.ne L_concat_length
    tbz x21, #63, L_concat_allocate
    cmp x23, #224
    b.hi L_concat_allocate
    mov x0, x19
    mov x9, #-1
    stp x9, xzr, [x0]
    stp x23, x23, [x0, #16]
    b L_concat_ready
L_concat_allocate:
    mov x1, x23
    bl values_text
    tbz x21, #63, L_concat_ready
    str x0, [x19]
L_concat_ready:
    mov x21, x0
    add x24, x0, #32
    add x24, x24, x23
L_concat_copy:
    ldp x1, x2, [x22], #16
    cbz x2, L_concat_next
    mov x8, x24
    sub x24, x24, x2
    cmp x2, #32
    b.hi L_concat_long
    // Work backwards. The last vector may overlap earlier fragments
    // or the two size words, both of which are written afterwards.
    // The full load stays within the text header and payload or within
    // the 32-byte decimal scratch slot, even for one-byte fragments.
    add x9, x1, x2
    ldr q0, [x9, #16]
    stur q0, [x8, #-16]
    cmp x2, #16
    b.ls L_concat_next
    ldr q0, [x1, #32]
    str q0, [x24]
    b L_concat_next
L_concat_long:
    mov x0, x24
    add x1, x1, #32
    bl _memcpy
L_concat_next:
    cmp x19, x22
    b.ne L_concat_copy
    // An empty result may be the read-only sentinel.
    cbz x23, L_concat_release_args
    stp x23, x23, [x21, #16]
L_concat_release_args:
    // Read every operand before releasing owned ones in source order.
    cbz x20, L_concat_done
L_concat_drop:
    sub x19, x19, #16
    tbz x20, #0, L_concat_skip
    ldr x0, [x19]
    bl _gi_drop
L_concat_skip:
    lsr x20, x20, #1
    cbnz x20, L_concat_drop
L_concat_done:
    mov x0, x21
    mov sp, x29
    values_return
L_concat_overflow:
    b _gi_overflow

// The consumer cannot store its argument outside this call. Text results
// may still be the local value itself, including via nested records.
.globl _gi_end_local_text
.p2align 2
_gi_end_local_text:
    mov x9, sp
    cmp x0, x9
    b.eq L_concat_promote
    b _gi_end_local
L_concat_promote:
    ldr x1, [sp, #16]
    add x0, sp, #32
    b _gi_string

.globl _gi_end_local
.p2align 2
_gi_end_local:
    ldr x8, [sp]
    cmn x8, #1
    b.ne L_concat_release
    ret
L_concat_release:
    stp x0, x30, [sp, #-16]!
    mov x0, x8
    bl _gi_drop
    ldp x0, x30, [sp], #16
    ret

.globl _gi_add_text
.p2align 2
_gi_add_text:
    values_enter
    ldp x23, x9, [x0, #16]
    ldr x21, [x1, #16]
    add x22, x1, #32
    // Empty left and nonempty right transfer the right-hand reference.
    cmp x21, #0
    ccmp x23, #0, #0, ne
    csel x19, x1, x0, eq
    csel x20, x0, x1, eq
    csel x21, xzr, x21, eq
    adds x24, x23, x21
    b.vc 1f
    b _gi_overflow
1:
    mov x1, x24
    b values_add_bytes

// A projected cell may be read before the source's checked write.
// Leave a placeholder for invalid keys so intervening faults keep their order.
.globl _gi_probe
.p2align 2
_gi_probe:
    ldp x8, x9, [x0, #8]
    cmp x1, x9
    b.hs 1f
    b values_valid_at
1:
    mov x0, #0
    ret

.globl _gi_borrow_at
.p2align 2
_gi_borrow_at:
    ldp x8, x9, [x0, #8]
    cmp x1, x9
    b.lo 1f
    b _gi_bounds
1:
.alt_entry values_valid_at
values_valid_at:
    cmp w8, #2
    b.lo L_flat_at
    mov x16, x0
    mov x17, x1
    mov x9, x30
    bl _gi_tree_value
    mov x30, x9
    mov x0, x16
    mov x1, x15
    ret
L_flat_at:
    tbnz x8, #63, L_scalar_at
    tbnz x8, #62, L_record_at
    add x9, x0, x1, lsl #4
    ldp x0, x1, [x9, #32]
    ret

L_scalar_at:
    add x9, x0, x1, lsl #3
    ldr x0, [x9, #32]
    mov x1, #0
    ret
L_record_at:
    values_mask x10, x0, x8
    add x9, x0, x1, lsl #3
    lsr x10, x10, x1
    ldr x0, [x9, #32]
    and x1, x10, #1
    ret

// A scan can also request a reusable part of the leaf in x12-x14. The
// checked index never needs bit 63. At width 64 a tree deep enough
// to select that bit would need over 2^60 distinct 8-byte slots,
// beyond the ARM64 virtual address space.
.globl _gi_tree_block
.p2align 2
_gi_tree_block:
    mov x14, x30
    orr x17, x17, #(1 << 63)
    bl _gi_tree_value
    mov x30, x14
// x12 is the first index, x13 the span, x14 the leaf adjusted to its
// first usable slot. The caller still checks the list's logical bounds.
// Never expose an overlaid slot through the underlying leaf, regardless
// of scan direction or subsequent jumps within the block.
    bic x12, x17, #(1 << 63)
    and x17, x12, #(Lchunk_width - 1)
    sub x12, x12, x17
    mov x13, #Lchunk_width
    mov x14, x16
    // Keep conditional targets in this symbol. A full branch carries
    // the linker relocation when the shared reader moves.
    tbz x15, #1, L_block_read
    ubfx x13, x15, #2, #Lchunk_bits
    cmp x17, x13
    b.lo L_block_scalar
    b.eq L_tree_override
    add x13, x13, #1
    add x12, x12, x13
    add x14, x14, x13, lsl #3
    neg x13, x13
    add x13, x13, #Lchunk_width
L_block_scalar:
    b values_tree_scalar
L_block_read:
    b values_tree_read
L_tree_override:
    asr x16, x15, #(Lchunk_bits + 2)
    mov x13, #0
    ret

// Shared cold path for bounds-checked list reads. Generated leaf functions
// keep all live registers, including the saved link in x9. Only x15-x17
// are scratch. x16 is the list then its element, x17 the absolute index
// and x15 the resulting reference flag.
.globl _gi_tree_value
.p2align 2
_gi_tree_value:
    ldr w15, [x16, #8]
    cmp w15, #2
    b.eq L_tree_leaf
    sub w15, w15, #1
.if Lchunk_bits == 6
    add w15, w15, w15, lsl #1
    lsl w15, w15, #1
.elseif Lchunk_bits == 9
    add w15, w15, w15, lsl #3
.elseif Lchunk_bits == 7
    sub w15, w15, w15, lsl #3
    neg w15, w15
.else
.error "Unsupported list chunk width"
.endif
    lsr x15, x17, x15
    and x15, x15, #(Lchunk_width - 1)
    add x16, x16, x15, lsl #4
    ldr x16, [x16, #32]
    b _gi_tree_value
L_tree_leaf:
    ubfx x15, x17, #Lchunk_bits, #Lchunk_bits
    add x16, x16, x15, lsl #4
    ldp x16, x15, [x16, #32]
    tbnz x17, #63, L_tree_return
    and x17, x17, #(Lchunk_width - 1)
    tbz x15, #1, L_tree_read
    eor x15, x15, x17, lsl #2
    tst x15, #((Lchunk_width - 1) << 2)
    b.ne L_tree_scalar
    asr x16, x15, #(Lchunk_bits + 2)
    b L_tree_scalar_done
.alt_entry values_tree_read
values_tree_read:
L_tree_read:
    ldr x15, [x16, #8]
    tbnz x15, #63, L_tree_scalar
    add x16, x16, x17, lsl #4
    ldp x16, x15, [x16, #32]
    ret
.alt_entry values_tree_scalar
values_tree_scalar:
L_tree_scalar:
    add x16, x16, x17, lsl #3
    ldr x16, [x16, #32]
L_tree_scalar_done:
    mov x15, #0
L_tree_return:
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
.if Lchunk_bits == 9
    mov x9, #Lchunk_bytes
    cmp x8, x9
.else
    cmp x8, #Lchunk_bytes
.endif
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
    ldp x10, x11, [x0, #16]
    cmp x10, #Lchunk_minimum
    b.hs L_edit_chunks
    // Share unchanged children for one edit to a flat tagged list.
    // Neither version may reach tree promotion while the pair is live.
    cmp x2, #Lchunk_minimum
    ccmp x10, #16, #0, lo
    ccmp x9, #1, #0, hs
    b.ne L_edit_copy
    tbnz x11, #63, L_edit_copy
L_edit_pair:
    values_enter
    mov x19, x0
    mov x20, x1
    mov x21, x2
    sub x8, x8, #1
    str x8, [x19]
    mov x0, #1
    mov x1, x21
    add x2, x21, #2
    bl values_allocate
    mov x22, x0
    add x0, x0, #32
    add x1, x19, #32
    ldr x2, [x19, #16]
    lsl x2, x2, #4
    bl _memcpy
    // Keep both addresses, the old capacity and the one changed index
    // in two spare slots. Negative capacities force a real copy on a
    // second edit. Clearing the returned tag prevents put from dropping
    // the displaced child, which still belongs to the old list.
    add x8, x0, x21, lsl #4
    ldr x9, [x19, #24]
    stp x19, x22, [x8]
    stp x9, x20, [x8, #16]
    neg x8, x8
    str x8, [x19, #24]
    str x8, [x22, #24]
    mov x0, x22
    add x1, x22, x20, lsl #4
    str xzr, [x1, #40]
    mov x2, #1
    values_return
L_edit_unique:
    ldr x8, [x0, #24]
    cmp x8, x2
    b.lt L_edit_copy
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
    stp x29, x30, [sp, #-32]!
    mov x29, sp
    stp x1, x2, [sp, #16]
    mov x1, x2
    bl values_reserve
    ldp x1, x8, [sp, #16]
    ldp x29, x30, [sp], #32
    str x8, [x0, #16]
    ldr x2, [x0, #8]
    b L_edit_position
L_edit_chunks:
    values_enter
    stp x3, xzr, [sp, #-16]!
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
    ldp x0, x9, [x24, #32]
    ldr x21, [x0, #16]
    tbz x22, #63, L_edit_descend
    cmp w22, #2
    b.ne L_edit_descend
    // Each parent already has a word marking its child as a reference.
    // On a shared packed leaf use its spare bits for one signed edit.
    // A second index or wider value materializes the leaf normally.
    tbnz x9, #1, L_edit_overlay
    ldr x8, [x0]
    cmp x8, #1
    b.eq L_edit_descend
    b L_edit_defer
L_edit_overlay:
    ubfx x8, x9, #2, #Lchunk_bits
    cmp x8, x20
    b.ne L_edit_flush
L_edit_defer:
    ldr x8, [sp]
    cbz x8, L_edit_flush
    orr x8, x8, x20, lsl #2
    str x8, [x24, #40]
    mov x1, #0
    add sp, sp, #16
    b L_edited
L_edit_tail:
    ldp x0, x9, [x24, #32]
L_edit_flush:
    str x9, [sp, #8]
L_edit_descend:
    mov x1, x20
    mov x2, x21
    ldr x3, [sp]
    bl values_edit
    ldp x8, x9, [sp], #16
    tbz x9, #1, L_edit_link
    ubfx x8, x9, #2, #Lchunk_bits
    asr x9, x9, #(Lchunk_bits + 2)
    add x8, x0, x8, lsl #3
    str x9, [x8, #32]
L_edit_link:
    mov x8, #1
    stp x0, x8, [x24, #32]
L_edited:
    mov x0, x19
    values_return

.globl _gi_put
.p2align 2
_gi_put:
    ldp x10, x8, [x0, #8]
    cmp x1, x8
    b.lo 1f
    b _gi_bounds
1:
    tbz x10, #63, L_put_copy
    ldr x9, [x0]
    cmp x9, #1
    ccmp w10, #1, #0, eq
    b.ne L_put_packed
    add x9, x0, x1, lsl #3
    str x2, [x9, #32]
    ret
L_put_packed:
    // The slow path and unique parent path share the signed edit tag.
    lsl x11, x2, #(Lchunk_bits + 2)
    cmp x2, x11, asr #(Lchunk_bits + 2)
    orr x11, x11, #3
    csel x3, x11, xzr, eq
    cmp x9, #1
    b.ne L_put_copy
    mov x9, x0
L_put_levels:
    sub w10, w10, #1
    cmp w10, #1
    b.eq L_put_one
    mov w11, #Lchunk_bits
    mul w11, w10, w11
    lsr x11, x1, x11
    and x11, x11, #(Lchunk_width - 1)
    add x11, x9, x11, lsl #4
    ldr x9, [x11, #32]
    ldr x11, [x9]
    cmp x11, #1
    b.ne L_put_copy
    b L_put_levels
L_put_one:
    ubfx x10, x1, #Lchunk_bits, #Lchunk_bits
    add x10, x9, x10, lsl #4
    ldp x9, x11, [x10, #32]
    tbnz x11, #1, L_put_pending
    ldr x11, [x9]
    cmp x11, #1
    b.ne L_put_shared
    and x10, x1, #(Lchunk_width - 1)
    add x9, x9, x10, lsl #3
    str x2, [x9, #32]
    ret
L_put_pending:
    eor x11, x11, x1, lsl #2
    tst x11, #((Lchunk_width - 1) << 2)
    b.ne L_put_flush
L_put_shared:
    cbz x3, L_put_copy
    bfi x3, x1, #2, #Lchunk_bits
    str x3, [x10, #40]
    ret
// All ancestors are unique. Materialize the old edit and the new write
// in the same leaf, without traversing those ancestors a second time.
L_put_flush:
    stp x29, x30, [sp, #-48]!
    mov x29, sp
    stp x0, x1, [sp, #16]
    stp x2, x10, [sp, #32]
    mov x0, x9
    ldr x1, [x9, #16]
    bl values_reserve
    ldp x2, x10, [sp, #32]
    ldp x1, x9, [sp, #16]
    ldp x29, x30, [sp], #48
    ldr x11, [x10, #40]
    mov x8, #1
    stp x0, x8, [x10, #32]
    ubfx x8, x11, #2, #Lchunk_bits
    asr x11, x11, #(Lchunk_bits + 2)
    add x8, x0, x8, lsl #3
    str x11, [x8, #32]
    and x9, x9, #(Lchunk_width - 1)
    add x9, x0, x9, lsl #3
    str x2, [x9, #32]
    mov x0, x1
    ret
L_put_copy:
    stp x29, x30, [sp, #-32]!
    mov x29, sp
    stp x2, x3, [sp, #16]
    mov x2, x8
    bl values_edit
    cbz x1, L_put_done
    ldp x10, x11, [sp, #16]
    tbnz x2, #63, L_put_scalar
    str x0, [sp, #16]
    ldp x0, x8, [x1, #32]
    and x11, x11, #1
    stp x10, x11, [x1, #32]
    cbz x8, L_put_restore
    bl _gi_drop
L_put_restore:
    ldr x0, [sp, #16]
    b L_put_done
L_put_scalar:
    str x10, [x1, #32]
L_put_done:
    ldp x29, x30, [sp], #32
    ret

.globl _gi_append
.p2align 2
_gi_append:
    // A flat, uniquely owned list can fill its next slot without a frame.
    // Signed length < capacity excludes paired lists and proves length + 1 fits.
    ldp x8, x9, [x0]
    ldp x10, x11, [x0, #16]
    cmp x8, #1
    ccmp w9, #1, #0, eq
    ccmp x10, x11, #0, eq
    b.ge L_append_slow
    add x8, x10, #1
    str x8, [x0, #16]
    tbnz x9, #63, L_append_packed
    add x10, x0, x10, lsl #4
    and x2, x2, #1
    stp x1, x2, [x10, #32]
    ret
L_append_packed:
    add x10, x0, x10, lsl #3
    str x1, [x10, #32]
    ret
L_append_slow:
    stp x29, x30, [sp, #-32]!
    mov x29, sp
    and x11, x2, #1
    stp x1, x11, [sp, #16]
    mov x1, x10
    cbnz x1, L_append_ready
    tbz x2, #1, L_append_ready
    tbnz x9, #63, L_append_ready
    cmn x8, #1
    b.ne L_append_ready
    adrp x0, values_scalars@PAGE
    add x0, x0, values_scalars@PAGEOFF
L_append_ready:
    adds x2, x1, #1
    b.vc 1f
    b _gi_overflow
1:
    bl values_edit
    ldp x9, x10, [sp, #16]
    ldp x29, x30, [sp], #32
    tbnz x2, #63, L_append_scalar
    stp x9, x10, [x1, #32]
    ret
L_append_scalar:
    str x9, [x1, #32]
    ret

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

// Both inputs are owned. Allocate the complete output only after checking
// the size, so overflow cannot turn into a short allocation.
.globl _gi_text_repeat
.p2align 2
_gi_text_repeat:
    tbnz x1, #63, L_repeat_bad
    ldr x8, [x0, #16]
    cbz x8, L_repeat_ready
    cmp x1, #1
    b.eq L_repeat_ready
    smulh x9, x8, x1
    mul x10, x8, x1
    cbnz x9, L_repeat_overflow
    tbnz x10, #63, L_repeat_overflow
    values_enter
    mov x19, x0
    mov x20, x8
    mov x21, x10
    mov x1, x21
    bl values_text
    mov x22, x0
    cbz x21, L_repeat_done
    add x0, x22, #32
    add x1, x19, #32
    mov x2, x20
    bl _memcpy
L_repeat_copy:
    sub x2, x21, x20
    cmp x2, x20
    csel x2, x2, x20, lo
    add x1, x22, #32
    add x0, x1, x20
    add x20, x20, x2
    bl _memcpy
    cmp x20, x21
    b.lo L_repeat_copy
L_repeat_done:
    mov x0, x19
    bl _gi_drop
    mov x0, x22
    values_return
L_repeat_ready:
    ret
L_repeat_bad:
    b _gi_bounds
L_repeat_overflow:
    b _gi_overflow

.globl _gi_text_join
.p2align 2
_gi_text_join:
    values_enter
    mov x19, x0
    mov x20, x1
    ldr x21, [x19, #16]
    mov x22, #0
    mov x23, #0
    cbz x21, L_join_allocate
    cmp x21, #1
    b.ne L_join_multiple
    mov x1, #0
    bl _gi_borrow_at
    bl _gi_retain
    mov x24, x0
    b L_join_done
L_join_multiple:
    ldr x8, [x20, #16]
    sub x9, x21, #1
    smulh x10, x8, x9
    mul x23, x8, x9
    cbnz x10, L_join_overflow
    tbnz x23, #63, L_join_overflow
L_join_length:
    mov x0, x19
    mov x1, x22
    bl _gi_borrow_at
    ldr x8, [x0, #16]
    adds x23, x23, x8
    b.vs L_join_overflow
    add x22, x22, #1
    cmp x22, x21
    b.lo L_join_length
L_join_allocate:
    mov x1, x23
    bl values_text
    mov x24, x0
    cbz x23, L_join_done
    mov x22, #0
    add x23, x24, #32
L_join_item:
    mov x0, x19
    mov x1, x22
    bl _gi_borrow_at
    add x1, x0, #32
    ldr x2, [x0, #16]
    mov x0, x23
    add x23, x23, x2
    bl _memcpy
    add x22, x22, #1
    cmp x22, x21
    b.hs L_join_done
    ldr x2, [x20, #16]
    cbz x2, L_join_item
    mov x0, x23
    add x1, x20, #32
    add x23, x23, x2
    bl _memcpy
    b L_join_item
L_join_done:
    mov x0, x19
    bl _gi_drop
    mov x0, x20
    bl _gi_drop
    mov x0, x24
    values_return
L_join_overflow:
    b _gi_overflow

// The search kernel reads raw UTF-8 bytes. The unaligned vector loads are
// bounded by the first and last bytes of sixteen complete candidates.
.macro values_candidates offset
    ldr q2, [x0, \offset]
    ldr q3, [x7, \offset]
    cmeq v2.16b, v0.16b, v2.16b
    cmeq v3.16b, v1.16b, v3.16b
    and v2.16b, v2.16b, v3.16b
    shrn v2.8b, v2.8h, #4
    fmov x8, d2
.endm

.globl _gi_borrow_find
.p2align 2
_gi_borrow_find:
    ldr x3, [x0, #16]
    ldr x4, [x1, #16]
    add x0, x0, #32
    add x1, x1, #32
    cbz x2, L_find_valid
    cmp x2, x3
    b.hi L_find_bounds
    b.eq L_find_valid
    ldrb w5, [x0, x2]
    and w5, w5, #0xc0
    cmp w5, #0x80
    b.eq L_find_boundary
L_find_valid:
    cbz x4, L_find_hit
    sub x3, x3, x2
    cmp x3, x4
    b.lo L_find_miss
    cmp x4, #32
    b.hi L_find_long
    sub x3, x3, x4
    add x3, x3, x2
    sub x4, x4, #1
    ldrb w5, [x1]
    ldrb w6, [x1, x4]
    add x7, x0, x4
    dup v0.16b, w5
    dup v1.16b, w6
L_find_step:
    sub x8, x3, x2
    cmp x8, #15
    b.lo L_find_tail
    values_candidates x2
    cbnz x8, L_find_candidate
    add x2, x2, #16
    cmp x2, x3
    b.ls L_find_step
    b L_find_miss
L_find_candidate:
    rbit x8, x8
    clz x8, x8
    add x2, x2, x8, lsr #2
    b L_find_check
L_find_tail:
    // End the last vector exactly at the last legal start. The first
    // 0..15 lanes may lie in an earlier prefix or in the 32-byte header.
    // Drop their nibbles before looking for a candidate or checking it.
    sub x12, x3, #15
    values_candidates x12
    sub x13, x2, x12
    lsl x13, x13, #2
    lsr x8, x8, x13
    cbnz x8, L_find_candidate
    b L_find_miss
L_find_check:
    cmp x4, #1
    b.ls L_find_hit
    add x8, x0, x2
    mov x9, #1
L_find_inside:
    ldrb w10, [x8, x9]
    ldrb w11, [x1, x9]
    cmp w10, w11
    b.ne L_find_more
    add x9, x9, #1
    cmp x9, x4
    b.lo L_find_inside
L_find_hit:
    mov x0, x2
    ret
L_find_more:
    add x2, x2, #1
    cmp x2, x3
    b.ls L_find_step
L_find_miss:
    mov x0, #-1
    ret
L_find_bounds:
    b _gi_bounds
L_find_boundary:
    b _gi_utf8_boundary
L_find_long:
    stp x29, x30, [sp, #-32]!
    mov x29, sp
    str x0, [sp, #16]
    add x0, x0, x2
    mov x2, x1
    mov x1, x3
    mov x3, x4
    bl _memmem
    ldr x8, [sp, #16]
    cmp x0, #0
    sub x0, x0, x8
    csinv x0, x0, xzr, ne
    ldp x29, x30, [sp], #32
    ret

// One-byte query, length 1..15. Load back from the end through the
// text header and shift out all four-bit matches before the payload.
.macro values_short_match data, length
    sub \length, \length, #16
    ldr q1, [\data, \length]
    cmeq v1.16b, v0.16b, v1.16b
    neg \length, \length, lsl #2
    shrn v1.8b, v1.8h, #4
    fmov x11, d1
    lsr x11, x11, \length
.endm

.globl _gi_borrow_contains
.p2align 2
_gi_borrow_contains:
    ldr x8, [x1, #16]
    cmp x8, #1
    b.ne L_contains_many
    ldr x8, [x0, #16]
    ldrb w9, [x1, #32]
    add x0, x0, #32
    dup v0.16b, w9
    cmp x8, #16
    b.lo L_contains_short
    add x10, x0, x8
    sub x10, x10, #16
L_contains_vector:
    ldr q1, [x0]
    cmeq v1.16b, v0.16b, v1.16b
    umaxv b1, v1.16b
    fmov w11, s1
    cbnz w11, L_contains_yes
    cmp x0, x10
    b.eq L_contains_no
    add x0, x0, #16
    cmp x0, x10
    csel x0, x0, x10, lo
    b L_contains_vector
L_contains_short:
    cbz x8, L_contains_no
    values_short_match x0, x8
    cbz x11, L_contains_no
L_contains_yes:
    mov x0, #1
    ret
L_contains_no:
    mov x0, #0
    ret
L_contains_many:
    stp x29, x30, [sp, #-16]!
    mov x29, sp
    mov x2, #0
    bl _gi_borrow_find
    cmn x0, #1
    cset x0, ne
    ldp x29, x30, [sp], #16
    ret

// A lowered byte-scanning loop returns its original start if the loop
// is already finished, and otherwise returns the end offset on a miss.
.globl _gi_borrow_scan
.p2align 2
_gi_borrow_scan:
    ldr x8, [x0, #16]
    cmp x1, x8
    b.ge L_scan_done
    tbnz x1, #63, L_scan_bounds
    cmp x2, #255
    b.hi L_scan_miss
    stp x29, x30, [sp, #-32]!
    mov x29, sp
    add x0, x0, #32
    stp x0, x8, [sp, #16]
    add x0, x0, x1
    sub x9, x8, x1
    mov x1, x2
    mov x2, x9
    bl _memchr
    ldp x8, x9, [sp, #16]
    cmp x0, #0
    sub x0, x0, x8
    csel x0, x9, x0, eq
    ldp x29, x30, [sp], #32
    ret
L_scan_done:
    mov x0, x1
    ret
L_scan_miss:
    mov x0, x8
    ret
L_scan_bounds:
    b _gi_bounds

// Checked row access and binary search share a width-specialized decoder.
// Intermediate products are bounded by the compiler's affine proof.
.macro values_decode width, ptr
    ldrb w9, [\ptr, #32]
    .if (\width & 1) == 0
        ldrb w10, [\ptr, #33]
        madd x9, x9, x2, x10
    .endif
    .set L_digit_lane, 2 - (\width & 1)
    .rept (\width - 1) / 2
        ldrb w10, [\ptr, #(L_digit_lane + 32)]
        ldrb w11, [\ptr, #(L_digit_lane + 33)]
        madd x10, x10, x2, x11
        madd x9, x9, x14, x10
        .set L_digit_lane, L_digit_lane + 2
    .endr
.endm

.macro values_digits width, shift
.globl _gi_digits\width
.p2align 2
_gi_digits\width:
.if \shift
    lsl x8, x1, #\shift
    cmp x1, x8, asr #\shift
    b.ne 1f
    ldr x8, [x0, #16]
    lsr x8, x8, #\shift
    cmp x1, x8
    b.hs 2f
    add x0, x0, x1, lsl #\shift
.else
    mov x8, #\width
    smulh x9, x1, x8
    mul x1, x1, x8
    cmp x9, x1, asr #63
    b.ne 1f
    ldr x8, [x0, #16]
    subs x8, x8, #\width
    ccmp x1, x8, #2, hs
    b.hi 2f
    add x0, x0, x1
.endif
    .if \width > 2
        mul x14, x2, x2
    .endif
    values_decode \width, x0
    sub x0, x9, x3
    ret
1:  b _gi_overflow
2:  b _gi_bounds

    values_search \width, \shift, 0
    values_search \width, \shift, 1
.endm

.macro values_search width, shift, exact
    .if \exact == 0
.globl _gi_digit_bound\width
.p2align 2
_gi_digit_bound\width:
    .else
.globl _gi_digit_exact\width
.p2align 2
_gi_digit_exact\width:
    .endif
    ldr x5, [x0, #16]
.if \shift
    lsr x5, x5, #\shift
.else
    mov x13, #\width
    udiv x5, x5, x13
.endif
    // A negative raw key is below all rows or a positive signed overflow.
    // The original key sign distinguishes the two, even on unsorted input.
    adds x3, x1, x3
    b.mi 4f
    mov x4, #0
    .if \exact
        mov x12, #0
    .endif
    .if \width > 2
        mul x14, x2, x2
    .endif
    cbz x5, 2f
1:
    add x6, x4, x5
    lsr x6, x6, #1
.if \shift
    add x7, x0, x6, lsl #\shift
.else
    madd x7, x6, x13, x0
.endif
    values_decode \width, x7
    cmp x9, x3
    .if \exact
        // Track the row that actually advanced lo, including unsorted input.
        csel x12, x9, x12, ls
    .endif
    // Two pairs fit the short conditional-select path. For longer
    // dependency chains a branch lets the CPU start the next load.
.if \width > 4
    b.hi 3f
    add x4, x6, #1
    cmp x4, x5
    b.lo 1b
    b 2f
3:  mov x5, x6
.else
    csel x5, x6, x5, hi
    add x6, x6, #1
    csel x4, x6, x4, ls
.endif
    cmp x4, x5
    b.lo 1b
2:
    .if \exact
        cmp x12, x3
        csel x0, x4, xzr, eq
        ret
4:      mov x0, #0
    .else
        mov x0, x4
        ret
4:      cmp x1, #0
        csel x0, xzr, x5, lt
    .endif
    ret
.endm

values_digits 2, 1
values_digits 3, 0
values_digits 4, 2
values_digits 5, 0
values_digits 6, 0
values_digits 7, 0
values_digits 8, 3

// Directory entries are either the prefix count of an empty page or a
// tagged offset to four 16-bit prefixes and four aligned masks. Exact mode
// returns zero for a miss and a one-based ordinal for a hit.
.globl _gi_rank_bits
.p2align 2
_gi_rank_bits:
    tbnz x1, #63, L_rank_miss
    ldrh w4, [x0, #2]
    lsr x3, x1, #8
    cmp x3, x4
    b.hs L_rank_after
    add x3, x0, x3, lsl #1
    ldrh w4, [x3, #8]
    tbz w4, #15, L_rank_empty
    and x4, x4, #0x7fff
    add x0, x0, x4
    ubfx x3, x1, #6, #2
    add x4, x0, #8
    ldr x4, [x4, x3, lsl #3]
    ldrh w0, [x0, x3, lsl #1]
    mvn x3, x1
    lsl x4, x4, x3
    cbz x2, L_rank_count
    tbz x4, #63, L_rank_miss
L_rank_count:
    fmov d0, x4
    cnt v0.8b, v0.8b
    addv b0, v0.8b
    umov w4, v0.b[0]
    add x0, x0, x4
    ret
L_rank_after:
    ldrh w4, [x0]
L_rank_empty:
    cmp x2, #0
    csel x0, x4, xzr, eq
    ret
L_rank_miss:
    mov x0, #0
    ret

// A page stores its prefix count and just the low bits of each key.
// The final padding byte makes a two-byte load valid in either layout.
.globl _gi_rank_pages
.p2align 2
_gi_rank_pages:
    ldrh w3, [x0, #2]
    ldrb w4, [x0, #4]
    lsr x5, x1, x4
    cmp x5, x3
    b.hs L_page_outside
    add x6, x0, x5, lsl #1
    ldrh w5, [x6, #8]
    ldrh w6, [x6, #10]
    ldrb w7, [x0, #5]
    add x0, x0, x3, lsl #1
    add x0, x0, #10
    mov x8, #-1
    lsl x8, x8, x4
    bic x1, x1, x8
    mov x3, #0
    cmp x5, x6
    b.eq L_page_done
L_page_next:
    add x9, x5, x6
    lsr x9, x9, #1
    lsl x10, x9, x7
    ldrh w10, [x0, x10]
    bic x10, x10, x8
    cmp x10, x1
    csel x6, x9, x6, hi
    add x9, x9, #1
    csel x5, x9, x5, ls
    csel x3, x9, x3, eq
    cmp x5, x6
    b.lo L_page_next
L_page_done:
    cmp x2, #0
    csel x0, x5, x3, eq
    ret
L_page_outside:
    ldrh w3, [x0]
    orr x2, x2, x1, lsr #63
    cmp x2, #0
    csel x0, x3, xzr, eq
    ret

// Reversible pages store 16 low bits per key, the place values and optional
// 4- or 8-bit high parts. Every column is a proved canonical radix digit.
.globl _gi_rank_byte
.p2align 2
_gi_rank_byte:
    ldrh w3, [x0]
    ldrh w4, [x0, #2]
    ldrb w5, [x0, #6]
    ldrb w6, [x0, #7]
    mul w8, w5, w3
    cmp x1, x8
    b.hs L_rank_bounds
    udiv w2, w1, w5
    msub w1, w2, w5, w1
    add x0, x0, x4, lsl #1
    add x0, x0, #10
    ldrh w8, [x0, x2, lsl #1]
    add x0, x0, x3, lsl #1
    ldr w9, [x0, x1, lsl #2]
    add x0, x0, x5, lsl #2
    ldrb w10, [x0]
    ldrb w11, [x0, #1]
    add w10, w10, #1
    cbz w6, L_rank_low
    add x0, x0, #2
    tbnz w6, #3, L_rank_octet
    lsr w4, w2, #1
    ldrb w4, [x0, x4]
    tst w2, #1
    lsr w3, w4, #4
    and w4, w4, #15
    csel w4, w4, w3, eq
    b L_rank_high
L_rank_octet:
    ldrb w4, [x0, x2]
L_rank_high:
    orr w8, w8, w4, lsl #16
L_rank_low:
    udiv w9, w8, w9
    udiv w8, w9, w10
    msub w9, w8, w10, w9
    add w0, w9, w11
    ret
L_rank_bounds:
    b _gi_bounds

// Header: mask, default result, longest key, then a table of 16-bit offsets
// to length, signed result and the exact UTF-8 bytes. Zero means no bucket.
.globl _gi_dispatch
.p2align 2
_gi_dispatch:
    add x0, x0, #32
    ldr x2, [x1, #16]
    add x1, x1, #32
    ldrh w3, [x0, #4]
    cmp x2, x3
    b.hi L_dispatch_miss
    ldrh w3, [x0]
    mov x4, #0
    mov x5, #0
    mov w6, #131
    add x7, x0, #6
    cbz x2, L_dispatch_probe
L_dispatch_hash:
    ldrb w8, [x1, x5]
    madd w4, w4, w6, w8
    add x5, x5, #1
    cmp x5, x2
    b.lo L_dispatch_hash
L_dispatch_probe:
    and x4, x4, x3
    ldrh w5, [x7, x4, lsl #1]
    cbz x5, L_dispatch_miss
    add x4, x4, #1
    add x5, x0, x5
    ldrh w6, [x5]
    cmp x6, x2
    b.ne L_dispatch_probe
    cbz x2, L_dispatch_found
    add x6, x5, #4
    mov x8, #0
L_dispatch_equal:
    ldrb w9, [x1, x8]
    ldrb w10, [x6, x8]
    cmp w9, w10
    b.ne L_dispatch_probe
    add x8, x8, #1
    cmp x8, x2
    b.lo L_dispatch_equal
L_dispatch_found:
    ldrsh x0, [x5, #2]
    ret
L_dispatch_miss:
    ldrsh x0, [x0, #2]
    ret

.globl _gi_borrow_matches
.p2align 2
_gi_borrow_matches:
    ldr x8, [x0, #16]
    cmp x2, x8
    b.hi L_match_no
    sub x8, x8, x2
    ldr x9, [x1, #16]
    cmp x9, x8
    b.hi L_match_no
    add x0, x0, x2
    add x0, x0, #32
    add x1, x1, #32
    mov x2, x9
    stp x29, x30, [sp, #-16]!
    mov x29, sp
    bl _memcmp
    cmp w0, #0
    cset x0, eq
    ldp x29, x30, [sp], #16
    ret
L_match_no:
    mov x0, #0
    ret

.macro values_find name, kernel
.globl \name
.p2align 2
\name:
    values_enter
    mov x19, x0
    mov x20, x1
    bl \kernel
    mov x21, x0
    mov x0, x19
    bl _gi_drop
    mov x0, x20
    bl _gi_drop
    mov x0, x21
    values_return
.endm

values_find _gi_text_find, _gi_borrow_find
values_find _gi_text_matches_at, _gi_borrow_matches
values_find _gi_text_equal, _gi_borrow_text_equal

// Pack one to seven bytes and the length. The other lengths have
// zero low bits and never compare equal to a packed nonempty key.
.globl _gi_text_key
.p2align 2
_gi_text_key:
    ldr x8, [x0, #16]
    cmp x8, #8
    csel x8, x8, xzr, lo
    add x9, x0, #24
    ldr x9, [x9, x8]
    neg x10, x8, lsl #3
    lsr x9, x9, x10
    add x0, x8, x9, lsl #3
    ret

.globl _gi_borrow_text_equal
.p2align 2
_gi_borrow_text_equal:
    cmp x0, x1
    b.eq L_text_same
    ldr x2, [x0, #16]
    ldr x8, [x1, #16]
    cmp x2, x8
    b.ne L_text_different
    cbz x2, L_text_same
    // For 1..8 bytes, read back from each exact end, including only
    // valid header bytes on the left. Ignore differing spare capacity.
    subs x8, x2, #8
    b.hi L_text_compare_bytes
    add x9, x0, #32
    add x10, x1, #32
    ldr x9, [x9, x8]
    ldr x10, [x10, x8]
    neg x8, x8, lsl #3
    eor x9, x9, x10
    lsr x9, x9, x8
    cmp x9, #0
    cset x0, eq
    ret
L_text_compare_bytes:
    stp x29, x30, [sp, #-16]!
    mov x29, sp
    add x0, x0, #32
    add x1, x1, #32
    bl _memcmp
    cmp w0, #0
    cset x0, eq
    ldp x29, x30, [sp], #16
    ret
L_text_same:
    mov x0, #1
    ret
L_text_different:
    mov x0, #0
    ret

// Return the UTF-8 width of a Unicode White_Space character, or zero.
// The caller always points at a scalar boundary in validated text.
.p2align 2
values_whitespace:
    ldrb w9, [x0]
    cmp w9, #32
    b.eq L_white_one
    sub w10, w9, #9
    cmp w10, #4
    b.ls L_white_one
    cmp w9, #0xc2
    b.lo L_white_none
    b.eq L_white_two
    cmp w9, #0xe1
    b.lo L_white_none
    cmp w9, #0xe3
    b.hi L_white_none
    ldrb w10, [x0, #1]
    ldrb w11, [x0, #2]
    and w9, w9, #15
    and w10, w10, #63
    and w11, w11, #63
    orr w11, w11, w10, lsl #6
    orr w11, w11, w9, lsl #12
    mov w9, #0x1680
    cmp w11, w9
    b.eq L_white_three
    cmp w11, #0x3000
    b.eq L_white_three
    sub w11, w11, #0x2000
    cmp w11, #10
    b.ls L_white_three
    cmp w11, #0x28
    b.eq L_white_three
    cmp w11, #0x29
    b.eq L_white_three
    cmp w11, #0x2f
    b.eq L_white_three
    cmp w11, #0x5f
    b.eq L_white_three
L_white_none:
    mov x0, #0
    ret
L_white_one:
    mov x0, #1
    ret
L_white_two:
    ldrb w9, [x0, #1]
    cmp w9, #0x85
    b.eq 1f
    cmp w9, #0xa0
    b.ne L_white_none
1:
    mov x0, #2
    ret
L_white_three:
    mov x0, #3
    ret

.globl _gi_text_trim
.p2align 2
_gi_text_trim:
    values_enter
    mov x19, x0
    mov x20, #0
    ldr x21, [x0, #16]
    add x22, x0, #32
L_trim_left:
    cmp x20, x21
    b.hs L_trim_done
    add x0, x22, x20
    bl values_whitespace
    cbz x0, L_trim_right
    add x20, x20, x0
    b L_trim_left
L_trim_right:
    mov x23, x21
L_trim_previous:
    sub x23, x23, #1
    ldrb w8, [x22, x23]
    and w8, w8, #0xc0
    cmp w8, #0x80
    b.eq L_trim_previous
    add x0, x22, x23
    bl values_whitespace
    cbz x0, L_trim_done
    mov x21, x23
    cmp x20, x21
    b.lo L_trim_right
L_trim_done:
    mov x0, x19
    mov x1, x20
    mov x2, x21
    bl _gi_slice
    values_return

// ASCII input can stay in a unique text buffer. Non-ASCII input takes the
// root-locale UTF-8 mapping as a whole to preserve context-sensitive cases.
.globl _gi_text_lower
.p2align 2
_gi_text_lower:
    mov x1, #65
    mov x2, #0
    b values_case

.globl _gi_text_upper
.p2align 2
_gi_text_upper:
    mov x1, #97
    mov x2, #1
    b values_case

.globl _gi_text_fold
.p2align 2
_gi_text_fold:
    mov x1, #65
    mov x2, #2
    b values_case

.section __TEXT,__const
values_root_locale:
    .byte 0
.text
.p2align 2
values_case:
    ldr x3, [x0, #16]
    add x8, x0, #32
    mov x9, #0
    cbz x3, L_case_same
    dup v0.16b, w1
    movi v1.16b, #26
    cmp x3, #16
    b.lo L_case_test
    movi v2.16b, #0
    movi v3.16b, #0
L_case_check_block:
    ldr q4, [x8, x9]
    orr v2.16b, v2.16b, v4.16b
    sub v4.16b, v4.16b, v0.16b
    cmhi v4.16b, v1.16b, v4.16b
    orr v3.16b, v3.16b, v4.16b
    add x9, x9, #16
    subs x10, x3, x9
    b.eq L_case_checked
    cmp x10, #16
    b.hs L_case_check_block
    sub x9, x3, #16
    b L_case_check_block
L_case_checked:
    // Any high bit requires Unicode. The other seven report ASCII edits.
    sri v2.16b, v3.16b, #1
    umaxv b2, v2.16b
    umov w11, v2.b[0]
    cbz w11, L_case_same
    and w11, w11, #128
    b L_case_begin
L_case_test:
    // Both masks exclude the leading lanes inside the Text header.
    sub x9, x3, #16
    ldr q4, [x8, x9]
    neg x10, x9, lsl #2
    cmlt v2.16b, v4.16b, #0
    sub v4.16b, v4.16b, v0.16b
    cmhi v3.16b, v1.16b, v4.16b
    shrn v2.8b, v2.8h, #4
    shrn v3.8b, v3.8h, #4
    fmov x11, d2
    fmov x12, d3
    lsr x11, x11, x10
    lsr x10, x12, x10
    cbnz x11, L_case_begin
    cbnz x10, L_case_begin
L_case_same:
    ret
L_case_begin:
    values_enter
    mov x19, x0
    mov x20, x3
    mov x21, x1
    cbnz x11, L_case_unicode
    ldr x9, [x19]
    cmp x9, #1
    b.eq L_case_owned
    // Map directly into the result, retaining the source until all
    // bytes are written. A unique source can serve as its own result.
    mov x1, x20
    bl values_text
L_case_owned:
    add x8, x0, #32
    add x12, x19, #32
    mov x9, #0
    cmp x20, #16
    b.lo L_case_tail
    dup v0.16b, w21
    movi v1.16b, #26
    movi v2.16b, #32
L_case_vector:
    ldr q3, [x12, x9]
    sub v4.16b, v3.16b, v0.16b
    cmhi v4.16b, v1.16b, v4.16b
    and v4.16b, v4.16b, v2.16b
    eor v3.16b, v3.16b, v4.16b
    str q3, [x8, x9]
    add x9, x9, #16
    sub x10, x20, x9
    cmp x10, #16
    b.hs L_case_vector
    cbz x10, L_case_return
    // ASCII upper and lower mappings are idempotent on overlap.
    sub x9, x20, #16
    b L_case_vector
L_case_tail:
    ldrb w10, [x12, x9]
    sub w11, w10, w21
    cmp w11, #26
    eor w11, w10, #32
    csel w10, w11, w10, lo
    strb w10, [x8, x9]
    add x9, x9, #1
    cmp x9, x20
    b.lo L_case_tail
L_case_return:
    cmp x0, x19
    b.eq L_case_complete
    mov x24, x0
L_case_finish_drop:
    mov x0, x19
    bl _gi_drop
    mov x0, x24
L_case_complete:
    values_return
L_case_unicode:
    mov x21, x2
    lsr x8, x20, #31
    cbnz x8, L_case_overflow
    sub sp, sp, #16
    str wzr, [sp]
    adrp x0, values_root_locale@PAGE
    add x0, x0, values_root_locale@PAGEOFF
    mov w1, #0
    mov x2, sp
    bl _ucasemap_open
    cbz x0, L_case_error
    mov x22, x0
    mov x23, x20
L_case_allocate:
    mov x0, #0
    mov x1, #0
    mov x2, x23
    bl values_allocate
    mov x24, x0
    mov x0, x22
    add x1, x24, #32
    mov w2, w23
    add x3, x19, #32
    mov w4, w20
    mov x5, sp
    str wzr, [sp]
    cmp x21, #1
    b.eq L_case_upper
    b.hi L_case_fold
    bl _ucasemap_utf8ToLower
    b L_case_finish
L_case_fold:
    bl _ucasemap_utf8FoldCase
    b L_case_finish
L_case_upper:
    bl _ucasemap_utf8ToUpper
L_case_finish:
    tbnz w0, #31, L_case_overflow
    uxtw x8, w0
    ldr w9, [sp]
    cmp w9, #15
    b.ne L_case_result
    cmp x8, x23
    b.ls L_case_error
    mov x23, x8
    mov x0, x24
    bl _gi_drop
    b L_case_allocate
L_case_result:
    cmp w9, #0
    b.gt L_case_error
    cmp x8, x23
    b.hi L_case_overflow
    str x8, [x24, #16]
    mov x0, x22
    bl _ucasemap_close
    add sp, sp, #16
    b L_case_finish_drop
L_case_overflow:
    b _gi_overflow
L_case_error:
    b _gi_unicode_error

.globl _gi_text_nfc
.p2align 2
_gi_text_nfc:
    mov x1, #0
    b values_normalize
.globl _gi_text_nfd
.p2align 2
_gi_text_nfd:
    mov x1, #1
    b values_normalize
.globl _gi_text_nfkc
.p2align 2
_gi_text_nfkc:
    mov x1, #2
    b values_normalize
.globl _gi_text_nfkd
.p2align 2
_gi_text_nfkd:
    mov x1, #3
    b values_normalize

// ASCII already satisfies all four normal forms. For other text use the
// platform Unicode data. The UTF-16 scratch buffers are ordinary counted
// allocations, never visible as text outside this routine.
.p2align 2
values_normalize:
    ldr x8, [x0, #16]
    add x9, x0, #32
    cmp x8, #16
    b.lo L_normal_tail
L_normal_ascii:
    ldr q0, [x9], #16
    umaxv b0, v0.16b
    umov w10, v0.b[0]
    tbnz w10, #7, L_normal_unicode
    sub x8, x8, #16
    cmp x8, #16
    b.hs L_normal_ascii
L_normal_tail:
    cbz x8, L_normal_identity
    ldrb w10, [x9], #1
    sub x8, x8, #1
    tbz w10, #7, L_normal_tail
    b L_normal_unicode
L_normal_identity:
    ret
L_normal_unicode:
    values_enter
    sub sp, sp, #16
    mov x19, x0
    ldr x20, [x19, #16]
    lsr x8, x20, #31
    cbnz x8, L_normal_overflow
    str wzr, [sp]
    mov x0, sp
    cbz x1, L_normal_c
    cmp x1, #2
    b.eq L_normal_kc
    b.hi L_normal_kd
    bl _unorm2_getNFDInstance
    b L_normal_input
L_normal_c:
    bl _unorm2_getNFCInstance
    b L_normal_input
L_normal_kc:
    bl _unorm2_getNFKCInstance
    b L_normal_input
L_normal_kd:
    bl _unorm2_getNFKDInstance
L_normal_input:
    cbz x0, L_normal_error
    mov x21, x0
    mov x0, #0
    mov x1, #0
    lsl x2, x20, #1
    bl values_allocate
    mov x22, x0
    add x0, x22, #32
    mov w1, w20
    add x2, sp, #4
    add x3, x19, #32
    mov w4, w20
    mov x5, sp
    bl _u_strFromUTF8
    ldr w8, [sp]
    cmp w8, #0
    b.gt L_normal_error
    mov x0, x19
    bl _gi_drop
    ldr w24, [sp, #4]
L_normal_buffer:
    mov x0, #0
    mov x1, #0
    lsl x2, x24, #1
    bl values_allocate
    mov x23, x0
    mov x0, x21
    add x1, x22, #32
    ldr w2, [sp, #4]
    add x3, x23, #32
    mov w4, w24
    mov x5, sp
    str wzr, [sp]
    bl _unorm2_normalize
    tbnz w0, #31, L_normal_overflow
    ldr w8, [sp]
    cmp w8, #15
    b.ne L_normal_size
    cmp w0, w24
    b.ls L_normal_error
    mov w24, w0
    mov x0, x23
    bl _gi_drop
    b L_normal_buffer
L_normal_size:
    cmp w8, #0
    b.gt L_normal_error
    cmp w0, w24
    b.hi L_normal_overflow
    mov w24, w0
    mov x0, x22
    bl _gi_drop
L_normal_utf8:
    mov x0, #0
    mov x1, #0
    mov x2, x20
    bl values_allocate
    mov x22, x0
    add x0, x22, #32
    mov w1, w20
    add x2, sp, #8
    add x3, x23, #32
    mov w4, w24
    mov x5, sp
    str wzr, [sp]
    bl _u_strToUTF8
    ldr w8, [sp]
    ldr w9, [sp, #8]
    tbnz w9, #31, L_normal_overflow
    cmp w8, #15
    b.ne L_normal_done
    cmp w9, w20
    b.ls L_normal_error
    mov w20, w9
    mov x0, x22
    bl _gi_drop
    b L_normal_utf8
L_normal_done:
    cmp w8, #0
    b.gt L_normal_error
    cmp w9, w20
    b.hi L_normal_overflow
    str x9, [x22, #16]
    mov x0, x23
    bl _gi_drop
    mov x0, x22
    add sp, sp, #16
    values_return
L_normal_overflow:
    b _gi_overflow
L_normal_error:
    b _gi_unicode_error

.macro values_slice_range source
    ldr x8, [\source, #16]
    cmp x2, x8
    b.hi 86f
    cmp x1, x2
    b.hi 86f
    add x9, \source, #32
    cmp x1, x8
    b.eq 88f
    ldrb w10, [x9, x1]
    and w10, w10, #0xc0
    cmp w10, #0x80
    b.eq 87f
    cmp x2, x8
    b.eq 88f
    ldrb w10, [x9, x2]
    and w10, w10, #0xc0
    cmp w10, #0x80
    b.ne 88f
87:
    b _gi_utf8_boundary
86:
    b _gi_bounds
88:
.endm

// x0 points at an immortal table. Each directory entry addresses a
// complete code for the next 128 uncompressed bytes. Unused source bytes
// denote pairs. Validate both original UTF-8 endpoints, even for empty cuts.
.globl _gi_pair_slice
.p2align 2
_gi_pair_slice:
    values_enter
    add x19, x0, #32
    ldr w22, [x19]
    cmp x2, x22
    b.hi L_pair_bounds
    cmp x1, x2
    b.hi L_pair_bounds
    mov x20, x1
    mov x21, x2
    sub x1, x21, x20
    bl values_text
    cmp x20, x22
    b.eq L_pair_ready
    add x8, x19, #516
    lsr x9, x20, #7
    ldr w9, [x8, x9, lsl #2]
    add x9, x19, x9
    and x10, x20, #0xffffffffffffff80
    add x11, x19, #4
    add x12, x0, #32
L_pair_code:
    ldrb w13, [x9], #1
    ldrh w14, [x11, x13, lsl #1]
    and w15, w14, #255
    cmp w15, w13
    cset w16, ne
L_pair_byte:
    cmp x10, x20
    b.lo L_pair_next
    b.eq L_pair_edge
    cmp x10, x21
    b.ne L_pair_put
L_pair_edge:
    and w17, w15, #0xc0
    cmp w17, #0x80
    b.eq L_pair_boundary
    cmp x10, x21
    b.eq L_pair_ready
L_pair_put:
    strb w15, [x12], #1
L_pair_next:
    add x10, x10, #1
    cmp x10, x22
    b.eq L_pair_ready
    cbz w16, L_pair_code
    lsr w15, w14, #8
    mov w16, #0
    b L_pair_byte
L_pair_ready:
    values_return
L_pair_bounds:
    b _gi_bounds
L_pair_boundary:
    b _gi_utf8_boundary

.globl _gi_slice
.p2align 2
_gi_slice:
    values_slice_range x0
    cbnz x1, L_slice_copy
    cmp x2, x8
    b.ne L_slice_copy
    ret
L_slice_copy:
    stp x29, x30, [sp, #-32]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    mov x19, x0
    add x0, x9, x1
    sub x1, x2, x1
    bl _gi_string
    mov x20, x0
    mov x0, x19
    bl _gi_drop
    mov x0, x20
    ldp x19, x20, [sp, #16]
    ldp x29, x30, [sp], #32
    ret

// The source has an independent reference, even for s = s + slice(s,...).
// The compiler has proved the ASCII arm of a byte loop is an affine
// substitution. Leave the suffix after the last edit pending, just like
// the source. Its non-ASCII arm still sees every original byte offset.
// x0 = owned builder, x1 = borrowed source, x2 = cursor, x3 = bound,
// x4 = pending start, x5 = low | high << 8 | mapped low << 16.
// Return the builder, cursor and pending start in x0, x1 and x2.
.globl _gi_translate
.p2align 2
_gi_translate:
    and x6, x5, #255
    ubfx x7, x5, #8, #8
    sub x7, x7, x6
    add x8, x1, #32
    ldr x9, [x1, #16]
    cmp x3, x9
    csel x3, x3, x9, lo
    mov x10, x3
    mov x11, #0
    sub x12, x3, x2
    dup v0.16b, w6
    dup v1.16b, w7
    mov x15, #-1
    cmp x12, #16
    b.hs L_translate_scan
    cmp x12, #1
    b.eq L_translate_lone
    // A partial vector can start in a previous run or the text header.
    // Mask its first 16 - length lanes, four bits per lane.
    sub x2, x3, #16
    neg x12, x12, lsl #2
    lsl x15, x15, x12
L_translate_scan:
    ldr q2, [x8, x2]
    cmlt v3.16b, v2.16b, #0
    sub v2.16b, v2.16b, v0.16b
    cmhs v2.16b, v1.16b, v2.16b
    shrn v3.8b, v3.8h, #4
    shrn v2.8b, v2.8h, #4
    fmov x12, d3
    fmov x13, d2
    // x15 is minus the first valid bit. Adding it sets the bits from
    // that bit up to the first non-ASCII nibble. Any higher set bits
    // in the result mark non-ASCII bytes, disjoint from ASCII edits.
    and x12, x12, x15
    add x14, x12, x15
    ands x13, x13, x14
    b.eq L_translate_advance
    rbit x14, x13
    clz x14, x14
    add x14, x2, x14, lsr #2
    cmp x14, x10
    csel x10, x14, x10, lo
    clz x13, x13
    add x11, x2, #16
    sub x11, x11, x13, lsr #2
L_translate_advance:
    cbnz x12, L_translate_nonascii
    add x2, x2, #16
    sub x12, x3, x2
    cmp x12, #16
    b.hs L_translate_scan
    cbz x12, L_translate_scanned
    // The overlap is already known to be ASCII. Taking the first and
    // last changed lane is idempotent on this previously scanned prefix.
    sub x2, x3, #16
    b L_translate_scan
L_translate_lone:
    ldrb w12, [x8, x2]
    tbnz w12, #7, L_translate_scanned
    sub w12, w12, w6
    cmp w12, w7
    csel x10, x2, x10, ls
    csel x11, x3, xzr, ls
    mov x2, x3
    b L_translate_scanned
L_translate_nonascii:
    rbit x12, x12
    clz x12, x12
    add x2, x2, x12, lsr #2
L_translate_scanned:
    cbnz x11, L_translate_edit
    mov x1, x2
    mov x2, x4
    ret
L_translate_edit:
    cmp x4, x10
    csel x4, x4, x10, lt
    tbnz x4, #63, L_translate_bounds
    ldrb w12, [x8, x4]
    and w12, w12, #0xc0
    cmp w12, #0x80
    b.eq L_translate_boundary
    stp x29, x30, [sp, #-80]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    stp x21, x22, [sp, #32]
    stp x23, x24, [sp, #48]
    stp x25, x26, [sp, #64]
    mov x19, x8
    ldr x20, [x0, #16]
    mov x21, x10
    mov x22, x11
    mov x23, x2
    mov x24, x5
    mov x25, x4
    sub x1, x22, x25
    adds x26, x20, x1
    b.vs L_translate_overflow
    mov x1, x26
    ldr x8, [x0, #24]
    cmp x1, x8
    b.ls L_translate_reserve
    mov x12, #96
    cmp x9, x12
    csel x9, x9, x12, lo
    cmp x1, x9
    csel x1, x1, x9, hs
L_translate_reserve:
    bl values_reserve
    str x26, [x0, #16]
    mov x26, x0
    add x20, x20, #32
    add x20, x0, x20
    subs x2, x21, x25
    b.eq L_translate_letters
    mov x0, x20
    add x1, x19, x25
    add x20, x20, x2
    bl _memcpy
L_translate_letters:
    and x6, x24, #255
    ubfx x7, x24, #8, #8
    sub x7, x7, x6
    lsr x8, x24, #16
    sub x8, x8, x6
    add x9, x19, x21
    sub x10, x22, x21
    cmp x10, #16
    b.lo L_translate_one
    dup v0.16b, w6
    dup v1.16b, w7
    dup v2.16b, w8
L_translate_block:
    ldr q3, [x9], #16
    sub v4.16b, v3.16b, v0.16b
    cmhs v4.16b, v1.16b, v4.16b
    and v4.16b, v4.16b, v2.16b
    add v3.16b, v3.16b, v4.16b
    str q3, [x20], #16
    sub x10, x10, #16
    cmp x10, #16
    b.hs L_translate_block
    cbz x10, L_translate_done
    sub x10, x10, #16
    add x9, x9, x10
    add x20, x20, x10
    mov x10, #16
    b L_translate_block
L_translate_one:
    ldrb w11, [x9], #1
    sub w12, w11, w6
    cmp w12, w7
    add w12, w11, w8
    csel w11, w12, w11, ls
    strb w11, [x20], #1
    subs x10, x10, #1
    b.ne L_translate_one
L_translate_done:
    mov x0, x26
    mov x1, x23
    mov x2, x22
    ldp x25, x26, [sp, #64]
    ldp x23, x24, [sp, #48]
    ldp x21, x22, [sp, #32]
    ldp x19, x20, [sp, #16]
    ldp x29, x30, [sp], #80
    ret
L_translate_overflow:
    b _gi_overflow
L_translate_boundary:
    b _gi_utf8_boundary
L_translate_bounds:
    b _gi_bounds

.globl _gi_add_slice
.p2align 2
_gi_add_slice:
    mov x11, x3
    b values_add_slice
.globl _gi_add_borrowed_slice
.p2align 2
_gi_add_borrowed_slice:
    mov x11, #0
    b values_add_slice
values_add_slice:
    values_slice_range x3
    values_enter
    mov x19, x0
    mov x20, x11
    sub x21, x2, x1
    add x22, x9, x1
    ldp x23, x9, [x19, #16]
    adds x24, x23, x21
    b.vs L_slice_overflow
    mov x1, x24
    cmp x24, x9
    b.ls L_slice_space
    // Use the source length as a hint only when the builder needs to grow.
    mov x10, #96
    cmp x8, x10
    csel x8, x8, x10, lo
    cmp x1, x8
    csel x1, x8, x1, lo
L_slice_space:
    b values_add_bytes
L_slice_overflow:
    b _gi_overflow

values_add_bytes:
    cbz x21, L_bytes_added
    values_extend
    mov x19, x0
    str x24, [x0, #16]
    add x0, x0, #32
    add x0, x0, x23
    mov x1, x22
    mov x2, x21
    bl _memcpy
L_bytes_added:
    cbz x20, L_bytes_ready
    mov x0, x20
    bl _gi_drop
L_bytes_ready:
    mov x0, x19
    values_return

.globl _gi_add_int
.p2align 2
_gi_add_int:
    values_enter 96
    mov x19, x0
    mov x0, x1
    add x1, sp, #96
    bl _gi_decimal_bytes
    mov x20, x0
    mov x21, x1
    ldp x22, x9, [x19, #16]
    adds x23, x22, x21
    b.vs L_int_overflow
    mov x0, x19
    mov x1, x23
    values_extend
    mov x19, x0
    str x23, [x0, #16]
    add x0, x0, #32
    add x0, x0, x22
    mov x1, x20
    mov x2, x21
    bl _memcpy
    mov x0, x19
    values_return 96
L_int_overflow:
    b _gi_overflow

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
    and x11, x8, x10
    tbnz x11, #62, L_compare_record
    b L_enqueue_pair
L_compare_kind:
    cbz x9, L_pair_same
    cbz x8, L_compare_text
    mov x11, #Lpacked
    cmp x8, x11
    b.eq L_compare_scalars
    tbnz x8, #62, L_compare_record
    values_slots x9, x8, x10
    add x10, x0, #32
    add x11, x1, #32
L_compare_flat:
    ldp x12, x13, [x10], #16
    ldp x14, x15, [x11], #16
    cmp x13, x15
    b.ne L_compare_tags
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
L_compare_tags:
    tbnz x8, #63, L_enqueue_pair
L_pair_different:
    mov x0, #0
    ret
L_compare_record:
    values_mask x11, x1, x10
    values_mask x10, x0, x8
    cmp x10, x11
    b.ne L_pair_different
    cbz x10, L_compare_scalars
    add x11, x0, #32
    add x12, x1, #32
L_compare_field:
    ldr x13, [x11], #8
    ldr x14, [x12], #8
    cmp x13, x14
    b.eq L_compare_field_next
    tbnz x10, #0, L_enqueue_pair
    b L_pair_different
L_compare_field_next:
    lsr x10, x10, #1
    subs x9, x9, #1
    b.ne L_compare_field
    b L_pair_same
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
    tbnz x8, #62, L_compare_mixed
    tbz x8, #63, 1f
    cmp w8, #2
    b.eq L_compare_mixed
1:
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
