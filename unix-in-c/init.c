#include "kernel.h"
#include "userland.h"

static char password_block[128];
static int tal, ebufp;

/* init.s:rline — @ starts over, # rubs out a character. */
static int init_rline(char *line, int size, int echo)
{
    int used = 0;
    char ch;
    while (sys_read(0, &ch, 1) == 1) {
        switch (ch) {
        case '\n':
            line[used < size ? used : 0] = 0;
            sys_write(1, "\n", 1);
            return 1;
        case '@':
            used = 0;
            if (echo)
                sys_write(1, "@\n", 2);
            break;
        case '#': case '\b': case 127:
            if (used > 0 && used < size) {
                --used;
                if (echo)
                    sys_write(1, "\b \b", 3);
            }
            break;
        default:
            if (used < size - 1)
                line[used] = ch;
            if (used < size)
                ++used;
            if (echo)
                sys_write(1, &ch, 1);
        }
    }
    return 0;
}

/* init.s:gchar — refill the password buffer when tal reaches the end. */
static int init_gchar(int fd)
{
    if (tal >= ebufp) {
        tal = 0;
        ebufp = sys_read(fd, password_block, sizeof password_block);
        if (ebufp <= 0)
            return -1;
    }
    return (unsigned char)password_block[tal++];
}

/* init.s:gline — take one record from the password file. */
static int init_gline(int fd, char *line, int size)
{
    int used = 0;
    for (;;) {
        int ch = init_gchar(fd);
        if (ch < 0)
            return 0;
        if (ch == '\n') {
            line[used < size ? used : 0] = 0;
            return 1;
        }
        if (used < size - 1)
            line[used] = (char)ch;
        if (used < size)
            ++used;
    }
}

/* The PDP-7 compared through the colon. Give the fields a name here. */
static char *init_field(char *line)
{
    while (*line && *line != ':')
        ++line;
    if (!*line)
        return 0;
    *line = 0;
    return line + 1;
}

static int init_equal(const char *a, const char *b)
{
    while (*a == *b) {
        if (!*a)
            return 1;
        ++a;
        ++b;
    }
    return 0;
}

/* init.s:error — tell init that the line went away. */
static int init_error(void)
{
    sys_write(1, "?\n", 2);
    sys_smes(1);
    sys_exit(1);
    return 1;
}

/* init.s:boot — read the program, close it, jump to its entry. */
static int init_boot(int fd)
{
    char entry;
    int n = sys_read(fd, &entry, 1);
    sys_close(fd);
    if (n != 1 || entry != 'S')
        return init_error();
    sh_clear();
    return 0;
}

/* init.s:login — check the password file and step into the user's directory. */
static int init_login(void)
{
    char input[100], record[100];
    sys_intrp(-1);
    int fd = sys_open("password", 0);
    if (fd < 0)
        return init_error();
    sys_write(1, "\nlogin: ", 8);
    if (!init_rline(input, sizeof input, 1)) {
        sys_close(fd);
        sys_exit(0);
        return 0;
    }

    tal = ebufp = 0;
    while (init_gline(fd, record, sizeof record)) {
        char *password = init_field(record);
        if (!password || !init_equal(record, input))
            continue;
        char *dir = init_field(password);
        char *uid = dir ? init_field(dir) : 0;
        if (!uid)
            break;
        if (*password) {
            sys_write(1, "password: ", 10);
            if (!init_rline(input, sizeof input, 0)) {
                sys_close(fd);
                sys_exit(0);
                return 0;
            }
            if (!init_equal(password, input))
                break;
        }

        int number = 0;
        for (; *uid >= '0' && *uid <= '7'; ++uid)
            number = ((number << 3) | (*uid - '0')) & 0777777;
        sys_setuid(number);
        int changed = sys_chdir("dd") == 0 && sys_chdir(dir) == 0;
        sys_close(fd);
        if (!changed)
            return init_error();

        fd = sys_open("sh", 0);
        if (fd < 0) {
            if (sys_link("system", "sh", "sh") < 0)
                return init_error();
            fd = sys_open("sh", 0);
            sys_unlink("sh");
            if (fd < 0)
                return init_error();
        }
        return init_boot(fd);
    }
    sys_close(fd);
    return init_error();
}

/* init.s:init1 — fork the Teletype session. Our child runs right here. */
static int init_init1(void)
{
    if (sys_fork() < 0)
        return 0;
    sys_open("ttyin", 0);
    sys_open("ttyout", 1);
    return init_login();
}

/* init.s:init2 — the other line was a 340 display and keyboard. */
static void init_init2(void)
{
    if (sys_fork() < 0)
        return;
    sys_open("keyboard", 0);
    sys_open("display", 1);
    /* There is no graphics login on this machine. */
    sys_exit(0);
}

/* init.s:3–16 — start the two lines, then reap and restart the tty on error. */
void init_entry(void)
{
    sys_intrp(-1);
    int retry = init_init1();
    init_init2();
    sys_rmes();
    while (retry) {
        retry = init_init1();
        sys_rmes();
    }
}
