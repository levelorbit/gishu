.subsections_via_symbols

.section __TEXT,__const
Ltarget: .ascii "macos-arm64"
Ltarget_end:
Lread_error: .ascii "FileError  Cannot read binary file "
Lread_error_end:
Ltemp_error: .ascii "FileError  Cannot create a private run directory."
Ltemp_error_end:
Ltmp_key: .asciz "TMPDIR"
Ltmp_fallback: .asciz "/tmp"
Ltmp_dir: .asciz "/hellfire.XXXXXX"
Ltmp_file: .asciz "/program"

.text
.p2align 2
.globl _g_os_target
_g_os_target:
    adrp x0, Ltarget@PAGE
    add x0, x0, Ltarget@PAGEOFF
    mov x1, #Ltarget_end-Ltarget
    b _gi_string

// Empty means the worker can inherit the current state via fork.
.globl _g_os_worker_image
_g_os_worker_image:
    mov x0, #0
    mov x1, #0
    b _gi_string

// Bundle and digest bytes are binary, never UTF-8. Expand in reverse so
// a file can also be read directly into the start of its result list.
darwin_bytes:
    stp x29, x30, [sp, #-32]!
    mov x29, sp
    str x0, [sp, #16]
    mov x0, x1
    mov x1, #0
    bl _gi_fill
    ldr x1, [sp, #16]
    ldp x29, x30, [sp], #32
    b darwin_expand

darwin_expand:
    ldr x8, [x0, #16]
    add x9, x0, #32
    cbz x8, 2f
1:
    sub x8, x8, #1
    ldrb w10, [x1, x8]
    str x10, [x9, x8, lsl #3]
    cbnz x8, 1b
2:
    ret

.globl _g_os_bundle_size
_g_os_bundle_size:
    adrp x0, _gi_bundle@PAGE
    add x0, x0, _gi_bundle@PAGEOFF
    ldr x0, [x0]
    tbz x0, #63, 1f
    b _gi_overflow
1:
    ret

.globl _g_os_bundle
_g_os_bundle:
    adrp x8, _gi_bundle@PAGE
    add x8, x8, _gi_bundle@PAGEOFF
    ldr x9, [x8], #8
    tbz x9, #63, 1f
    b _gi_overflow
1:
    subs x9, x9, x0
    b.lo 2f
    cmp x1, x9
    b.hi 2f
    add x0, x8, x0
    b darwin_bytes
2:
    b _gi_bounds

.globl _g_os_utf8
_g_os_utf8:
    stp x29, x30, [sp, #-16]!
    mov x29, sp
    bl _gi_byte_buffer
    ldp x29, x30, [sp], #16
    b _gi_checked_buffer

.globl _g_os_sha_bytes
_g_os_sha_bytes:
    stp x29, x30, [sp, #-64]!
    mov x29, sp
    lsr x8, x2, #32
    cbz x8, 1f
    tbz x2, #63, 2f
    b _gi_bounds
2:
    b _gi_overflow
1:
    bl _gi_byte_buffer
    str x0, [sp, #16]
    ldr x1, [x0, #16]
    add x0, x0, #32
    add x2, sp, #32
    bl _CC_SHA256
    ldr x0, [sp, #16]
    bl _gi_drop
    add x0, sp, #32
    mov x1, #32
    bl darwin_bytes
    ldp x29, x30, [sp], #64
    ret

.globl _g_os_publish
_g_os_publish:
    stp x29, x30, [sp, #-32]!
    mov x29, sp
    stp x0, x2, [sp, #16]
    mov x0, x1
    mov x1, #0
    ldr x2, [x0, #16]
    bl _gi_byte_buffer
    mov x1, x0
    ldp x0, x2, [sp, #16]
    add x2, x2, #2
    ldp x29, x30, [sp], #32
    b _g_os_save

.globl _g_os_read_bytes
_g_os_read_bytes:
    mov x1, #0x7fffffffffffffff
    b _g_os_read_prefix

.globl _g_os_read_prefix
_g_os_read_prefix:
    tbz x1, #63, 1f
    b _gi_bounds
1:
    stp x29, x30, [sp, #-208]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    stp x21, x22, [sp, #32]
    stp x23, x24, [sp, #48]
    mov x24, x1
    mov x19, x0
    bl _gi_c_path
    mov x20, x0
    // O_NONBLOCK prevents waiting on a FIFO before the regular-file check.
    mov w1, #4
    bl _open
    mov w21, w0
    mov x0, x20
    bl _free
    tbnz w21, #31, Lbinary_fail
    mov w0, w21
    add x1, sp, #64
    bl _fstat
    cbnz w0, Lbinary_abort
    ldrh w8, [sp, #68]
    and w8, w8, #0xf000
    cmp w8, #8, lsl #12
    b.ne Lbinary_abort
    ldr x8, [sp, #160]
    tbnz x8, #63, Lbinary_abort
    cmp x8, x24
    csel x22, x8, x24, lo
    mov x24, x8
    mov x0, x22
    mov x1, #0
    bl _gi_fill
    mov x20, x0
    add x23, x0, #32
Lbinary_read:
    cbz x22, Lbinary_end
    mov w0, w21
    mov x1, x23
    mov x8, #0x40000000
    cmp x22, x8
    csel x2, x22, x8, lo
    bl _read
    cbz x0, Lbinary_abort
    tbnz x0, #63, Lbinary_retry
    add x23, x23, x0
    sub x22, x22, x0
    b Lbinary_read
Lbinary_end:
    // Reject a growing file as well as a truncated one.
    ldr x8, [x20, #16]
    cmp x8, x24
    b.eq Lbinary_full
    mov w0, w21
    add x1, sp, #64
    bl _fstat
    cbnz w0, Lbinary_abort
    ldr x8, [sp, #160]
    cmp x8, x24
    b.ne Lbinary_abort
    b Lbinary_close
Lbinary_full:
    mov w0, w21
    add x1, sp, #64
    mov x2, #1
    bl _read
    tbnz x0, #63, Lbinary_retry
    cbnz x0, Lbinary_abort
Lbinary_close:
    mov w0, w21
    bl _close
    cbnz w0, Lbinary_fail
    mov x0, x19
    bl _gi_drop
    mov x0, x20
    add x1, x20, #32
    ldp x23, x24, [sp, #48]
    ldp x21, x22, [sp, #32]
    ldp x19, x20, [sp, #16]
    ldp x29, x30, [sp], #208
    b darwin_expand
Lbinary_retry:
    bl ___error
    ldr w8, [x0]
    cmp w8, #4
    b.eq Lbinary_read
Lbinary_abort:
    mov w0, w21
    bl _close
Lbinary_fail:
    adrp x0, Lread_error@PAGE
    add x0, x0, Lread_error@PAGEOFF
    mov x1, #Lread_error_end-Lread_error
    bl _gi_string
    mov x1, x19
    bl _gi_add_text
    b _gi_fail

// Convert a consumed path. Its caller owns the C string.
darwin_path:
    stp x29, x30, [sp, #-32]!
    mov x29, sp
    str x0, [sp, #16]
    bl _gi_c_path
    str x0, [sp, #24]
    ldr x0, [sp, #16]
    bl _gi_drop
    ldr x0, [sp, #24]
    ldp x29, x30, [sp], #32
    ret

darwin_stat:
    stp x29, x30, [sp, #-32]!
    mov x29, sp
    stp x1, x2, [sp, #16]
    bl darwin_path
    ldp x1, x2, [sp, #16]
    str x0, [sp, #16]
    cbz x2, 1f
    bl _stat
    b 2f
1:
    bl _lstat
2:
    str w0, [sp, #24]
    ldr x0, [sp, #16]
    bl _free
    ldr w0, [sp, #24]
    ldp x29, x30, [sp], #32
    ret

.globl _g_os_exists
_g_os_exists:
    stp x29, x30, [sp, #-160]!
    mov x29, sp
    add x1, sp, #16
    mov x2, #0
    bl darwin_stat
    cmp w0, #0
    cset w0, eq
    ldp x29, x30, [sp], #160
    ret

.globl _g_os_same_file
_g_os_same_file:
    stp x29, x30, [sp, #-336]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    mov x19, x1
    add x1, sp, #48
    mov x2, #1
    bl darwin_stat
    cbz w0, Lsame_second
    mov x0, x19
    bl _gi_drop
    b Lsame_no
Lsame_second:
    mov x0, x19
    ldr x8, [x19, #16]
    cbz x8, Lsame_self
    add x1, sp, #192
    mov x2, #1
    bl darwin_stat
    cbnz w0, Lsame_no
    b Lsame_compare
Lsame_self:
    // An empty second argument designates this executable, including
    // invocation through PATH. Fail closed if its identity is unavailable.
    bl _gi_drop
    str wzr, [sp, #32]
    mov x0, #0
    add x1, sp, #32
    bl __NSGetExecutablePath
    ldr w0, [sp, #32]
    cbz w0, Lsame_yes
    bl _malloc
    cbz x0, Lsame_yes
    mov x19, x0
    add x1, sp, #32
    bl __NSGetExecutablePath
    mov w20, w0
    cbnz w0, Lsame_free
    mov x0, x19
    add x1, sp, #192
    bl _stat
    mov w20, w0
Lsame_free:
    mov x0, x19
    bl _free
    cbnz w20, Lsame_yes
Lsame_compare:
    // Compare device and inode, so aliases and hard links are protected.
    ldr w8, [sp, #48]
    ldr w9, [sp, #192]
    cmp w8, w9
    b.ne Lsame_no
    ldr x8, [sp, #56]
    ldr x9, [sp, #200]
    cmp x8, x9
    b.ne Lsame_no
Lsame_yes:
    mov w0, #1
    b Lsame_done
Lsame_no:
    mov w0, #0
Lsame_done:
    ldp x19, x20, [sp, #16]
    ldp x29, x30, [sp], #336
    ret

// Each run owns a private directory. Remember its exact path so that
// cleanup can never remove a user-supplied filename or descend recursively.
.zerofill __DATA,__bss,darwin_temps,16,3

// fork inherits the exit handler and a copy of the list. A worker must
// never clean its parent's files, even if it fails before its first run.
darwin_registry:
    stp x29, x30, [sp, #-16]!
    mov x29, sp
    bl _getpid
    adrp x8, darwin_temps@PAGE
    add x8, x8, darwin_temps@PAGEOFF
    ldr w9, [x8, #8]
    cmp w9, w0
    b.eq Lregistry_ready
    str xzr, [x8]
    str w0, [x8, #8]
    cbnz w9, Lregistry_ready
    adrp x0, darwin_cleanup@PAGE
    add x0, x0, darwin_cleanup@PAGEOFF
    bl _atexit
    cbz w0, 1f
    b _gi_memory
1:
    adrp x8, darwin_temps@PAGE
    add x8, x8, darwin_temps@PAGEOFF
Lregistry_ready:
    mov x0, x8
    ldp x29, x30, [sp], #16
    ret

darwin_cleanup:
    stp x29, x30, [sp, #-32]!
    mov x29, sp
    str x19, [sp, #16]
    bl darwin_registry
    ldr x19, [x0]
    str xzr, [x0]
1:
    cbz x19, 2f
    add x0, x19, #8
    bl darwin_delete
    mov x0, x19
    ldr x19, [x19]
    bl _free
    b 1b
2:
    ldr x19, [sp, #16]
    ldp x29, x30, [sp], #32
    ret

.globl _g_os_temp
_g_os_temp:
    stp x29, x30, [sp, #-48]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    stp x21, x22, [sp, #32]
    bl darwin_registry
    mov x22, x0
    adrp x0, Ltmp_key@PAGE
    add x0, x0, Ltmp_key@PAGEOFF
    bl _getenv
    cbz x0, Ltemp_default
    ldrb w8, [x0]
    cmp w8, #47
    b.eq Ltemp_start
Ltemp_default:
    adrp x0, Ltmp_fallback@PAGE
    add x0, x0, Ltmp_fallback@PAGEOFF
Ltemp_start:
    mov x19, x0
    bl _strlen
    mov x20, x0
    // next pointer + root + "/hellfire.XXXXXX/program" + NUL
    add x0, x0, #33
    bl _malloc
    cbnz x0, 1f
    b _gi_memory
1:
    mov x21, x0
    add x0, x21, #8
    mov x1, x19
    mov x2, x20
    bl _memcpy
    add x0, x0, x20
    adrp x1, Ltmp_dir@PAGE
    add x1, x1, Ltmp_dir@PAGEOFF
    mov x2, #17
    bl _memcpy
    add x0, x21, #8
    bl _mkdtemp
    cbnz x0, Ltemp_created
    mov x0, x21
    bl _free
    adrp x0, Ltemp_error@PAGE
    add x0, x0, Ltemp_error@PAGEOFF
    mov x1, #Ltemp_error_end-Ltemp_error
    bl _gi_string
    b _gi_fail
Ltemp_created:
    add x0, x0, x20
    add x0, x0, #16
    adrp x1, Ltmp_file@PAGE
    add x1, x1, Ltmp_file@PAGEOFF
    mov x2, #9
    bl _memcpy
    ldr x9, [x22]
    str x9, [x21]
    str x21, [x22]
    add x0, x21, #8
    add x1, x20, #24
    mov x2, #0
    ldp x21, x22, [sp, #32]
    ldp x19, x20, [sp, #16]
    ldp x29, x30, [sp], #48
    b _gi_checked_string

.globl _g_os_remove
_g_os_remove:
    stp x29, x30, [sp, #-48]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    stp x21, x22, [sp, #32]
    bl darwin_path
    mov x19, x0
    bl darwin_registry
    mov x20, x0
Lremove_next:
    ldr x21, [x20]
    cbz x21, Lremove_failed
    mov x0, x19
    add x1, x21, #8
    bl _strcmp
    cbz w0, Lremove_found
    mov x20, x21
    b Lremove_next
Lremove_found:
    mov x0, x19
    bl darwin_delete
    cbz w0, Lremove_failed
    ldr x8, [x21]
    str x8, [x20]
    mov x0, x21
    bl _free
    mov w22, #1
    b Lremove_done
Lremove_failed:
    mov w22, #0
Lremove_done:
    mov x0, x19
    bl _free
    mov w0, w22
    ldp x21, x22, [sp, #32]
    ldp x19, x20, [sp, #16]
    ldp x29, x30, [sp], #48
    ret

// Accept a missing file if staging failed before creating it. The path
// is a writable copy owned by the caller and always ends in "/program".
darwin_delete:
    stp x29, x30, [sp, #-32]!
    mov x29, sp
    str x19, [sp, #16]
    mov x19, x0
    bl _unlink
    cbz w0, Lremove_dir
    bl ___error
    ldr w8, [x0]
    mov w0, #0
    cmp w8, #2
    b.ne Ldelete_done
Lremove_dir:
    mov x0, x19
    bl _strlen
    sub x8, x0, #8
    strb wzr, [x19, x8]
    mov x0, x19
    bl _rmdir
    cmp w0, #0
    cset w0, eq
Ldelete_done:
    ldr x19, [sp, #16]
    ldp x29, x30, [sp], #32
    ret

// File actions modify only the child. Create both output files exclusively
// and inherit stdin unless the driver has saved an input file for replay.
.globl _g_os_run_capture
_g_os_run_capture:
    stp x29, x30, [sp, #-80]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    stp x0, x1, [sp, #32]
    stp x2, x3, [sp, #48]
    str x4, [sp, #64]
    mov x19, #0
Lcapture_paths:
    add x8, sp, #48
    ldr x0, [x8, x19, lsl #3]
    bl darwin_path
    add x8, sp, #48
    str x0, [x8, x19, lsl #3]
    add x19, x19, #1
    cmp x19, #3
    b.lo Lcapture_paths
    mov x20, #-1
    add x0, sp, #72
    bl _posix_spawn_file_actions_init
    cbnz w0, Lcapture_cleanup
    mov x19, #0
Lcapture_stream:
    add x8, sp, #48
    ldr x2, [x8, x19, lsl #3]
    mov w3, #0xa01
    mov w4, #384
    cbnz x19, Lcapture_open
    ldrb w8, [x2]
    cbz w8, Lcapture_next
    mov w3, #0
    mov w4, #0
Lcapture_open:
    add x0, sp, #72
    mov w1, w19
    bl _posix_spawn_file_actions_addopen
    cbnz w0, Lcapture_destroy
Lcapture_next:
    add x19, x19, #1
    cmp x19, #3
    b.lo Lcapture_stream
    ldp x0, x1, [sp, #32]
    stp xzr, xzr, [sp, #32]
    add x2, sp, #72
    bl darwin_run
    mov x20, x0
Lcapture_destroy:
    add x0, sp, #72
    bl _posix_spawn_file_actions_destroy
Lcapture_cleanup:
    ldr x0, [sp, #32]
    bl _gi_drop
    ldr x0, [sp, #40]
    bl _gi_drop
    mov x19, #0
Lcapture_free:
    add x8, sp, #48
    ldr x0, [x8, x19, lsl #3]
    bl _free
    add x19, x19, #1
    cmp x19, #3
    b.lo Lcapture_free
    mov x0, x20
    ldp x19, x20, [sp, #16]
    ldp x29, x30, [sp], #80
    ret

// posix_spawn takes an exact path and an argv array. No shell, PATH
// lookup or quoting is involved. Keep the caller's standard streams.
.globl _g_os_run
_g_os_run:
    mov x2, #0
    b darwin_run

darwin_run:
    stp x29, x30, [sp, #-80]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    stp x21, x22, [sp, #32]
    stp x23, x24, [sp, #48]
    mov x19, x1
    mov x24, x2
    bl darwin_path
    mov x20, x0
    ldr x21, [x19, #16]
    add x0, x21, #2
    mov x1, #8
    bl _calloc
    cbnz x0, 1f
    b _gi_memory
1:
    mov x22, x0
    str x20, [x22]
    mov x23, #0
Lrun_argument:
    cmp x23, x21
    b.hs Lrun_spawn
    mov x0, x19
    mov x1, x23
    bl _gi_borrow_at
    bl _gi_c_path
    add x23, x23, #1
    str x0, [x22, x23, lsl #3]
    b Lrun_argument
Lrun_spawn:
    mov x0, x19
    bl _gi_drop
    bl __NSGetEnviron
    ldr x5, [x0]
    add x0, sp, #64
    mov x1, x20
    mov x2, x24
    mov x3, #0
    mov x4, x22
    bl _posix_spawn
    mov x19, #-1
    cbnz w0, Lrun_release
Lrun_wait:
    ldr w0, [sp, #64]
    add x1, sp, #68
    mov w2, #0
    bl _waitpid
    tbz w0, #31, Lrun_status
    bl ___error
    ldr w8, [x0]
    cmp w8, #4
    b.eq Lrun_wait
    b Lrun_release
Lrun_status:
    ldr w8, [sp, #68]
    and w9, w8, #127
    cmp w9, #127
    b.eq Lrun_wait
    ubfx w19, w8, #8, #8
    cbz w9, Lrun_release
    add w19, w9, #128
Lrun_release:
    ldr x0, [x22, x23, lsl #3]
    bl _free
    subs x23, x23, #1
    b.hs Lrun_release
    mov x0, x22
    bl _free
    mov x0, x19
    ldp x23, x24, [sp, #48]
    ldp x21, x22, [sp, #32]
    ldp x19, x20, [sp, #16]
    ldp x29, x30, [sp], #80
    ret
