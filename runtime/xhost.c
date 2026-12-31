/* Hellfire host functions own their incoming references. Native handles and
   NUL-terminated paths stay inside this translation unit. */
#include "x64.h"
#include "xhost_sha.h"

static void *storage(size_t n) {
    void *p = malloc(n ? n : 1);
    if (!p) gi_fault("OutOfMemory");
    return p;
}

static GiWord text(const char *s) { return gi_string(s, strlen(s)); }
static _Noreturn void fail(const char *s) { gi_fail(text(s)); }

static char *cstring(GiWord value) {
    size_t n = (size_t)gi_byte_count(value);
    if (memchr(gi_data(value), 0, n)) fail("FileError  Embedded NUL in path or argument.");
    char *result = storage(n+1);
    memcpy(result, gi_data(value), n);
    result[n] = 0;
    return result;
}

static GiWord bytes(const unsigned char *data, size_t count) {
    if (count > (INT64_MAX - sizeof(GiHeader)) / sizeof(GiWord)) gi_fault("Overflow");
    GiWord result = gi_sequence(GI_INTS, (GiWord)count);
    for (size_t i = 0; i < count; ++i) gi_words(result)[i] = data[i];
    return result;
}

static unsigned char *pack(GiWord list, GiWord start, GiWord size, int words) {
    if (start < 0 || size < 0 || size > gi_byte_count(list) - start) gi_fault("Bounds");
    if (words && size >= (1LL << 30)) gi_fault("Overflow");
    unsigned char *result = storage((size_t)size * (words ? 4 : 1));
    int flat = gi_header(list)->kind == GI_INTS;
    for (GiWord i = 0; i < size; ++i) {
        GiWord value = flat ? gi_words(list)[start+i] : gi_at(list, start+i);
        if (words) {
            if ((uint64_t)value > 0xffffffffu) gi_fault("Bounds");
            uint32_t word = (uint32_t)value;
            memcpy(result + i * 4, &word, 4);
        } else {
            if ((uint64_t)value > 255) gi_fault("Bounds");
            result[i] = (unsigned char)value;
        }
    }
    return result;
}

GiWord g_os_sha(GiWord data) {
    static const char digits[] = "0123456789abcdef";
    unsigned char digest[32];
    sha256(gi_data(data), (size_t)gi_byte_count(data), digest);
    gi_drop(data);
    char hex[64];
    for (unsigned i = 0; i < 32; ++i) {
        hex[2*i] = digits[digest[i] >> 4];
        hex[2*i+1] = digits[digest[i] & 15];
    }
    return gi_string(hex, sizeof hex);
}

GiWord g_os_sha_binary(GiWord data, GiWord start, GiWord size, GiWord words) {
    unsigned char digest[32], *p = pack(data, start, size, words);
    gi_drop(data);
    sha256(p, (size_t)size * (words ? 4 : 1), digest);
    free(p);
    return bytes(digest, sizeof digest);
}

GiWord g_os_utf8(GiWord data, GiWord start, GiWord size) {
    unsigned char *p = pack(data, start, size, 0);
    gi_drop(data);
    GiWord result = gi_string((const char *)p, (size_t)size);
    free(p);
    return result;
}

GiWord g_os_scalar(GiWord code) {
    if ((uint64_t)code > 0x10ffff || (code >= 0xd800 && code <= 0xdfff)) gi_fault("Utf8Boundary");
    char utf8[4];
    int n = code < 128 ? 1 : code < 2048 ? 2 : code < 65536 ? 3 : 4;
    for (int i = n - 1; i > 0; --i) {
        utf8[i] = (char)(128 | (code & 63));
        code >>= 6;
    }
    utf8[0] = (char)(code | (n == 1 ? 0 : n == 2 ? 192 : n == 3 ? 224 : 240));
    return gi_string(utf8, (size_t)n);
}

GiWord g_os_same(GiWord a, GiWord b) {
    int same = a == b;
    gi_drop(a);
    gi_drop(b);
    return same;
}

GiWord g_os_bucket(GiWord value, GiWord size) {
    if (size <= 0) gi_fault("Bounds");
    uintptr_t h = (uintptr_t)value >> 4;
    gi_drop(value);
    return (GiWord)((h ^ (h >> 13)) % (uintptr_t)size);
}

static GiWord context;
GiWord g_os_context(GiWord header) {
    gi_drop(context);
    context = header;
    return 0;
}
GiWord g_os_current(void) { return context ? gi_retain(context) : text(""); }

GiWord g_os_args(void) {
    GiWord args = gi_sequence(GI_REFS, gi_argc > 0 ? gi_argc - 1 : 0);
    for (int i = 1; i < gi_argc; ++i) gi_words(args)[i-1] = text(gi_argv[i]);
    return args;
}

GiWord g_os_print(GiWord stream, GiWord data) {
    if (stream != 1 && stream != 2) gi_fault("Bounds");
    GiWord ok = gi_write((int)stream, gi_data(data), (size_t)gi_byte_count(data));
    gi_drop(data);
    if (!ok && stream != 2) gi_fault("WriteError");
    return 0;
}

enum Save { CREATE_NEW_FILE, REPLACE_FILE, PUBLISH_DATA, PUBLISH_PROGRAM, CREATE_PROGRAM };
typedef struct Temp {
    struct Temp *next;
    char *path;
#ifdef _WIN32
    void *image;
#endif
} Temp;
static Temp *temporary;
static GiWord trial_peak, child_status;

static Temp **temp_slot(const char *name) {
    Temp **slot = &temporary;
    while (*slot && strcmp((*slot)->path, name)) slot = &(*slot)->next;
    return slot;
}

#ifdef _WIN32
# include "xhost_windows.h"
#else
# include "xhost_linux.h"
#endif

GiWord g_os_precise(void) { return g_os_now(); }
GiWord g_os_trial_peak(void) { return trial_peak; }
GiWord g_os_child_status(void) { return child_status; }

GiWord g_os_info(GiWord platform) {
    if (platform) return platform_name();
    unsigned registers[4];
    char brand[49];
    for (unsigned i = 0; i < 4; ++i) {
        __asm__ volatile ("cpuid" : "=a"(registers[0]), "=b"(registers[1]),
                          "=c"(registers[2]), "=d"(registers[3])
                          : "a"(0x80000000u + (i ? i + 1 : 0)), "c"(0));
        if (i == 0) {
            if (registers[0] < 0x80000004u) return text("x86-64");
        } else {
            memcpy(brand + (i-1)*16, registers, 16);
        }
    }
    brand[48] = 0;
    return gi_valid_utf8((unsigned char *)brand, strlen(brand)) ? text(brand) : text("x86-64");
}

static GiWord checked_text(const unsigned char *p, size_t n) {
    if (!gi_valid_utf8(p, n)) fail("FileError  stream did not contain valid UTF-8");
    GiWord result = gi_sequence(GI_TEXT, (GiWord)n);
    if (n) memcpy(gi_data(result), p, n);
    return result;
}

static FileHandle input_file(GiWord path) {
    if (gi_byte_count(path) == 1 && *gi_data(path) == '-') return STD_INPUT;
    char *name = cstring(path);
    FileHandle handle = open_input(name);
    free(name);
    if (handle == BAD_FILE) gi_fail(gi_concat(text("FileError  Cannot read "), path));
    return handle;
}

GiWord g_os_read(GiWord path) {
    FileHandle handle = input_file(path);
    gi_drop(path);
    size_t capacity = 16384, len = 0;
    unsigned char *buffer = storage(capacity);
    for (;;) {
        if (len == capacity) {
            if (capacity > INT64_MAX / 2) gi_fault("Overflow");
            capacity *= 2;
            buffer = realloc(buffer, capacity);
            if (!buffer) gi_fault("OutOfMemory");
        }
        GiWord count = read_input(handle, buffer + len, capacity - len);
        if (count < 0) fail("FileError  Cannot read input.");
        if (!count) break;
        len += (size_t)count;
    }
    if (handle != STD_INPUT) close_input(handle);
    GiWord result = checked_text(buffer, len);
    free(buffer);
    return result;
}

/* Binary inputs must be regular files. Reject size changes during a read. */
static unsigned char *binary_file(GiWord path, size_t limit, size_t *size) {
    char *name = cstring(path);
    size_t total, current;
    FileHandle handle = open_binary(name, &total);
    free(name);
    if (handle != BAD_FILE) {
        *size = total < limit ? total : limit;
        unsigned char *p = storage(*size), extra;
        size_t used = 0;
        while (used < *size) {
            GiWord got = read_input(handle, p + used, *size - used);
            if (got <= 0) break;
            used += (size_t)got;
        }
        int ok = used == *size && (used == total ? read_input(handle, &extra, 1) == 0
                                                  : binary_size(handle, &current) && current == total);
        if (!close_input(handle) && ok) {
            gi_drop(path);
            return p;
        }
        free(p);
    }
    gi_fail(gi_concat(text("FileError  Cannot read binary file "), path));
}

GiWord g_os_read_prefix(GiWord path, GiWord limit) {
    if (limit < 0) gi_fault("Bounds");
    size_t n;
    unsigned char *buffer = binary_file(path, (size_t)limit, &n);
    GiWord result = bytes(buffer, n);
    free(buffer);
    return result;
}

/* LSP requests interleave newline-terminated headers with exact byte counts.
   Never consume part of the next packet. */
GiWord g_os_packet(GiWord count) {
    if ((uint64_t)count > 64*1024*1024) gi_fault("Bounds");
    unsigned char *buffer = storage((size_t)count);
    GiWord len = 0;
    while (len < count) {
        GiWord got = gi_read_stdin(buffer + len, (size_t)(count - len));
        if (got < 0) fail("FileError  Cannot read input.");
        if (!got) break;
        len += got;
    }
    GiWord result = checked_text(buffer, (size_t)len);
    free(buffer);
    return result;
}

GiWord g_os_line(void) {
    unsigned char *buffer = storage(8192);
    size_t n = 0;
    while (n < 8192) {
        GiWord got = gi_read_stdin(buffer+n, 1);
        if (got < 0) fail("FileError  Cannot read input.");
        if (!got || buffer[n++] == '\n') break;
    }
    GiWord result = checked_text(buffer, n);
    free(buffer);
    return result;
}

/* Keep opaque IDs so a stale or invented handle never becomes a pointer. */
typedef struct Input {
    struct Input *next;
    GiWord id;
    FileHandle file;
    size_t first, end;
    unsigned char block[8192];
} Input;
static Input *inputs;
static GiWord last_input;

GiWord g_os_open_input(GiWord path) {
    FileHandle file = input_file(path);
    gi_drop(path);
    if (last_input == INT64_MAX) gi_fault("Overflow");
    Input *stream = storage(sizeof *stream);
    stream->file = file;
    stream->first = stream->end = 0;
    stream->id = ++last_input;
    stream->next = inputs;
    inputs = stream;
    return stream->id;
}

static Input **lookup_input(GiWord id) {
    Input **slot = &inputs;
    while (*slot && (*slot)->id != id) slot = &(*slot)->next;
    if (!*slot) fail("DriverRead  Invalid input handle.");
    return slot;
}

GiWord g_os_next_line(GiWord id) {
    Input *in = *lookup_input(id);
    size_t size = 0, capacity = 0;
    unsigned char *line = NULL;
    for (;;) {
        if (in->first == in->end) {
            GiWord got = read_input(in->file, in->block, sizeof in->block);
            if (got < 0) fail("DriverRead  Cannot read driver input.");
            if (!got) break;
            in->first = 0;
            in->end = (size_t)got;
        }
        const unsigned char *start = in->block + in->first;
        const unsigned char *nl = memchr(start, '\n', in->end - in->first);
        size_t count = nl ? (size_t)(nl - start) + 1 : in->end - in->first;
        in->first += count;
        if (!size && nl) return checked_text(start, count);
        if (size + count > capacity) {
            if (size + count > INT64_MAX / 2) gi_fault("Overflow");
            capacity = (size + count) * 2;
            line = realloc(line, capacity);
            if (!line) gi_fault("OutOfMemory");
        }
        memcpy(line + size, start, count);
        size += count;
        if (nl) break;
    }
    GiWord result = checked_text(line, size);
    free(line);
    return result;
}

GiWord g_os_close_input(GiWord id) {
    Input **slot = lookup_input(id);
    Input *in = *slot;
    *slot = in->next;
    int result = in->file == STD_INPUT ? 0 : close_input(in->file);
    free(in);
    return result;
}

GiWord g_os_mkdir(GiWord path) {
    char *name = cstring(path);
    int result = make_dir(name);
    free(name);
    gi_drop(path);
    return result;
}

GiWord g_os_exists(GiWord path) {
    char *name = cstring(path);
    int result = file_exists(name);
    free(name);
    gi_drop(path);
    return result;
}

GiWord g_os_same_file(GiWord a, GiWord b) {
    char *left = cstring(a), *right = cstring(b);
    int result = same_file(left, right);
    free(left);
    free(right);
    gi_drop(a);
    gi_drop(b);
    return result;
}

GiWord g_os_save(GiWord path, GiWord data, GiWord replace) {
    char *name = cstring(path);
    int ok = save_file(name, gi_data(data), (size_t)gi_byte_count(data),
                       replace ? REPLACE_FILE : CREATE_NEW_FILE);
    free(name);
    gi_drop(path);
    gi_drop(data);
    return ok;
}

static GiWord save_bytes(GiWord path, GiWord data, enum Save mode, int words) {
    char *name = cstring(path);
    GiWord n = gi_byte_count(data);
    unsigned char *p = pack(data, 0, n, words);
    gi_drop(data);
    gi_drop(path);
    int ok = save_file(name, p, (size_t)n * (words ? 4 : 1), mode);
    free(p);
    free(name);
    return ok;
}

GiWord g_os_save_bytes(GiWord path, GiWord data) {
    return save_bytes(path, data, CREATE_NEW_FILE, 0);
}

GiWord g_os_publish_binary(GiWord path, GiWord data, GiWord executable, GiWord words) {
    return save_bytes(path, data, executable ? PUBLISH_PROGRAM : PUBLISH_DATA, words);
}

GiWord g_os_copy_build(GiWord source, GiWord destination) {
    size_t n;
    unsigned char *p = binary_file(source, SIZE_MAX, &n);
    char *name = cstring(destination);
    int ok = save_file(name, p, n, CREATE_PROGRAM);
    free(p);
    free(name);
    gi_drop(destination);
    return ok;
}

GiWord g_os_temp(void) {
    char *name = temp_name();
    if (!name) fail("FileError  Cannot create a private temporary directory.");
    Temp *entry = storage(sizeof *entry);
    *entry = (Temp){ .next = temporary, .path = name };
    temporary = entry;
    return text(name);
}

static int dispose_temp(Temp *entry, char *name) {
#ifdef _WIN32
    if (entry->image) {
        int ok = CloseHandle(entry->image);
        entry->image = NULL;
        if (!ok) return 0;
    }
#else
    (void)entry;
#endif
    if (!remove_file(name)) return 0;
    /* temp_name always puts the executable in a fresh directory. */
    size_t i = strlen(name);
    while (i && name[i-1] != '/') --i;
    if (!i) return 0;
    name[i-1] = 0;
    return remove_dir(name);
}

void gi_cleanup_temps(void) {
    while (temporary) {
        Temp *entry = temporary;
        temporary = entry->next;
        dispose_temp(entry, entry->path);
        free(entry->path);
        free(entry);
    }
}

GiWord g_os_remove(GiWord path) {
    char *name = cstring(path);
    Temp **slot = temp_slot(name);
    int ok = *slot && dispose_temp(*slot, name);
    if (ok) {
        Temp *entry = *slot;
        *slot = entry->next;
        free(entry->path);
        free(entry);
    }
    free(name);
    gi_drop(path);
    return ok;
}

static GiWord execute(GiWord path, GiWord params, GiWord input, GiWord out, GiWord err,
                      GiWord timeout, GiWord memory) {
    trial_peak = 0;
    int capture = input != 0;
    size_t n = (size_t)gi_byte_count(params);
    GiWord code = -1;
    if ((!out || capture || n <= 255) && n <= SIZE_MAX / sizeof(char *) - 2) {
        char **args = storage((n + 2) * sizeof *args);
        args[0] = cstring(path);
        for (size_t i = 0; i < n; ++i) args[i+1] = cstring(gi_at(params, (GiWord)i));
        args[n+1] = NULL;
        char *stdin_path = input && gi_byte_count(input) ? cstring(input) : NULL;
        char *stdout_path = out ? cstring(out) : NULL;
        char *stderr_path = err ? cstring(err) : NULL;
        code = run_process(args, stdin_path, stdout_path, stderr_path, capture, timeout, memory);
        free(stdin_path);
        free(stdout_path);
        free(stderr_path);
        for (size_t i = 0; i <= n; ++i) free(args[i]);
        free(args);
    }
    gi_drop(path);
    gi_drop(params);
    gi_drop(input);
    gi_drop(out);
    gi_drop(err);
    return code;
}

GiWord g_os_run(GiWord path, GiWord params) {
    return execute(path, params, 0, 0, 0, -1, -1);
}

GiWord g_os_run_capture(GiWord path, GiWord params, GiWord input, GiWord out, GiWord err) {
    return execute(path, params, input, out, err, -1, -1);
}

GiWord g_os_trial(GiWord path, GiWord params, GiWord out, GiWord err, GiWord timeout, GiWord memory) {
    return execute(path, params, 0, out, err, timeout, memory);
}
