/* Begin Hellfire runtime. This portion is licensed under Apache-2.0 WITH LLVM-exception. */
#ifndef GI_NATIVE_X64
#include <limits.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#if defined(_WIN32)
#  define WIN32_LEAN_AND_MEAN
#  define NOMINMAX
#  ifndef _WIN32_WINNT
#    define _WIN32_WINNT 0x0602
#  endif
#  include <windows.h>
#  if defined(GI_CLI)
#    include <shellapi.h>
#    include <fcntl.h>
#    include <io.h>
#    if defined(_MSC_VER)
#      pragma comment(lib, "shell32.lib")
#    endif
#  endif
#elif defined(__APPLE__) && defined(GI_RECURSION)
#  include <pthread.h>
#endif
#endif

#if defined(_M_X64) || defined(__x86_64__)
#  include <emmintrin.h>
#elif defined(__aarch64__)
#  include <arm_neon.h>
#endif
#if defined(__GNUC__) || defined(__clang__)
#  define GI_UNUSED __attribute__((unused))
#else
#  define GI_UNUSED
#endif
#if defined(_MSC_VER)
#  define GI_TLS __declspec(thread)
#  define GI_NORETURN __declspec(noreturn)
#  define GI_NOINLINE __declspec(noinline)
#else
#  define GI_TLS _Thread_local
#  define GI_NORETURN _Noreturn
#  define GI_NOINLINE __attribute__((noinline))
#endif
#define GI_LOCAL static GI_UNUSED
#ifdef GI_NATIVE_X64
/* Native code calls these directly. Keep the rest private so unused
   specializations disappear when building the shared runtime. */
#  define GI_ENTRY
#  define GI_PIECE GI_BOUNDARY
#  define gi_copy_fixed __builtin_memcpy
#else
#  define GI_ENTRY GI_LOCAL
#  define GI_PIECE inline
#  define gi_copy_fixed memcpy
#  define gi_malloc malloc
#  define gi_calloc calloc
#  define gi_realloc realloc
#  define gi_free free
#endif
#if defined(__clang__)
#  define GI_BOUNDARY __attribute__((minsize, noinline))
#  define GI_COLD __attribute__((cold))
#else
#  define GI_BOUNDARY GI_NOINLINE
#  define GI_COLD
#endif
#ifdef GI_LIBRARY
#  define GI_API
#else
#  define GI_API GI_LOCAL
#endif

#ifndef GI_NATIVE_X64
typedef int64_t GiWord;
typedef struct { GiWord refs, kind, length, capacity; } GiHeader;
typedef struct { GiWord value, reference; } GiField;
enum { GI_TEXT, GI_RECORD, GI_INTS, GI_REFS };
#endif
/* Closed programs with only single-word fields need no tagged layout.
   Libraries and programs calling host code accept either representation. */
#ifdef GI_WORD_AGGREGATES
#define GI_IS_TAGGED(kind) 0
#else
#define GI_IS_TAGGED(kind) ((kind) == GI_RECORD)
#endif
/* Internal records with up to 63 fields store one word per field. Scalar
   records use GI_INTS. Otherwise the complement of the reference bitmap
   is a negative kind, leaving all public kinds and tagged fields intact. */
#ifdef GI_PACKED_RECORDS
#define GI_PACKED(mask) (~INT64_C(mask))
#define GI_PRIVATE(k) ((k) < 0)
#else
#define GI_PRIVATE(k) 0
#endif
_Static_assert(sizeof(void *) == 8 && sizeof(GiHeader) == 32 && sizeof(GiField) == 16,
               "Hellfire requires a 64-bit target");

/* Built-in diagnostics are literals. Emit the newline in the same write.
   User-supplied messages keep their explicit byte count in gi_fail. */
#ifndef GI_NATIVE_X64
#define gi_fault(reason) gi_fault_line(reason "\n", sizeof(reason "\n") - 1)
GI_LOCAL GI_COLD GI_NORETURN void gi_fault_line(const char *line, size_t count) {
    fwrite(line, 1, count, stderr);
    exit(1);
}
#endif

#ifdef GI_RECURSION
static GI_TLS uintptr_t gi_low;
static GI_TLS unsigned gi_depth;

GI_LOCAL int gi_enter(void) {
    char marker = 0;
    if (!gi_depth) {
#if defined(_WIN32)
        MEMORY_BASIC_INFORMATION region;
        if (!VirtualQuery(&marker, &region, sizeof region)) gi_fault("StackLimit");
        gi_low = (uintptr_t)region.AllocationBase + 65536;
#elif defined(__APPLE__)
        pthread_t self = pthread_self();
        gi_low = (uintptr_t)pthread_get_stackaddr_np(self) - pthread_get_stacksize_np(self) + 65536;
#else
        gi_low = (uintptr_t)&marker - 524288;
#endif
    }
    return ++gi_depth <= 32768 && (uintptr_t)&marker >= gi_low;
}
GI_LOCAL void gi_leave(void) { --gi_depth; }
#endif

/* Keep the error message and its size out of each inlined arithmetic check. */
GI_ENTRY GI_COLD GI_NOINLINE GI_NORETURN void gi_overflow(void) {
    gi_fault("Overflow");
}

GI_ENTRY GiWord gi_add(GiWord a, GiWord b) {
#if defined(__clang__) || defined(__GNUC__)
    GiWord result;
    if (__builtin_add_overflow(a, b, &result)) gi_overflow();
    return result;
#else
    if ((b > 0 && a > INT64_MAX - b) || (b < 0 && a < INT64_MIN - b)) gi_overflow();
    return a + b;
#endif
}

GI_ENTRY GiWord gi_sub(GiWord a, GiWord b) {
#if defined(__clang__) || defined(__GNUC__)
    GiWord result;
    if (__builtin_sub_overflow(a, b, &result)) gi_overflow();
    return result;
#else
    if ((b < 0 && a > INT64_MAX + b) || (b > 0 && a < INT64_MIN + b)) gi_overflow();
    return a - b;
#endif
}

GI_ENTRY GiWord gi_mul(GiWord a, GiWord b) {
#if defined(__clang__) || defined(__GNUC__)
    GiWord result;
    if (__builtin_mul_overflow(a, b, &result)) gi_overflow();
    return result;
#else
    if ((a > 0 && (b > INT64_MAX / a || b < INT64_MIN / a)) ||
        (a == -1 && b == INT64_MIN) ||
        (a < -1 && (b < INT64_MAX / a || b > INT64_MIN / a))) gi_overflow();
    return a * b;
#endif
}

#ifdef GI_NATIVE_X64
/* Only zero and -1 can make a signed divide instruction fault. */
GI_LOCAL GI_COLD GI_NOINLINE GiWord gi_edge_divisor(GiWord a, GiWord b, int remainder) {
    if (!b) gi_fault("DivideByZero");
    GiWord quotient = gi_sub(0, a);
    return remainder ? 0 : quotient;
}
GI_ENTRY GiWord gi_div(GiWord a, GiWord b) {
    if ((uint64_t)b + 1 <= 1) return gi_edge_divisor(a, b, 0);
    return a / b;
}
GI_ENTRY GiWord gi_mod(GiWord a, GiWord b) {
    if ((uint64_t)b + 1 <= 1) return gi_edge_divisor(a, b, 1);
    return a % b;
}
#else
GI_LOCAL void gi_divisor(GiWord a, GiWord b) {
    if (!b) gi_fault("DivideByZero");
    if (b == -1 && a == INT64_MIN) gi_overflow();
}
GI_ENTRY GiWord gi_div(GiWord a, GiWord b) { gi_divisor(a, b); return a / b; }
GI_ENTRY GiWord gi_mod(GiWord a, GiWord b) { gi_divisor(a, b); return a % b; }
#endif

/* ((x % n) + n) % n. Keep both checked operations even if the remainder
   already has the desired sign. The final division cannot fault. */
GI_LOCAL GiWord gi_mod_shift(GiWord x, GiWord n) {
    GiWord r = gi_mod(x, n);
    GiWord shifted = gi_add(r, n);
    return n > 0 ? (r < 0 ? shifted : r) : (r > 0 ? shifted : r);
}

#ifndef GI_NATIVE_X64
GI_LOCAL GiWord gi_word(const void *p) { return (GiWord)(uintptr_t)p; }
GI_LOCAL GiHeader *gi_header(GiWord h) { return (GiHeader *)(uintptr_t)h; }
GI_LOCAL unsigned char *gi_data(GiWord h) { return (unsigned char *)((uintptr_t)h + sizeof(GiHeader)); }
GI_LOCAL GiWord *gi_words(GiWord h) { return (GiWord *)(void *)gi_data(h); }
GI_LOCAL GiField *gi_fields(GiWord h) { return (GiField *)(void *)gi_data(h); }
GI_LOCAL GiWord gi_byte_count(GiWord h) { return gi_header(h)->length; }

GI_LOCAL GI_COLD GI_NORETURN void gi_fail(GiWord message) {
    fwrite(gi_data(message), 1, (size_t)gi_byte_count(message), stderr);
    fputc('\n', stderr);
    exit(1);
}
#endif

GI_LOCAL void *gi_memory(size_t bytes) {
    void *p = gi_malloc(bytes);
    if (!p) gi_fault("OutOfMemory");
    return p;
}

/* Byte, word and tagged-field widths are powers of two. */
GI_LOCAL unsigned gi_stride_shift(GiWord kind) {
    return kind == GI_TEXT ? 0 : GI_IS_TAGGED(kind) ? 4 : 3;
}

GI_LOCAL size_t gi_stride(GiWord kind) {
    return (size_t)1 << gi_stride_shift(kind);
}

GI_LOCAL size_t gi_size(GiWord kind, GiWord capacity) {
    unsigned shift = gi_stride_shift(kind);
    if ((uint64_t)capacity > (INT64_MAX - sizeof(GiHeader)) >> shift) gi_overflow();
    return sizeof(GiHeader) + ((size_t)capacity << shift);
}

GI_LOCAL GI_NOINLINE GiWord gi_alloc(GiWord kind, GiWord length, GiWord capacity) {
    GiHeader *p = (GiHeader *)gi_memory(gi_size(kind, capacity));
    p->refs = 1;
    p->kind = kind;
    p->length = length;
    p->capacity = capacity;
    return gi_word(p);
}

GI_ENTRY GiWord gi_sequence(GiWord kind, GiWord n) {
    static const GiHeader empty[] = {
        {-1, GI_TEXT, 0, 0}, {-1, GI_RECORD, 0, 0},
        {-1, GI_INTS, 0, 0}, {-1, GI_REFS, 0, 0}
    };
    return n || GI_PRIVATE(kind) ? gi_alloc(kind, n, n) : gi_word(&empty[kind]);
}

GI_API GiWord gi_empty(void) { return gi_sequence(GI_RECORD, 0); }

GI_API GiWord gi_retain(GiWord value) {
    GiHeader *h = gi_header(value);
    if (h && h->refs != -1) h->refs = gi_add(h->refs, 1);
    return value;
}

/* Called while traversing a reference list or a tagged record. */
GI_LOCAL GiWord gi_ref_value(GiWord base, GiWord i) {
    if (gi_header(base)->kind == GI_REFS) return gi_words(base)[i];
    return gi_fields(base)[i].reference ? gi_fields(base)[i].value : 0;
}

GI_LOCAL GiWord gi_child(GiWord base, GiWord i) {
    GiWord kind = gi_header(base)->kind;
    if (kind == GI_REFS) return gi_words(base)[i];
    if (GI_PRIVATE(kind)) return ((~kind >> i) & 1) ? gi_words(base)[i] : 0;
    return GI_IS_TAGGED(kind) ? gi_ref_value(base, i) : 0;
}

#ifdef GI_PATCHES
/* Keep the first shared edit flat (GI_SAVED) for one-off snapshots and
   sequential scans. A second shared edit can start a bounded set of edits
   over this backing. One-based offsets leave zero for empty slots. At most
   half the slots are occupied, even for colliding keys. */
enum { GI_SAVED = GI_REFS + 1, GI_PATCH, GI_PATCH_MIN = 4096, GI_PATCH_BITS = 8,
       GI_PATCH_SLOTS = 1 << GI_PATCH_BITS, GI_PATCH_LIMIT = GI_PATCH_SLOTS / 2 };
typedef struct { GiWord index, value; } GiChange;
typedef struct {
    GiHeader head;
    GiWord backing;
    unsigned used;
    uint8_t offsets[GI_PATCH_SLOTS];
    GiChange changes[GI_PATCH_LIMIT];
} GiPatch;
_Static_assert(GI_PATCH_LIMIT <= UINT8_MAX, "Patch offsets must fit in one byte");

GI_LOCAL GiPatch *gi_patch(GiWord value) { return (GiPatch *)(uintptr_t)value; }

GI_LOCAL unsigned gi_patch_slot(const GiPatch *p, GiWord index) {
    uint64_t hash = (uint64_t)index * UINT64_C(11400714819323198485);
    unsigned i = (unsigned)(hash >> (64 - GI_PATCH_BITS));
    while (p->offsets[i] && p->changes[p->offsets[i] - 1].index != index)
        i = (i + 1) & (GI_PATCH_SLOTS - 1);
    return i;
}

GI_LOCAL GI_BOUNDARY GiWord gi_patch_read(const GiPatch *p, GiWord index) {
    unsigned offset = p->offsets[gi_patch_slot(p, index)];
    return offset ? p->changes[offset - 1].value : gi_words(p->backing)[index];
}
#endif

#if defined(GI_GROUPS) || defined(GI_PACKED_RECORDS)
/* The records in a growing list can share an allocation. Each is still
   independently owned. Negative capacity is a byte offset to the block.
   Slots are never reused, so a retained row stays at a stable address. */
GI_LOCAL GiHeader *gi_block(GiHeader *row) {
    return (GiHeader *)((uintptr_t)row + (uintptr_t)row->capacity);
}

/* Negative layouts are private. Public tagged rows share a nonnegative
   reference mask in the otherwise unused kind of the backing block. */
#define GI_TAGGED(mask) INT64_C(mask)
#define GI_SCALAR_GROUP (-INT64_C(1))
GI_LOCAL GI_BOUNDARY GiWord gi_group(GiWord list, GiWord width, GiWord layout) {
    GiWord kind = layout == GI_SCALAR_GROUP ? GI_INTS : layout < 0 ? layout : GI_RECORD;
    GiWord n = gi_byte_count(list);
    if (n < 4 || gi_header(list)->kind != GI_REFS || gi_header(list)->refs != 1)
        return gi_alloc(kind, width, width);
    /* 1..63 fields. Use an ordinary byte buffer as the backing block. */
    GiWord bytes = (GiWord)sizeof(GiHeader) + (GiWord)gi_stride(kind) * width;
    GiHeader *prev = gi_header(gi_words(list)[n - 1]);
    GiHeader *block = prev && prev->capacity < 0 ? gi_block(prev) : NULL;
    if (!block || block->length + bytes > block->capacity || (layout >= 0 && block->kind != layout)) {
        GiWord count = n < 64 ? n : 64;
        GiWord limit = (4096 - (GiWord)sizeof(GiHeader)) / bytes;
        if (count > limit) count = limit;
        block = gi_header(gi_alloc(GI_TEXT, 0, count * bytes));
        if (layout >= 0) block->kind = layout;
    } else ++block->refs;
    GiHeader *p = (GiHeader *)(gi_data(gi_word(block)) + block->length);
    *p = (GiHeader){1, kind, width, -block->length - (GiWord)sizeof(GiHeader)};
    block->length += bytes;
    return gi_word(p);
}
#endif

#ifdef GI_PAIRS
/* Two versions of a reference list can share ownership of the unchanged
   elements. Both capacities point to the same descriptor (negated so
   ordinary updates and growth copy first). Neither version owns the
   other. Whichever disappears first releases only its changed slot. */
typedef struct {
    GiHeader *original, *copy;
    GiWord capacity, index;
} GiListPair;
#endif

GI_LOCAL GiHeader *gi_release_child(GiHeader *head, GiWord value) {
    GiHeader *child = gi_header(value);
    if (child && child->refs != -1 && !--child->refs) {
        child->refs = gi_word(head);
        return child;
    }
    return head;
}

GI_LOCAL unsigned gi_ref_slot(uint64_t refs) {
#if defined(__clang__) || defined(__GNUC__)
    return (unsigned)__builtin_ctzll(refs);
#else
    unsigned i = 0;
    while (!(refs & (UINT64_C(1) << i))) ++i;
    return i;
#endif
}

#ifdef GI_GROUPS
#define GI_TAGGED_GROUP(h) (GI_IS_TAGGED((h)->kind) && (h)->capacity < 0)
#else
#define GI_TAGGED_GROUP(h) 0
#endif

/* Once a count reaches zero it can hold the next pending free. */
GI_API GI_NOINLINE GiWord gi_drop(GiWord value) {
    GiHeader *head = gi_header(value);
    if (!head || head->refs == -1 || --head->refs) return 0;
    while (head) {
        GiHeader *h = head;
        head = gi_header(h->refs);
#ifdef GI_PAIRS
        if (h->kind == GI_REFS && h->capacity < 0) {
            GiListPair *pair = (GiListPair *)(uintptr_t)-h->capacity;
            pair->original->capacity = pair->capacity;
            pair->copy->capacity = h->length;
            head = gi_release_child(head, gi_words(gi_word(h))[pair->index]);
            gi_free(h);
            continue;
        }
#endif
#if defined(GI_PACKED_RECORDS) || defined(GI_TAGGED_GROUPS)
        if (GI_PRIVATE(h->kind) || GI_TAGGED_GROUP(h)) {
            uint64_t mask = GI_PRIVATE(h->kind) ? (uint64_t)~h->kind : (uint64_t)gi_block(h)->kind;
            for (uint64_t refs = mask; refs; refs &= refs - 1) {
                unsigned i = gi_ref_slot(refs);
                GiWord item = GI_PRIVATE(h->kind) ? gi_words(gi_word(h))[i] : gi_fields(gi_word(h))[i].value;
                head = gi_release_child(head, item);
            }
        } else
#endif
        if (GI_IS_TAGGED(h->kind) || h->kind == GI_REFS) {
#if defined(GI_WORD_AGGREGATES) && defined(__clang__)
            /* Keep one copy of the reference-counting loop. */
#pragma clang loop unroll(disable)
#endif
            for (GiWord i = 0; i < h->length; ++i)
                head = gi_release_child(head, gi_ref_value(gi_word(h), i));
        }
#ifdef GI_GROUPS
        if (h->capacity < 0) {
            GiHeader *block = gi_block(h);
            if (!--block->refs) gi_free(block);
            continue;
        }
#endif
#ifdef GI_PATCHES
        /* Backing is always GI_SAVED and has no children. */
        if (h->kind == GI_PATCH) gi_drop(((GiPatch *)h)->backing);
#endif
        gi_free(h);
    }
    return 0;
}

GI_LOCAL GI_NOINLINE GiWord gi_unique(GiWord value, GiWord required) {
    GiHeader *h = gi_header(value);
    GiWord n = h->length;
    if (required < n) required = n;
    if (h->refs == 1 && required <= h->capacity) return value;
    GiWord capacity = required;
    if (required > n && n <= INT64_MAX / 2) {
        GiWord grown = n < 4 ? 8 : n * 2;
        if (grown > capacity) capacity = grown;
    }
#ifdef GI_PATCHES
    if (h->kind == GI_PATCH) {
        GiPatch *p = gi_patch(value);
        GiWord flat = gi_alloc(GI_SAVED, n, capacity);
        memcpy(gi_words(flat), gi_words(p->backing), (size_t)n * sizeof(GiWord));
        for (unsigned i = 0; i < p->used; ++i)
            gi_words(flat)[p->changes[i].index] = p->changes[i].value;
        gi_drop(value);
        return flat;
    }
#endif
    if (h->refs == 1 && h->capacity >= 0) {
        size_t bytes = gi_size(h->kind, capacity);
        GiHeader *p = (GiHeader *)gi_realloc(h, bytes);
        if (!p) gi_fault("OutOfMemory");
        p->capacity = capacity;
        return gi_word(p);
    }
    GiWord copy = gi_alloc(h->kind, n, capacity);
    if (n) memcpy(gi_data(copy), gi_data(value), (size_t)n * gi_stride(h->kind));
    if (h->kind == GI_REFS || GI_IS_TAGGED(h->kind)) {
        for (GiWord i = 0; i < n; ++i) gi_retain(gi_ref_value(copy, i));
    } else if (GI_PRIVATE(h->kind)) {
        for (uint64_t refs = (uint64_t)~h->kind; refs; refs &= refs - 1)
            gi_retain(gi_words(copy)[gi_ref_slot(refs)]);
    }
    gi_drop(value);
    return copy;
}

/* Only for full replacement of an internal record. All incoming references
   are owned before any of the old fields can be released. */
GI_LOCAL GiWord gi_overwrite(GiWord value) {
    GiHeader *h = gi_header(value);
    if (h->refs != 1) {
        GiWord out = gi_alloc(h->kind, h->length, h->length);
        gi_drop(value);
        return out;
    }
    if (GI_PRIVATE(h->kind)) {
        for (uint64_t refs = (uint64_t)~h->kind; refs; refs &= refs - 1)
            gi_drop(gi_words(value)[gi_ref_slot(refs)]);
    }
    return value;
}

GI_LOCAL GiWord gi_edit_record(GiWord value) {
    return gi_header(value)->refs == 1 ? value : gi_unique(value, gi_byte_count(value));
}

/* The caller proved this field is no longer read. A shared record still
   owns its copy. A unique record can transfer its reference to the callee. */
GI_LOCAL GiWord gi_take_member(GiWord owner, GiWord index) {
    GiWord *field = &gi_words(owner)[index];
    GiWord value = *field;
    if (gi_header(owner)->refs != 1) return gi_retain(value);
    *field = 0;
    return value;
}

GI_LOCAL GiWord gi_edit_member(GiWord *field) {
    *field = gi_edit_record(*field);
    return *field;
}

GI_LOCAL void gi_init(GiWord base, GiWord index, GiWord value, GiWord reference) {
    if (GI_IS_TAGGED(gi_header(base)->kind)) {
        GiField *entry = &gi_fields(base)[index];
        entry->value = value;
        entry->reference = reference;
    } else {
        gi_words(base)[index] = value;
    }
}

GI_LOCAL void gi_replace(GiWord base, GiWord index, GiWord value, GiWord reference) {
    gi_drop(gi_child(base, index));
    gi_init(base, index, value, reference);
}

GI_LOCAL void gi_bound(GiWord base, GiWord index) {
    if ((uint64_t)index >= (uint64_t)gi_byte_count(base)) gi_fault("Bounds");
}

GI_ENTRY GiWord gi_at(GiWord base, GiWord index) {
    gi_bound(base, index);
#ifdef GI_PATCHES
    if (gi_header(base)->kind == GI_PATCH) return gi_patch_read(gi_patch(base), index);
#endif
#ifdef GI_NATIVE_X64
    if (__builtin_expect(GI_IS_TAGGED(gi_header(base)->kind), 0)) return gi_fields(base)[index].value;
    return gi_words(base)[index];
#else
    return GI_IS_TAGGED(gi_header(base)->kind) ? gi_fields(base)[index].value : gi_words(base)[index];
#endif
}

#ifdef GI_LIBRARY
GiWord gi_count(GiWord object) { return gi_byte_count(object); }
GiWord gi_get(GiWord aggregate, GiWord index) {
    if (gi_header(aggregate)->kind == GI_TEXT) gi_fault("Expected aggregate");
    return gi_at(aggregate, index);
}
const char *gi_utf8(GiWord text) {
    if (gi_header(text)->kind != GI_TEXT) gi_fault("Expected Text");
    return (const char *)gi_data(text);
}
#endif

/* Compact, non-escaping constants only. Width and signedness are fixed
   at every call site. Load exactly one element, including the final one. */
GI_LOCAL GiWord gi_compact_at(const unsigned char *data, GiWord count, GiWord index, int width) {
    if ((uint64_t)index >= (uint64_t)count) gi_fault("Bounds");
    if (width == 1) return (data[index / 8] >> (index & 7)) & 1;
    unsigned bits = (unsigned)(width < 0 ? -width : width);
    uint64_t value = 0;
    memcpy(&value, data + (size_t)index * (bits / 8), bits / 8);
    if (width < 0 && bits < 64 && (value >> (bits - 1))) value |= UINT64_MAX << bits;
    GiWord result;
    memcpy(&result, &value, sizeof result);
    return result;
}

GI_ENTRY GiWord gi_reserve(GiWord base, GiWord capacity) {
    if (capacity < 0) gi_fault("Bounds");
    return capacity <= gi_header(base)->capacity ? base : gi_unique(base, capacity);
}

GI_LOCAL GI_NOINLINE GiWord gi_put_general(GiWord base, GiWord index, GiWord item, GiWord reference) {
    gi_bound(base, index);
#ifdef GI_NATIVE_X64
    GiWord kind = gi_header(base)->kind;
    if (kind == GI_INTS || kind == GI_REFS) {
        if (gi_header(base)->refs != 1) base = gi_unique(base, gi_byte_count(base));
        if (kind == GI_REFS) gi_drop(gi_words(base)[index]);
        gi_words(base)[index] = item;
        return base;
    }
#endif
#ifdef GI_PAIRS
    GiHeader *h = gi_header(base);
    if (reference && h->kind == GI_REFS && h->length >= 16 && h->refs > 1 && h->capacity >= 0) {
        GiWord n = h->length;
        GiWord copy = gi_alloc(GI_REFS, n, gi_add(n, sizeof(GiListPair) / sizeof(GiWord)));
        GiWord *data = gi_words(copy);
        memcpy(data, gi_words(base), (size_t)n * sizeof *data);
        data[index] = item;
        GiListPair *pair = (GiListPair *)(data + n);
        *pair = (GiListPair){h, gi_header(copy), h->capacity, index};
        h->capacity = gi_header(copy)->capacity = -gi_word(pair);
        --h->refs;
        return copy;
    }
#endif
    GiWord result = gi_unique(base, gi_byte_count(base));
    gi_replace(result, index, item, reference);
    return result;
}

/* Keep the copy and child ownership work off the stack of a scalar edit. */
GI_ENTRY GiWord gi_put(GiWord base, GiWord index, GiWord item, GiWord reference) {
    GiHeader *h = gi_header(base);
    if (h->refs == 1 && h->kind == GI_INTS && (uint64_t)index < (uint64_t)h->length) {
        gi_words(base)[index] = item;
        return base;
    }
    return gi_put_general(base, index, item, reference);
}

#ifdef GI_PATCHES
GI_LOCAL GI_BOUNDARY GiWord gi_patch_put(GiWord base, GiWord index, GiWord item) {
    GiHeader *h = gi_header(base);
    GiPatch *p;
    if (h->kind == GI_PATCH) {
        p = gi_patch(base);
        if (p->used == GI_PATCH_LIMIT) {
            GiWord flat = gi_unique(base, h->length);
            gi_words(flat)[index] = item;
            return flat;
        }
        if (h->refs != 1) {
            GiPatch *copy = (GiPatch *)gi_memory(sizeof *copy);
            memcpy(copy, p, offsetof(GiPatch, changes) + p->used * sizeof(GiChange));
            copy->head.refs = 1;
            gi_retain(copy->backing);
            gi_drop(base);
            p = copy;
        }
    } else {
        /* Transfer the input reference. Zero inline capacity makes append,
           growth and a saturated patch materialize a flat list in gi_unique. */
        p = (GiPatch *)gi_memory(sizeof *p);
        p->head = (GiHeader){1, GI_PATCH, h->length, 0};
        p->backing = base;
        p->used = 0;
        memset(p->offsets, 0, sizeof p->offsets);
    }
    unsigned slot = gi_patch_slot(p, index);
    if (!p->offsets[slot]) p->offsets[slot] = (uint8_t)++p->used;
    p->changes[p->offsets[slot] - 1] = (GiChange){index, item};
    return gi_word(p);
}

GI_LOCAL GiWord gi_put_scalar(GiWord base, GiWord index, GiWord item) {
    gi_bound(base, index);
    GiHeader *h = gi_header(base);
    if (h->kind == GI_PATCH || (h->kind == GI_SAVED && h->refs != 1))
        return gi_patch_put(base, index, item);
    if (h->kind != GI_INTS && h->kind != GI_SAVED) return gi_put(base, index, item, 0);
    if (h->refs != 1) {
        GiWord n = h->length;
        base = gi_unique(base, n);
        if (n >= GI_PATCH_MIN) gi_header(base)->kind = GI_SAVED;
    }
    gi_words(base)[index] = item;
    return base;
}
#endif

GI_LOCAL int gi_can_append_in_place(GiWord base, GiWord n) {
    return gi_header(base)->refs == 1 && n < gi_header(base)->capacity;
}

GI_LOCAL GI_NOINLINE GiWord gi_append_general(GiWord base, GiWord item, GiWord reference) {
    GiWord n = gi_byte_count(base);
    GiWord length = gi_add(n, 1);
    GiWord result = gi_can_append_in_place(base, n) ? base : gi_unique(base, length);
    /* append([], value) can determine the element type only at this point.
       Both packed kinds have the same stride. Never change a shared header. */
    if (!n && !GI_IS_TAGGED(gi_header(result)->kind))
        gi_header(result)->kind = reference ? GI_REFS : GI_INTS;
    gi_init(result, n, item, reference);
    gi_header(result)->length = length;
    return result;
}

GI_API GiWord gi_append(GiWord base, GiWord item, GiWord reference) {
    GiHeader *h = gi_header(base);
    GiWord n = h->length;
    /* A nonempty list already has its element kind. With room for another
       word, n + 1 fits both the allocation and the length field. */
    if (n && !GI_IS_TAGGED(h->kind) && gi_can_append_in_place(base, n)) {
        h->length = n + 1;
        gi_words(base)[n] = item;
        return base;
    }
    return gi_append_general(base, item, reference);
}

GI_LOCAL int gi_flat_scalars(GiWord kind) {
#ifdef GI_PATCHES
    if (kind == GI_SAVED) return 1;
#endif
    return kind == GI_INTS;
}

GI_ENTRY GiWord gi_text_equal(GiWord a, GiWord b) {
    return a == b || (gi_byte_count(a) == gi_byte_count(b) &&
                      !memcmp(gi_data(a), gi_data(b), (size_t)gi_byte_count(a)));
}

/* Pair identities cap work on shared, deeply nested values. */
typedef struct { GiWord a, b; size_t bucket; } GiPair;
typedef struct { GiPair *pending; size_t count, capacity; } GiPairs;

GI_LOCAL size_t gi_bucket(GiPairs *q, GiWord a, GiWord b) {
    uint64_t mix = ((uint64_t)a >> 3) + ((uint64_t)b >> 3) * UINT64_C(2654435761);
    size_t i = (size_t)(mix ^ (mix >> 19)) & (q->capacity - 1);
    while (q->pending[i].bucket) {
        GiPair item = q->pending[q->pending[i].bucket - 1];
        if (item.a == a && item.b == b) break;
        i = (i + 1) & (q->capacity - 1);
    }
    return i;
}

GI_LOCAL int gi_pair(GiPairs *q, GiWord a, GiWord b) {
    if (a == b) return 1;
    GiHeader *left = gi_header(a), *right = gi_header(b);
    if (!left || !right) return 0;
    if (left->kind == GI_TEXT || right->kind == GI_TEXT)
        return left->kind == right->kind && gi_text_equal(a, b);
    if (left->length != right->length) return 0;
    if (gi_flat_scalars(left->kind) && gi_flat_scalars(right->kind))
        return !memcmp(gi_data(a), gi_data(b), (size_t)left->length * sizeof(GiWord));
    if (q->count == q->capacity / 2) {
        GiPair *old = q->pending;
        size_t previous = q->capacity;
        if (previous > SIZE_MAX / sizeof(GiPair) / 2) gi_overflow();
        q->capacity *= 2;
        q->pending = (GiPair *)gi_calloc(q->capacity, sizeof(GiPair));
        if (!q->pending) gi_fault("OutOfMemory");
        for (size_t i = 0; i < q->count; ++i) {
            q->pending[i].a = old[i].a;
            q->pending[i].b = old[i].b;
            q->pending[gi_bucket(q, old[i].a, old[i].b)].bucket = i + 1;
        }
        if (previous > 8) gi_free(old);
    }
    size_t bucket = gi_bucket(q, a, b);
    if (!q->pending[bucket].bucket) {
        q->pending[q->count].a = a;
        q->pending[q->count].b = b;
        q->pending[bucket].bucket = ++q->count;
    }
    return 1;
}

GI_ENTRY GiWord gi_equal(GiWord a, GiWord b) {
    if (a == b) return 1;
    GiPair first[8] = {{0}};
    GiPairs q = {first, 0, 8};
    int equal = gi_pair(&q, a, b);
    for (size_t p = 0; equal && p < q.count; ++p) {
        GiPair pair = q.pending[p];
        for (GiWord i = 0; equal && i < gi_byte_count(pair.a); ++i) {
            GiWord left = gi_child(pair.a, i), right = gi_child(pair.b, i);
            equal = left || right ? gi_pair(&q, left, right) : gi_at(pair.a, i) == gi_at(pair.b, i);
        }
    }
    if (q.pending != first) gi_free(q.pending);
    return equal;
}

GI_LOCAL int gi_continuation(unsigned char c) { return (c & 192) == 128; }

GI_LOCAL unsigned gi_try_decode(const unsigned char *p, size_t remaining, size_t *width) {
    unsigned first = p[0];
    if (first < 128) { *width = 1; return first; }
    size_t n = first < 224 ? 2 : first < 240 ? 3 : 4;
    if (first < 194 || first >= 245 || n > remaining) return UINT_MAX;
    unsigned code = first & (127u >> n);
    for (size_t j = 1; j < n; ++j) {
        if (!gi_continuation(p[j])) return UINT_MAX;
        code = (code << 6) | (p[j] & 63u);
    }
    if ((n == 3 && code < 2048) || (n == 4 && code < 65536) ||
        (code >= 0xd800 && code <= 0xdfff) || code > 0x10ffff) return UINT_MAX;
    *width = n;
    return code;
}

GI_LOCAL unsigned gi_decode(const unsigned char *p, size_t remaining, size_t *width) {
    unsigned code = gi_try_decode(p, remaining, width);
    if (code == UINT_MAX) gi_fault("InvalidUtf8");
    return code;
}

GI_LOCAL GiWord gi_bytes(const void *p, size_t count) {
    if (count > INT64_MAX) gi_overflow();
    GiWord value = gi_sequence(GI_TEXT, (GiWord)count);
    if (count) memcpy(gi_data(value), p, count);
    return value;
}

GI_ENTRY GI_NOINLINE int gi_valid_utf8(const unsigned char *data, size_t count) {
    while (count) {
        if (*data < 128) { ++data; --count; continue; }
        size_t width;
        if (gi_try_decode(data, count, &width) == UINT_MAX) return 0;
        data += width;
        count -= width;
    }
    return 1;
}

GI_LOCAL void gi_validate_utf8(const unsigned char *data, size_t count) {
    if (!gi_valid_utf8(data, count)) gi_fault("InvalidUtf8");
}

GI_API GiWord gi_string(const char *p, size_t count) {
    gi_validate_utf8((const unsigned char *)p, count);
    return gi_bytes(p, count);
}

GI_ENTRY GiWord gi_len(GiWord value) {
    GiWord n = gi_byte_count(value);
    const unsigned char *data = gi_data(value);
    GiWord length = 0;
    for (GiWord i = 0; i < n; ++i) length += !gi_continuation(data[i]);
    return length;
}

GI_ENTRY GiWord gi_byte_at(GiWord text, GiWord index) {
    gi_bound(text, index);
    return gi_data(text)[index];
}

/* Width and all intermediate products are proven by the compiler. */
GI_LOCAL GiWord gi_digit_value(const unsigned char *p, GiWord radix, GiWord width) {
    GiWord start = width & 1;
    GiWord value = start ? p[0] : 0;
    for (GiWord j = start; j < width; j += 2) {
        GiWord pair = p[j] * radix + p[j + 1];
        value = value * (radix * radix) + pair;
    }
    return value;
}

GI_LOCAL GiWord gi_packed(GiWord text, GiWord index, GiWord radix, GiWord bias, GiWord width) {
    GiWord offset = gi_mul(index, width);
    if ((uint64_t)index >= (uint64_t)gi_byte_count(text) / (uint64_t)width) gi_fault("Bounds");
    return gi_digit_value(gi_data(text) + offset, radix, width) - bias;
}

GI_LOCAL GiWord gi_bound_range(GiWord text, GiWord key, GiWord radix, GiWord bias, GiWord width, int exact) {
    GiWord lo = 0, hi = gi_byte_count(text) / width, previous = 0;
    /* Hoist the correction on long multiply chains. The width is constant
       at every call, so short decoders keep a single signed comparison. */
    if (width > 4 && bias) {
        if ((uint64_t)key + (uint64_t)bias > INT64_MAX) return exact || key < 0 ? lo : hi;
        key += bias;
        bias = 0;
    }
    const unsigned char *p = gi_data(text);
    while (lo < hi) {
        GiWord mid = (lo + hi) / 2;
        GiWord value = gi_digit_value(p + mid * width, radix, width) - bias;
        if (exact && value <= key) previous = value;
        lo = value <= key ? mid + 1 : lo;
        hi = value <= key ? hi : mid;
    }
    return exact && previous != key ? 0 : lo;
}

GI_LOCAL GiWord gi_upper_bound(GiWord text, GiWord key, GiWord radix, GiWord bias, GiWord width) {
    return gi_bound_range(text, key, radix, bias, width, 0);
}

GI_LOCAL unsigned gi_u16(const unsigned char *p) {
    return (unsigned)p[0] | ((unsigned)p[1] << 8);
}

/* Match the page and prefix format used by the ARM64 rank primitive. */
GI_LOCAL GiWord gi_rank_series(GiWord key, GiWord first, GiWord last, GiWord stride, GiWord run, GiWord count, int exact) {
    if (key < first) return 0;
    if (key > last) return exact ? 0 : count;
    if (exact && (key - first) % stride) return 0;
    GiWord rank = ((key - first) / stride + 1) * run;
    return rank < count ? rank : count;
}

GI_LOCAL GiWord gi_rank_bits(const unsigned char *dir, GiWord key, int exact) {
    if (key < 0) return 0;
    uint64_t page = (uint64_t)key >> 8;
    if (page >= gi_u16(dir + 2)) return exact ? 0 : gi_u16(dir);
    unsigned offset = gi_u16(dir + 8 + page * 2);
    if (offset < 32768) return exact ? 0 : offset;
    const unsigned char *group = dir + (offset - 32768);
    unsigned slot = (unsigned)(key >> 6) & 3;
    const unsigned char *p = group + slot * 2;
    uint64_t mask;
    memcpy(&mask, group + 8 + slot * 8, sizeof mask);
    mask <<= 63 - (key & 63);
    if (exact && !(mask >> 63)) return 0;
#if defined(__GNUC__) || defined(__clang__)
    return (GiWord)gi_u16(p) + __builtin_popcountll(mask);
#else
    GiWord count = gi_u16(p);
    for (; mask; mask &= mask - 1) ++count;
    return count;
#endif
}

GI_LOCAL GiWord gi_rank_byte(const unsigned char *dir, GiWord index) {
    unsigned rows = gi_u16(dir), width = dir[6];
    if ((uint64_t)index >= rows * width) gi_fault("Bounds");
    unsigned row = (unsigned)index / width, column = (unsigned)index % width;
    const unsigned char *p = dir + 10 + 2 * gi_u16(dir + 2);
    unsigned value = gi_u16(p + 2 * row);
    p += 2 * rows;
    uint32_t divisor;
    memcpy(&divisor, p + 4 * column, sizeof divisor);
    p += 4 * width;
    if (dir[7]) {
        unsigned top = dir[7] == 4 ? (p[2 + row / 2] >> ((row & 1) * 4)) & 15 : p[2 + row];
        value |= top << 16;
    }
    return (value / divisor) % (1u + p[0]) + p[1];
}

GI_LOCAL GiWord gi_rank_pages(const unsigned char *dir, GiWord key, int exact) {
    unsigned pages = gi_u16(dir + 2), shift = dir[4], scale = dir[5];
    uint64_t page = (uint64_t)key >> shift;
    if (page >= pages) return exact || key < 0 ? 0 : gi_u16(dir);
    const unsigned char *p = dir + 8 + page * 2;
    unsigned lo = gi_u16(p), hi = gi_u16(p + 2), match = 0;
    const unsigned char *values = dir + 10 + pages * 2;
    unsigned mask = (1u << shift) - 1, target = (unsigned)key & mask;
    while (lo < hi) {
        unsigned mid = (lo + hi) / 2;
        unsigned value = gi_u16(values + (mid << scale)) & mask;
        if (value == target) match = mid + 1;
        if (value <= target) lo = mid + 1;
        else hi = mid;
    }
    return exact ? match : lo;
}

GI_LOCAL void gi_boundary(GiWord value, GiWord index) {
    GiWord n = gi_byte_count(value);
    if ((uint64_t)index > (uint64_t)n) gi_fault("Bounds");
    if (index < n && gi_continuation(gi_data(value)[index])) gi_fault("Utf8Boundary");
}

GI_LOCAL void gi_check_slice(GiWord value, GiWord start, GiWord end) {
    if (start < 0 || start > end || end > gi_byte_count(value)) gi_fault("Bounds");
    gi_boundary(value, start);
    gi_boundary(value, end);
}

GI_ENTRY GiWord gi_slice(GiWord value, GiWord start, GiWord end) {
    gi_check_slice(value, start, end);
    if (!start && end == gi_byte_count(value)) return gi_retain(value);
    return gi_bytes(gi_data(value) + start, (size_t)(end - start));
}

/* Dictionary codes use bytes absent from the source. Each block starts
   on a code boundary, including when a UTF-8 scalar straddles the block. */
GI_LOCAL uint32_t gi_u32(const unsigned char *p) {
    return gi_u16(p) | ((uint32_t)gi_u16(p + 2) << 16);
}

GI_LOCAL GiWord gi_pair_slice(GiWord table, GiWord start, GiWord end) {
    const unsigned char *p = gi_data(table);
    GiWord n = gi_u32(p);
    if (start < 0 || start > end || end > n) gi_fault("Bounds");
    GiWord out = gi_sequence(GI_TEXT, end - start);
    if (start == n) return out;
    GiWord at = start & ~INT64_C(127);
    /* The emitter uses two-byte offsets exactly when the encoded table fits. */
    const unsigned char *directory = p + 516;
    const unsigned char *cursor = p + (gi_byte_count(table) <= UINT16_MAX
        ? gi_u16(directory + (at / 128) * 2)
        : gi_u32(directory + (at / 128) * 4));
    while (at <= end && at < n) {
        unsigned code = *cursor++;
        const unsigned char *pair = p + 4 + 2 * code;
        unsigned width = pair[0] == code ? 1 : 2;
        for (unsigned j = 0; j < width; ++j, ++at) {
            if ((at == start || at == end) && gi_continuation(pair[j])) gi_fault("Utf8Boundary");
            if (at >= start && at < end) gi_data(out)[at - start] = pair[j];
        }
    }
    return out;
}

GI_ENTRY GiWord gi_concat(GiWord left, GiWord right) {
    GiWord n = gi_byte_count(left), m = gi_byte_count(right);
    if (!m) return left;
    if (!n) {
        gi_retain(right);
        gi_drop(left);
        return right;
    }
    GiWord length = gi_add(n, m);
    GiWord out = gi_unique(left, length);
    memcpy(gi_data(out) + n, gi_data(left == right ? out : right), (size_t)m);
    gi_header(out)->length = length;
    return out;
}

GI_ENTRY GiWord gi_add_slice(GiWord left, GiWord source, GiWord start, GiWord end) {
    gi_check_slice(source, start, end);
    if (start == end) return left;
    if (!start && end == gi_byte_count(source)) return gi_concat(left, source);
    GiWord n = gi_byte_count(left), length = gi_add(n, end - start);
    /* A run of slices often reconstructs a string about as long as its source.
       On growth only, use that length as a hint capped at a 128-byte object. */
    GiWord capacity = length;
    if (length > gi_header(left)->capacity) {
        GiWord hint = gi_byte_count(source);
        if (hint > 96) hint = 96;
        if (hint > capacity) capacity = hint;
    }
    GiWord out = gi_unique(left, capacity);
    memcpy(gi_data(out) + n, gi_data(source == left ? out : source) + start, (size_t)(end - start));
    gi_header(out)->length = length;
    return out;
}

GI_LOCAL size_t gi_decimal(char *end, GiWord value) {
    char *cursor = end;
    uint64_t magnitude = value < 0 ? 0u - (uint64_t)value : (uint64_t)value;
    do {
        *--cursor = (char)('0' + magnitude % 10);
        magnitude /= 10;
    } while (magnitude);
    if (value < 0) *--cursor = '-';
    return (size_t)(end - cursor);
}

GI_ENTRY GiWord gi_text_int(GiWord value) {
    char digits[24];
    size_t n = gi_decimal(digits + sizeof digits, value);
    return gi_bytes(digits + sizeof digits - n, n);
}

GI_ENTRY GiWord gi_add_int(GiWord left, GiWord value) {
    char digits[24];
    size_t count = gi_decimal(digits + sizeof digits, value);
    GiWord n = gi_byte_count(left), length = gi_add(n, (GiWord)count);
    GiWord out = gi_unique(left, length);
    memcpy(gi_data(out) + n, digits + sizeof digits - count, count);
    gi_header(out)->length = length;
    return out;
}

/* Preserve evaluation order by checking each slice before the next operand.
   The caller keeps borrowed sources alive until all fragments have been copied. */
typedef struct { GiWord source, start, length; char digits[24]; } GiFragment;

GI_LOCAL void gi_piece_text(GiFragment *part, GiWord source) {
    part->source = source;
    part->start = 0;
    part->length = gi_byte_count(source);
}

GI_LOCAL void gi_piece_slice(GiFragment *part, GiWord source, GiWord start, GiWord end) {
    gi_check_slice(source, start, end);
    part->source = source;
    part->start = start;
    part->length = end - start;
}

GI_LOCAL GI_NOINLINE void gi_piece_int(GiFragment *part, GiWord value) {
    part->source = 0;
    part->length = (GiWord)gi_decimal(part->digits + sizeof part->digits, value);
}

/* A short argument can live in its caller's frame for one closed Hellfire call.
   The caller copies any returned alias before this storage leaves scope. */
typedef struct { GiHeader head; unsigned char data[128]; } GiTemporary;

GI_LOCAL GI_PIECE void gi_copy_piece(unsigned char *cursor, const unsigned char *p, size_t n) {
    if (!n) return;
    /* Small pieces are common. Copy both ends at a fixed width, always
       within the two disjoint ranges, including when reusing prefix. */
    if (n <= 3) {
        cursor[0] = p[0];
        cursor[n >> 1] = p[n >> 1];
        cursor[n - 1] = p[n - 1];
    } else if (n <= 8) {
        gi_copy_fixed(cursor, p, 4);
        gi_copy_fixed(cursor + n - 4, p + n - 4, 4);
    } else if (n <= 16) {
        gi_copy_fixed(cursor, p, 8);
        gi_copy_fixed(cursor + n - 8, p + n - 8, 8);
    } else if (n <= 32) {
        gi_copy_fixed(cursor, p, 16);
        gi_copy_fixed(cursor + n - 16, p + n - 16, 16);
    } else {
        memcpy(cursor, p, n);
    }
}

GI_LOCAL GI_NOINLINE GiWord gi_build(GiWord prefix, const GiFragment *pieces, size_t count,
                                     GiTemporary *local) {
    GiWord first = prefix ? gi_byte_count(prefix) : 0;
    GiWord total = first;
    for (size_t i = 0; i < count; ++i) total = gi_add(total, pieces[i].length);
    if (total == first) return prefix ? prefix : gi_sequence(GI_TEXT, 0);
    GiWord out;
    if (local && !prefix && total <= (GiWord)sizeof local->data) {
        local->head = (GiHeader){-1, GI_TEXT, total, total};
        out = gi_word(local);
    } else {
        out = prefix ? gi_unique(prefix, total) : gi_sequence(GI_TEXT, total);
    }
    unsigned char *cursor = gi_data(out) + first;
    for (size_t i = 0; i < count; ++i) {
        const GiFragment *part = &pieces[i];
        size_t n = (size_t)part->length;
        if (!n) continue;
        GiWord source = part->source == prefix ? out : part->source;
        const unsigned char *p = part->source ? gi_data(source) + part->start :
            (const unsigned char *)part->digits + sizeof part->digits - n;
        gi_copy_piece(cursor, p, n);
        cursor += n;
    }
    gi_header(out)->length = total;
    return out;
}

GI_ENTRY GiWord gi_text_bool(GiWord value) {
    static const struct { GiHeader h; char data[6]; } literals[] = {
        {{-1, GI_TEXT, 5, 5}, "false"}, {{-1, GI_TEXT, 4, 4}, "true"}
    };
    return gi_word(&literals[value != 0].h);
}

GI_ENTRY GiWord gi_text_repeat(GiWord value, GiWord count) {
    if (count < 0) gi_fault("Bounds");
    GiWord n = gi_byte_count(value);
    if (count == 1 || !n) return gi_retain(value);
    GiWord total = gi_mul(n, count);
    GiWord out = gi_sequence(GI_TEXT, total);
    if (total) {
        unsigned char *data = gi_data(out);
        memcpy(data, gi_data(value), (size_t)n);
        while (n < total) {
            GiWord chunk = n < total - n ? n : total - n;
            memcpy(data + n, data, (size_t)chunk);
            n += chunk;
        }
    }
    return out;
}

GI_ENTRY GiWord gi_text_join(GiWord values, GiWord delimiter) {
    GiWord count = gi_byte_count(values), separator = gi_byte_count(delimiter);
    if (!count) return gi_sequence(GI_TEXT, 0);
    if (count == 1) return gi_retain(gi_at(values, 0));
    GiWord bytes = gi_mul(separator, count - 1);
    for (GiWord i = 0; i < count; ++i)
        bytes = gi_add(bytes, gi_byte_count(gi_at(values, i)));
    GiWord out = gi_sequence(GI_TEXT, bytes);
    unsigned char *cursor = gi_data(out);
    for (GiWord i = 0; i < count; ++i) {
        if (i && separator) {
            memcpy(cursor, gi_data(delimiter), (size_t)separator);
            cursor += separator;
        }
        GiWord part = gi_at(values, i);
        GiWord n = gi_byte_count(part);
        if (n) {
            memcpy(cursor, gi_data(part), (size_t)n);
            cursor += n;
        }
    }
    return out;
}

GI_LOCAL int gi_space(unsigned c) {
    return (c >= 9 && c <= 13) || c == 32 || c == 0x85 || c == 0xa0 || c == 0x1680 ||
           (c >= 0x2000 && c <= 0x200a) || c == 0x2028 || c == 0x2029 ||
           c == 0x202f || c == 0x205f || c == 0x3000;
}

GI_ENTRY GiWord gi_text_trim(GiWord value) {
    size_t first = 0, end = (size_t)gi_byte_count(value), width;
    const unsigned char *bytes = gi_data(value);
    while (first < end && gi_space(gi_decode(bytes + first, end - first, &width))) first += width;
    while (end > first) {
        size_t p = end - 1;
        while (p > first && gi_continuation(bytes[p])) --p;
        if (!gi_space(gi_decode(bytes + p, end - p, &width))) break;
        end = p;
    }
    return gi_slice(value, (GiWord)first, (GiWord)end);
}

/* Little-endian table of offsets, with linear probing in declaration order.
   The length and the full UTF-8 bytes must match before we return a value. */
GI_LOCAL GiWord gi_dispatch(const unsigned char *table, GiWord key) {
    unsigned mask = gi_u16(table);
    unsigned answer = gi_u16(table + 2);
    size_t n = (size_t)gi_byte_count(key);
    if (n <= gi_u16(table + 4)) {
        const unsigned char *bytes = gi_data(key);
        unsigned bucket = 0;
        for (size_t i = 0; i < n; ++i) bucket = (bucket * 131 + bytes[i]) & mask;
        for (;;) {
            unsigned pos = gi_u16(table + 6 + 2 * bucket);
            if (!pos) break;
            if (n == gi_u16(table + pos) && memcmp(table + pos + 4, bytes, n) == 0) {
                answer = gi_u16(table + pos + 2);
                break;
            }
            bucket = (bucket + 1) & mask;
        }
    }
    return answer >= 32768 ? (GiWord)answer - 65536 : (GiWord)answer;
}

GI_ENTRY GiWord gi_scan(GiWord value, GiWord start, GiWord byte) {
    GiWord n = gi_byte_count(value);
    if (start < 0) gi_fault("Bounds");
    if (start >= n) return start;
    if ((uint64_t)byte > 255) return n;
    const unsigned char *p = gi_data(value);
    const unsigned char *found = (const unsigned char *)memchr(p + start, (int)byte, (size_t)(n - start));
    return found ? (GiWord)(found - p) : n;
}

GI_LOCAL int gi_low_bit(unsigned mask) {
#if defined(__GNUC__) || defined(__clang__)
    return __builtin_ctz(mask);
#else
    int i = 0;
    while (!(mask & 1u)) { ++i; mask >>= 1; }
    return i;
#endif
}

GI_LOCAL int gi_high_bit(unsigned mask) {
#if defined(__GNUC__) || defined(__clang__)
    return 31 - __builtin_clz(mask);
#else
    int i = 0;
    while (mask >>= 1) ++i;
    return i;
#endif
}

/* The surrounding loop still handles every non-ASCII byte. Process only a
   contiguous ASCII run, deferring the unmatched tail exactly as in the source. */
GI_LOCAL GiWord gi_translate(GiWord left, GiWord source, GiWord limit,
                            GiWord *index, GiWord *pending,
                            unsigned low, unsigned high, unsigned mapped) {
    GiWord n = gi_byte_count(source);
    if (limit > n) limit = n;
    const unsigned char *p = gi_data(source);
    GiWord i = *index, first = -1, last = -1;
#if defined(_M_X64) || defined(__x86_64__)
    __m128i begin = _mm_set1_epi8((char)low);
    __m128i span = _mm_set1_epi8((char)(high - low));
    while (limit - i >= 16) {
        __m128i bytes = _mm_loadu_si128((const __m128i *)(const void *)(p + i));
        unsigned stop = (unsigned)_mm_movemask_epi8(bytes);
        unsigned take = stop ? (unsigned)gi_low_bit(stop) : 16;
        __m128i excess = _mm_subs_epu8(_mm_sub_epi8(bytes, begin), span);
        unsigned hits = (unsigned)_mm_movemask_epi8(_mm_cmpeq_epi8(excess, _mm_setzero_si128()));
        hits &= (1u << take) - 1u;
        if (hits) {
            if (first < 0) first = i + gi_low_bit(hits);
            last = i + gi_high_bit(hits);
        }
        i += take;
        if (stop) break;
    }
#elif defined(__aarch64__) && !defined(__AARCH64EB__)
    while (limit - i >= 16) {
        uint8x16_t bytes = vld1q_u8(p + i);
        uint8x16_t other = vcgeq_u8(bytes, vdupq_n_u8(128));
        uint8x16_t mask = vcleq_u8(vsubq_u8(bytes, vdupq_n_u8((uint8_t)low)),
                                   vdupq_n_u8((uint8_t)(high - low)));
        uint8x8_t stop_bytes = vshrn_n_u16(vreinterpretq_u16_u8(other), 4);
        uint8x8_t hit_bytes = vshrn_n_u16(vreinterpretq_u16_u8(mask), 4);
        uint64_t stop = vget_lane_u64(vreinterpret_u64_u8(stop_bytes), 0);
        uint64_t hits = vget_lane_u64(vreinterpret_u64_u8(hit_bytes), 0);
        if (stop) hits &= (stop & (0 - stop)) - 1;
        if (hits) {
            if (first < 0) first = i + (__builtin_ctzll(hits) >> 2);
            last = i + ((63 - __builtin_clzll(hits)) >> 2);
        }
        i += stop ? (__builtin_ctzll(stop) >> 2) : 16;
        if (stop) break;
    }
#endif
    while (i < limit && p[i] < 128) {
        if ((unsigned)p[i] - low <= high - low) {
            if (first < 0) first = i;
            last = i;
        }
        ++i;
    }
    *index = i;
    if (first < 0) return left;
    GiWord start = *pending < first ? *pending : first;
    if (start < first) gi_check_slice(source, start, first);
    *pending = last + 1;
    GiWord prefix = gi_byte_count(left);
    GiWord length = gi_add(prefix, last + 1 - start);
    GiWord hint = n < 96 ? n : 96;
    GiWord out = gi_unique(left, length > hint ? length : hint);
    if (source == left) p = gi_data(out);
    unsigned char *dst = gi_data(out) + prefix;
    if (start < first) memcpy(dst, p + start, (size_t)(first - start));
    for (GiWord j = first; j <= last; ++j) {
        unsigned delta = (unsigned)p[j] - low;
        dst[j - start] = delta <= high - low ? (unsigned char)(mapped + delta) : p[j];
    }
    gi_header(out)->length = length;
    return out;
}

/* Factor the needle at the larger of its two maximal suffixes. The two-way
   search keeps a matched prefix across periodic shifts without a heap table. */
typedef struct { size_t split, period; } GiFactor;

GI_LOCAL GiFactor gi_suffix(const unsigned char *part, size_t m, int reverse) {
    size_t left = 0, right = 1, common = 0, period = 1;
    while (right + common < m) {
        unsigned char a = part[left + common], b = part[right + common];
        if (a == b) {
            if (++common == period) {
                right += period;
                common = 0;
            }
        } else if (reverse ? a < b : a > b) {
            right += common + 1;
            period = right - left;
            common = 0;
        } else {
            left = right++;
            common = 0;
            period = 1;
        }
    }
    GiFactor factor = {left, period};
    return factor;
}

GI_LOCAL GiWord gi_find_long(const unsigned char *p, size_t n, const unsigned char *part, size_t m) {
    GiFactor a = gi_suffix(part, m, 0), b = gi_suffix(part, m, 1);
    GiFactor f = a.split >= b.split ? a : b;
    size_t split = f.split, period = f.period, overlap = 0;
    if (split <= m - period && !memcmp(part, part + period, split))
        overlap = m - period;
    else
        period = split > m - split ? split : m - split + 1;
    size_t start = 0, known = 0;
    while (start <= n - m) {
        size_t k = split > known ? split : known;
        while (k < m && p[start + k] == part[k]) ++k;
        if (k < m) {
            start += k - split + 1;
            known = 0;
        } else {
            k = split;
            while (k > known && p[start + k - 1] == part[k - 1]) --k;
            if (k <= known) return (GiWord)start;
            start += period;
            known = overlap;
        }
    }
    return -1;
}

#if defined(_M_X64) || defined(__x86_64__)
GI_LOCAL inline __m128i gi_equal_bytes(const unsigned char *p, __m128i byte) {
    return _mm_cmpeq_epi8(_mm_loadu_si128((const __m128i *)(const void *)p), byte);
}

/* The final 16 candidates can overlap a previous block. Only a membership
   query for up to eight bytes may combine blocks and skip positional results. */
GI_LOCAL inline GiWord gi_find_block(const unsigned char *p, size_t limit,
        const unsigned char *part, size_t m, __m128i begin, __m128i end, int any) {
    size_t i = 0, tail = limit - 16;
    if (any) {
        for (;;) {
            size_t j = i + 16 <= tail ? i + 16 : tail;
            __m128i a = gi_equal_bytes(p + i, begin);
            __m128i b = gi_equal_bytes(p + j, begin);
            if (m > 1) {
                a = _mm_and_si128(a, gi_equal_bytes(p + i + m - 1, end));
                b = _mm_and_si128(b, gi_equal_bytes(p + j + m - 1, end));
            }
            if (_mm_movemask_epi8(_mm_or_si128(a, b))) {
                if (m <= 2) return 0;
                for (size_t k = 1; k < m - 1; ++k) {
                    __m128i middle = _mm_set1_epi8((char)part[k]);
                    a = _mm_and_si128(a, gi_equal_bytes(p + i + k, middle));
                    b = _mm_and_si128(b, gi_equal_bytes(p + j + k, middle));
                }
                if (_mm_movemask_epi8(_mm_or_si128(a, b))) return 0;
            }
            if (j == tail) return -1;
            i = j + 16 <= tail ? j + 16 : tail;
        }
    }
    for (;;) {
        __m128i a = _mm_loadu_si128((const __m128i *)(const void *)(p + i));
        __m128i b = _mm_loadu_si128((const __m128i *)(const void *)(p + i + m - 1));
        __m128i hits = _mm_and_si128(_mm_cmpeq_epi8(a, begin), _mm_cmpeq_epi8(b, end));
        unsigned mask = (unsigned)_mm_movemask_epi8(hits);
        if (m <= 2 && mask) return (GiWord)(i + (size_t)gi_low_bit(mask));
        while (mask) {
            size_t at = i + (size_t)gi_low_bit(mask);
            const unsigned char *q = p + at;
            if (!memcmp(q + 1, part + 1, m - 2)) return (GiWord)at;
            mask &= mask - 1;
        }
        if (i == tail) return -1;
        i = i + 16 <= tail ? i + 16 : tail;
    }
}
#endif

/* Short windows end at the last legal candidate. Discard lanes in the
   32-byte Text header or in the prefix before the validated start. */
GI_LOCAL GiWord gi_find_text(GiWord value, size_t start, const unsigned char *part, size_t m) {
    const unsigned char *p = gi_data(value) + start;
    size_t n = (size_t)gi_byte_count(value) - start;
    if (!m) return 0;
    if (n < m) return -1;
    if (m > 32 && n - m > 64) return gi_find_long(p, n, part, m);
    size_t limit = n - m + 1;
    unsigned char first = part[0], last = part[m - 1];
#if defined(_M_X64) || defined(__x86_64__)
    __m128i begin = _mm_set1_epi8((char)first), end = _mm_set1_epi8((char)last);
    if (limit >= 16) return gi_find_block(p, limit, part, m, begin, end, 0);
    size_t skip = 16 - limit;
    const unsigned char *base = (const unsigned char *)((uintptr_t)p - skip);
    __m128i hits = _mm_and_si128(gi_equal_bytes(base, begin), gi_equal_bytes(base + m - 1, end));
    unsigned mask = (unsigned)_mm_movemask_epi8(hits) >> skip;
    while (mask) {
        size_t index = (size_t)gi_low_bit(mask);
        if (m <= 2 || !memcmp(p + index + 1, part + 1, m - 2)) return (GiWord)index;
        mask &= mask - 1;
    }
    return -1;
#elif defined(__aarch64__) && !defined(__AARCH64EB__)
    uint8x16_t begin = vdupq_n_u8(first), end = vdupq_n_u8(last);
    size_t skip = limit < 16 ? 16 - limit : 0;
    size_t i = 0, tail = limit + skip - 16;
    for (;;) {
        const unsigned char *base = (const unsigned char *)((uintptr_t)(p + i) - skip);
        uint8x16_t hits = vceqq_u8(vld1q_u8(base), begin);
        if (m > 1) hits = vandq_u8(hits, vceqq_u8(vld1q_u8(base + m - 1), end));
        uint8x8_t packed = vshrn_n_u16(vreinterpretq_u16_u8(hits), 4);
        uint64_t candidates = vget_lane_u64(vreinterpret_u64_u8(packed), 0) >> (skip * 4);
        while (candidates) {
            unsigned bits = (unsigned)__builtin_ctzll(candidates);
            size_t index = i + (bits >> 2);
            if (m <= 2 || !memcmp(p + index + 1, part + 1, m - 2)) return (GiWord)index;
            candidates &= ~(UINT64_C(15) << bits);
        }
        if (i == tail) return -1;
        i = i + 16 <= tail ? i + 16 : tail;
    }
#else
    for (size_t i = 0; i < limit; ++i) {
        if (p[i] == first && p[i + m - 1] == last && (m <= 2 || !memcmp(p + i + 1, part + 1, m - 2)))
            return (GiWord)i;
    }
    return -1;
#endif
}

GI_ENTRY GiWord gi_text_find_from(GiWord value, GiWord part, GiWord start) {
    gi_boundary(value, start);
#ifdef GI_NATIVE_X64
    GiWord remaining = gi_byte_count(value) - start;
    if (gi_byte_count(part) == 1 && remaining >= 16) {
        __m128i key = _mm_set1_epi8((char)gi_data(part)[0]);
        GiWord at = gi_find_block(gi_data(value) + start, (size_t)remaining,
                                  gi_data(part), 1, key, key, 0);
        return at < 0 ? -1 : at + start;
    }
#endif
    GiWord at = gi_find_text(value, (size_t)start, gi_data(part), (size_t)gi_byte_count(part));
    return at < 0 ? -1 : at + start;
}

GI_ENTRY GiWord gi_text_matches_at(GiWord value, GiWord part, GiWord offset) {
    GiWord n = gi_byte_count(value), m = gi_byte_count(part);
    return offset >= 0 && offset <= n && m <= n - offset &&
           !memcmp(gi_data(value) + offset, gi_data(part), (size_t)m);
}

GI_ENTRY GiWord gi_contains(GiWord value, GiWord part) {
    return gi_find_text(value, 0, gi_data(part), (size_t)gi_byte_count(part)) >= 0;
}

GI_ENTRY GiWord gi_fill(GiWord count, GiWord value) {
    GiWord out = gi_sequence(GI_INTS, count > 0 ? count : 0);
    for (GiWord i = 0; i < count; ++i) gi_words(out)[i] = value;
    return out;
}

GI_ENTRY GiWord gi_range(GiWord count) {
    GiWord out = gi_sequence(GI_INTS, count > 0 ? count : 0);
    for (GiWord i = 0; i < count; ++i) gi_words(out)[i] = i;
    return out;
}

GI_LOCAL inline GiWord gi_filter_scan(GiWord values, GiWord query, GiWord rows, int count_only) {
    GiWord n = gi_byte_count(rows ? rows : values);
    const unsigned char *key = gi_data(query);
    size_t width = (size_t)gi_byte_count(query);
    if (!rows && !width) return count_only ? n : gi_range(n);
#if defined(_M_X64) || defined(__x86_64__)
    __m128i begin = _mm_set1_epi8((char)(width ? key[0] : 0));
    __m128i end = _mm_set1_epi8((char)(width ? key[width - 1] : 0));
#endif
    const GiWord *dense = !rows && gi_header(values)->kind == GI_REFS ? gi_words(values) : NULL;
    GiWord small[128], count = 0, out = 0;
    for (GiWord i = 0; i < n; ++i) {
        GiWord index = rows ? gi_at(rows, i) : i;
        GiWord item = dense ? dense[i] : gi_at(values, index);
        size_t length = (size_t)gi_byte_count(item);
        if (length < width) continue;
#if defined(_M_X64) || defined(__x86_64__)
        if (width && width <= 8 && length - width >= 15) {
            if (gi_find_block(gi_data(item), length - width + 1, key, width, begin, end, 1) < 0) continue;
        } else
#endif
        if (gi_find_text(item, 0, key, width) < 0) continue;
        if (count_only) {
            ++count;
            continue;
        }
        if (count < 128) {
            small[count] = index;
        } else {
            if (!out) {
                out = gi_alloc(GI_INTS, 128, n < 256 ? n : 256);
                memcpy(gi_words(out), small, sizeof small);
            }
            out = gi_append(out, index, 0);
        }
        ++count;
    }
    if (count_only) return count;
    if (out) return out;
    out = gi_sequence(GI_INTS, count);
    if (count) memcpy(gi_words(out), small, (size_t)count * sizeof(GiWord));
    return out;
}

GI_LOCAL GI_NOINLINE GiWord gi_filter_rows(GiWord values, GiWord query, GiWord rows) {
    return gi_filter_scan(values, query, rows, 0);
}

GI_ENTRY GI_NOINLINE GiWord gi_filter_count(GiWord values, GiWord query, GiWord rows) {
    return gi_filter_scan(values, query, rows, 1);
}

GI_ENTRY GiWord gi_text_filter(GiWord values, GiWord query) {
    return gi_filter_rows(values, query, 0);
}

#if (defined(GI_CASEMAP) || defined(GI_NORMALIZE)) && defined(_WIN32)
GI_LOCAL HMODULE gi_icu_library(void) {
    return LoadLibraryExW(L"icu.dll", NULL, LOAD_LIBRARY_SEARCH_SYSTEM32);
}
#define GI_RESOLVE(destination, name) do { \
    FARPROC pointer = GetProcAddress(library, name); \
    memcpy(&(destination), &pointer, sizeof pointer); \
} while (0)
#endif

#ifdef GI_CASEMAP
#if defined(_WIN32) || defined(GI_LINUX_ICU)
/* Use the system ICU when available, falling back to invariant NLS. */
typedef void *(__cdecl *GiMapOpen)(const char *, uint32_t, int32_t *);
typedef void (__cdecl *GiMapClose)(void *);
typedef int32_t (__cdecl *GiMapCase)(const void *, char *, int32_t, const char *, int32_t, int32_t *);
static GiMapOpen gi_map_open;
static GiMapClose gi_map_close;
static GiMapCase gi_map_lower, gi_map_upper, gi_map_fold;
#ifdef GI_NATIVE_X64
#define GI_SHARED_CASEMAP 1
/* All three UTF-8 mappings take a const UCaseMap. Use the root locale
   and initialize the immutable context once with the system library. */
static void *gi_case_context;
GI_LOCAL void gi_prepare_case(void) {
    int32_t error = 0;
    gi_case_context = gi_map_open("", 0, &error);
    if (!gi_case_context || error > 0) gi_fault("UnicodeError");
}
#endif
#ifdef _WIN32
static INIT_ONCE gi_icu_once = INIT_ONCE_STATIC_INIT;

GI_LOCAL BOOL CALLBACK gi_load_icu(PINIT_ONCE once, PVOID parameter, PVOID *context) {
    (void)once; (void)parameter; (void)context;
    HMODULE library = gi_icu_library();
    if (library) {
        GI_RESOLVE(gi_map_open, "ucasemap_open");
        GI_RESOLVE(gi_map_close, "ucasemap_close");
        GI_RESOLVE(gi_map_lower, "ucasemap_utf8ToLower");
        GI_RESOLVE(gi_map_upper, "ucasemap_utf8ToUpper");
        GI_RESOLVE(gi_map_fold, "ucasemap_utf8FoldCase");
#ifdef GI_SHARED_CASEMAP
        if (gi_map_open && gi_map_close && gi_map_lower && gi_map_upper) gi_prepare_case();
#endif
    }
    return TRUE;
}

GI_LOCAL GiWord gi_nls(const char *data, int n, int upper) {
    int length = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, data, n, NULL, 0);
    if (!length) gi_fault("InvalidUtf8");
    wchar_t *input = (wchar_t *)gi_memory((size_t)length * sizeof(wchar_t));
    if (!MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, data, n, input, length))
        gi_fault("InvalidUtf8");
    DWORD flags = upper ? LCMAP_UPPERCASE : LCMAP_LOWERCASE;
    int count = LCMapStringEx(LOCALE_NAME_INVARIANT, flags, input, length, NULL, 0, NULL, NULL, 0);
    if (!count) gi_fault("UnicodeError");
    wchar_t *mapped = (wchar_t *)gi_memory((size_t)count * sizeof(wchar_t));
    if (!LCMapStringEx(LOCALE_NAME_INVARIANT, flags, input, length, mapped, count, NULL, NULL, 0))
        gi_fault("UnicodeError");
    gi_free(input);
    int bytes = WideCharToMultiByte(CP_UTF8, WC_ERR_INVALID_CHARS, mapped, count, NULL, 0, NULL, NULL);
    if (!bytes) gi_fault("UnicodeError");
    GiWord out = gi_sequence(GI_TEXT, bytes);
    if (!WideCharToMultiByte(CP_UTF8, WC_ERR_INVALID_CHARS, mapped, count, (char *)gi_data(out), bytes, NULL, NULL))
        gi_fault("UnicodeError");
    gi_free(mapped);
    return out;
}
#endif
#else
#  if defined(__APPLE__)
/* The public macOS libicucore ABI uses unversioned C symbols. */
typedef struct UCaseMap UCaseMap;
extern UCaseMap *ucasemap_open(const char *, uint32_t, int32_t *);
extern void ucasemap_close(UCaseMap *);
extern int32_t ucasemap_utf8ToLower(const UCaseMap *, char *, int32_t, const char *, int32_t, int32_t *);
extern int32_t ucasemap_utf8ToUpper(const UCaseMap *, char *, int32_t, const char *, int32_t, int32_t *);
extern int32_t ucasemap_utf8FoldCase(const UCaseMap *, char *, int32_t, const char *, int32_t, int32_t *);
#  else
#    include <unicode/ucasemap.h>
#  endif
#  define gi_map_open ucasemap_open
#  define gi_map_close ucasemap_close
#  define gi_map_lower ucasemap_utf8ToLower
#  define gi_map_upper ucasemap_utf8ToUpper
#  define gi_map_fold ucasemap_utf8FoldCase
#endif

GI_LOCAL GiWord gi_unicode_case(GiWord value, int mode) {
    if (gi_byte_count(value) > INT32_MAX) gi_overflow();
    int32_t n = (int32_t)gi_byte_count(value);
    const char *input = (const char *)gi_data(value);
#if defined(GI_LINUX_ICU)
    gi_linux_icu();
#elif defined(_WIN32)
    if (!InitOnceExecuteOnce(&gi_icu_once, gi_load_icu, NULL, NULL) ||
        !gi_map_open || !gi_map_close || !gi_map_lower || !gi_map_upper || (mode == 2 && !gi_map_fold)) {
        if (mode == 2) gi_fault("UnicodeError");
        return gi_nls(input, n, mode);
    }
#endif
#if defined(__APPLE__) || defined(_WIN32) || defined(GI_LINUX_ICU)
    int32_t error = 0;
#else
    UErrorCode error = U_ZERO_ERROR;
#endif
#ifdef GI_SHARED_CASEMAP
    const void *ctx = gi_case_context;
#else
    void *ctx = gi_map_open("", 0, &error);
    if (!ctx || error > 0) gi_fault("UnicodeError");
#endif
    int32_t capacity = n;
    for (;;) {
        GiWord out = gi_sequence(GI_TEXT, capacity);
        error = 0;
        int32_t written = (mode == 2 ? gi_map_fold : mode ? gi_map_upper : gi_map_lower)(
            ctx, (char *)gi_data(out), capacity, input, n, &error);
        if (written < 0) gi_overflow();
        if (error == 15 && written > capacity) {
            gi_drop(out);
            capacity = written;
            continue;
        }
        if (error > 0 || written > capacity) gi_fault("UnicodeError");
        gi_header(out)->length = written;
#ifndef GI_SHARED_CASEMAP
        gi_map_close(ctx);
#endif
        return out;
    }
}

GI_LOCAL GiWord gi_case(GiWord value, int mode) {
    GiWord n = gi_byte_count(value);
    const unsigned char *data = gi_data(value);
    unsigned char low = mode == 1 ? 'a' : 'A';
    int changes = 0;
    for (GiWord i = 0; i < n; ++i) {
        if (data[i] & 128) return gi_unicode_case(value, mode);
        changes |= (unsigned)(data[i] - low) < 26u;
    }
    if (!changes) return gi_retain(value);
    GiWord out = gi_sequence(GI_TEXT, n);
    for (GiWord i = 0; i < n; ++i)
        gi_data(out)[i] = data[i] ^ ((unsigned)(data[i] - low) < 26u ? 32 : 0);
    return out;
}

GI_ENTRY GiWord gi_text_upper(GiWord value) { return gi_case(value, 1); }
GI_ENTRY GiWord gi_text_lower(GiWord value) { return gi_case(value, 0); }
GI_ENTRY GiWord gi_text_fold(GiWord value) { return gi_case(value, 2); }
#endif

#ifdef GI_NORMALIZE
#if defined(_WIN32) || defined(__APPLE__) || defined(GI_LINUX_ICU)
typedef int32_t GiUnicodeError;
typedef uint16_t GiUnit;
typedef struct UNormalizer2 GiNormalizer;
#else
#  include <unicode/unorm2.h>
#  include <unicode/ustring.h>
typedef UErrorCode GiUnicodeError;
typedef UChar GiUnit;
typedef UNormalizer2 GiNormalizer;
#endif
typedef const GiNormalizer *(*GiNormalForm)(GiUnicodeError *);
#if defined(_WIN32) || defined(GI_LINUX_ICU)
static GiNormalForm gi_forms[4];
static GiUnit *(*gi_from_utf8)(GiUnit *, int32_t, int32_t *, const char *, int32_t, GiUnicodeError *);
static char *(*gi_to_utf8)(char *, int32_t, int32_t *, const GiUnit *, int32_t, GiUnicodeError *);
static int32_t (*gi_transform)(const GiNormalizer *, const GiUnit *, int32_t, GiUnit *, int32_t, GiUnicodeError *);

#ifdef _WIN32
static INIT_ONCE gi_normal_once = INIT_ONCE_STATIC_INIT;
GI_LOCAL BOOL CALLBACK gi_load_normalize(PINIT_ONCE once, PVOID parameter, PVOID *context) {
    (void)once; (void)parameter; (void)context;
    HMODULE library = gi_icu_library();
    if (library) {
        GI_RESOLVE(gi_forms[0], "unorm2_getNFCInstance");
        GI_RESOLVE(gi_forms[1], "unorm2_getNFDInstance");
        GI_RESOLVE(gi_forms[2], "unorm2_getNFKCInstance");
        GI_RESOLVE(gi_forms[3], "unorm2_getNFKDInstance");
        GI_RESOLVE(gi_transform, "unorm2_normalize");
        GI_RESOLVE(gi_from_utf8, "u_strFromUTF8");
        GI_RESOLVE(gi_to_utf8, "u_strToUTF8");
    }
    return TRUE;
}
#endif
#else
#  if defined(__APPLE__)
extern const GiNormalizer *unorm2_getNFCInstance(GiUnicodeError *);
extern const GiNormalizer *unorm2_getNFDInstance(GiUnicodeError *);
extern const GiNormalizer *unorm2_getNFKCInstance(GiUnicodeError *);
extern const GiNormalizer *unorm2_getNFKDInstance(GiUnicodeError *);
extern int32_t unorm2_normalize(const GiNormalizer *, const GiUnit *, int32_t, GiUnit *, int32_t, GiUnicodeError *);
extern GiUnit *u_strFromUTF8(GiUnit *, int32_t, int32_t *, const char *, int32_t, GiUnicodeError *);
extern char *u_strToUTF8(char *, int32_t, int32_t *, const GiUnit *, int32_t, GiUnicodeError *);
#  endif
static const GiNormalForm gi_forms[4] = {
    unorm2_getNFCInstance, unorm2_getNFDInstance, unorm2_getNFKCInstance, unorm2_getNFKDInstance
};
#  define gi_from_utf8 u_strFromUTF8
#  define gi_to_utf8 u_strToUTF8
#  define gi_transform unorm2_normalize
#endif

GI_LOCAL GiWord gi_normalize(GiWord value, int form) {
    GiWord length = gi_byte_count(value), i = 0;
    const unsigned char *data = gi_data(value);
    while (i < length && data[i] < 128) ++i;
    if (i == length) return gi_retain(value);
    if (length > INT32_MAX) gi_overflow();
#if defined(GI_LINUX_ICU)
    gi_linux_icu();
#elif defined(_WIN32)
    if (!InitOnceExecuteOnce(&gi_normal_once, gi_load_normalize, NULL, NULL) ||
        !gi_forms[form] || !gi_transform || !gi_from_utf8 || !gi_to_utf8) gi_fault("UnicodeError");
#endif
    GiUnicodeError error = 0;
    const GiNormalizer *norm = gi_forms[form](&error);
    if (error > 0 || !norm) gi_fault("UnicodeError");
    int32_t n = (int32_t)length, units = 0, size, bytes = 0;
    GiUnit *input = (GiUnit *)gi_memory((size_t)n * sizeof(GiUnit));
    gi_from_utf8(input, n, &units, (const char *)data, n, &error);
    if (error > 0) gi_fault("UnicodeError");
    GiUnit *mapped;
    int32_t capacity = units;
    for (;;) {
        mapped = (GiUnit *)gi_memory((size_t)capacity * sizeof(GiUnit));
        error = 0;
        size = gi_transform(norm, input, units, mapped, capacity, &error);
        if (size < 0) gi_overflow();
        if (error != 15 || size <= capacity) break;
        gi_free(mapped);
        capacity = size;
    }
    gi_free(input);
    if (error > 0 || size > capacity) gi_fault("UnicodeError");
    for (;;) {
        error = 0;
        GiWord out = gi_sequence(GI_TEXT, n);
        gi_to_utf8((char *)gi_data(out), n, &bytes, mapped, size, &error);
        if (bytes < 0) gi_overflow();
        if (error == 15 && bytes > n) {
            gi_drop(out);
            n = bytes;
            continue;
        }
        gi_free(mapped);
        if (error > 0 || bytes > n) gi_fault("UnicodeError");
        gi_header(out)->length = bytes;
        return out;
    }
}

GI_ENTRY GiWord gi_text_nfc(GiWord value) { return gi_normalize(value, 0); }
GI_ENTRY GiWord gi_text_nfd(GiWord value) { return gi_normalize(value, 1); }
GI_ENTRY GiWord gi_text_nfkc(GiWord value) { return gi_normalize(value, 2); }
GI_ENTRY GiWord gi_text_nfkd(GiWord value) { return gi_normalize(value, 3); }
#endif

#ifdef GI_CLI
typedef struct { int count; char **values; } GiArgs;

GI_LOCAL GiArgs gi_cli(int argc, char **argv) {
#if defined(_WIN32)
#  ifndef GI_NATIVE_X64
    _setmode(_fileno(stdin), _O_BINARY);
    _setmode(_fileno(stdout), _O_BINARY);
    _setmode(_fileno(stderr), _O_BINARY);
#  endif
    wchar_t **wide = CommandLineToArgvW(GetCommandLineW(), &argc);
    if (!wide) gi_fault("ReadError");
    argv = (char **)gi_memory(sizeof(char *) * ((size_t)argc + 1));
    for (int i = 0; i < argc; ++i) {
        int n = WideCharToMultiByte(CP_UTF8, WC_ERR_INVALID_CHARS, wide[i], -1, NULL, 0, NULL, NULL);
        if (!n) gi_fault("InvalidUtf8");
        argv[i] = (char *)gi_memory((size_t)n);
        if (!WideCharToMultiByte(CP_UTF8, WC_ERR_INVALID_CHARS, wide[i], -1, argv[i], n, NULL, NULL))
            gi_fault("InvalidUtf8");
    }
    LocalFree(wide);
    argv[argc] = NULL;
#endif
    GiArgs result = {argc, argv};
    return result;
}

GI_LOCAL void gi_cli_done(GiArgs args) {
#if defined(_WIN32)
    for (int i = 0; i < args.count; ++i) gi_free(args.values[i]);
    gi_free(args.values);
#else
    (void)args;
#endif
}

GI_ENTRY GI_BOUNDARY GiWord gi_arg_int(const char *arg) {
    int negative = *arg == '-';
    const unsigned char *p = (const unsigned char *)arg + negative;
    uint64_t value = 0, limit = (uint64_t)INT64_MAX + (unsigned)negative;
    if (!*p) gi_fault("Expected Int");
    while (*p) {
        unsigned digit = *p++ - (unsigned)'0';
        if (digit > 9 || value > (limit - digit) / 10) gi_fault("Expected Int");
        value = value * 10 + digit;
    }
    if (value > INT64_MAX) return INT64_MIN;
    return negative ? -(GiWord)value : (GiWord)value;
}

GI_ENTRY GI_BOUNDARY GiWord gi_arg_bool(const char *arg) {
    int value = *arg == 't';
    const char *word = value ? "true" : "false";
    do {
        if (*arg++ != *word) gi_fault("Expected Bool");
    } while (*word++);
    return value;
}

#ifndef GI_NATIVE_X64
GI_LOCAL GiWord gi_arg_text(const char *arg) {
    if (strcmp(arg, "-")) return gi_string(arg, strlen(arg));
    size_t size = 0, capacity = 0;
    GiHeader *text = NULL;
    for (;;) {
        if (size == capacity) {
            /* Confirm there is more input before growing, even on the first byte. */
            int byte = fgetc(stdin);
            if (byte == EOF) break;
            if (capacity > INT64_MAX / 2) gi_overflow();
            capacity = capacity ? capacity * 2 : 4096;
            text = (GiHeader *)gi_realloc(text, sizeof *text + capacity);
            if (!text) gi_fault("OutOfMemory");
            ((unsigned char *)(text + 1))[size++] = (unsigned char)byte;
        }
        size_t next = fread((unsigned char *)(text + 1) + size, 1, capacity - size, stdin);
        if (!next) break;
        size += next;
    }
    if (ferror(stdin)) gi_fault("ReadError");
    if (!text) return gi_sequence(GI_TEXT, 0);
    gi_validate_utf8((const unsigned char *)(text + 1), size);
    if (size < capacity) {
        GiHeader *fit = (GiHeader *)gi_realloc(text, sizeof *text + size);
        if (fit) text = fit;
    }
    *text = (GiHeader){1, GI_TEXT, (GiWord)size, (GiWord)size};
    return gi_word(text);
}

GI_LOCAL int gi_write_line(const void *p, size_t n) {
    if (fwrite(p, 1, n, stdout) != n || fputc('\n', stdout) == EOF || fflush(stdout))
        gi_fault("WriteError");
    return 0;
}
#endif

GI_ENTRY int gi_print_int(GiWord value) {
    char digits[24];
    size_t n = gi_decimal(digits + sizeof digits, value);
    return gi_write_line(digits + sizeof digits - n, n);
}

GI_ENTRY int gi_print_text(GiWord value) {
    int result = gi_write_line(gi_data(value), (size_t)gi_byte_count(value));
    gi_drop(value);
    return result;
}

GI_ENTRY int gi_print_bool(GiWord value) { return gi_print_text(gi_text_bool(value)); }
#endif
/* End Hellfire runtime. */
