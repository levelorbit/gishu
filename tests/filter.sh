cat >"$sandbox/filter.c" <<'C'
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <unistd.h>

extern uint64_t *gi_borrow_filter_rows(const void *, const void *, const void *);
extern uint64_t gi_borrow_filter_count(const void *, const void *, const void *);
extern int64_t gi_borrow_find(const void *, const void *, int64_t);
extern uint64_t gi_borrow_contains(const void *, const void *);
extern uint64_t gi_drop(void *);

static unsigned char *boundary(void) {
    size_t page = (size_t)sysconf(_SC_PAGESIZE);
    unsigned char *p = mmap(NULL, 2 * page, PROT_NONE, MAP_ANON | MAP_PRIVATE, -1, 0);
    if (p == MAP_FAILED || mprotect(p, page, PROT_READ | PROT_WRITE)) abort();
    return p + page;
}

/* An unaligned header lets both strings end exactly at an inaccessible page. */
static unsigned char *string_at(unsigned char *end, size_t n) {
    uint64_t header[] = {UINT64_MAX, 0, n, n};
    memset(end - n, 'a', n);
    memcpy(end - n - sizeof header, header, sizeof header);
    return end - n - sizeof header;
}

int main(void) {
    unsigned char *end = boundary(), *stop = boundary();
    uint64_t rows[] = {UINT64_MAX, UINT64_C(0x8000000000000001), 4, 4, 1, 0, 1, 1};
    for (size_t m = 0; m <= 10; ++m) {
        unsigned char *query = string_at(stop, m);
        if (m) query[32 + m / 2] = 'b';
        for (size_t n = 0; n <= 130; ++n) {
            unsigned char *key = string_at(end, n);
            uint64_t keys[] = {UINT64_MAX, 1, 2, 2, (uintptr_t)key, 1, (uintptr_t)query, 1};
            /* Check every start, plus a miss with many matching first and last bytes. */
            for (size_t at = 0; at <= n; ++at) {
                int hit = at + m <= n;
                if (m && hit) key[32 + at + m / 2] = 'b';
                uint64_t *all = gi_borrow_filter_rows(keys, query, NULL);
                uint64_t *some = gi_borrow_filter_rows(keys, query, rows);
                int64_t next = (int64_t)(at < n ? at + 1 : n);
                int64_t expected = !m ? 0 : hit ? (int64_t)at : -1;
                if (gi_borrow_find(key, query, 0) != expected ||
                    gi_borrow_find(key, query, next) != (m ? -1 : next) ||
                    gi_borrow_contains(key, query) != (uint64_t)hit ||
                    gi_borrow_filter_count(keys, query, NULL) != all[2] ||
                    gi_borrow_filter_count(keys, query, rows) != some[2] ||
                    all[2] != 1u + hit || all[4] != !hit || all[4 + hit] != 1 ||
                    some[2] != 3u + hit || some[4] != 1 || some[5] != !hit ||
                    some[6] != 1 || some[6 + hit] != 1) {
                    fprintf(stderr, "Filter mismatch at length %zu, query %zu, position %zu\n", n, m, at);
                    return 1;
                }
                gi_drop(all);
                gi_drop(some);
                if (m && hit) key[32 + at + m / 2] = 'a';
            }
        }
    }
    /* Zero bytes in the header must never count as payload matches. */
    for (size_t m = 1; m <= 8; ++m) {
        unsigned char *query = string_at(stop, m);
        memset(query + 32, 0, m);
        for (size_t n = 0; n < m + 16; ++n) {
            unsigned char *key = string_at(end, n);
            uint64_t keys[] = {UINT64_MAX, 1, 1, 1, (uintptr_t)key, 1};
            if (gi_borrow_find(key, query, 0) != -1 || gi_borrow_contains(key, query) ||
                gi_borrow_filter_count(keys, query, NULL)) return 2;
        }
    }
    puts("match");
}
C
xcrun clang -O2 -Wall -Wextra -Werror -pedantic -std=c11 -Wl,-dead_strip "$sandbox/filter.c" \
    "$cached/host.o" "$cached/values.o" -o "$sandbox/filter"
equal match "$sandbox/filter"
