#include "kernel.h"
#include "userland.h"

static void ln_putname(const char *name)
{
    const char *end = name;
    while (*end)
        ++end;
    sys_write(1, name, (int)(end - name));
}

/* ln.s:error */
static void ln_error(void)
{
    sys_write(1, "?\n", 2);
}

/* ln.s:dlink — give one inode a new name. */
static void ln_dlink(const char *dir, const char *name, const char *alias)
{
    if (sys_link(dir, name, alias) < 0) {
        ln_putname(dir);
        sys_write(1, " ", 1);
        ln_putname(name);
        sys_write(1, " ", 1);
        ln_putname(alias);
        sys_write(1, " ?\n", 3);
    }
}

/* ln.s:clink, arg1, arg2, arg3 — link has three ways to supply the names. */
static void ln_clink(int argc, char **argv)
{
    switch (argc) {
    case 2: ln_dlink("system", argv[1], argv[1]); break;
    case 3: ln_dlink(argv[1], argv[2], argv[2]); break;
    case 4: ln_dlink(argv[1], argv[2], argv[3]); break;
    default: ln_error();
    }
}

/* ln.s:3–36 — ln and link are names for the same program. */
void ln_entry(int argc, char **argv)
{
    const char *name = argv[0];
    for (const char *path = name; *path; ++path)
        if (*path == '/')
            name = path + 1;

    if (argc < 2) {
        ln_error();
    } else if (name[0] == 'l' && name[1] == 'i') {
        ln_clink(argc, argv);
    } else {
        for (int i = 2; i < argc; ++i) { /* ln.s:loop */
            if (sys_link(argv[1], argv[i], argv[i]) < 0) {
                ln_putname(argv[i]);
                sys_write(1, " ?\n", 3);
            }
        }
    }
    sys_exit(0);
}
