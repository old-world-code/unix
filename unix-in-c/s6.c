#include "kernel.h"

Word inode[INODE_WORDS];
Word dnode[DENT_WORDS];
static int ii;
static int di_block;
static int di_offset;

/* s6.s:iget. Five 12-word inodes fit in a 64-word block. */
void iget(int ino)
{
    ii = ino;
    dskrd(2 + ino / INODES_PER_BLOCK);
    copy(dskbuf + ino % INODES_PER_BLOCK * INODE_WORDS, inode, INODE_WORDS);
}

/* s6.s:iput. Write the inode back if its words changed. */
void iput(void)
{
    int block = 2 + ii / INODES_PER_BLOCK;
    dskrd(block);
    Word *slot = dskbuf + ii % INODES_PER_BLOCK * INODE_WORDS;
    for (int i = 0; i < INODE_WORDS; ++i) {
        if (slot[i] != inode[i]) {
            copy(inode, slot, INODE_WORDS);
            dskwr(block);
            return;
        }
    }
}

/* s6.s:pget. This little disk takes the direct-block branch. */
int pget(int offset)
{
    int slot = offset / BLOCK_WORDS;
    if (!betwen(slot, 0, 6))
        halt();
    return inode[I_BLOCKS + slot];
}

/* s6.s:dget. Fetch the eight-word directory entry at this slot. */
void dget(int slot)
{
    int offset = slot * DENT_WORDS;
    di_block = pget(offset);
    di_offset = offset % BLOCK_WORDS;
    if (!di_block) {
        for (int i = 0; i < DENT_WORDS; ++i)
            dnode[i] = 0;
        return;
    }

    dskrd(di_block);
    copy(dskbuf + di_offset, dnode, DENT_WORDS);
}

/* s6.s:dput. Put the entry back in the slot dget found. */
void dput(void)
{
    dskrd(di_block);
    copy(dnode, dskbuf + di_offset, DENT_WORDS);
    dskwr(di_block);
}

/* s6.s:namei. Read the directory inode and walk its entries by name. */
int namei(int dir, const char *name)
{
    iget(dir);
    if (!(inode[I_FLAGS] & F_DIR))
        return -1;
    for (unsigned int i = 0; i < inode[I_SIZE] / DENT_WORDS; ++i) {
        char entry[NAME_BYTES];
        dget(i);
        if (!dnode[0])
            continue;
        dir_name(entry);
        int j = 0;
        while (j < NAME_BYTES && name[j] && name[j] == entry[j])
            ++j;
        if (!name[j] && (j == NAME_BYTES || !entry[j]))
            return dnode[0];
    }
    return -1;
}

/* s6.s:iread. Copy up to a block at a time from the inode's data. */
int iread(int offset, void *out, int count)
{
    char *bytes = out;
    int size = inode[I_SIZE];
    if (offset >= size)
        return 0;
    if (!betwen(count, 0, size - offset))
        count = size - offset;

    for (int i = 0; i < count;) {
        int block = pget(offset);
        if (!block)
            return i;
        dskrd(block);
        do {
            bytes[i++] = dskbuf[offset++ % BLOCK_WORDS];
        } while (i < count && offset % BLOCK_WORDS);
    }
    return count;
}

/* s6.s:iwrite. Share iread's block walk. This disk has fixed extents. */
int iwrite(int offset, const void *in, int count)
{
    const unsigned char *bytes = in;
    int i = 0;
    while (i < count) {
        int block = pget(offset);
        if (!block)
            break;
        dskrd(block);
        do {
            dskbuf[offset++ % BLOCK_WORDS] = bytes[i++];
        } while (i < count && offset % BLOCK_WORDS);
        if (inode[I_SIZE] < (Word)offset)
            inode[I_SIZE] = offset;
        dskwr(block);
    }
    return i;
}

/* s6.s:finac. Turn a descriptor into the file and its current inode. */
struct File *finac(int fd)
{
    struct File *file = fget(fd);
    if (!file || !file->ino) {
        error();
        return 0;
    }
    iget(file->ino);
    return file;
}

/* These helpers live here with the directory format. PDP-7 name loads were inline. */
void dir_name(char name[NAME_BYTES])
{
    for (int i = 0; i < NAME_BYTES / 2; ++i) {
        name[2 * i] = dnode[1 + i] & 0377;
        name[2 * i + 1] = dnode[1 + i] >> 8;
    }
}

void dir_set(int ino, const char *name)
{
    dnode[0] = ino;
    for (int i = 0; i < NAME_BYTES / 2; ++i) {
        Word pair = 0;
        if (*name)
            pair = (unsigned char)*name++;
        if (*name)
            pair |= (Word)(unsigned char)*name++ << 8;
        dnode[1 + i] = pair;
    }
    dnode[5] = inode[I_UNIQ];
    dnode[6] = dnode[7] = 0;
}

/* A path is a series of namei calls. The old syscalls took one name. */
int walk(int dir, const char *path)
{
    if (!path)
        return dir;
    if (*path == '/')
        dir = ROOT_INODE;
    while (*path) {
        while (*path == '/')
            ++path;
        if (!*path)
            break;
        char part[NAME_BYTES + 1];
        int len = 0;
        while (*path && *path != '/') {
            if (len == NAME_BYTES)
                return -1;
            part[len++] = *path++;
        }
        part[len] = 0;
        if (len == 1 && part[0] == '.') {
            iget(dir);
            if (!(inode[I_FLAGS] & F_DIR))
                return -1;
            continue;
        }
        dir = namei(dir, part);
        if (dir < 0)
            return -1;
    }
    return dir;
}
