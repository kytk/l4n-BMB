/*
 * mozc-exe-shim: make Mozc work under Rosetta (Docker Desktop on Apple Silicon).
 *
 * Before the Mozc client (inside fcitx5) talks to mozc_server, it checks that
 * the peer really is /usr/lib/mozc/mozc_server by reading /proc/<pid>/exe.
 * Under Rosetta that link is always /run/rosetta/rosetta, so the client
 * rejects the server, restarts it again and again, and fcitx5 stops responding.
 *
 * Preloaded into fcitx5 only (build/fcitx5/fcitx5.desktop). It
 * overrides readlink(): when /proc/<pid>/exe is the emulator, it returns
 * argv[0] of that process, which is the real path because Mozc starts its
 * server by absolute path. Everything else, including every call on a native
 * x86_64 host, gets the unchanged result.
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

    char file[64], arg0[4096];
    snprintf(file, sizeof(file), "/proc/%u/cmdline", pid);
    int fd = open(file, O_RDONLY | O_CLOEXEC);
    if (fd < 0) return n;
    ssize_t r = read(fd, arg0, sizeof(arg0) - 1);
    close(fd);
    if (r <= 0 || arg0[0] != '/') return n;
    arg0[r] = '\0';
    size_t len = strlen(arg0);
    if (len > size) len = size;
    memcpy(buf, arg0, len);
    return (ssize_t)len;
}
