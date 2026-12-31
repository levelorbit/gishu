/* Developer-only comparison of two integer functions from an independent caller. */
#define _POSIX_C_SOURCE 200809L
#include <inttypes.h>
#include <stdio.h>
#include <stdlib.h>
#ifdef _WIN32
#include <windows.h>
static uint64_t ticks(void) {
    LARGE_INTEGER t;
    if (!QueryPerformanceCounter(&t)) abort();
    return t.QuadPart;
}
static uint64_t frequency(void) {
    LARGE_INTEGER t;
    if (!QueryPerformanceFrequency(&t)) abort();
    return t.QuadPart;
}
#else
#include <time.h>
static uint64_t ticks(void) {
    struct timespec t;
    if (clock_gettime(CLOCK_MONOTONIC, &t)) abort();
    return (uint64_t)t.tv_sec * 1000000000 + t.tv_nsec;
}
static uint64_t frequency(void) { return 1000000000; }
#endif

typedef int64_t (*Function)(int64_t);
extern int64_t ENTRY(int64_t);
extern int64_t previous(int64_t);
enum { BATCH = 128, TRIALS = 101 };

static uint64_t measure(Function function, int64_t input, int64_t expected) {
    uint64_t start = ticks();
    for (int i = 0; i < BATCH; ++i) {
        if (function(input) != expected) abort();
    }
    uint64_t stop = ticks();
    if (stop <= start) abort();
    return stop - start;
}

int main(int argc, char **argv) {
    if (argc != 3) return 2;
    int64_t input = strtoll(argv[1], NULL, 10), expected = strtoll(argv[2], NULL, 10);
    Function functions[2] = { previous, ENTRY };
    uint64_t samples[2][TRIALS];
    for (int i = 0; i < 20; ++i) {
        if (previous(input) != expected || ENTRY(input) != expected) return 1;
    }
    for (int i = 0; i < TRIALS; ++i) {
        for (int j = 0; j < 2; ++j) {
            int side = (i + j) % 2;
            samples[side][i] = measure(functions[side], input, expected);
        }
    }
    printf("{\"batch\":%d,\"frequency\":%" PRIu64, BATCH, frequency());
    for (int side = 0; side < 2; ++side) {
        printf(",\"%s\":[", side ? "candidate" : "control");
        for (int i = 0; i < TRIALS; ++i) printf("%s%" PRIu64, i ? "," : "", samples[side][i]);
        putchar(']');
    }
    puts("}");
    return 0;
}
