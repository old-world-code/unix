#include "kernel.h"

/* s2.s:.status. Find the directory, then find and read the inode in it. */
int sys_status(const char *dir, const char *name)
{
    dir = (const char *)arg((uintptr_t)dir);
    name = (const char *)arg((uintptr_t)name);
    int base = walk(current->cwd, dir);
    if (base < 0)
        return error();
    int ino = walk(base, name);
    if (ino < 0)
        return error();
    iget(ino);
    return sysexit(inode[I_FLAGS]);
}

/* s2.s:.setuid. Only the login process starts with a negative UID. */
int sys_setuid(int uid)
{
    if (current->uid >= 0)
        return error();
    current->uid = uid;
    return sysexit(0);
}

/* s2.s:.chdir. The current directory is an inode number, nothing more. */
int sys_chdir(const char *name)
{
    int ino = argname(name);
    if (ino < 0)
        return error();
    iget(ino);
    if (!(inode[I_FLAGS] & F_DIR))
        return error();
    current->cwd = ino;
    return okexit();
}

/* s2.s:.open. Look up the file, check it, then give it a descriptor. */
int sys_open(const char *name, int mode)
{
    name = (const char *)arg((uintptr_t)name);
    mode = arg((uintptr_t)mode);
    int ino = walk(current->cwd, name);
    if (ino < 0)
        return error();
    iget(ino);
    if (inode_access(mode) < 0 || (mode && inode[I_FLAGS] & F_DIR))
        return error();
    int fd = fassign(ino, mode);
    if (fd < 0)
        return error();
    return sysexit(fd);
}

/* s2.s:.close. The old code cleared f.flags. Zero ino frees our slot. */
int sys_close(int fd)
{
    struct File *file = finac(fd);
    if (!file)
        return -1;
    file->ino = 0;
    fput(file);
    return sysexit(0);
}

/* s2.s:exitrw. Advance the open file and save its new position. */
static int exitrw(struct File *file, int count)
{
    file->offset += count;
    iput();
    fput(file);
    return sysexit(count);
}

/* s2.s:.read. Devices branch away. Files and directories come from disk. */
int sys_read(int fd, void *out, int count)
{
    out = (void *)arg((uintptr_t)out);
    count = arg((uintptr_t)count);
    if (count < 0)
        return error();
    struct File *file = finac(fd);
    if (!file || file->mode)
        return error();
    if (inode[I_FLAGS] & F_DEVICE)
        return rttyi(out, count);
    if (!(inode[I_FLAGS] & F_DIR))
        return exitrw(file, iread(file->offset, out, count));

    /* The PDP returned raw eight-word dnodes. Give the caller their names. */
    if (!count)
        return 0;
    if (count < NAME_BYTES)
        return error();
    int offset = file->offset;
    while ((Word)offset < inode[I_SIZE]) {
        dget(offset / DENT_WORDS);
        offset += DENT_WORDS;
        if (dnode[0]) {
            dir_name(out);
            exitrw(file, offset - file->offset);
            return NAME_BYTES;
        }
    }
    exitrw(file, offset - file->offset);
    return 0;
}

/* s2.s:.write. Just like read, with a separate path for the tty. */
int sys_write(int fd, const void *in, int count)
{
    in = (const void *)arg((uintptr_t)in);
    count = arg((uintptr_t)count);
    if (count < 0)
        return error();
    struct File *file = finac(fd);
    if (!file || !file->mode)
        return error();
    if (inode[I_FLAGS] & F_DEVICE)
        return wttyo(in, count);
    return exitrw(file, iwrite(file->offset, in, count));
}

/* s2.s:.link. Give an existing inode another name in this directory. */
int sys_link(const char *dir, const char *name, const char *alias)
{
    dir = (const char *)arg((uintptr_t)dir);
    name = (const char *)arg((uintptr_t)name);
    alias = (const char *)arg((uintptr_t)alias);
    int len = 0;
    while (alias[len] && alias[len] != '/')
        ++len;
    if (alias[len] || !len || len > NAME_BYTES)
        return error();
    int from = walk(LINK_DIRECTORY, dir);
    if (from < 0)
        return error();
    int ino = walk(from, name);
    if (ino < 0 || walk(current->cwd, alias) >= 0)
        return error();
    if (inode_access(1) < 0 || dslot() < 0)
        return error();
    iget(ino);
    dir_set(ino, alias);
    --inode[I_LINKS];
    iput();
    dput();
    return okexit();
}

/* s2.s:.unlink. Clear the directory entry and drop the inode's link count. */
int sys_unlink(const char *name)
{
    name = (const char *)arg((uintptr_t)name);
    int ino = namei(current->cwd, name);
    if (ino < 0 || inode_access(1) < 0)
        return error();
    dnode[0] = 0;
    dput();
    iget(ino);
    ++inode[I_LINKS];
    iput();
    return sysexit(0);
}
