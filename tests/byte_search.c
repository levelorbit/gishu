#include "../runtime/portable.c"

#if !defined(_WIN32)
#  include <sys/mman.h>
#  include <unistd.h>
#endif

/* Make a read beyond either input fail, even at unaligned lengths. */
static unsigned char *boundary(void) {
#if defined(_WIN32)
    SYSTEM_INFO info;
    GetSystemInfo(&info);
    size_t page = info.dwPageSize;
    unsigned char *base = VirtualAlloc(NULL, 2 * page, MEM_RESERVE, PAGE_NOACCESS);
    if (!base || !VirtualAlloc(base, page, MEM_COMMIT, PAGE_READWRITE)) abort();
#else
    size_t page = (size_t)sysconf(_SC_PAGESIZE);
    unsigned char *base = mmap(NULL, 2 * page, PROT_NONE, MAP_ANON | MAP_PRIVATE, -1, 0);
    if (base == MAP_FAILED || mprotect(base, page, PROT_READ | PROT_WRITE)) abort();
#endif
    return base + page;
}

static int64_t reference(const unsigned char *p, size_t n, const unsigned char *key, size_t m) {
    for (size_t i = 0; i + m <= n; ++i) {
        size_t j = 0;
        while (j < m && p[i + j] == key[j]) ++j;
        if (j == m) return (int64_t)i;
    }
    return -1;
}

int main(int argc, char **argv) {
    unsigned char *end = boundary(), *stop = boundary();
    for (size_t n = 0; n <= 160; ++n) {
        unsigned char *p = end - n;
        size_t start = (8 - n % 8) % 8;
        GiWord value = gi_word(p - start - sizeof(GiHeader));
        GiWord bytes = (GiWord)(start + n);
        *gi_header(value) = (GiHeader){-1, GI_TEXT, bytes, bytes};
        for (size_t i = 0; i < n; ++i) p[i] = (unsigned char)((i % 7) * 41);
        for (size_t m = 0; m <= 48; ++m) {
            unsigned char *key = stop - m;
            for (size_t at = 0; at <= n; ++at) {
                for (size_t j = 0; j < m; ++j) key[j] = at + j < n ? p[at + j] : 255;
                if (m && at % 3 == 2) key[m / 2] ^= 1;
                int64_t result = reference(p, n, key, m);
                if (gi_find_text(value, start, key, m) != result) return 1;
#if defined(_M_X64) || defined(__x86_64__)
                if (m && m <= 8 && n >= m + 15) {
                    int hit = gi_match_block(p, n - m + 1, key, m,
                        _mm_set1_epi8((char)key[0]), _mm_set1_epi8((char)key[m - 1]));
                    if (hit != (result >= 0)) return 2;
                    GiWord absolute = gi_find_block(p - start, n - m + 1 + start, key, m,
                        _mm_set1_epi8((char)key[0]), _mm_set1_epi8((char)key[m - 1]), start, 0);
                    if (absolute != (result < 0 ? -1 : result + (GiWord)start)) return 7;
                }
#endif
            }
        }
    }

    /* Two candidate windows in the same lane each fail a different byte.
       Combining their masks before checking the interior would report a hit. */
    memset(end - 35, 'x', 35);
    memcpy(end - 35, "abxd", 4);
    memcpy(end - 19, "axcd", 4);
    GiWord pattern = gi_bytes((const unsigned char *)"abcd", 4);
    GiWord record = gi_sequence(GI_RECORD, 2);
    gi_init(record, 0, gi_bytes(end - 35, 35), 1);
    memcpy(end - 4, "abcd", 4);
    gi_init(record, 1, gi_bytes(end - 35, 35), 1);
    GiWord hits = gi_filter_rows(record, pattern, 0);
    if (gi_byte_count(hits) != 1 || gi_at(hits, 0) != 1 || gi_filter_count(record, pattern, 0) != 1) return 6;
    gi_drop(hits);
    gi_drop(pattern);
    gi_drop(record);

    GiWord list = gi_sequence(GI_REFS, 300), rows = gi_sequence(GI_INTS, 600);
    for (GiWord i = 0; i < 300; ++i) {
        memset(end - 96, 'a', 96);
        end[-1] = 'b';
        gi_init(list, i, gi_bytes(end - (i % 97), (size_t)(i % 97)), 1);
        gi_init(rows, i * 2, 299 - i, 0);
        gi_init(rows, i * 2 + 1, 299 - i, 0);
    }
    if (argc > 1) {
        gi_words(rows)[599] = (GiWord)strtoll(argv[1], NULL, 10);
        gi_drop(gi_filter_rows(list, gi_sequence(GI_TEXT, 0), rows));
        return 3;
    }
    for (size_t m = 0; m <= 48; ++m) {
        GiWord key = gi_bytes(end - m, m);
        for (GiWord subset = 0; subset < 2; ++subset) {
            GiWord out = gi_filter_rows(list, key, subset ? rows : 0), count = 0;
            for (GiWord i = 0; i < (subset ? 600 : 300); ++i) {
                GiWord index = subset ? 299 - i / 2 : i;
                if ((size_t)(index % 97) >= m && gi_at(out, count++) != index) return 4;
            }
            if (count != gi_byte_count(out) || count != gi_filter_count(list, key, subset ? rows : 0)) return 5;
            gi_drop(out);
        }
        gi_drop(key);
    }
    gi_drop(list);
    gi_drop(rows);
    puts("match");
    return 0;
}
