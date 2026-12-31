/* Reference caller for runtime/x64.c. Link as a separate translation unit
   to check the native value ABI without running a generated program. */
#include "../runtime/x64.h"

extern GiWord gi_arg_int(const char *), gi_arg_bool(const char *), gi_arg_text(const char *);
extern GiWord gi_enter(void);
extern void gi_leave(void);
extern _Noreturn void gi_arity(void);
extern _Noreturn void gi_stack(void);
extern GiWord gi_add(GiWord, GiWord), gi_div(GiWord, GiWord), gi_mod(GiWord, GiWord);
extern GiWord gi_put(GiWord, GiWord, GiWord, GiWord), gi_equal(GiWord, GiWord);
extern GiWord gi_text_upper(GiWord), gi_text_fold(GiWord), gi_text_nfc(GiWord);
extern GiWord gi_slice(GiWord, GiWord, GiWord), gi_text_join(GiWord, GiWord);
extern GiWord gi_append_slice(GiWord, GiWord, GiWord, GiWord);
extern GiWord gi_concat_int(GiWord, GiWord, GiWord), gi_filter_count(GiWord, GiWord, GiWord);
extern GiWord gi_text_find_from(GiWord, GiWord, GiWord);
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

static void text_ownership(void) {
    char source[600];
    memset(source, 'x', sizeof source);
    source[5] = ':';
    source[599] = ':';
    GiWord s = gi_string(source, sizeof source), needle = text(":");
    for (GiWord i = 0; i <= 600; ++i) {
        check(gi_text_find_from(s, needle, i) == (i <= 5 ? 5 : i < 600 ? 599 : -1));
    }

    /* Repeated short fields across empty cells can share one Text.
       A retained field must outlive the list without pinning its siblings. */
    GiWord rows = gi_sequence(GI_REFS, 0);
    for (int i = 0; i < 2000; ++i) rows = gi_append_slice(rows, s, 0, i % 2 ? 0 : 6);
    check(gi_count(rows) == 2000 && gi_filter_count(rows, needle, 0) == 1000);
    check(live < 100);
    GiWord sparse = gi_append(gi_append(gi_sequence(GI_INTS, 0), 2, 0), 3, 0);
    check(gi_filter_count(rows, needle, sparse) == 1);
    gi_drop(sparse);
    GiWord kept = gi_retain(gi_at(rows, 64));
    check(gi_header(kept)->capacity == 6);
    expect_text(gi_concat(gi_retain(kept), needle), "xxxxx::");
    check(gi_count(gi_at(rows, 66)) == 6);
    GiWord next = gi_append_slice(gi_retain(rows), s, 0, sizeof source);
    check(gi_count(rows) == 2000 && gi_count(next) == 2001 && gi_at(next, 2000) == s);
    gi_drop(rows);
    gi_drop(next);
    expect_text(gi_concat(kept, needle), "xxxxx::");

    /* Matching endpoints do not imply matching contents. Include a NUL
       and compare a retained row after releasing all other references. */
    GiWord cells = gi_string("a\0aa_a", 6);
    rows = gi_sequence(GI_REFS, 0);
    for (int i = 0; i < 100; ++i) {
        GiWord start = (i % 2) * 3;
        rows = gi_append_slice(rows, cells, start, start + 3);
        check(!memcmp(gi_data(gi_at(rows, i)), gi_data(cells) + start, 3));
    }
    kept = gi_retain(gi_at(rows, 30));
    gi_drop(cells);
    gi_drop(rows);
    check(gi_count(kept) == 3 && !memcmp(gi_data(kept), "a\0a", 3));
    gi_drop(kept);

    rows = gi_sequence(GI_REFS, 0);
    for (int w = 0; w <= 520; ++w) {
        rows = gi_append_slice(rows, s, 1, 1 + w);
        GiWord part = gi_at(rows, w);
        check(gi_count(part) == w && !memcmp(gi_data(part), source + 1, (size_t)w));
        GiWord label = gi_concat_int(part, INT64_MIN, part);
        check(gi_count(label) == 2*w + 20);
        check(!memcmp(gi_data(label), source + 1, (size_t)w));
        check(!memcmp(gi_data(label) + w, "-9223372036854775808", 20));
        check(!memcmp(gi_data(label) + w + 20, source + 1, (size_t)w));
        gi_drop(label);
    }
    gi_drop(rows);
    expect_text(gi_concat_int(needle, 0, needle), ":0:");
    gi_drop(needle);
    gi_drop(s);
}

static void values(void) {
    text_ownership();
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
    rows = gi_append(gi_sequence(GI_REFS, 0), gi_retain(one), 1);
    check(gi_put(rows, 0, gi_retain(two), 1) == rows && gi_at(rows, 0) == two);
    check(gi_header(one)->refs == 1 && gi_header(two)->refs == 2);
    gi_drop(rows);
    GiWord tagged = gi_append(gi_append(gi_empty(), gi_retain(one), 1), gi_retain(two), 1);
    GiWord packed = gi_sequence(~(GiWord)3, 2);
    gi_words(packed)[0] = one;
    gi_words(packed)[1] = two;
    check(gi_equal(tagged, packed));
    GiWord mixed = gi_put(gi_retain(tagged), 0, 7, 0);
    check(gi_at(mixed, 0) == 7 && gi_at(tagged, 0) == one && gi_at(mixed, 1) == two);
    check(gi_header(one)->refs == 2 && gi_header(two)->refs == 3);
    gi_drop(mixed);
    check(gi_header(one)->refs == 2 && gi_header(two)->refs == 2);
    gi_drop(tagged);
    expect_text(gi_text_join(packed, sep), "one/two");
    gi_drop(packed);
    gi_drop(sep);
    GiWord chain = text("leaf");
    for (int i = 0; i < 50000; ++i) chain = gi_append(gi_empty(), chain, 1);
    gi_drop(chain);
}

int main(int argc, char **argv) {
    if (argc == 3 && !strcmp(argv[1], "bool")) return (int)gi_arg_bool(argv[2]);
    if (argc == 2) {
        if (!strcmp(argv[1], "arity")) gi_arity();
        if (!strcmp(argv[1], "huge-record"))
            return (int)gi_sequence(GI_RECORD, INT64_MAX / (GiWord)sizeof(GiField));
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
        if (!strcmp(argv[1], "slice-boundary")) return (int)gi_append_slice(gi_sequence(GI_REFS, 0), text("猫"), 1, 3);
        if (!strcmp(argv[1], "slice-order")) return (int)gi_append_slice(gi_sequence(GI_REFS, 0), text("猫"), 1, 4);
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
    expect_text(gi_arg_text(""), "");
    expect_text(gi_arg_text("--"), "--");
    for (int i = 0; i < 100000; ++i) {
        check(gi_enter());
        gi_leave();
    }
    GiWord inputs[] = {INT64_MIN, INT64_MAX, -7, -1, 0, 1, 2, 16, 23};
    for (size_t i = 0; i < sizeof inputs / sizeof *inputs; ++i) {
        for (size_t j = 0; j < sizeof inputs / sizeof *inputs; ++j) {
            GiWord a = inputs[i], b = inputs[j];
            if (b && !(a == INT64_MIN && b == -1)) {
                check(gi_div(a, b) == a / b && gi_mod(a, b) == a % b);
            }
        }
    }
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
