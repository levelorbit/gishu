#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <unistd.h>

extern int64_t g_exact(void *, void *), g_blank(void *), g_fixed(void *), g_classify(void *);
extern int64_t g_different(void *), g_changed(void *, void *), g_digit(void *), g_affix(void *);

static unsigned char *make(unsigned char *end, const char *data, size_t n, size_t capacity) {
    int64_t header[] = {-1, 0, (int64_t)n, (int64_t)capacity};
    unsigned char *start = end - n - sizeof header;
    memcpy(start, header, sizeof header);
    memcpy(start + sizeof header, data, n);
    return start;
}

int main(void) {
    const char *labels[] = {"", "x", "aj", "XYZ", "ping", "Øabc", "hybrid", "a🙂Ω",
                            "abcdefgh", "xylophone", "a\tb", "a\\b", "↗", "é"};
    size_t page = (size_t)sysconf(_SC_PAGESIZE);
    unsigned char *base = mmap(NULL, 4 * page, PROT_NONE, MAP_ANON | MAP_PRIVATE, -1, 0);
    if (base == MAP_FAILED || mprotect(base, page, PROT_READ | PROT_WRITE) ||
        mprotect(base + 2 * page, page, PROT_READ | PROT_WRITE)) return 1;
    unsigned char *a_end = base + page, *b_end = base + 3 * page;
    char data[128];
    for (size_t i = 0; i < 256; i++) {
        memset(data, 'x', sizeof data);
        size_t n = i % sizeof data;
        if (i >= 128) data[n / 2] = 0;
        if (i < sizeof labels / sizeof labels[0]) {
            n = strlen(labels[i]);
            memcpy(data, labels[i], n);
        }
        void *a = make(a_end, data, n, n);
        int64_t ref = 0;
        for (int j = 1; j <= 7; ++j) {
            if (n == strlen(labels[j]) && !memcmp(data, labels[j], n)) ref = j;
        }
        if (g_blank(a) != (n == 0) || g_classify(a) != (ref != 0) || g_different(a) != (ref == 0) ||
            g_digit(a) != ref || g_fixed(a) != (ref == 6) || g_affix(a) != (i != 8)) return 2;
        for (unsigned j = 0; j < 20; j++) {
            size_t m = j < 14 ? strlen(labels[j]) : n;
            void *b = make(b_end, j < 14 ? labels[j] : data, m, m + 15);
            if (m && j >= 17) b_end[-1 - (j - 17) * (m - 1) / 2] ^= 1;
            int eq = n == m && !memcmp(a_end - n, b_end - m, n);
            if (g_exact(a, b) != eq || !g_exact(a, a)) return 3;
            int after = ref == 2 ? m == 3 && !memcmp(b_end - 3, "XYZ", 3) : ref == 3;
            if (g_changed(a, b) != after) return 4;
        }
    }
    return munmap(base, 4 * page);
}
