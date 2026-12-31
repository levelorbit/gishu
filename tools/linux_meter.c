/* Developer-only Linux benchmark launcher. A Python parent's memory can
   set a high floor for wait4's peak RSS before the measured image starts.
   This small process forks once, reports only its child and then exits. */
#define _GNU_SOURCE
#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/resource.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

static long long nanos(void) {
    struct timespec t;
    if (clock_gettime(CLOCK_MONOTONIC, &t)) exit(125);
    return 1000000000LL * t.tv_sec + t.tv_nsec;
}

int main(int argc, char **argv) {
    if (argc < 3) return 125;
    int result = atoi(argv[1]);
    if (result < 3) return 125;
    long long start = nanos();
    pid_t pid = fork();
    if (pid < 0) return 125;
    if (!pid) {
        close(result);
        execv(argv[2], argv + 2);
        perror(argv[2]);
        _exit(127);
    }
    int status;
    struct rusage usage;
    while (wait4(pid, &status, 0, &usage) < 0) {
        if (errno != EINTR) return 125;
    }
    long long wall = nanos() - start;
    long long user = 1000000000LL * usage.ru_utime.tv_sec + 1000LL * usage.ru_utime.tv_usec;
    long long system = 1000000000LL * usage.ru_stime.tv_sec + 1000LL * usage.ru_stime.tv_usec;
    if (dprintf(result, "%lld %lld %lld %lld\n", wall, user, system, 1024LL * usage.ru_maxrss) < 0)
        return 125;
    return WIFEXITED(status) ? WEXITSTATUS(status) : 128 + WTERMSIG(status);
}
