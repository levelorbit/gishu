#include <assert.h>
#include <string.h>

#ifdef NATIVE
#include "../runtime/portable.h"
typedef struct { GiWord value, reference; } Entry;
extern Entry gi_borrow_at(GiWord, GiWord);
extern GiWord gi_borrow_len(GiWord);
extern GiWord gi_text_join(GiWord, GiWord);
extern GiWord gi_text_repeat(GiWord, GiWord);
extern GiWord gi_reserve(GiWord, GiWord, GiWord);
extern GiWord gi_put(GiWord, GiWord, GiWord, GiWord);
static GiWord reserve_refs(GiWord list, GiWord n) { return gi_reserve(list, n, 1); }
static GiWord get(GiWord list, GiWord i) {
    Entry item = gi_borrow_at(list, i);
    assert(item.reference == 1);
    return item.value;
}
#else
#define GI_GROUPS 1
#define GI_PAIRS 1
#define GI_PATCHES 1
#include "../runtime/portable.c"
#define gi_borrow_len gi_byte_count
#define reserve_refs gi_reserve
#define get gi_at
#endif

static GiWord refs(GiWord handle) {
    GiWord count;
    memcpy(&count, (const void *)(uintptr_t)handle, sizeof count);
    return count;
}

enum { MAX_LENGTH = 4097 };
enum Scenario { CONTAINER, DROP_FIRST, ALIAS, RESERVE, APPEND, SECOND_PUT };
typedef struct { GiWord list, n, items[MAX_LENGTH + 5]; } Version;

static void check(const Version *v) {
    assert(gi_borrow_len(v->list) == v->n);
    for (GiWord i = 0; i < v->n; ++i) assert(get(v->list, i) == v->items[i]);
}

static void add(Version *v, GiWord item) {
    v->list = gi_append(v->list, gi_retain(item), 1);
    v->items[v->n++] = item;
}

static void put(Version *v, GiWord i, GiWord item) {
    v->list = gi_put(v->list, i, gi_retain(item), 1);
    v->items[i] = item;
}

static void exercise(int n, int pos, int first, enum Scenario mode) {
    GiWord child[9];
    for (int i = 0; i < 9; ++i) child[i] = gi_string(&"abcdefghi"[i], 1);
    Version v[2] = {0};
#ifdef NATIVE
    v[0].list = gi_empty();
#else
    v[0].list = gi_sequence(GI_REFS, 0);
#endif
    v[0].list = reserve_refs(v[0].list, n + 2);
    for (int i = 0; i < n; ++i) add(&v[0], child[i % 7]);
    GiWord before = refs(child[0]);
    v[1] = v[0];
    gi_retain(v[1].list);
    if (pos == n) {
        add(&v[1], child[7]);
#ifdef NATIVE
        if (n >= 16 && n + 1 < 512) assert(refs(child[0]) == before);
#endif
    } else {
        put(&v[1], pos, child[7]);
        if (n >= 16 && n < 512) assert(refs(child[0]) == before);
    }
    Version *a = &v[first], *b = &v[1 - first];
    check(a);
    check(b);
    if (mode == CONTAINER) {
        /* Both versions are pending release when the container dies. */
        gi_drop(gi_append(gi_append(gi_empty(), a->list, 1), b->list, 1));
    } else {
        if (mode != DROP_FIRST) {
            Version alias = *a;
            if (mode == ALIAS) gi_retain(alias.list);
            if (mode == RESERVE) a->list = reserve_refs(a->list, n + 32);
            if (mode == APPEND) add(a, child[8]);
            for (int j = 0; j < 17; ++j) {
                put(a, (pos + j + 1) % a->n, child[(j + 8) % 9]);
                check(a);
                check(b);
            }
            if (mode == ALIAS) {
                check(&alias);
                gi_drop(alias.list);
            }
        }
        gi_drop(a->list);
        check(b);
        for (int i = 0; i < 9; ++i) {
            GiWord expected = 1;
            for (GiWord j = 0; j < b->n; ++j) expected += b->items[j] == child[i];
            assert(refs(child[i]) == expected);
        }
        /* Either length can survive. Reuse its capacity, then grow past it. */
        GiWord slot = pos % b->n;
        put(b, slot, b->items[slot]);
        for (int i = 0; i < 4; ++i) add(b, child[i]);
        check(b);
        gi_drop(b->list);
    }
    for (int i = 0; i < 9; ++i) {
        assert(refs(child[i]) == 1);
        gi_drop(child[i]);
    }
}

static void check_text_sharing(void) {
    GiWord empty = gi_string("", 0);
    GiWord empty_list = gi_empty();
    GiWord delimiter = gi_string(",", 1);
    GiWord part = gi_string("a", 1);
    GiWord single = gi_string("xyz", 3);
    GiWord only_owner = gi_append(gi_empty(), single, 1);
    GiWord joined = gi_text_join(only_owner, delimiter);
    GiWord none = gi_text_join(empty_list, empty);
    GiWord zero = gi_text_repeat(part, 0);
#ifndef NATIVE
    /* Portable builtins borrow inputs. The assembly entries consume them. */
    gi_drop(only_owner);
    gi_drop(empty_list);
    gi_drop(delimiter);
    gi_drop(part);
#endif
    assert(refs(empty) == -1 && none == empty && zero == empty);
    assert(joined == single && refs(joined) == 1 && gi_borrow_len(joined) == 3);
    gi_drop(joined);
    gi_drop(empty);
    gi_drop(none);
    gi_drop(zero);
}

int main(void) {
    check_text_sharing();
    int lengths[] = {1, 15, 16, 17, 64, 65, 127, 128, 129, 510, 511, 512, 513, MAX_LENGTH};
    for (size_t i = 0; i < sizeof lengths / sizeof *lengths; ++i) {
        int n = lengths[i];
        for (enum Scenario mode = CONTAINER; mode <= SECOND_PUT; ++mode)
            for (int first = 0; first < 2; ++first) {
                exercise(n, 0, first, mode);
                exercise(n, n / 2, first, mode);
                exercise(n, n - 1, first, mode);
                exercise(n, n, first, mode);
            }
    }
    return 0;
}
