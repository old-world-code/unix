#include "kernel.h"

/* s5.s:dspinit. The PDP-7 started a vector display list here. */
void dspinit(void)
{
    return;
}

/* s5.s:movdsp. On this machine the console is a serial line. */
void movdsp(void)
{
    return;
}

/* s5.s:arg. x86 already passed the argument. There is no saved PDP PC. */
uintptr_t arg(uintptr_t value)
{
    return value;
}

/* s5.s:argname. Get the name out of the call and look it up in cwd. */
int argname(const char *name)
{
    name = (const char *)arg((uintptr_t)name);
    return walk(current->cwd, name);
}

/* s5.s:access. The seed disk has public reads and owner directory writes. */
int inode_access(int mode)
{
    if (!mode || current->uid < 0 || current->uid == (int)inode[I_UID])
        return 0;
    return error();
}

/* s5.s:fget. Ten descriptor slots, three fields per slot. */
struct File *fget(int fd)
{
    if (!betwen(fd, 0, FD_COUNT - 1))
        return 0;
    return &current->files[fd];
}

/* s5.s:fput. The entry is already in the current process's table. */
void fput(struct File *file)
{
    (void)file;
    return;
}

/* s5.s:fassign. Scan for the first unused descriptor. */
int fassign(int ino, int mode)
{
    for (int fd = 0; fd < FD_COUNT; ++fd) {
        struct File *file = fget(fd);
        if (!file)
            halt();
        if (!file->ino) {
            file->ino = ino;
            file->mode = mode;
            file->offset = 0;
            fput(file);
            return fd;
        }
    }
    return -1;
}

/* s5.s:dslot. Reuse an empty directory entry or extend into a vacant slot. */
int dslot(void)
{
    int count = inode[I_SIZE] / DENT_WORDS;
    for (int slot = 0; slot < count; ++slot) {
        dget(slot);
        if (!dnode[0])
            return slot;
    }
    if (!pget(count * DENT_WORDS))
        return error();
    dget(count);
    inode[I_SIZE] += DENT_WORDS;
    iput();
    return count;
}

/* s5.s:dskswap. Our parent stays in RAM while its child runs. */
void dskswap(void)
{
    return;
}


/* s5.s:forall. Peek at a character in the user's write buffer. */
int forall(const unsigned char *data, int offset, int count)
{
    return offset < count ? data[offset] : -1;
}
