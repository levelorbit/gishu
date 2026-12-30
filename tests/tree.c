#include <assert.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

/* Compare the runtime and a compiled read against plain independent arrays.
   Cover the flat-to-tree boundary, every leaf slot, multiple tree depths,
   held versions, repeated writes and the full signed integer range. */
typedef struct { int64_t value, reference; } Entry;
extern void *gi_range(int64_t);
extern void *gi_retain(void *);
extern void gi_drop(void *);
extern void *gi_put(void *, int64_t, int64_t, int64_t);
extern void *gi_append(void *, int64_t, int64_t);
extern int64_t gi_borrow_len(const void *);
extern Entry gi_borrow_at(const void *, int64_t);
extern int64_t gi_borrow_equal(const void *, const void *);
extern int64_t g_compiled_total(const void *);
extern int64_t g_compiled_at(const void *, int64_t);
extern int64_t g_changed_at(const void *, const void *, int64_t);

static uint32_t next(void) {
    static uint32_t state = 94543;
    state = state * 1664525u + 1013904223u;
    return state;
}

typedef struct {
    void *list;
    int64_t count;
    int64_t *model;
} Version;

static void check(const Version *v, int64_t pos) {
    Entry item = gi_borrow_at(v->list, pos);
    assert(item.reference == 0 && item.value == v->model[pos]);
    assert(g_compiled_at(v->list, pos) == item.value);
}

static void exercise(int64_t initial, int rounds) {
    enum { SLOTS = 9 };
    const int64_t limit = INT64_C(1) << 54;
    const int64_t special[] = {INT64_MIN, INT64_MAX, -limit - 1, -limit, -1, 0, 1, limit - 1, limit};
    Version versions[SLOTS];
    for (int i = 0; i < SLOTS; ++i) {
        versions[i].list = gi_range(initial);
        versions[i].count = initial;
        versions[i].model = malloc((size_t)(initial + rounds) * sizeof(int64_t));
        assert(versions[i].model);
        for (int64_t j = 0; j < initial; ++j) versions[i].model[j] = j;
    }
    for (int r = 0; r < rounds; ++r) {
        unsigned a = next() % SLOTS;
        unsigned b = (a + 1 + next() % (SLOTS - 1)) % SLOTS;
        Version *v = versions + a, *other = versions + b;
        if (r % 3 == 0) {
            gi_drop(v->list);
            v->list = gi_retain(other->list);
            v->count = other->count;
            memcpy(v->model, other->model, (size_t)v->count * sizeof(int64_t));
        }
        int64_t pos = next() % v->count;
        if (r % 11 == 0) pos = v->count - 1;
        if (r % 13 == 0) pos = 0;
        int64_t value = special[next() % (sizeof special / sizeof *special)];
        if (r % 2 == 0) value = (int64_t)next() - INT32_MAX;
        if (r % 17 == 0) value = v->model[pos];
        v->list = gi_put(v->list, pos, value, 2);
        v->model[pos] = value;
        if (r % 5 == 0) {
            v->list = gi_append(v->list, value, 2);
            v->model[v->count++] = value;
        }
        if (r % 7 == 0) {
            v->list = gi_put(v->list, pos, ~value, 2);
            v->model[pos] = ~value;
        }
        assert(gi_borrow_len(v->list) == v->count);
        check(v, pos);
        check(v, v->count - 1);
        check(other, pos % other->count);
        check(other, next() % other->count);
        int same = v->count == other->count &&
                   memcmp(v->model, other->model, (size_t)v->count * sizeof(int64_t)) == 0;
        assert(gi_borrow_equal(v->list, other->list) == same);
        if (r % 31 == 0) {
            void *equal = gi_put(gi_retain(v->list), pos, v->model[pos], 2);
            assert(gi_borrow_equal(v->list, equal));
            gi_drop(equal);
        }
    }
    for (int i = 0; i < SLOTS; ++i) {
        for (int64_t j = 0; j < versions[i].count; ++j) check(versions + i, j);
        gi_drop(versions[i].list);
        free(versions[i].model);
    }
}

int main(void) {
    const int64_t n = 2048, sum = n * (n - 1) / 2;
    void *base = gi_range(n);
    void *edit = gi_put(gi_retain(base), 17, -3, 2);
    assert(g_compiled_total(base) == sum);
    assert(g_compiled_total(edit) == sum - 20);
    edit = gi_put(edit, 17, -11, 2);
    edit = gi_put(edit, 894, 7, 2);
    assert(g_compiled_total(edit) == sum - 28 - 887);
    assert(g_compiled_total(base) == sum);
    void *prior = gi_retain(edit);
    edit = gi_put(edit, 894, INT64_MIN, 2);
    edit = gi_put(edit, 18, INT64_MAX, 2);
    assert(g_compiled_at(edit, 17) == -11 && g_compiled_at(edit, 18) == INT64_MAX);
    assert(g_compiled_at(edit, 894) == INT64_MIN);
    assert(g_changed_at(edit, prior, 894) == INT64_MIN && g_changed_at(prior, edit, 894) == 7);
    assert(g_changed_at(base, edit, 894) == 894 && g_changed_at(base, base, -1) == 0);
    assert(g_compiled_at(prior, 894) == 7 && g_compiled_at(prior, 18) == 18);
    assert(g_compiled_at(base, 894) == 894 && g_compiled_at(base, 17) == 17);
    gi_drop(prior);
    gi_drop(base);
    gi_drop(edit);

    /* The backing leaf may become unique while an edit is pending. */
    base = gi_range(n);
    edit = gi_put(gi_retain(base), n - 2, -8, 2);
    gi_drop(base);
    edit = gi_put(edit, n - 1, INT64_MIN, 2);
    assert(g_compiled_at(edit, n - 2) == -8 && g_compiled_at(edit, n - 1) == INT64_MIN);
    edit = gi_append(edit, INT64_MAX, 2);
    assert(g_compiled_at(edit, n) == INT64_MAX && g_compiled_at(edit, n - 1) == INT64_MIN);
    gi_drop(edit);

    int lengths[] = {1, 127, 128, 511, 512, 513, 641, 2048, 16383, 16384, 16385, 65536};
    for (size_t i = 0; i < sizeof lengths / sizeof *lengths; ++i) exercise(lengths[i], 750);
    return 0;
}
