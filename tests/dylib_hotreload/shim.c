#include <dlfcn.h>
#include <stdint.h>
#include <stdio.h>

int64_t run_plug_e2e(const char *path, uint64_t host_tid) {
    void *h = dlopen(path, RTLD_NOW | RTLD_LOCAL);
    if (!h) {
        fprintf(stderr, "dlopen(%s) failed: %s\n", path, dlerror());
        return -1;
    }

    uint64_t (*f_add)(uint64_t, uint64_t) =
        (uint64_t (*)(uint64_t, uint64_t))dlsym(h, "plug_add");
    uint64_t (*f_arena)(uint64_t) =
        (uint64_t (*)(uint64_t))dlsym(h, "plug_arena");
    uint64_t (*f_tid)(void) =
        (uint64_t (*)(void))dlsym(h, "plug_tid");

    if (!f_add || !f_arena || !f_tid) {
        fprintf(stderr, "dlsym failed for plugin exports\n");
        dlclose(h);
        return -2;
    }

    uint64_t sum = f_add(19, 23);
    uint64_t arena_len = f_arena(64);
    uint64_t plug_tid = f_tid();
    dlclose(h);

    if (sum != 42 || arena_len != 64 || plug_tid != host_tid) {
        fprintf(
            stderr,
            "unexpected results: sum=%llu arena=%llu plug_tid=%llu host_tid=%llu\n",
            (unsigned long long)sum,
            (unsigned long long)arena_len,
            (unsigned long long)plug_tid,
            (unsigned long long)host_tid
        );
        return -3;
    }
    return (int64_t)sum;
}
