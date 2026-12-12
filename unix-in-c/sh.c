#include "kernel.h"
#include "userland.h"

static char lineb[256];
static char *cursor;
static char *args[16];
static int narg;

/* sh.s:getcha — get a character from fd 0. Bytes here, 9-bit pairs there. */
static int sh_getcha(void)
{
    unsigned char ch;
    return sys_read(0, &ch, 1) == 1 ? ch : -1;
}

/* sh.s:rline — read a line and do the old # and @ editing. */
static int sh_rline(void)
{
    int used = 0;
    for (;;) {
        int ch = sh_getcha();
        if (ch < 0)
            return 0;
        switch (ch) {
        case '\n':
            lineb[used < (int)sizeof lineb ? used : 0] = 0;
            sys_write(1, "\n", 1);
            cursor = lineb;
            return 1;
        case '@':
            used = 0;
            sys_write(1, "@\n", 2);
            break;
        case '#': case '\b': case 127:
            if (used > 0 && used < (int)sizeof lineb) {
                --used;
                sys_write(1, "\b \b", 3);
            }
            break;
        default: {
            char byte = (char)ch;
            if (used < (int)sizeof lineb - 1)
                lineb[used] = byte;
            if (used < (int)sizeof lineb)
                ++used;
            sys_write(1, &byte, 1);
            break;
        }
        }
    }
}

/* sh.s:get — the PDP-7 advanced an index register to do this. */
static int sh_get(void)
{
    return (unsigned char)*cursor++;
}

/* sh.s:checkdlm — the characters that end a word. */
static int sh_checkdlm(int ch)
{
    return !ch || ch == ' ' || ch == '\t' || ch == ';' || ch == '&';
}

/* sh.s:getparm — save one argument and hand its delimiter back to getcom. */
static int sh_getparm(void)
{
    args[narg++] = cursor - 1;
    int ch;
    do {
        ch = sh_get();
    } while (!sh_checkdlm(ch));
    cursor[-1] = 0;
    return ch;
}

/* sh.s:getcom — split one command out of the line. */
static int sh_getcom(void)
{
    narg = 0;
    int ch = sh_get();
    while (ch && ch != ';' && ch != '&') {
        if (ch == ' ' || ch == '\t') {
            ch = sh_get();
            continue;
        }
        if (narg == (int)(sizeof args / sizeof args[0]))
            return -1;
        ch = sh_getparm();
    }
    return ch;
}

/* sh.s:comerr — you get a question mark. */
static void sh_comerr(void)
{
    sys_write(1, "?\n", 2);
}

/* sh.s:cherr — name the directory that stopped ch. */
static void sh_cherr(const char *name)
{
    const char *end = name;
    while (*end)
        ++end;
    sys_write(1, name, (int)(end - name));
    sh_comerr();
}

/* sh.s:doch — the built-in was ch. Each name is a separate chdir. */
static void sh_doch(void)
{
    for (int i = 1; i < narg; ++i) {
        if (sys_chdir(args[i]) < 0) {
            sh_cherr(args[i]);
            return;
        }
    }
}

/* sh.s:boot — the last piece of the old image read in the next program. */
static void sh_boot(int fd)
{
    char entry;
    int n = sys_read(fd, &entry, 1);
    sys_close(fd);
    if (n == 1 && entry == 'L') {
        ls_entry(narg, args);
    } else if (n == 1 && entry == 'C') {
        cat_entry(narg, args);
    } else if (n == 1 && entry == 'N') {
        ln_entry(narg, args);
    } else if (n == 1 && entry == 'R') {
        rm_entry(narg, args);
    } else {
        sh_comerr();
        sys_exit(1);
    }
}

/* sh.s:loadcom — open here, or borrow a link from system for the open. */
static void sh_loadcom(void)
{
    int fd = sys_open(args[0], 0);
    if (fd < 0) {
        if (sys_link("system", args[0], args[0]) == 0) {
            fd = sys_open(args[0], 0);
            sys_unlink(args[0]);
        }
        if (fd < 0) {
            const char *end = args[0];
            while (*end)
                ++end;
            sys_write(1, args[0], (int)(end - args[0]));
            sh_comerr();
            sys_exit(1);
            return;
        }
    }
    sh_boot(fd);
}

/* sh.s:lgout — EOF tells init the session is done. */
static void sh_lgout(void)
{
    sys_smes(1);
    sys_exit(0);
}

/* sh.s:shell1 — go straight to the next command after a semicolon. */
static void sh_shell1(void)
{
    int delim;
    do {
        delim = sh_getcom();
        if (delim < 0) {
            sh_comerr();
            return;
        }
        if (!narg)
            continue;
        if (args[0][0] == 'c' && args[0][1] == 'h' && !args[0][2]) {
            sh_doch();
        } else {
            int pid = sys_fork();
            if (pid < 0) {
                sh_comerr();
                continue;
            }
            sh_loadcom();
            if (delim != '&')
                sys_smes(pid);
        }
    } while (delim); /* sh.s:comretrn */
}

/* sh.s:shell — each new line gets the @ prompt. */
static void sh_shell(void)
{
    for (;;) {
        sys_write(1, "@ ", 2);
        if (!sh_rline()) {
            sh_lgout();
            return;
        }
        sh_shell1();
    }
}

/* sh.s:clear — the entry jumps round the old memory-clearing trampoline. */
void sh_clear(void)
{
    sh_shell();
}
