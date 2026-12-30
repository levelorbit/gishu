.subsections_via_symbols
.zerofill __DATA,__bss,arena_pool,72,3
.set Larena_size, 1048576

.macro arena_address reg
    adrp \reg, arena_pool@PAGE
    add \reg, \reg, arena_pool@PAGEOFF
.endm

.macro arena_record size, heap
    ldp x14, x15, [x8, #40]
    adds x15, x15, \size
    b.vc 90f
    str xzr, [x8, #32]
    b 91f
90:
    add x14, x14, #1
    stp x14, x15, [x8, #40]
.if \heap
    ldp x14, x15, [x8, #56]
    add x14, x14, #1
    add x15, x15, \size
    stp x14, x15, [x8, #56]
.endif
91:
.endm

.text
.p2align 2
.globl _g_os_meter_start
_g_os_meter_start:
    arena_address x8
    ldr x9, [x8, #32]
    mov x0, #0
    cbnz x9, Lmeter_busy
    mov x0, #1
    str x0, [x8, #32]
    stp xzr, xzr, [x8, #40]
    stp xzr, xzr, [x8, #56]
Lmeter_busy:
    ret

.globl _g_os_meter_stop
_g_os_meter_stop:
    arena_address x8
    ldp x9, x0, [x8, #32]
    str xzr, [x8, #32]
    cbnz x9, Lmeter_done
    mov x0, #-1
Lmeter_done:
    ret

.globl _g_os_meter_bytes
_g_os_meter_bytes:
    arena_address x8
    ldr x0, [x8, #48]
    ret

.globl _g_os_meter_heap
_g_os_meter_heap:
    arena_address x8
    ldr x0, [x8, #56]
    ret

.globl _g_os_meter_heap_bytes
_g_os_meter_heap_bytes:
    arena_address x8
    ldr x0, [x8, #64]
    ret

.globl _gi_arena_unpooled
_gi_arena_unpooled:
    arena_address x8
    ldr x13, [x8, #32]
    cbz x13, Lunpooled
    arena_record x0, 1
Lunpooled:
    b _malloc

.globl _gi_arena_table
_gi_arena_table:
    arena_address x8
    ldr x13, [x8, #32]
    cbz x13, Ltable
    mul x12, x0, x1
    arena_record x12, 1
Ltable:
    b _calloc

.globl _g_os_arena_start
_g_os_arena_start:
    arena_address x8
    ldp x9, x10, [x8, #16]
    orr x9, x9, x10
    cbnz x9, Lstart_busy
    ldr x9, [x8]
    cbnz x9, Lstart_ready
    stp x29, x30, [sp, #-16]!
    mov x29, sp
    mov x0, #Larena_size
    bl _malloc
    ldp x29, x30, [sp], #16
    cbz x0, Lstart_busy
    arena_address x8
    mov x9, x0
    add x10, x9, #Larena_size
    stp x9, x10, [x8]
Lstart_ready:
    str x9, [x8, #16]
    mov x0, #1
    ret
Lstart_busy:
    mov x0, #0
    ret

.globl _g_os_arena_stop
_g_os_arena_stop:
    cbz x0, Lstop_done
    arena_address x8
    ldp x9, x10, [x8, #16]
    str xzr, [x8, #16]
    cmp x9, #0
    ccmp x10, #0, #0, ne
    cset x0, eq
Lstop_done:
    ret

.globl _g_os_arena_release
_g_os_arena_release:
    arena_address x8
    ldp x9, x10, [x8, #16]
    orr x9, x9, x10
    mov x0, #0
    cbnz x9, Lrelease_busy
    ldr x0, [x8]
    cbz x0, Lrelease_done
    stp xzr, xzr, [x8]
    stp x29, x30, [sp, #-16]!
    mov x29, sp
    bl _free
    ldp x29, x30, [sp], #16
Lrelease_done:
    mov x0, #1
Lrelease_busy:
    ret

.globl _gi_arena_alloc
_gi_arena_alloc:
    arena_address x8
    ldp x9, x10, [x8, #8]
    cbz x10, Lalloc_heap
    cmp x0, #Larena_size
    b.hi Lalloc_heap
    cbz x0, Lalloc_heap
    add x11, x0, #15
    and x11, x11, #-16
    add x11, x10, x11
    cmp x11, x9
    b.hi Lalloc_heap
    ldp x12, x13, [x8, #24]
    add x12, x12, #1
    stp x11, x12, [x8, #16]
    cbnz x13, Lalloc_pooled_count
    mov x0, x10
    ret
Lalloc_heap:
    ldr x13, [x8, #32]
    cbnz x13, Lalloc_heap_count
    b _malloc
Lalloc_pooled_count:
    arena_record x0, 0
    mov x0, x10
    ret
Lalloc_heap_count:
    arena_record x0, 1
    b _malloc

.globl _gi_arena_free
_gi_arena_free:
    arena_address x8
    ldr x9, [x8]
    cbz x9, Lfree_heap
    sub x10, x0, x9
    cmp x10, #Larena_size
    b.hs Lfree_heap
    ldp x10, x11, [x8, #16]
    subs x11, x11, #1
    ccmp x10, #0, #4, eq
    csel x10, x9, x10, ne
    stp x10, x11, [x8, #16]
    ret
Lfree_heap:
    b _free

.globl _gi_arena_realloc
_gi_arena_realloc:
    arena_address x8
    ldr x9, [x8]
    cbz x9, Lgrow_heap
    sub x10, x0, x9
    cmp x10, #Larena_size
    b.hs Lgrow_heap
    ldr x9, [x0, #8]
    ldr x10, [x0, #24]
    mov x11, #0x8000000000000001
    cmp x9, x11
    lsl x11, x10, #3
    lsl x12, x10, #4
    csel x11, x11, x12, eq
    cmp x9, #0
    csel x10, x10, x11, eq
    add x10, x10, #32
    cmp x1, x10
    b.ls Lgrow_done
    cmp x1, #Larena_size
    b.hi Lmove
    ldr x9, [x8, #16]
    add x11, x10, #15
    and x11, x11, #-16
    add x11, x0, x11
    cmp x11, x9
    b.ne Lmove
    add x11, x1, #15
    and x11, x11, #-16
    add x11, x0, x11
    ldr x9, [x8, #8]
    cmp x11, x9
    b.hi Lmove
    str x11, [x8, #16]
Lgrow_done:
    ldr x13, [x8, #32]
    cbnz x13, Lgrow_pool_count
    ret
Lgrow_heap:
    ldr x13, [x8, #32]
    cbnz x13, Lgrow_heap_count
    b _realloc
Lgrow_pool_count:
    arena_record x1, 0
    ret
Lgrow_heap_count:
    arena_record x1, 1
    b _realloc
Lmove:
    stp x29, x30, [sp, #-32]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    mov x19, x0
    mov x20, x10
    mov x0, x1
    bl _gi_arena_alloc
    cbz x0, Lmove_done
    mov x1, x19
    mov x2, x20
    bl _memcpy
    mov x20, x0
    mov x0, x19
    bl _gi_arena_free
    mov x0, x20
Lmove_done:
    ldp x19, x20, [sp, #16]
    ldp x29, x30, [sp], #32
    ret

// Reuse still serves a logical allocation request. The caller keeps x10.
.globl _gi_arena_reused
_gi_arena_reused:
    arena_address x8
    ldr x13, [x8, #32]
    cbz x13, 1f
    arena_record x1, 0
1:
    ret

// Never hold a slot from an active arena past its last ordinary release.
.globl _gi_arena_cacheable
_gi_arena_cacheable:
    arena_address x8
    ldr x8, [x8]
    sub x8, x0, x8
    cmp x8, #Larena_size
    cset x1, hs
    ret
