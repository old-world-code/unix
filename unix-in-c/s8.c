#include "kernel.h"

Word sysdata[15];
char init_image[4096];

/* s8.s:coldentry. Load block zero, then find and load init from inode 3. */
void coldentry(void)
{
    dspinit();
    movdsp();
    dskio(0, READ_DISK);
    copy(dskbuf, sysdata, sizeof(sysdata) / sizeof(sysdata[0]));

    int init = namei(ROOT_INODE, "init");
    if (init < 0)
        halt();
    iget(init);
    if (iread(0, init_image, 4096) != 1 || init_image[0] != 'I')
        halt();

    /* The PDP jumps to word 4096. Our one-word file names compiled init. */
    init_entry();
}
