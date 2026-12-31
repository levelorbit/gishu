/* Reference caller for runtime/x64.c. Link as a separate translation unit
   to check the native value ABI without running a generated program. */
#include "../runtime/x64.h"

extern GiWord gi_arg_int(const char *), gi_arg_bool(const char *), gi_arg_text(const char *);
extern GiWord gi_enter(void);
extern void gi_leave(void);
extern _Noreturn void gi_stack(void);
extern GiWord gi_add(GiWord, GiWord), gi_div(GiWord, GiWord), gi_mod(GiWord, GiWord);
extern GiWord gi_put(GiWord, GiWord, GiWord, GiWord), gi_equal(GiWord, GiWord);
extern GiWord gi_text_upper(GiWord), gi_text_fold(GiWord), gi_text_nfc(GiWord);
extern GiWord gi_slice(GiWord, GiWord, GiWord), gi_text_join(GiWord, GiWord);
extern int gi_print_text(GiWord);
extern void gi_trial_begin(GiWord);
extern void gi_trial_step(GiWord);
extern void gi_meter_hooks(void);
extern GiWord g_os_arena_start(void), g_os_arena_stop(GiWord), g_os_arena_release(void);

static GiWord ticks, tick_step;
GiWord g_os_now(void) {
    ticks += tick_step;
    return ticks / 1000 * 1000;
}
GiWord g_os_peak(void) { return 65536; }

#define check(condition) do { if (!(condition)) gi_fault("Failed: " #condition); } while (0)
static GiWord text(const char *s) { return gi_string(s, strlen(s)); }
static void expect_text(GiWord value, const char *s) {
    check((size_t)gi_byte_count(value) == strlen(s));
    check(!memcmp(gi_data(value), s, strlen(s)));
    gi_drop(value);
}

static GiWord handle_error(GiWord message) {
    check(!gi_error_handler);
    expect_text(message, "UserFailure");
    check(gi_write(2, "Handled\n", 8));
    return 1;
}

static int live;
static void *allocate(size_t n) { ++live; return malloc(n); }
static void *zeros(size_t n, size_t width) { ++live; return calloc(n, width); }
static void *resize(void *p, size_t n) { live += !p; return realloc(p, n); }
static void release(void *p) { live -= p != NULL; free(p); }

static void values(void) {
    GiWord empty = gi_sequence(~(GiWord)0, 0);
    check(gi_header(empty)->kind == -1 && gi_count(empty) == 0);
    gi_drop(empty);
    GiWord ints = gi_append(gi_append(gi_sequence(GI_INTS, 0), 7, 0), 9, 0);
    GiWord edited = gi_put(gi_retain(ints), 0, INT64_MIN, 0);
    check(edited != ints && gi_at(ints, 0) == 7 && gi_at(edited, 0) == INT64_MIN);
    check(gi_put(edited, 1, INT64_MAX, 0) == edited && gi_at(edited, 1) == INT64_MAX);
    check(gi_at(ints, 1) == 9 && gi_count(edited) == 2);
    gi_drop(edited);
    gi_drop(ints);
    GiWord one = text("one"), two = text("two"), sep = text("/");
    GiWord rows = gi_append(gi_sequence(GI_REFS, 0), gi_retain(one), 1);
    for (int i = 0; i < 32; ++i) rows = gi_append(rows, gi_retain(two), 1);
    GiWord copy = gi_put(gi_retain(rows), 0, gi_retain(two), 1);
    check(gi_at(rows, 0) == one && gi_at(copy, 0) == two && !gi_equal(rows, copy));
    gi_drop(copy);
    gi_drop(rows);
    check(gi_header(one)->refs == 1 && gi_header(two)->refs == 1);
    GiWord tagged = gi_append(gi_append(gi_empty(), gi_retain(one), 1), gi_retain(two), 1);
    GiWord packed = gi_sequence(~(GiWord)3, 2);
    gi_words(packed)[0] = one;
    gi_words(packed)[1] = two;
    check(gi_equal(tagged, packed));
    gi_drop(tagged);
    expect_text(gi_text_join(packed, sep), "one/two");
    gi_drop(packed);
    gi_drop(sep);
    GiWord chain = text("leaf");
    for (int i = 0; i < 50000; ++i) chain = gi_append(gi_empty(), chain, 1);
    gi_drop(chain);
}

int main(int argc, char **argv) {
    if (argc == 2) {
        if (!strcmp(argv[1], "coarse") || !strcmp(argv[1], "frozen") ||
            !strcmp(argv[1], "backwards") || !strcmp(argv[1], "unstable")) {
            int unstable = !strcmp(argv[1], "unstable");
            tick_step = !strcmp(argv[1], "backwards") ? -1000 : !strcmp(argv[1], "frozen") ? 0 : 50;
            gi_trial_begin(unstable);
            for (int i = 0; i < 5000000; ++i) {
                if (tick_step) ticks += 750;
                gi_trial_step(unstable ? text(i ? "next" : "first") : 36);
            }
            return 2;
        }
        if (!strcmp(argv[1], "-")) return gi_print_text(gi_arg_text("-"));
        if (!strcmp(argv[1], "overflow")) return (int)gi_add(INT64_MAX, 1);
        if (!strcmp(argv[1], "divide")) return (int)gi_div(1, 0);
        if (!strcmp(argv[1], "div-min")) return (int)gi_div(INT64_MIN, -1);
        if (!strcmp(argv[1], "mod-min")) return (int)gi_mod(INT64_MIN, -1);
        if (!strcmp(argv[1], "put-low") || !strcmp(argv[1], "put-high")) {
            GiWord list = gi_append(gi_sequence(GI_INTS, 0), 0, 0);
            return (int)gi_put(list, !strcmp(argv[1], "put-low") ? -1 : 1, 7, 0);
        }
        if (!strcmp(argv[1], "depth")) {
            for (int i = 0; i < 1000000; ++i) if (!gi_enter()) gi_stack();
            return 2;
        }
        if (!strcmp(argv[1], "boundary")) return (int)gi_slice(text("猫"), 0, 1);
        if (!strcmp(argv[1], "fail")) gi_fail(text("UserFailure"));
        if (!strcmp(argv[1], "handled")) {
            gi_error_handler = handle_error;
            gi_fail(text("UserFailure"));
        }
        return (int)gi_arg_int(argv[1]);
    }
    check(gi_arg_int("-9223372036854775808") == INT64_MIN);
    check(gi_arg_int("9223372036854775807") == INT64_MAX);
    check(gi_arg_bool("true") == 1 && gi_arg_bool("false") == 0);
    for (int i = 0; i < 100000; ++i) {
        check(gi_enter());
        gi_leave();
    }
    check(gi_div(-7, 2) == -3 && gi_mod(-7, 2) == -1);
    check(!gi_valid_utf8((const unsigned char *)"\xed\xa0\x80", 3));
    check(!gi_valid_utf8((const unsigned char *)"\xc0\x80", 2));
    check(!gi_valid_utf8((const unsigned char *)"\xf4\x90\x80\x80", 4));
    check(!gi_valid_utf8((const unsigned char *)"\xe2\x80", 2));
    check(gi_valid_utf8((const unsigned char *)"\0\xf4\x8f\xbf\xbf", 5));
    values();
    static GiAllocator hooks;
    hooks.alloc = allocate;
    hooks.zero = zeros;
    hooks.resize = resize;
    hooks.release = release;
    gi_allocator = &hooks;
    values();
    GiWord word = text("Straße"), accent = text("e\xcc\x81");
    expect_text(gi_text_upper(word), "STRASSE");
    expect_text(gi_text_fold(word), "strasse");
    expect_text(gi_text_nfc(accent), "é");
    gi_drop(word);
    gi_drop(accent);
    check(live == 0);
    gi_meter_hooks();
    check(g_os_arena_release() == 1);
    check(g_os_arena_start() == 1 && g_os_arena_start() == 0);
    check(g_os_arena_release() == 0);
    GiWord held = text("retained until drop");
    check(g_os_arena_stop(1) == 0 && g_os_arena_release() == 0);
    expect_text(held, "retained until drop");
    check(g_os_arena_release() == 1 && g_os_arena_release() == 1);
    gi_allocator = NULL;
    return 0;
}
