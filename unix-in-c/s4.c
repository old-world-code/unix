#include "kernel.h"

Word dskbuf[BLOCK_WORDS];
static int dskaddr = -1;

struct DiskBuffer {
    int block;
    Word words[BLOCK_WORDS];
};

static struct DiskBuffer dskbs[4] = {
    { .block = -1 }, { .block = -1 }, { .block = -1 }, { .block = -1 },
};
static unsigned int next_buf;

/* s4.s:betwen. The original skips its caller's next word when in range. */
int betwen(int value, int low, int high)
{
    return low <= value && value <= high;
}

/* s4.s:copy. Count words here, even on the host. */
void copy(const Word *src, Word *dst, int count)
{
    while (count-- > 0)
        *dst++ = *src++;
}

/* s4.s:laci. There are no inline PDP-7 instructions to fetch. */
void laci(void)
{
    return;
}

/* s4.s:dsktrans. Keep the three inline fetches in order. The DMA is a copy. */
void dsktrans(int block, int direction)
{
    laci();
    laci();
    laci();
    if (direction == WRITE_DISK)
        copy(dskbuf, disk_image[block], BLOCK_WORDS);
    else
        copy(disk_image[block], dskbuf, BLOCK_WORDS);
}

/* s4.s:dskio. RAM doesn't need the platter's cylinder and track arithmetic. */
void dskio(int block, int direction)
{
    dskaddr = block;
    dsktrans(block, direction);
}

/* s4.s:srcdbs. Is a copy of this block already in the cache? */
static struct DiskBuffer *srcdbs(int block)
{
    for (int i = 0; i < 4; ++i)
        if (dskbs[i].block == block)
            return &dskbs[i];
    return 0;
}

/* s4.s:collapse. Keep four blocks handy, swapping out the oldest slot. */
static void collapse(void)
{
    struct DiskBuffer *slot = &dskbs[next_buf++ % 4];
    slot->block = dskaddr;
    copy(dskbuf, slot->words, BLOCK_WORDS);
}

/* s4.s:dskrd. Look in the current buffer, then the cache, then the disk. */
void dskrd(int block)
{
    if (!betwen(block, 2, DISK_BLOCKS - 1))
        halt();
    if (block == dskaddr)
        return;

    dskaddr = block;
    struct DiskBuffer *slot = srcdbs(block);
    if (slot) {
        slot->block = -1;
        copy(slot->words, dskbuf, BLOCK_WORDS);
    } else {
        dskio(block, READ_DISK);
    }
    collapse();
}

/* s4.s:dskwr. A writer has already filled dskbuf. */
void dskwr(int block)
{
    if (!betwen(block, 2, DISK_BLOCKS - 1))
        halt();
    dskio(block, WRITE_DISK);
    struct DiskBuffer *slot = srcdbs(block);
    if (slot)
        slot->block = -1;
    collapse();
}

/* s4.s:halt. Stop at the fault, like the original HLT. */
_Noreturn void halt(void)
{
    platform_exit(1);
}

/* s4.s:getchar. The serial or host terminal owns the input queue. */
int ttygetchar(void)
{
    return console_getc();
}
