#include "kernel.h"
#include "userland.h"

static char inbuf[128], outbuf[128];
static int ipt, eipt, noc;

/* cat.s:getc — empty the buffer before asking the kernel for another block. */
static int cat_getc(int fd)
{
    if (ipt >= eipt) {
        ipt = 0;
        eipt = sys_read(fd, inbuf, sizeof inbuf);
        if (eipt <= 0)
            return -1;
    }
    return (unsigned char)inbuf[ipt++];
}

/* cat.s:putc — write the block when it fills. */
static void cat_putc(char ch)
{
    outbuf[noc++] = ch;
    if (noc == (int)sizeof outbuf) {
        sys_write(1, outbuf, noc);
        noc = 0;
    }
}

/* cat.s:badfile */
static void cat_badfile(const char *name)
{
    const char *end = name;
    while (*end)
        ++end;
    sys_write(1, name, (int)(end - name));
    sys_write(1, " ?\n", 3);
}

/* cat.s:nofiles */
static void cat_nofiles(void)
{
    sys_write(1, "no files\n", 9);
    sys_exit(0);
}

/* cat.s:done — write the last short block. */
static void cat_done(void)
{
    if (noc)
        sys_write(1, outbuf, noc);
    sys_exit(0);
}

/* cat.s:11–37 — open, get, put, close. */
void cat_entry(int argc, char **argv)
{
    if (argc == 1) {
        cat_nofiles();
        return;
    }
    noc = 0;
    for (int i = 1; i < argc; ++i) {
        int fd = sys_open(argv[i], 0);
        if (fd < 0) {
            cat_badfile(argv[i]);
            continue;
        }
        ipt = eipt = 0;
        int ch;
        while ((ch = cat_getc(fd)) >= 0)
            cat_putc((char)ch);
        sys_close(fd);
    }
    cat_done();
}
