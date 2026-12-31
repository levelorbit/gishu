/* Optional allocation and timing support for Hellfire and measurement programs. */
#include "x64.h"

extern GiWord g_os_now(void);
extern GiWord g_os_peak(void);
extern GiWord gi_equal(GiWord, GiWord);
extern int gi_print_int(GiWord);

/* A stopped scope may have surviving references. Reuse its memory only
   after every allocation has been released by the ordinary value runtime. */
enum { ARENA_BYTES = 1024 * 1024 };
static struct {
    unsigned char *base;
    size_t cursor, live;
    int active;
} pool;
static struct {
    GiWord count, bytes, heap, heap_bytes;
    int active;
} meter;

GiWord g_os_arena_start(void) {
    if (pool.active || pool.live) return 0;
    if (!pool.base) pool.base = malloc(ARENA_BYTES);
    return pool.active = pool.base != NULL;
}

GiWord g_os_arena_stop(GiWord token) {
    if (!token || !pool.active) return 0;
    pool.active = 0;
    return pool.live == 0;
}

GiWord g_os_arena_release(void) {
    if (pool.active || pool.live) return 0;
    free(pool.base);
    pool.base = NULL;
    return 1;
}

GiWord g_os_meter_start(void) {
    if (meter.active) return 0;
    meter.count = meter.bytes = meter.heap = meter.heap_bytes = 0;
    return meter.active = 1;
}

GiWord g_os_meter_stop(void) {
    if (!meter.active) return -1;
    meter.active = 0;
    return meter.count;
}

GiWord g_os_meter_bytes(void) { return meter.bytes; }
GiWord g_os_meter_heap(void) { return meter.heap; }
GiWord g_os_meter_heap_bytes(void) { return meter.heap_bytes; }

static void record(size_t n, int heap) {
    if (!meter.active) return;
    if (meter.count == INT64_MAX || n > (size_t)(INT64_MAX - meter.bytes)) {
        meter.active = 0;
        return;
    }
    ++meter.count;
    meter.bytes += (GiWord)n;
    if (heap) {
        ++meter.heap;
        meter.heap_bytes += (GiWord)n;
    }
}

static int pooled(const void *p) {
    return pool.base && (uintptr_t)p - (uintptr_t)pool.base < ARENA_BYTES;
}

/* Store the requested size separately so temporary buffers, equality
   tables and value headers use the same realloc convention. */
static size_t padded(size_t n) { return (n + 15) & ~(size_t)15; }

static void *arena_alloc(size_t n) {
    if (pool.active && n && n <= ARENA_BYTES && 16 + padded(n) <= ARENA_BYTES - pool.cursor) {
        unsigned char *p = pool.base + pool.cursor + 16;
        ((size_t *)p)[-1] = n;
        pool.cursor += 16 + padded(n);
        ++pool.live;
        record(n, 0);
        return p;
    }
    record(n, 1);
    return malloc(n);
}

static void *arena_zero(size_t count, size_t width) {
    if (width && count > SIZE_MAX / width) return NULL;
    size_t n = count * width;
    void *p = arena_alloc(n);
    if (p) memset(p, 0, n);
    return p;
}

static void arena_free(void *p) {
    if (pooled(p)) {
        if (!--pool.live) pool.cursor = 0;
    } else {
        free(p);
    }
}

static void *arena_resize(void *p, size_t n) {
    if (!p) return arena_alloc(n);
    if (!pooled(p)) {
        record(n, 1);
        return realloc(p, n);
    }
    size_t prior = ((size_t *)p)[-1];
    size_t start = (uintptr_t)p - (uintptr_t)pool.base;
    if (n <= prior || (start + padded(prior) == pool.cursor && n <= ARENA_BYTES - start)) {
        if (start + padded(prior) == pool.cursor) pool.cursor = start + padded(n);
        ((size_t *)p)[-1] = n;
        record(n, 0);
        return p;
    }
    void *replacement = arena_alloc(n);
    if (replacement) {
        memcpy(replacement, p, prior);
        arena_free(p);
    }
    return replacement;
}

void gi_meter_hooks(void) {
    static GiAllocator hooks;
    hooks.alloc = arena_alloc;
    hooks.zero = arena_zero;
    hooks.resize = arena_resize;
    hooks.release = arena_free;
    gi_allocator = &hooks;
}

void gi_count_start(void) {
    gi_meter_hooks();
    if (!g_os_meter_start()) gi_fault("MeasurementError  Cannot start allocation counting.");
}

void gi_count_stop(void) {
    GiWord calls = g_os_meter_stop();
    if (calls < 0) gi_fault("MeasurementError  Allocation counter overflow.");
    gi_print_int(calls);
    gi_print_int(g_os_meter_bytes());
    gi_print_int(g_os_meter_heap());
    gi_print_int(g_os_meter_heap_bytes());
}

/* Match clock.s. Each timed process measures one input. The first result is
   owned until all samples agree. Warmups calibrate the batch four at a time. */
enum { WARMUPS = 20, SAMPLES = 1000, MAX_BATCH = 4096 };
static GiWord samples[SAMPLES];
static GiWord pointer_result, expected, index_sample, remaining, batch, start, threshold;

void gi_trial_begin(GiWord pointer) {
    pointer_result = pointer;
    index_sample = -WARMUPS;
    remaining = batch = 1;
    /* A monotonic source can still return the same value for many reads.
       Calibrate before the warmups so all 1000 observations have one width. */
    GiWord quantum = 4000, last = g_os_now();
    for (int i = 0; i < 64; ++i) {
        GiWord now = g_os_now();
        if (now < last) gi_fault("ClockError  Monotonic time went backwards");
        if (now > last && now - last < quantum) quantum = now - last;
        last = now;
    }
    threshold = quantum < 125 ? 2000 : quantum * 16;
    start = g_os_now();
}

void gi_trial_step(GiWord value) {
    if (index_sample == -WARMUPS) {
        expected = value;
    } else {
        if (pointer_result) {
            if (!gi_equal(value, expected)) gi_fault("ClockMismatch  Result changed during measurement");
            gi_drop(value);
        } else if (value != expected) {
            gi_fault("ClockMismatch  Result changed during measurement");
        }
    }
    if (--remaining) return;
    if (index_sample < 0) {
        if (++index_sample % 4) {
            remaining = 1;
            return;
        }
        GiWord ns = g_os_now() - start;
        if (ns < 0) gi_fault("ClockError  Monotonic time went backwards");
        if (ns < threshold) {
            GiWord width = ns > 0 ? 64000 / ns + 1 : MAX_BATCH;
            if (width > MAX_BATCH) width = MAX_BATCH;
            if (batch < width) batch = width;
        }
    } else {
        GiWord ns = g_os_now() - start;
        if (ns <= 0) gi_fault("ClockError  Nonpositive sample duration");
        samples[index_sample++] = ns;
        if (index_sample == SAMPLES) {
            if (pointer_result) gi_drop(expected);
            GiWord peak = g_os_peak();
            if (peak <= 0 || peak == INT64_MAX) gi_fault("ClockError  Peak memory unavailable");
            gi_print_int(batch);
            gi_print_int(peak);
            for (int i = 0; i < SAMPLES; ++i) gi_print_int(samples[i]);
            exit(0);
        }
    }
    remaining = index_sample < 0 ? 1 : batch;
    start = g_os_now();
}
