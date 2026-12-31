/* Independent caller for the x64 host ABI. Compile this file in place of
   the Hellfire engine, then link it with x64.o, xhost.o, xmeasure.o and xmain.o. Use the
   normal gi_start entry and this file's tiny gi_bundle. Run by explicit
   path without arguments, in a directory with a writable temporary area.
   Pipe "header\n1234" to the additional --packet check. */
#include "../runtime/x64.h"

extern GiWord g_os_target(void), g_os_args(void), g_os_bundle_size(void), g_os_temp(void);
extern GiWord g_os_bundle(GiWord, GiWord);
extern GiWord g_os_now(void), g_os_precise(void), g_os_peak(void), g_os_executable_bytes(void);
extern GiWord g_os_arena_start(void), g_os_arena_stop(GiWord), g_os_arena_release(void);
extern GiWord g_os_meter_start(void), g_os_meter_stop(void), g_os_meter_bytes(void);
extern GiWord g_os_meter_heap(void), g_os_meter_heap_bytes(void);
extern GiWord g_os_line(void), g_os_packet(GiWord), g_os_print(GiWord, GiWord);
extern GiWord g_os_info(GiWord), g_os_scalar(GiWord), g_os_context(GiWord), g_os_current(void);
extern GiWord g_os_sha(GiWord), g_os_sha_binary(GiWord, GiWord, GiWord, GiWord);
extern GiWord g_os_read(GiWord), g_os_exists(GiWord), g_os_remove(GiWord);
extern GiWord g_os_read_prefix(GiWord, GiWord);
extern GiWord g_os_open_input(GiWord), g_os_next_line(GiWord), g_os_close_input(GiWord);
extern GiWord g_os_save(GiWord, GiWord, GiWord), g_os_publish_binary(GiWord, GiWord, GiWord, GiWord);
extern GiWord g_os_same_file(GiWord, GiWord), g_os_copy_build(GiWord, GiWord);
extern GiWord g_os_run(GiWord, GiWord);
extern GiWord g_os_run_capture(GiWord, GiWord, GiWord, GiWord, GiWord);
extern GiWord g_os_utf8(GiWord, GiWord, GiWord);
extern GiWord g_os_trial(GiWord, GiWord, GiWord, GiWord, GiWord, GiWord);
#ifndef _WIN32
extern GiWord g_os_measure_open(void), g_os_measure_close(void), g_os_measure_result(GiWord);
extern GiWord g_os_child(void), g_os_done(GiWord), g_os_child_status(void);
extern GiWord g_os_measure_quiet(void), g_os_measure_post(GiWord, GiWord);
#else
/* The runtime also calls this import directly through its linker thunk. */
__declspec(dllimport) unsigned long GetCurrentProcessId(void);
#endif

const unsigned char gi_bundle[] = {3,0,0,0,0,0,0,0, 0,255,1};

#define check(condition) do { if (!(condition)) gi_fault("Failed: " #condition); } while (0)
static GiWord text(const char *s) { return gi_string(s, strlen(s)); }
static int matches(GiWord value, const char *s) {
    return (size_t)gi_byte_count(value) == strlen(s) && !memcmp(gi_data(value), s, strlen(s));
}
static void expect(GiWord value, const char *s) {
    if (!matches(value, s)) {
        gi_write(2, gi_data(value), (size_t)gi_byte_count(value));
        gi_fault(" does not match expected text");
    }
    gi_drop(value);
}
static GiWord one(const char *s) { return gi_append(gi_sequence(GI_REFS, 0), text(s), 1); }

extern GiWord g_read_cell(GiWord, GiWord), g_read_label(GiWord, GiWord);
extern GiWord g_sum_cells(GiWord), g_saved_cell(GiWord, GiWord);

static void list_inputs(void) {
    for (int tagged = 0; tagged < 2; ++tagged) {
        GiWord cells = tagged ? gi_empty() : gi_sequence(GI_INTS, 0);
        GiWord labels = tagged ? gi_empty() : gi_sequence(GI_REFS, 0);
        cells = gi_append(gi_append(cells, 11, 0), 22, 0);
        labels = gi_append(gi_append(labels, text("first"), 1), text("last"), 1);
        check(g_read_cell(cells, 1) == 22);
        check(g_sum_cells(cells) == 33);
        check(g_saved_cell(cells, 1) == 22);
        check(gi_at(cells, 1) == 22);
        expect(g_read_label(labels, 1), "last");
        check(matches(gi_at(labels, 1), "last"));
        gi_drop(labels);
        gi_drop(cells);
    }
}

static void hashes(void) {
    expect(g_os_sha(text("")), "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855");
    expect(g_os_sha(text("abc")), "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad");
    char a[64];
    memset(a, 'a', sizeof a);
    expect(g_os_sha(gi_string(a, 55)), "9f4390f8d30c2dd92ec9f095b65e2b9ae9b0a925a5258e241c9f1e910f734318");
    expect(g_os_sha(gi_string(a, 56)), "b35439a4ac6f0948b6d6f9e3c6af0f5f590ce20f1bde7090ef7970686ec6738a");
    expect(g_os_sha(gi_string(a, 64)), "ffe054fe7ae0cb6dc65c3af9b61d5209f439851db43d0ba5997337df154668eb");
    GiWord list = gi_sequence(GI_INTS, 4098);
    for (int i = 0; i < 4098; ++i) gi_words(list)[i] = (i-1) & 255;
    GiWord digest = g_os_sha_binary(list, 1, 4096, 0);
    check(gi_byte_count(digest) == 32);
    GiWord words = gi_sequence(GI_INTS, 1026);
    for (int i = 1; i <= 1024; ++i) {
        uint32_t first = (uint32_t)(4 * (i-1)) & 255;
        gi_words(words)[i] = first * 0x01010101u + 0x03020100u;
    }
    GiWord packed = g_os_sha_binary(words, 1, 1024, 1);
    check(gi_byte_count(packed) == 32);
    char hex[64];
    for (int i = 0; i < 32; ++i) {
        GiWord byte = gi_at(digest, i);
        check((uint64_t)byte < 256 && gi_at(packed, i) == byte);
        hex[2*i] = "0123456789abcdef"[byte >> 4];
        hex[2*i + 1] = "0123456789abcdef"[byte & 15];
    }
    gi_drop(digest);
    gi_drop(packed);
    expect(gi_string(hex, sizeof hex), "c8f5d0341d54d951a71b136e6e2afcb14d11ed8489a7ae126a8fee0df6ecf193");
}

static void files(void) {
    GiWord name = g_os_temp();
    check(!g_os_exists(gi_retain(name)));
    check(!g_os_save(gi_retain(name), text("missing"), 1));
    check(g_os_save(gi_retain(name), text("original"), 0));
    check(!g_os_save(gi_retain(name), text("conflict"), 0));
    expect(g_os_read(gi_retain(name)), "original");
    check(g_os_exists(gi_retain(name)));
    check(g_os_same_file(gi_retain(name), gi_retain(name)));
    check(!g_os_same_file(gi_retain(name), text("")));
    char *block = malloc(8200);
    check(block != NULL);
    memset(block, 'x', 8191);
    memcpy(block+8191, "猫\n\nlast", 9);
    check(g_os_save(gi_retain(name), gi_string(block, 8200), 1));
    GiWord stream = g_os_open_input(gi_retain(name));
    GiWord first = g_os_next_line(stream);
    check(gi_byte_count(first) == 8195 && !memcmp(gi_data(first), block, 8195));
    gi_drop(first);
    free(block);
    expect(g_os_next_line(stream), "\n");
    expect(g_os_next_line(stream), "last");
    expect(g_os_next_line(stream), "");
    check(!g_os_close_input(stream));
    check(g_os_bundle_size() == 3);
    GiWord pair = g_os_bundle(1, 2);
    check(gi_byte_count(pair) == 2 && gi_at(pair, 0) == 255 && gi_at(pair, 1) == 1);
    gi_drop(pair);
    GiWord end = g_os_bundle(3, 0);
    check(gi_byte_count(end) == 0);
    gi_drop(end);
    check(g_os_publish_binary(gi_retain(name), g_os_bundle(0, 3), 0, 0));
    for (GiWord limit = 0; limit <= 4; ++limit) {
        GiWord prefix = g_os_read_prefix(gi_retain(name), limit);
        check(gi_byte_count(prefix) == (limit < 3 ? limit : 3));
        if (limit >= 2) check(gi_at(prefix, 1) == 255);
        gi_drop(prefix);
    }
    GiWord raw = g_os_read_prefix(gi_retain(name), INT64_MAX);
    check(gi_byte_count(raw) == 3 && gi_at(raw, 0) == 0 && gi_at(raw, 1) == 255 && gi_at(raw, 2) == 1);
    gi_drop(raw);
    GiWord word = gi_sequence(GI_INTS, 1);
    gi_words(word)[0] = 0xff800100u;
    check(g_os_publish_binary(gi_retain(name), word, 0, 1));
    raw = g_os_read_prefix(gi_retain(name), 5);
    check(gi_byte_count(raw) == 4 && gi_at(raw, 0) == 0 && gi_at(raw, 1) == 1 &&
          gi_at(raw, 2) == 128 && gi_at(raw, 3) == 255);
    gi_drop(raw);
    GiWord encoded = gi_sequence(GI_INTS, 5);
    for (int i = 0; i < 5; ++i) gi_words(encoded)[i] = (unsigned char)"A猫Z"[i];
    expect(g_os_utf8(encoded, 1, 3), "猫");
    check(g_os_remove(gi_retain(name)));
    check(!g_os_exists(gi_retain(name)));
    check(!g_os_remove(name));
    check(g_os_remove(g_os_temp()));
}

static void allocations(void) {
    check(g_os_arena_start() && !g_os_arena_start());
    check(g_os_meter_start() && !g_os_meter_start());
    void *first = gi_allocator->zero(2, 8);
    check(first != NULL && !*(uint64_t *)first);
    *(uint64_t *)first = 123;
    void *second = gi_allocator->alloc(24);
    first = gi_allocator->resize(first, 64);
    check(first && *(uint64_t *)first == 123);
    gi_allocator->release(second);
    check(g_os_meter_stop() == 3 && g_os_meter_bytes() == 104);
    check(!g_os_meter_heap() && !g_os_meter_heap_bytes());
    check(!g_os_arena_stop(1) && !g_os_arena_release());
    check(!g_os_arena_start());
    gi_allocator->release(first);
    check(g_os_arena_start());
    gi_drop(g_os_args());
    gi_drop(text("ephemeral"));
    check(g_os_arena_stop(1) && g_os_arena_release());
    check(g_os_meter_start());
    gi_drop(text("heap"));
    check(g_os_meter_stop() == 1 && g_os_meter_heap() == 1);
    check(g_os_meter_heap_bytes() == g_os_meter_bytes() && g_os_meter_bytes() == 36);
}

#ifdef _WIN32
extern int MultiByteToWideChar(unsigned, unsigned long, const char *, int, wchar_t *, int);
extern void *CreateFileW(const wchar_t *, unsigned long, unsigned long, void *,
                         unsigned long, unsigned long, void *);
extern int DeleteFileW(const wchar_t *);
extern int CloseHandle(void *);
#define BAD_FILE ((void *)(uintptr_t)-1)

static const wchar_t *wide_name(GiWord path) {
    static wchar_t name[32768];
    int n = MultiByteToWideChar(65001, 8, (const char *)gi_data(path),
                                (int)gi_byte_count(path), name, 32767);
    check(n > 0);
    name[n] = 0;
    return name;
}

/* A reader omitting FILE_SHARE_DELETE must conflict with a private image
   held for deletion, even when the child has already returned. */
static void *deny_delete(GiWord path) {
    return CreateFileW(wide_name(path), 0x80000000u, 3, NULL, 3, 128, NULL);
}

static void private_images(GiWord program) {
    void *reader = deny_delete(program);
    if (reader != BAD_FILE) CloseHandle(reader);
    check(reader == BAD_FILE);
    GiWord copy = g_os_temp();
    check(g_os_copy_build(gi_retain(program), gi_retain(copy)));
    check(!g_os_copy_build(gi_retain(program), gi_retain(copy)));

    /* A failed redirection must never mark an unregistered file for deletion. */
    GiWord other = gi_concat(gi_retain(copy), text(".other.exe"));
    check(g_os_save(gi_retain(other), text("original"), 0));
    check(g_os_run_capture(gi_retain(other), one("--trial"), text(""),
                           gi_retain(copy), gi_retain(copy)) == -1);
    check(!g_os_remove(gi_retain(other)));
    reader = deny_delete(other);
    check(reader != BAD_FILE);
    check(!g_os_save(gi_retain(other), text("replacement"), 1));
    expect(g_os_read(gi_retain(other)), "original");
    check(CloseHandle(reader) && DeleteFileW(wide_name(other)));
    gi_drop(other);

    reader = deny_delete(copy);
    check(reader != BAD_FILE);
    check(!g_os_remove(gi_retain(copy)));
    check(CloseHandle(reader) && g_os_remove(copy));
}
#endif

static void processes(void) {
    check(gi_argc && g_os_same_file(text(gi_argv[0]), text("")));
    GiWord program = g_os_temp();
    check(g_os_run(gi_retain(program), one("--missing")) == -1);
    check(g_os_copy_build(text(gi_argv[0]), gi_retain(program)));
    GiWord args = one("--arguments");
    args = gi_append(args, text(""), 1);
    args = gi_append(args, text("a b"), 1);
    args = gi_append(args, text("quote\"here"), 1);
    args = gi_append(args, text("path\\"), 1);
    args = gi_append(args, text("A\\\"B"), 1);
    args = gi_append(args, text("π猫"), 1);
    args = gi_append(args, text("&%$()!"), 1);
    check(g_os_run(gi_retain(program), args) == 127);
    check(g_os_run(gi_retain(program), one("--fail")) == 42);
    GiWord out = g_os_temp(), err = g_os_temp(), input = g_os_temp();
    check(g_os_save(gi_retain(input), text("header\n1234"), 0));
    check(g_os_run_capture(gi_retain(program), one("--packet"), gi_retain(input),
                           gi_retain(out), gi_retain(err)) == 0);
    check(g_os_run_capture(gi_retain(program), one("--trial"), text(""),
                           gi_retain(out), gi_retain(err)) == -1);
    expect(g_os_read(gi_retain(out)), "");
    expect(g_os_read(gi_retain(err)), "");
    check(g_os_remove(input));
    check(g_os_trial(gi_retain(program), one("--trial"), gi_retain(out), gi_retain(err), -1, -1) == 37);
    expect(g_os_read(gi_retain(out)), "standard output\n");
    expect(g_os_read(gi_retain(err)), "standard error\n");
    for (int fail = 0; fail < 2; ++fail) {
        GiWord request = one(fail ? "--fail-cleanup" : "--cleanup");
        check(g_os_trial(gi_retain(program), request, gi_retain(out), gi_retain(err),
                         -1, -1) == (fail ? 42 : 0));
        GiWord prior = g_os_read(gi_retain(out));
        check(gi_byte_count(prior) > 0 && !g_os_exists(prior));
    }
    check(g_os_trial(gi_retain(program), one("--spin"), gi_retain(out), gi_retain(err), 1000000, -1) == -2);
    check(g_os_remove(out));
    check(g_os_remove(err));
#ifdef _WIN32
    private_images(program);
#endif
    check(g_os_remove(gi_retain(program)));
    check(!g_os_exists(program));
#ifndef _WIN32
    GiWord owned = g_os_temp();
    check(g_os_save(gi_retain(owned), text("parent"), 0));
    if (g_os_child()) gi_fail(text("DeliberateFailure"));
    check(g_os_child_status() == 42 * 256);
    expect(g_os_read(gi_retain(owned)), "parent");
    check(g_os_remove(owned));
    check(g_os_measure_open());
    if (g_os_child()) {
        check(g_os_measure_quiet());
        check(g_os_measure_post(3, text("shared")));
        g_os_done(3);
    }
    check(g_os_child_status() == 3 * 256);
    expect(g_os_measure_result(3), "shared");
    check(g_os_measure_close() == 0);
#endif
}

GiWord g_gs_error(GiWord message) {
    if (matches(message, "DeliberateFailure")) return 42;
    gi_write(2, gi_data(message), (size_t)gi_byte_count(message));
    return 2;
}

GiWord g_gs_tool(void) {
    if (gi_argc > 1) {
        if (!strcmp(gi_argv[1], "--arguments")) {
            GiWord args = g_os_args();
            check(gi_byte_count(args) == 8);
            check(matches(gi_at(args, 1), "") && matches(gi_at(args, 2), "a b"));
            check(matches(gi_at(args, 3), "quote\"here") && matches(gi_at(args, 4), "path\\"));
            check(matches(gi_at(args, 5), "A\\\"B") && matches(gi_at(args, 6), "π猫"));
            check(matches(gi_at(args, 7), "&%$()!"));
            gi_drop(args);
            return 127;
        }
        if (!strcmp(gi_argv[1], "--fail")) gi_fail(text("DeliberateFailure"));
        if (!strcmp(gi_argv[1], "--fail-cleanup") || !strcmp(gi_argv[1], "--cleanup")) {
            GiWord path = g_os_temp();
            check(g_os_save(gi_retain(path), text("temporary"), 0));
            g_os_print(1, path);
            if (!strcmp(gi_argv[1], "--fail-cleanup")) gi_fail(text("DeliberateFailure"));
            return 0;
        }
        if (!strcmp(gi_argv[1], "--trial")) {
            g_os_print(1, text("standard output\n"));
            g_os_print(2, text("standard error\n"));
            return 37;
        }
        if (!strcmp(gi_argv[1], "--spin")) {
            GiWord start = g_os_now();
            while (g_os_now() - start < 1000000000) {}
            return 1;
        }
        if (!strcmp(gi_argv[1], "--packet")) {
            expect(g_os_line(), "header\n");
            expect(g_os_packet(4), "1234");
            expect(g_os_line(), "");
            return 0;
        }
        return 2;
    }
#ifdef _WIN32
    check(GetCurrentProcessId() != 0);
#endif
    GiWord now = g_os_now();
    check(g_os_precise() >= now && g_os_executable_bytes() > 0);
    check(g_os_peak() > 0 && g_os_peak() != INT64_MAX);
    GiWord platform = g_os_info(1);
    check(gi_byte_count(platform) > 0);
    gi_drop(platform);
    expect(g_os_scalar(0x1f642), "🙂");
    expect(g_os_current(), "");
    g_os_context(text("context"));
    expect(g_os_current(), "context");
    g_os_context(text(""));
    list_inputs();
    hashes();
    files();
    allocations();
    processes();
    g_os_print(1, text("PASS  x64 host services on "));
    g_os_print(1, g_os_target());
    g_os_print(1, text("\n"));
    return 0;
}
