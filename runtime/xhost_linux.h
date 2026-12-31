/* Linux x86-64 kernel and glibc ABI. All paths are UTF-8 byte strings. */
typedef int FileHandle;
enum { STD_INPUT = -2, BAD_FILE = -1 };
enum { ENOENT_ = 2, EINTR_ = 4, O_WRITE = 1, O_CREATE = 64, O_TRUNCATE = 512,
       O_NOFOLLOW_ = 131072, O_CLOEXEC_ = 524288 };
typedef struct {
    uint64_t dev, ino, links;
    uint32_t mode, uid, gid, pad;
    uint64_t rdev;
    int64_t size, rest[11];
} FileStat;
typedef struct { int64_t cpu[4], maxrss, rest[13]; } Usage;
typedef struct { int64_t sec, nsec; } TimeSpec;
typedef struct { char system[65], node[65], release[65], rest[3][65]; } UtsName;
typedef void (*SignalHandler)(int);
_Static_assert(sizeof(FileStat) == 144 && sizeof(Usage) == 144, "Linux x86-64 ABI");

extern int *__errno_location(void);
extern long syscall(long, ...);
extern int open(const char *, int, ...);
extern long read(int, void *, size_t);
extern long write(int, const void *, size_t);
extern int close(int);
extern int mkdir(const char *, unsigned);
extern int rmdir(const char *);
extern int unlink(const char *);
extern int rename(const char *, const char *);
extern int link(const char *, const char *);
/* The old glibc realpath symbol rejects a null destination. This GNU
   interface has only one ABI and always allocates the resolved path. */
extern char *canonicalize_file_name(const char *);
extern int mkstemp(char *);
extern char *mkdtemp(char *);
extern char *getenv(const char *);
extern int fchmod(int, unsigned);
extern int fsync(int);
extern int uname(UtsName *);
extern int clock_gettime(int, TimeSpec *);
extern int getrusage(int, Usage *);
extern SignalHandler signal(int, SignalHandler);
extern int fork(void);
extern int pipe2(int *, int);
extern int dup2(int, int);
extern int execv(const char *, char *const *);
extern int wait4(int, int *, int, Usage *);
extern int kill(int, int);
extern int usleep(unsigned);
extern _Noreturn void _exit(int);
extern void *mmap(void *, size_t, int, int, int, long);
extern int munmap(void *, size_t);

static volatile int cancelled;
static void interrupt(int sig) { (void)sig; cancelled = 1; }
void gi_watch_interrupts(void) { signal(2, interrupt); }
GiWord g_os_cancelled(void) { return cancelled; }
GiWord g_os_target(void) { return text("linux-x64"); }
GiWord g_os_worker_image(void) { return text(""); }

static GiWord platform_name(void) {
    UtsName info;
    if (uname(&info)) return text("Linux x64");
    GiWord release = text(info.release), arch = text(" x64");
    GiWord result = gi_concat(gi_concat(text("Linux "), release), arch);
    gi_drop(release);
    gi_drop(arch);
    return result;
}

GiWord g_os_now(void) {
    TimeSpec ts;
    if (clock_gettime(1, &ts)) fail("ClockError  Cannot read monotonic time.");
    return ts.sec * 1000000000 + ts.nsec;
}

GiWord g_os_peak(void) {
    Usage usage;
    return getrusage(0, &usage) ? INT64_MAX : usage.maxrss * 1024;
}

/* Linux newfstatat with AT_FDCWD. This also works on older glibc versions
   where stat was an inline SDK wrapper rather than a public dynamic import. */
static int file_stat(const char *path, FileStat *s, int nofollow) {
    return (int)syscall(262, -100, path, s, nofollow ? 256 : 0);
}

static int file_exists(const char *path) {
    FileStat s;
    return !file_stat(path, &s, 1);
}

static int same_file(const char *a, const char *b) {
    FileStat left, right;
    if (file_stat(a, &left, 0)) return 0;
    if (file_stat(*b ? b : "/proc/self/exe", &right, 0)) {
        if (!*b) fail("FileError  Cannot identify the running compiler via /proc/self/exe.");
        return 0;
    }
    return left.dev == right.dev && left.ino == right.ino;
}

GiWord g_os_executable_bytes(void) {
    FileStat s;
    return file_stat("/proc/self/exe", &s, 0) ? -1 : s.size;
}

static int make_dir(const char *path) { return !mkdir(path, 0700); }
static int remove_dir(const char *path) { return !rmdir(path); }
static int remove_file(const char *path) { return !unlink(path) || *__errno_location() == ENOENT_; }

static char *temp_name(void) {
    const char *base = getenv("TMPDIR");
    if (!base || base[0] != '/') base = "/tmp";
    size_t n = strlen(base);
    char *path = storage(n + sizeof "/hellfire.XXXXXX/program");
    memcpy(path, base, n);
    memcpy(path+n, "/hellfire.XXXXXX", sizeof "/hellfire.XXXXXX");
    if (!mkdtemp(path)) {
        free(path);
        return NULL;
    }
    memcpy(path + strlen(path), "/program", sizeof "/program");
    return path;
}

static FileHandle open_input(const char *path) { return open(path, O_CLOEXEC_); }
static int close_input(FileHandle fd) { return close(fd); }

static int binary_size(FileHandle fd, size_t *n) {
    FileStat s;
    if (syscall(5 /* fstat */, fd, &s) || (s.mode & 0170000) != 0100000 || s.size < 0) return 0;
    *n = (size_t)s.size;
    return 1;
}

static FileHandle open_binary(const char *path, size_t *n) {
    int fd = open(path, O_CLOEXEC_ | 2048 /* O_NONBLOCK */);
    if (fd < 0) return BAD_FILE;
    if (!binary_size(fd, n)) {
        close(fd);
        return BAD_FILE;
    }
    return fd;
}

static GiWord read_input(FileHandle fd, void *p, size_t count) {
    if (fd == STD_INPUT) return gi_read_stdin(p, count);
    long n;
    do { n = read(fd, p, count); } while (n < 0 && *__errno_location() == EINTR_);
    return n;
}

/* Write and sync the sibling completely before publishing its directory
   entry. link is the atomic create-only operation, even under contention. */
static int save_file(const char *requested, const unsigned char *p, size_t n, enum Save mode) {
    int exclusive = mode == CREATE_NEW_FILE || mode == CREATE_PROGRAM;
    unsigned permissions = mode == PUBLISH_PROGRAM || mode == CREATE_PROGRAM ? 0700 : 0600;
    char *resolved = mode == REPLACE_FILE ? canonicalize_file_name(requested) : NULL;
    if (mode == REPLACE_FILE && !resolved) return 0;
    const char *path = resolved ? resolved : requested;
    int ok = 0;
    if (!exclusive) {
        FileStat s;
        if (!file_stat(path, &s, 1)) {
            if ((s.mode & 0170000) != 0100000 || !(s.mode & 0222)) goto done;
            if (mode == REPLACE_FILE) permissions = s.mode & 0777;
        } else if (mode == REPLACE_FILE || *__errno_location() != ENOENT_) {
            goto done;
        }
    }
    size_t dir = strlen(path);
    while (dir && path[dir-1] != '/') --dir;
    char *tmp = storage(dir + sizeof ".hellfire.XXXXXX");
    memcpy(tmp, path, dir);
    memcpy(tmp + dir, ".hellfire.XXXXXX", sizeof ".hellfire.XXXXXX");
    int fd = mkstemp(tmp);
    if (fd >= 0) {
        while (n) {
            long wrote = write(fd, p, n);
            if (wrote < 0 && *__errno_location() == EINTR_) continue;
            if (wrote <= 0) break;
            p += wrote;
            n -= (size_t)wrote;
        }
        int complete = !n && !fchmod(fd, permissions) && !fsync(fd);
        if (!close(fd) && complete) ok = !(exclusive ? link(tmp, path) : rename(tmp, path));
        if (exclusive || !ok) unlink(tmp);
    }
    free(tmp);
done:
    free(resolved);
    return ok;
}

static int wait_child(int pid, int *status, int poll, Usage *usage) {
    int result;
    do { result = wait4(pid, status, poll, usage); } while (result < 0 && *__errno_location() == EINTR_);
    return result;
}

GiWord g_os_child(void) {
    int pid = fork();
    if (pid < 0) fail("WorkerError  Cannot start worker.");
    if (!pid) {
        /* Workers must never clean up their parent's temporary programs. */
        temporary = NULL;
        return 1;
    }
    int status;
    child_status = wait_child(pid, &status, 0, NULL) == pid ? status : -1;
    return 0;
}

_Noreturn GiWord g_os_done(GiWord status) { _exit((int)status); }

static int redirect(const char *path, int stream, int exclusive) {
    int flags = O_WRITE | O_CREATE | O_NOFOLLOW_ | (exclusive ? 128 /* O_EXCL */ : O_TRUNCATE);
    int fd = stream ? open(path, flags, 0600) : open(path, 0);
    if (fd < 0) return 0;
    if (fd == stream) return 1;
    int ok = dup2(fd, stream) == stream;
    close(fd);
    return ok;
}

/* Sample a live trial only when a memory budget was requested. wait4 also
   checks the final high-water mark for processes which exit between polls. */
static GiWord resident_peak(int pid) {
    char path[40], buffer[2048];
    size_t at = 6;
    memcpy(path, "/proc/", at);
    unsigned factor = 1;
    while ((unsigned)pid / factor >= 10) factor *= 10;
    for (; factor; factor /= 10) path[at++] = (char)('0' + (unsigned)pid / factor % 10);
    memcpy(path + at, "/status", sizeof "/status");
    int fd = open_input(path);
    if (fd < 0) return -1;
    long n = read_input(fd, buffer, sizeof buffer);
    close(fd);
    for (long i = 0; i + 7 < n; ++i) {
        if (buffer[i] != '\n' || memcmp(buffer + i + 1, "VmHWM:", 6)) continue;
        i += 7;
        while (i < n && (buffer[i] == ' ' || buffer[i] == '\t')) ++i;
        GiWord kb = 0;
        while (i < n && buffer[i] >= '0' && buffer[i] <= '9') kb = kb*10 + buffer[i++] - '0';
        return kb*1024;
    }
    return -1;
}

static GiWord run_process(char **args, const char *input, const char *out, const char *err,
                          int capture, GiWord timeout, GiWord memory) {
    int error_pipe[2];
    if (pipe2(error_pipe, O_CLOEXEC_)) return -1;
    int pid = fork();
    if (pid == 0) {
        close(error_pipe[0]);
        if (out && !capture) input = "/dev/null";
        if ((!input || redirect(input, 0, 0)) &&
            (!out || (redirect(out, 1, capture) && redirect(err, 2, capture))))
            execv(args[0], args);
        /* A successful exec closes this pipe, even for an app returning 127. */
        while (write(error_pipe[1], "!", 1) < 0 && *__errno_location() == EINTR_) {}
        _exit(127);
    }
    close(error_pipe[1]);
    char error;
    int failed = pid < 0 || read_input(error_pipe[0], &error, 1) != 0;
    close(error_pipe[0]);
    if (pid < 0) return -1;
    int status;
    Usage usage;
    GiWord start = timeout >= 0 ? g_os_now() : 0;
    for (;;) {
        int result = wait_child(pid, &status, out && !capture, &usage);
        if (result < 0) return -1;
        if (result == pid) break;
        int stop = 0;
        if (cancelled || (timeout >= 0 && g_os_now() - start >= timeout)) stop = -2;
        else if (memory >= 0 && resident_peak(pid) >= memory) stop = -3;
        if (stop) {
            kill(pid, 9);
            wait_child(pid, &status, 0, NULL);
            return stop;
        }
        usleep(250);
    }
    if (failed) return -1;
    trial_peak = usage.maxrss * 1024;
    if (memory >= 0 && trial_peak >= memory) return -3;
    return (status & 127) ? 128 + (status & 127) : ((status >> 8) & 255);
}

enum { SLOTS = 4 };
typedef struct { size_t size; unsigned char data[65536 - sizeof(size_t)]; } Slot;
static Slot *measurements;

GiWord g_os_measure_open(void) {
    if (measurements) return 0;
    void *p = mmap(NULL, SLOTS * sizeof(Slot), 3, 0x21, -1, 0);
    if (p == (void *)-1) return 0;
    measurements = p;
    return 1;
}

GiWord g_os_measure_quiet(void) { return redirect("/dev/null", 1, 0) && redirect("/dev/null", 2, 0); }

GiWord g_os_measure_post(GiWord slot, GiWord payload) {
    size_t size = (size_t)gi_byte_count(payload);
    int ok = measurements && (uint64_t)slot < SLOTS && size <= sizeof measurements->data;
    if (ok) {
        memcpy(measurements[slot].data, gi_data(payload), size);
        measurements[slot].size = size;
    }
    gi_drop(payload);
    return ok;
}

GiWord g_os_measure_result(GiWord slot) {
    if (!measurements || (uint64_t)slot >= SLOTS) return text("");
    const Slot *page = measurements + slot;
    if (page->size > sizeof page->data) return text("");
    return gi_string((const char *)page->data, page->size);
}

GiWord g_os_measure_close(void) {
    if (!measurements) return 0;
    int result = munmap(measurements, SLOTS * sizeof(Slot));
    measurements = NULL;
    return result;
}
