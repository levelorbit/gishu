/* Regenerate the shared x64 runtime with a freestanding C compiler.
   The Hellfire linker selects the reachable sections for each application. */
#include "x64.h"

#define GI_NATIVE_X64 1
#define GI_LIBRARY 1
#define GI_CLI 1
#define GI_PACKED_RECORDS 1
#define GI_CASEMAP 1
#define GI_NORMALIZE 1

#ifdef _WIN32
/* All calls use the native x64 ABI. No import libraries or SDK headers. */
typedef unsigned long DWORD;
typedef int BOOL;
typedef void *PVOID, *HMODULE, *FARPROC, *INIT_ONCE, **PINIT_ONCE;
#define CALLBACK
#define TRUE 1
#define INIT_ONCE_STATIC_INIT NULL
#define LOAD_LIBRARY_SEARCH_SYSTEM32 0x800
#define CP_UTF8 65001
#define WC_ERR_INVALID_CHARS 0x80
#define MB_ERR_INVALID_CHARS 8
#define LCMAP_UPPERCASE 0x200
#define LCMAP_LOWERCASE 0x100
#define LOCALE_NAME_INVARIANT L""
HMODULE LoadLibraryExW(const wchar_t *, void *, DWORD);
FARPROC GetProcAddress(HMODULE, const char *);
BOOL InitOnceExecuteOnce(PINIT_ONCE, BOOL (*)(PINIT_ONCE, PVOID, PVOID *), PVOID, PVOID *);
int MultiByteToWideChar(unsigned, DWORD, const char *, int, wchar_t *, int);
int WideCharToMultiByte(unsigned, DWORD, const wchar_t *, int, char *, int, const char *, BOOL *);
int LCMapStringEx(const wchar_t *, DWORD, const wchar_t *, int, wchar_t *, int, void *, void *, intptr_t);
wchar_t *GetCommandLineW(void);
wchar_t **CommandLineToArgvW(const wchar_t *, int *);
void *LocalFree(void *);
void *GetStdHandle(DWORD);
DWORD GetLastError(void);
BOOL GetConsoleMode(void *, DWORD *);
BOOL WriteConsoleW(void *, const wchar_t *, DWORD, DWORD *, void *);
BOOL ReadConsoleW(void *, wchar_t *, DWORD, DWORD *, void *);
BOOL WriteFile(void *, const void *, DWORD, DWORD *, void *);
BOOL ReadFile(void *, void *, DWORD, DWORD *, void *);
void GetCurrentThreadStackLimits(uintptr_t *, uintptr_t *);
#else
intptr_t read(int, void *, size_t);
intptr_t write(int, const void *, size_t);
#ifdef __linux__
int *__errno_location(void);
int getrlimit(int, uint64_t *);
#define GI_LINUX_ICU 1
static void gi_linux_icu(void);
#else
/* This path lets the reference harness run on an x64 Darwin host. */
int *__error(void);
#endif
#endif

const GiAllocator *gi_allocator;
GiWord (*gi_error_handler)(GiWord);
int gi_argc;
char **gi_argv;

static int gi_write_line(const void *, size_t);

/* The compiler may pool and count allocations. Startup, external hosts,
   and plain applications otherwise use the operating system allocator. */
#define gi_malloc(n) (gi_allocator ? gi_allocator->alloc(n) : malloc(n))
#define gi_calloc(c,n) (gi_allocator ? gi_allocator->zero(c,n) : calloc(c,n))
#define gi_realloc(p,n) (gi_allocator ? gi_allocator->resize(p,n) : realloc(p,n))
#define gi_free(p) (gi_allocator ? gi_allocator->release(p) : free(p))
#include "portable.c"

/* Reuse equal short fields without keeping the rest of the input alive.
   Search up to eight recent rows. Once the list grows, check only the
   nearest two when the most recent field has a single owner. */
static GiWord gi_text_row(GiWord rows, const unsigned char *p, GiWord width) {
    GiWord n = gi_byte_count(rows);
    if (width > 0 && width <= 32 && n && gi_header(rows)->kind == GI_REFS) {
        const GiWord *recent = gi_words(rows) + n;
        GiWord count = n <= 8 ? n : (gi_header(recent[-1])->refs == 1 ? 2 : 8);
        while (count--) {
            GiWord v = *--recent;
            if (gi_byte_count(v) != width || gi_data(v)[0] != p[0] ||
                gi_data(v)[width - 1] != p[width - 1]) continue;
            if (width <= 2 || !memcmp(gi_data(v) + 1, p + 1, (size_t)width - 2))
                return gi_retain(v);
        }
    }
    GiWord value = gi_sequence(GI_TEXT, width);
    gi_copy_piece(gi_data(value), p, (size_t)width);
    return value;
}

GiWord gi_append_slice(GiWord rows, GiWord text, GiWord start, GiWord end) {
    gi_check_slice(text, start, end);
    GiWord width = end - start;
    GiWord value = width == gi_byte_count(text) ? gi_retain(text) :
        gi_text_row(rows, gi_data(text) + start, width);
    return gi_append(rows, value, 1);
}

/* Borrow both Text operands and allocate a single result. */
GiWord gi_concat_int(GiWord prefix, GiWord number, GiWord suffix) {
    char digits[24];
    size_t count = gi_decimal(digits + sizeof digits, number);
    GiWord a = gi_byte_count(prefix), b = gi_byte_count(suffix);
    GiWord result = gi_sequence(GI_TEXT, gi_add(gi_add(a, (GiWord)count), b));
    unsigned char *p = gi_data(result);
    gi_copy_piece(p, gi_data(prefix), (size_t)a);
    gi_copy_piece(p + a, (const unsigned char *)digits + sizeof digits - count, count);
    gi_copy_piece(p + a + count, gi_data(suffix), (size_t)b);
    return result;
}

#ifdef GI_LINUX_ICU
/* Linux distributions ship libicuuc.so.NN and symbols suffixed with _NN.
   Load only on the first non-ASCII conversion. ASCII needs no ICU. */
void *dlopen(const char *, int);
void *dlsym(void *, const char *);
int pthread_once(int *, void (*)(void));

static void *gi_icu_symbol(void *library, const char *name, const char *suffix) {
    char symbol[64];
    size_t n = strlen(name);
    if (n + 4 > sizeof symbol) gi_fault("UnicodeError");
    memcpy(symbol, name, n);
    memcpy(symbol + n, suffix, 4);
    void *result = dlsym(library, symbol);
    if (!result) gi_fault("UnicodeError");
    return result;
}

static void gi_resolve_icu(void) {
    char path[] = "libicuuc.so.00", suffix[] = "_00";
    void *library = NULL;
    for (int version = 99; version >= 60 && !library; --version) {
        suffix[1] = path[12] = (char)('0' + version / 10);
        suffix[2] = path[13] = (char)('0' + version % 10);
        library = dlopen(path, 2 /* RTLD_NOW */);
    }
    if (!library) gi_fault("UnicodeError: Install the system ICU runtime (libicuuc).");
    if (dlsym(library, "ucasemap_open")) suffix[0] = 0;
#define GI_ICU(dest, name) do { \
    void *address = gi_icu_symbol(library, name, suffix); \
    memcpy(&(dest), &address, sizeof address); \
} while (0)
    GI_ICU(gi_map_open, "ucasemap_open");
    GI_ICU(gi_map_close, "ucasemap_close");
    GI_ICU(gi_map_lower, "ucasemap_utf8ToLower");
    GI_ICU(gi_map_upper, "ucasemap_utf8ToUpper");
    GI_ICU(gi_map_fold, "ucasemap_utf8FoldCase");
    GI_ICU(gi_forms[0], "unorm2_getNFCInstance");
    GI_ICU(gi_forms[1], "unorm2_getNFDInstance");
    GI_ICU(gi_forms[2], "unorm2_getNFKCInstance");
    GI_ICU(gi_forms[3], "unorm2_getNFKDInstance");
    GI_ICU(gi_transform, "unorm2_normalize");
    GI_ICU(gi_from_utf8, "u_strFromUTF8");
    GI_ICU(gi_to_utf8, "u_strToUTF8");
#undef GI_ICU
    gi_prepare_case();
}

static void gi_linux_icu(void) {
    static int once;
    if (pthread_once(&once, gi_resolve_icu)) gi_fault("UnicodeError");
}
#endif

#ifndef _WIN32
static int gi_interrupted(void) {
#ifdef __linux__
    return *__errno_location() == 4;
#else
    return *__error() == 4;
#endif
}
#endif

/* A terminal expects UTF-16 on Windows. Pipes and files always carry
   exact UTF-8 bytes, including embedded NULs and LF line endings. */
GiWord gi_write(int fd, const void *buffer, size_t count) {
    const char *p = buffer;
#ifdef _WIN32
    void *handle = GetStdHandle((DWORD)(-10 - fd));
    DWORD mode;
    int console = GetConsoleMode(handle, &mode);
#endif
    while (count) {
#ifdef _WIN32
        DWORD written;
        if (console) {
            wchar_t wide[1024];
            size_t n = count < 1024 ? count : 1024;
            while (n < count && n && gi_continuation((unsigned char)p[n])) --n;
            int units = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, p, (int)n, wide, 1024);
            if (!units) return 0;
            for (DWORD i = 0; i < (DWORD)units; i += written) {
                if (!WriteConsoleW(handle, wide + i, (DWORD)units - i, &written, NULL) || !written)
                    return 0;
            }
            written = (DWORD)n;
        } else {
            DWORD n = count > INT32_MAX ? INT32_MAX : (DWORD)count;
            if (!WriteFile(handle, p, n, &written, NULL) || !written) return 0;
        }
#else
        intptr_t written = write(fd, p, count);
        if (written < 0 && gi_interrupted()) continue;
        if (written <= 0) return 0;
#endif
        p += written;
        count -= (size_t)written;
    }
    return 1;
}

_Noreturn void gi_fault_line(const char *line, size_t count) {
    gi_write(2, line, count);
    exit(1);
}

_Noreturn void gi_fail(GiWord message) {
    if (gi_error_handler) {
        GiWord (*handler)(GiWord) = gi_error_handler;
        gi_error_handler = NULL;
        exit((int)handler(message));
    }
    gi_write(2, gi_data(message), (size_t)gi_byte_count(message));
    gi_fault_line("\n", 1);
}

_Noreturn void gi_arity(void) { gi_fault("Arity: wrong number of arguments"); }
_Noreturn void gi_bounds(void) { gi_fault("Bounds"); }
_Noreturn void gi_stack(void) { gi_fault("StackLimit"); }

/* Called at guarded Hellfire entries. Leave room to report the error. */
static uintptr_t gi_floor;
static unsigned gi_depth;
GiWord gi_enter(void) {
    char marker;
    if (!gi_floor) {
#ifdef _WIN32
        uintptr_t high;
        GetCurrentThreadStackLimits(&gi_floor, &high);
        gi_floor += 65536;
#else
        uintptr_t span = 6 * 1024 * 1024;
#ifdef __linux__
        uint64_t limits[2];
        if (!getrlimit(3 /* RLIMIT_STACK */, limits) && limits[0] < span + 65536)
            span = limits[0] > 65536 ? limits[0] - 65536 : 0;
#endif
        gi_floor = (uintptr_t)&marker - span;
#endif
    }
    return ++gi_depth <= 32768 && (uintptr_t)&marker > gi_floor;
}

void gi_leave(void) { --gi_depth; }

intptr_t gi_read_stdin(void *p, size_t count) {
    if (!count) return 0;
#ifdef _WIN32
    void *handle = GetStdHandle((DWORD)-10);
    DWORD n, mode;
    if (GetConsoleMode(handle, &mode)) {
        /* A caller may ask for a byte at a time (e.g. a protocol header).
           A surrogate pair or a UTF-8 scalar may cross either boundary. */
        static char pending[1539];
        static size_t first, end;
        if (first == end) {
            wchar_t wide[513];
            if (!ReadConsoleW(handle, wide, 512, &n, NULL)) return -1;
            if (!n || wide[0] == 26) return 0;
            if (wide[n - 1] >= 0xd800 && wide[n - 1] <= 0xdbff) {
                DWORD extra;
                if (!ReadConsoleW(handle, wide + n, 1, &extra, NULL) || !extra) return -1;
                ++n;
            }
            first = 0;
            end = (size_t)WideCharToMultiByte(CP_UTF8, WC_ERR_INVALID_CHARS, wide, (int)n,
                                              pending, sizeof pending, NULL, NULL);
            if (!end) return -1;
        }
        if (count > end - first) count = end - first;
        memcpy(p, pending + first, count);
        first += count;
        return (intptr_t)count;
    }
    if (count > INT32_MAX) count = INT32_MAX;
    if (ReadFile(handle, p, (DWORD)count, &n, NULL)) return n;
    DWORD error = GetLastError();
    return error == 109 /* broken pipe */ || error == 38 /* EOF */ ? 0 : -1;
#else
    intptr_t n;
    do { n = read(0, p, count); } while (n < 0 && gi_interrupted());
    return n;
#endif
}

GiWord gi_arg_text(const char *arg) {
    if (strcmp(arg, "-")) return gi_string(arg, strlen(arg));
    GiWord value = gi_sequence(GI_TEXT, 0), size = 0;
    for (;;) {
        /* Don't double a full buffer just to discover that input ended. */
        if (size == gi_header(value)->capacity) {
            unsigned char first;
            intptr_t n = gi_read_stdin(&first, 1);
            if (n < 0) gi_fault("ReadError");
            if (!n) break;
            value = gi_reserve(value, size ? gi_add(size, 1) : 16384);
            gi_data(value)[size++] = first;
            gi_header(value)->length = size;
        }
        size_t room = (size_t)(gi_header(value)->capacity - size);
        intptr_t n = gi_read_stdin(gi_data(value) + size, room);
        if (n < 0) gi_fault("ReadError");
        if (!n) break;
        size += n;
        gi_header(value)->length = size;
    }
    gi_validate_utf8(gi_data(value), (size_t)size);
    return value;
}

static int gi_write_line(const void *p, size_t n) {
    if (!gi_write(1, p, n) || !gi_write(1, "\n", 1)) gi_fault("WriteError");
    return 0;
}

extern int main(int, char **);

#ifdef _WIN32
_Noreturn void gi_start(void) {
    GiArgs args = gi_cli(0, NULL);
    gi_argc = args.count;
    gi_argv = args.values;
    int status = main(gi_argc, gi_argv);
    gi_allocator = NULL;
    gi_cli_done(args);
    exit(status);
}
#elif defined(__linux__)
__attribute__((used)) static int gi_entry(int argc, char **argv) {
    gi_argc = argc;
    gi_argv = argv;
    return main(argc, argv);
}

/* ELF starts on a 16-byte aligned stack holding argc and argv. Preserve
   the loader's finalizer and let libc initialize the process environment. */
__attribute__((naked, noreturn)) void gi_start(void) {
    __asm__("xor %ebp, %ebp\n"
            "mov %rdx, %r9\n"
            "pop %rsi\n"
            "mov %rsp, %rdx\n"
            "and $-16, %rsp\n"
            "push %rax\n"
            "push %rsp\n"
            "xor %r8d, %r8d\n"
            "xor %ecx, %ecx\n"
            "lea gi_entry(%rip), %rdi\n"
            "call __libc_start_main@PLT\n"
            "ud2");
}
#endif
