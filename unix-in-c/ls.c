#include "kernel.h"
#include "userland.h"

static char names[256][9];
static int ndir;

/* ls.s:putc — the original packed two characters per word. */
static void ls_putc(char ch)
{
    sys_write(1, &ch, 1);
}

/* ls.s:putfn */
static void ls_putfn(const char *name)
{
    while (*name)
        ls_putc(*name++);
}

/* ls.s:readdir — each of these entries carries the old eight-byte name. */
static void ls_readdir(int fd)
{
    ndir = 0;
    while (ndir < (int)(sizeof names / sizeof names[0]) &&
           sys_read(fd, names[ndir], 8) == 8)
        ++ndir;
}

/* ls.s:findf — scan for the next name and erase it after printing. */
static char *ls_findf(void)
{
    char *first = 0;
    for (int i = 0; i < ndir; ++i) {
        char *name = names[i];
        if (!*name)
            continue;
        const char *a = name, *b = first;
        if (b) {
            while (*a && *a == *b) {
                ++a;
                ++b;
            }
            if ((unsigned char)*a >= (unsigned char)*b)
                continue;
        }
        first = name;
    }
    return first;
}

/* ls.s:badfile */
static void ls_badfile(const char *name)
{
    ls_putfn(name);
    sys_write(1, " ?\n", 3);
}

/* ls.s:loop, done */
void ls_entry(int argc, char **argv)
{
    for (int i = 1; i < argc || i == 1; ++i) {
        const char *name = i < argc ? argv[i] : ".";
        int flags = sys_status(0, name);
        int fd = flags >= 0 && (flags & 020) ? sys_open(name, 0) : -1;
        if (fd < 0) {
            ls_badfile(name);
            continue;
        }
        ls_readdir(fd);
        sys_close(fd);
        char *next;
        while ((next = ls_findf())) {
            ls_putfn(next);
            ls_putc('\n');
            *next = 0;
        }
    }
    sys_exit(0);
}
