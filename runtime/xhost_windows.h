/* Windows x64, Unicode kernel32 entry points. Keep the import surface
   independent of SDK import libraries and the process locale. */
typedef unsigned long DWORD;
typedef int BOOL;
typedef void *FileHandle;
#define BAD_FILE ((FileHandle)(uintptr_t)-1)
#define STD_INPUT NULL
#define READ_ACCESS 0x80000000u
#define WRITE_ACCESS 0x40000000u
enum { SHARE_ALL = 7, NEW = 1, TRUNCATE = 2, EXISTING = 3, NORMAL = 128,
       READ_ONLY = 1, DIRECTORY = 16, REPARSE_POINT = 1024, PATH_CAP = 32768 };

typedef struct {
    DWORD length;
    void *descriptor;
    BOOL inherit;
} Security;
typedef struct {
    DWORD attrs, timestamps[6], volume, size_high, size_low, links, id_high, id_low;
} FileInfo;
typedef struct {
    DWORD size, faults;
    size_t peak, rest[7];
} Counters;
typedef struct {
    DWORD size;
    void *reserved, *desktop, *title;
    DWORD dimensions[7], flags;
    uint16_t show, reserved_size;
    void *extra, *input, *output, *error;
} Startup;
typedef struct { void *process, *thread; DWORD process_id, thread_id; } Process;
_Static_assert(sizeof(Security) == 24 && sizeof(FileInfo) == 52 &&
               sizeof(Counters) == 72 && sizeof(Startup) == 104 &&
               sizeof(Process) == 24 && sizeof(wchar_t) == 2, "Win64 ABI");

extern BOOL QueryPerformanceFrequency(GiWord *);
extern BOOL QueryPerformanceCounter(GiWord *);
extern BOOL SetConsoleCtrlHandler(BOOL (*)(DWORD), BOOL);
extern DWORD GetLastError(void);
extern DWORD GetCurrentProcessId(void);
extern void *GetCurrentProcess(void);
extern BOOL K32GetProcessMemoryInfo(void *, Counters *, DWORD);
extern DWORD GetModuleFileNameW(void *, wchar_t *, DWORD);
extern DWORD GetFullPathNameW(const wchar_t *, DWORD, wchar_t *, wchar_t **);
extern DWORD GetTempPathW(DWORD, wchar_t *);
extern DWORD GetFileAttributesW(const wchar_t *);
extern BOOL GetFileInformationByHandle(FileHandle, FileInfo *);
extern BOOL GetFileSizeEx(FileHandle, GiWord *);
extern DWORD GetFileType(FileHandle);
extern FileHandle CreateFileW(const wchar_t *, DWORD, DWORD, Security *, DWORD, DWORD, FileHandle);
extern BOOL CreateDirectoryW(const wchar_t *, Security *);
extern BOOL RemoveDirectoryW(const wchar_t *);
extern BOOL DeleteFileW(const wchar_t *);
extern BOOL MoveFileExW(const wchar_t *, const wchar_t *, DWORD);
extern BOOL CloseHandle(FileHandle);
extern BOOL WriteFile(FileHandle, const void *, DWORD, DWORD *, void *);
extern BOOL ReadFile(FileHandle, void *, DWORD, DWORD *, void *);
extern BOOL FlushFileBuffers(FileHandle);
extern int MultiByteToWideChar(unsigned, DWORD, const char *, int, wchar_t *, int);
extern int WideCharToMultiByte(unsigned, DWORD, const wchar_t *, int, char *, int, const char *, BOOL *);
extern BOOL CreateProcessW(const wchar_t *, wchar_t *, Security *, Security *, BOOL, DWORD,
                           void *, const wchar_t *, Startup *, Process *);
extern FileHandle GetStdHandle(DWORD);
extern BOOL DuplicateHandle(void *, FileHandle, void *, FileHandle *, DWORD, BOOL, DWORD);
extern BOOL GetExitCodeProcess(void *, DWORD *);
extern DWORD WaitForSingleObject(void *, DWORD);
extern BOOL TerminateProcess(void *, unsigned);
extern void Sleep(DWORD);

static int cancelled;
static BOOL interrupt(DWORD event) {
    if (event > 1) return 0;
    __atomic_store_n(&cancelled, 1, __ATOMIC_RELAXED);
    return 1;
}
void gi_watch_interrupts(void) { SetConsoleCtrlHandler(interrupt, 1); }
GiWord g_os_cancelled(void) { return __atomic_load_n(&cancelled, __ATOMIC_RELAXED); }
GiWord g_os_target(void) { return text("windows-x64"); }
static GiWord platform_name(void) { return text("Windows x64"); }

GiWord g_os_now(void) {
    static GiWord frequency;
    GiWord ticks;
    if ((!frequency && !QueryPerformanceFrequency(&frequency)) || frequency <= 0 ||
        !QueryPerformanceCounter(&ticks)) fail("ClockError  Cannot read monotonic time.");
    return ticks / frequency * 1000000000 +
           (GiWord)((uint64_t)(ticks % frequency) * 1000000000 / (uint64_t)frequency);
}

static GiWord process_peak(void *process) {
    Counters counters;
    counters.size = sizeof counters;
    return K32GetProcessMemoryInfo(process, &counters, sizeof counters) ? (GiWord)counters.peak : -1;
}

GiWord g_os_peak(void) {
    GiWord peak = process_peak(GetCurrentProcess());
    return peak < 0 ? INT64_MAX : peak;
}

static wchar_t *wide(const char *s) {
    int n = MultiByteToWideChar(65001, 8, s, -1, NULL, 0);
    if (!n) fail("FileError  Invalid UTF-8.");
    wchar_t *w = storage((size_t)n * sizeof *w);
    if (!MultiByteToWideChar(65001, 8, s, -1, w, n)) fail("FileError  Invalid UTF-8.");
    return w;
}

static char *utf8(const wchar_t *w) {
    int n = WideCharToMultiByte(65001, 128, w, -1, NULL, 0, NULL, NULL);
    if (!n) fail("FileError  Invalid UTF-16.");
    char *s = storage((size_t)n);
    if (!WideCharToMultiByte(65001, 128, w, -1, s, n, NULL, NULL))
        fail("FileError  Invalid UTF-16.");
    return s;
}

static wchar_t *module_path(void) {
    wchar_t *w = storage(PATH_CAP * sizeof *w);
    DWORD n = GetModuleFileNameW(NULL, w, PATH_CAP);
    if (!n || n >= PATH_CAP) fail("FileError  Cannot identify the running compiler.");
    return w;
}

GiWord g_os_worker_image(void) {
    wchar_t *path = module_path();
    char *name = utf8(path);
    GiWord result = text(name);
    free(name);
    free(path);
    return result;
}

/* Win32's extended path prefix requires an absolute path with backslashes. */
static wchar_t *wide_path(const char *path) {
    wchar_t *name = wide(path);
    if (strlen(path) < 225 || (name[0] == '\\' && name[1] == '\\' && name[2] == '?')) return name;
    wchar_t *absolute = storage((PATH_CAP + 8) * sizeof *absolute);
    DWORD n = GetFullPathNameW(name, PATH_CAP, absolute + 8, NULL);
    if (!n || n >= PATH_CAP - 8) {
        free(absolute);
        return name;
    }
    free(name);
    if (absolute[8] == '\\' && absolute[9] == '\\') {
        memmove(absolute + 8, absolute + 10, (n-1) * sizeof *absolute);
        memcpy(absolute, L"\\\\?\\UNC\\", 8 * sizeof *absolute);
    } else {
        memmove(absolute + 4, absolute + 8, (n+1) * sizeof *absolute);
        memcpy(absolute, L"\\\\?\\", 4 * sizeof *absolute);
    }
    return absolute;
}

static int file_exists(const char *path) {
    wchar_t *name = wide_path(path);
    int ok = GetFileAttributesW(name) != (DWORD)-1;
    free(name);
    return ok;
}

static int identity(const wchar_t *name, FileInfo *info) {
    FileHandle handle = CreateFileW(name, 0, SHARE_ALL, NULL, EXISTING, 0x02000000, NULL);
    if (handle == BAD_FILE) return 0;
    int ok = GetFileInformationByHandle(handle, info);
    CloseHandle(handle);
    return ok;
}

static int same_file(const char *a, const char *b) {
    FileInfo left, right;
    wchar_t *name = wide_path(a);
    int found = identity(name, &left);
    free(name);
    if (!found) return 0;
    name = *b ? wide_path(b) : module_path();
    found = identity(name, &right);
    free(name);
    if (!*b && !found) fail("FileError  Cannot identify the running compiler.");
    return found && left.volume == right.volume && left.id_high == right.id_high && left.id_low == right.id_low;
}

GiWord g_os_executable_bytes(void) {
    wchar_t *name = module_path();
    FileInfo info;
    int ok = identity(name, &info);
    free(name);
    if (!ok) return -1;
    return (GiWord)((uint64_t)info.size_high << 32 | info.size_low);
}

static int make_dir(const char *path) {
    wchar_t *name = wide_path(path);
    int ok = CreateDirectoryW(name, NULL);
    free(name);
    return ok;
}

/* The loader can retain an executable handle briefly after process exit.
   Retry only cleanup of private run files, never a user's save operation. */
static int remove_temporary(const char *path, int directory) {
    wchar_t *name = wide_path(path);
    int ok;
    for (unsigned delay = 1; ; delay *= 2) {
        ok = directory ? RemoveDirectoryW(name) : DeleteFileW(name);
        if (ok) break;
        DWORD error = GetLastError();
        if (error == 2 || error == 3) { ok = 1; break; }
        if (delay > 128 || (error != 5 && error != 32 && error != 33 && error != 145)) break;
        Sleep(delay);
    }
    free(name);
    return ok;
}

static int remove_dir(const char *path) { return remove_temporary(path, 1); }
static int remove_file(const char *path) { return remove_temporary(path, 0); }

/* CREATE_NEW and CreateDirectoryW, not the candidate name, reserve the
   entry. Never reopen a pre-existing temporary file. */
static const char temp_prefix[] = ".hellfire.";
enum { PREFIX_LEN = sizeof temp_prefix - 1, SUFFIX_LEN = PREFIX_LEN + 16 };

static void suffix(char *out) {
    static uint64_t serial;
    static const char digits[] = "0123456789abcdef";
    uint64_t x = ((uint64_t)GetCurrentProcessId() << 32) ^ ++serial;
    memcpy(out, temp_prefix, PREFIX_LEN);
    for (unsigned i = 0; i < 16; ++i) out[PREFIX_LEN+i] = digits[(x >> (i*4)) & 15];
    out[SUFFIX_LEN] = 0;
}

static char *temp_name(void) {
    wchar_t *dir = storage(PATH_CAP * sizeof *dir);
    DWORD n = GetTempPathW(PATH_CAP, dir);
    if (!n || n >= PATH_CAP) {
        free(dir);
        return NULL;
    }
    char *base = utf8(dir);
    free(dir);
    size_t len = strlen(base);
    char *path = storage(len + SUFFIX_LEN + sizeof "/program.exe");
    memcpy(path, base, len);
    free(base);
    for (unsigned i = 0; i < 32; ++i) {
        suffix(path + len);
        if (make_dir(path)) {
            memcpy(path + len + SUFFIX_LEN, "/program.exe", sizeof "/program.exe");
            return path;
        }
    }
    free(path);
    return NULL;
}

static FileHandle open_input(const char *path) {
    wchar_t *name = wide_path(path);
    FileHandle h = CreateFileW(name, READ_ACCESS, SHARE_ALL, NULL, EXISTING, NORMAL, NULL);
    free(name);
    return h;
}

static int binary_size(FileHandle h, size_t *n) {
    GiWord size;
    if (GetFileType(h) != 1 || !GetFileSizeEx(h, &size) || size < 0) return 0;
    *n = (size_t)size;
    return 1;
}

static FileHandle open_binary(const char *path, size_t *n) {
    FileHandle h = open_input(path);
    if (h == BAD_FILE) return BAD_FILE;
    if (!binary_size(h, n)) {
        CloseHandle(h);
        return BAD_FILE;
    }
    return h;
}

static int close_input(FileHandle file) { return !CloseHandle(file); }

static GiWord read_input(FileHandle file, void *p, size_t count) {
    if (file == STD_INPUT) return gi_read_stdin(p, count);
    DWORD got;
    if (ReadFile(file, p, count > INT32_MAX ? INT32_MAX : (DWORD)count, &got, NULL)) return got;
    DWORD error = GetLastError();
    return error == 38 || error == 109 ? 0 : -1;
}

static FileHandle stage_file(const char *path, wchar_t **staged_name) {
    size_t n = strlen(path);
    while (n && path[n-1] != '/' && path[n-1] != '\\' && path[n-1] != ':') --n;
    char *candidate = storage(n + SUFFIX_LEN + 1);
    memcpy(candidate, path, n);
    for (unsigned i = 0; i < 32; ++i) {
        suffix(candidate + n);
        wchar_t *name = wide_path(candidate);
        FileHandle h = CreateFileW(name, WRITE_ACCESS, 0, NULL, NEW, NORMAL, NULL);
        if (h != BAD_FILE) {
            free(candidate);
            *staged_name = name;
            return h;
        }
        DWORD error = GetLastError();
        free(name);
        if (error != 80 && error != 183) break;
    }
    free(candidate);
    return BAD_FILE;
}

static int save_file(const char *path, const unsigned char *p, size_t n, enum Save mode) {
    wchar_t *name = wide_path(path), *temp = NULL;
    int ok = 0;
    DWORD attributes = GetFileAttributesW(name);
    int exclusive = mode == CREATE_NEW_FILE || mode == CREATE_PROGRAM;
    if (attributes == (DWORD)-1) {
        if (mode == REPLACE_FILE || GetLastError() != 2) goto done;
    } else if (exclusive || (attributes & (READ_ONLY | DIRECTORY | REPARSE_POINT))) {
        goto done;
    }
    FileHandle file = stage_file(path, &temp);
    if (file != BAD_FILE) {
        while (n) {
            DWORD wrote;
            if (!WriteFile(file, p, n > INT32_MAX ? INT32_MAX : (DWORD)n, &wrote, NULL) || !wrote) break;
            p += wrote;
            n -= wrote;
        }
        int complete = !n && FlushFileBuffers(file);
        /* No copy fallback across volumes. MOVEFILE_WRITE_THROUGH plus
           MOVEFILE_REPLACE_EXISTING only for an intentional replacement. */
        if (CloseHandle(file) && complete) ok = MoveFileExW(temp, name, 8 | !exclusive);
        if (!ok) DeleteFileW(temp);
        free(temp);
    }
done:
    free(name);
    return ok;
}

/* The Windows child parses its command line with CommandLineToArgvW.
   Backslashes double before the closing quote. A literal quote also
   requires one additional escape after any preceding backslashes. */
static wchar_t *command_line(char **args) {
    size_t capacity = 1;
    for (size_t i = 0; args[i]; ++i) {
        size_t n = strlen(args[i]);
        if (n >= PATH_CAP*4 || capacity > PATH_CAP*8) return NULL;
        capacity += 3 + n*2;
    }
    char *buffer = storage(capacity), *p = buffer;
    for (size_t i = 0; args[i]; ++i) {
        if (i) *p++ = ' ';
        *p++ = '"';
        const char *s = args[i];
        while (*s) {
            size_t count = 0;
            while (*s == '\\') { ++count; ++s; }
            if (!*s || *s == '"') count *= 2;
            if (*s == '"') ++count;
            while (count--) *p++ = '\\';
            if (*s) *p++ = *s++;
        }
        *p++ = '"';
    }
    *p = 0;
    wchar_t *result = wide(buffer);
    free(buffer);
    size_t n = 0;
    while (result[n]) ++n;
    if (n < PATH_CAP) return result;
    free(result);
    return NULL;
}

static FileHandle redirect(int stream, const char *path, int exclusive) {
    if (!path) {
        FileHandle parent = GetStdHandle((DWORD)(-10-stream)), copy;
        void *self = GetCurrentProcess();
        if (parent && parent != BAD_FILE && DuplicateHandle(self, parent, self, &copy, 0, 1, 2)) return copy;
        path = "NUL";
    }
    wchar_t *name = wide_path(path);
    int null_device = !strcmp(path, "NUL");
    Security access = { sizeof access, NULL, 1 };
    DWORD create = !stream || null_device ? EXISTING : exclusive ? NEW : TRUNCATE;
    FileHandle h = CreateFileW(name, stream ? WRITE_ACCESS : READ_ACCESS, SHARE_ALL,
                               &access, create, NORMAL, NULL);
    free(name);
    return h;
}

/* Windows on ARM can retain an x64 mapping long after the child exits.
   Request deletion before launch, holding one non-inherited handle across
   repeat runs. Only a registered private file can receive this handle. */
static void hold_image(const char *path, const wchar_t *name) {
    Temp *entry = *temp_slot(path);
    if (!entry || entry->image) return;
    enum { DELETE_ACCESS = 0x10000, OPEN_REPARSE_POINT = 0x200000,
           DELETE_ON_CLOSE = 0x4000000 };
    FileHandle h = CreateFileW(name, DELETE_ACCESS, SHARE_ALL, NULL,
                               EXISTING, OPEN_REPARSE_POINT | DELETE_ON_CLOSE, NULL);
    if (h != BAD_FILE) entry->image = h;
}

static GiWord run_process(char **args, const char *input, const char *out, const char *err,
                          int capture, GiWord timeout, GiWord memory) {
    wchar_t *line = command_line(args);
    if (!line) return -1;
    wchar_t *application = wide_path(args[0]);
    hold_image(args[0], application);
    Startup startup = {0};
    startup.size = sizeof startup;
    startup.flags = 0x100; /* STARTF_USESTDHANDLES */
    startup.input = redirect(0, out && !capture ? "NUL" : input, 0);
    startup.output = redirect(1, out, capture);
    startup.error = redirect(2, err, capture);
    Process child;
    int launched = startup.input != BAD_FILE && startup.output != BAD_FILE && startup.error != BAD_FILE &&
        CreateProcessW(application, line, NULL, NULL, 1, 0, NULL, NULL, &startup, &child);
    if (startup.input != BAD_FILE) CloseHandle(startup.input);
    if (startup.output != BAD_FILE) CloseHandle(startup.output);
    if (startup.error != BAD_FILE) CloseHandle(startup.error);
    free(application);
    free(line);
    if (!launched) return -1;
    CloseHandle(child.thread);
    GiWord start = timeout >= 0 ? g_os_now() : 0, result = -1;
    for (;;) {
        DWORD wait = WaitForSingleObject(child.process, out && !capture ? 1 : (DWORD)-1);
        GiWord peak = process_peak(child.process);
        if (peak > trial_peak) trial_peak = peak;
        if (wait == 0) {
            DWORD code;
            if (GetExitCodeProcess(child.process, &code)) result = code;
            if (memory >= 0 && trial_peak >= memory) result = -3;
            break;
        }
        if (wait != 258) break;
        if (g_os_cancelled() || (timeout >= 0 && g_os_now() - start >= timeout)) result = -2;
        else if (memory >= 0 && trial_peak >= memory) result = -3;
        else continue;
        TerminateProcess(child.process, 1);
        WaitForSingleObject(child.process, (DWORD)-1);
        break;
    }
    CloseHandle(child.process);
    return result;
}

/* Windows workers enter a fresh copy of the program. A request to fork
   or access POSIX shared memory here is a dispatch error. */
static _Noreturn void no_fork(void) {
    fail("UnsupportedHost  This command requires process snapshots, unavailable on Windows.");
}

GiWord g_os_child(void) { no_fork(); }
_Noreturn GiWord g_os_done(GiWord status) { exit((int)status); }
GiWord g_os_measure_open(void) { no_fork(); }
GiWord g_os_measure_quiet(void) { no_fork(); }
GiWord g_os_measure_post(GiWord slot, GiWord payload) { (void)slot; (void)payload; no_fork(); }
GiWord g_os_measure_result(GiWord slot) { (void)slot; no_fork(); }
GiWord g_os_measure_close(void) { no_fork(); }
