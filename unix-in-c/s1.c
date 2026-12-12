#include "kernel.h"

/* s1.s:orig + 0100. Zero is a halt. The cold jump lives at octal 100. */
void orig(void)
{
    coldentry();
}

/* s1.s:chkint. There is no PDP-7 console interrupt on this machine. */
void chkint(void)
{
    return;
}

/* s1.s:sysexit. No PDP-7 registers to pull off the way out. */
int sysexit(int result)
{
    chkint();
    return result;
}

/* s1.s:okexit. This path clears the accumulator before it returns. */
int okexit(void)
{
    return sysexit(0);
}

/* s1.s:.intrp. Remember the user's choice for a console interrupt. */
int sys_intrp(int flag)
{
    current->intrp = flag;
    return okexit();
}

/* s1.s:swap. The next live slot is the parent of our inline child. */
void swap(void)
{
    if (current != ulist)
        --current;
}
