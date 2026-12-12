#include "kernel.h"

struct Process ulist[PROC_COUNT] = {
    { .pid = 1, .uid = -1, .cwd = ROOT_INODE, .intrp = 1 },
};
struct Process *current = ulist;
static int uniqpid = 1;

/* s3.s:searchu. Run through the process slots until one matches. */
static struct Process *searchu(int pid)
{
    for (int i = 0; i < PROC_COUNT; ++i)
        if (ulist[i].pid == pid)
            return &ulist[i];
    return 0;
}

/* s3.s:lookfor. A PID of zero is an unused slot here. */
static struct Process *lookfor(void)
{
    return searchu(0);
}

/* s3.s:.fork. The child gets its own cwd and descriptor slots. */
int sys_fork(void)
{
    struct Process *child = lookfor();
    if (!child)
        return error();
    dskswap();
    *child = *current;
    current = child;
    current->pid = ++uniqpid;
    current->message = 0;
    current->intrp = 0;
    return sysexit(current->pid);
}

/* s3.s:awake. The parent is one slot down in this inline execution. */
static void awake(void)
{
    return;
}

/* s3.s:.exit. Wake the parent and release the child slot. */
int sys_exit(int status)
{
    if (current == ulist)
        return sysexit(status);
    awake();
    int pid = current->pid;
    current->pid = 0;
    swap();
    current->message = pid;
    return sysexit(status);
}

/* s3.s:.rmes. The inline child has already posted its exit. */
int sys_rmes(void)
{
    awake();
    int result = current->message;
    current->message = 0;
    return sysexit(result);
}

/* s3.s:.smes. Leave a message for a child if it's still around. */
int sys_smes(int pid)
{
    struct Process *receiver = pid > 0 ? searchu(pid) : 0;
    if (receiver)
        receiver->message = current->pid;
    return sysexit(0);
}

/* s3.s:error. The accumulator held all ones on a failed call. */
int error(void)
{
    return sysexit(-1);
}

/* s3.s:chkint1. Let a console call check the process before touching I/O. */
static void chkint1(void)
{
    chkint();
}

/* s3.s:passone. One character goes in the caller's buffer. */
static int passone(char *out, int c)
{
    if (c < 0)
        return okexit();
    *out = c;
    return sysexit(1);
}

/* s3.s:rttyi. The serial line waits for the next character. */
int rttyi(char *out, int count)
{
    chkint1();
    if (!count)
        return okexit();
    return passone(out, ttygetchar());
}

/* s3.s:wttyo. Give the teletype each character in the write buffer. */
int wttyo(const char *in, int count)
{
    chkint1();
    for (int offset = 0;; ++offset) {
        int c = forall((const unsigned char *)in, offset, count);
        if (c < 0)
            return sysexit(count);
        console_putc(c);
        if (c == '\n')
            putcr();
    }
}
