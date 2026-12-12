#include "kernel.h"
#include "userland.h"

/* rm.s:7–25 — drop each name, leaving the inode to the kernel. */
void rm_entry(int argc, char **argv)
{
    for (int i = 1; i < argc; ++i) {
        const char *name = argv[i];
        if (sys_unlink(name) < 0) {
            const char *end = name;
            while (*end)
                ++end;
            sys_write(1, name, (int)(end - name));
            sys_write(1, " ?\n", 3);
        }
    }
    sys_exit(0);
}
