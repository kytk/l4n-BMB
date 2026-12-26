/*
 * mozc-exe-shim: make Mozc work under Rosetta (Docker Desktop on Apple Silicon).
 *
 * Before the Mozc client (inside fcitx5) talks to mozc_server, it checks that
 * the peer really is /usr/lib/mozc/mozc_server by reading /proc/<pid>/exe.
 * Under Rosetta that link is always /run/rosetta/rosetta, so the client
 * rejects the server, restarts it again and again, and fcitx5 stops responding.
 *
 * Preloaded into fcitx5 only (build/fcitx5/fcitx5.desktop). It
 * overrides readlink(): when /proc/<pid>/exe is the emulator, it returns the
 * first absolute path in that process's command line that is not the emulator
 * itself. Depending on the Mac, the command line is either
 *   /usr/lib/mozc/mozc_server
 * or
 *   /run/rosetta/rosetta /usr/lib/mozc/mozc_server /usr/lib/mozc/mozc_server
 * so reading only argv[0] is not enough. Everything else, including every call
 * on a native x86_64 host, gets the unchanged result.
 */
#define _GNU_SOURCE
#include <fcntl.h>
#include <stdio.h>
#include <string.h>
#include <sys/syscall.h>
#include <unistd.h>

static int is_emulator(const char *p, size_t n) {
    static const char rosetta[] = "/run/rosetta/rosetta";
    if (n == sizeof(rosetta) - 1 && memcmp(p, rosetta, n) == 0) return 1;
    return memmem(p, n, "/qemu-x86_64", 12) != NULL;
}

ssize_t readlink(const char *restrict path, char *restrict buf, size_t size) {
    ssize_t n = syscall(SYS_readlinkat, AT_FDCWD, path, buf, size);
    unsigned pid;
    int end = 0;
    if (n <= 0 || sscanf(path, "/proc/%u/exe%n", &pid, &end) != 1 ||
        end == 0 || path[end] != '\0' || !is_emulator(buf, (size_t)n))
        return n;

    char file[64], args[4096];
    snprintf(file, sizeof(file), "/proc/%u/cmdline", pid);
    int fd = open(file, O_RDONLY | O_CLOEXEC);
    if (fd < 0) return n;
    ssize_t r = read(fd, args, sizeof(args) - 1);
    close(fd);
    if (r <= 0) return n;
    args[r] = '\0';
    for (const char *p = args; p < args + r; p += strlen(p) + 1) {
        size_t len = strlen(p);
        if (p[0] != '/' || is_emulator(p, len)) continue;
        if (len > size) len = size;
        memcpy(buf, p, len);
        return (ssize_t)len;
    }
    return n;
}
