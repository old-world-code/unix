#ifndef UNIX_V0_KERNEL_H
#define UNIX_V0_KERNEL_H

#include <stdint.h>

#include "../disk/format.h"
#include "../platform/platform.h"

typedef unsigned int Word;

struct File {
    int ino;
    int mode;
    int offset;
};

struct Process {
    int pid;
    int uid;
    int cwd;
    int intrp;
    int message;
    struct File files[FD_COUNT];
};

extern struct Process *current;
extern struct Process ulist[PROC_COUNT];
extern Word disk_image[][BLOCK_WORDS];
extern Word dskbuf[BLOCK_WORDS];
extern Word sysdata[15];
extern Word inode[INODE_WORDS];
extern Word dnode[DENT_WORDS];

void init_entry(void);
void orig(void);
void coldentry(void);
void dspinit(void);
void movdsp(void);
void copy(const Word *src, Word *dst, int count);
int betwen(int value, int low, int high);
void dskio(int block, int direction);
void dsktrans(int block, int direction);
void dskrd(int block);
void dskwr(int block);
_Noreturn void halt(void);
void iget(int ino);
void iput(void);
void dget(int slot);
void dput(void);
int namei(int dir, const char *name);
uintptr_t arg(uintptr_t value);
int argname(const char *name);
int pget(int offset);
int iread(int offset, void *out, int count);
int iwrite(int offset, const void *in, int count);
int dslot(void);
void dir_name(char name[NAME_BYTES]);
void dir_set(int ino, const char *name);
int walk(int dir, const char *path);
struct File *fget(int fd);
struct File *finac(int fd);
void fput(struct File *file);
int fassign(int ino, int mode);
int inode_access(int mode);
int error(void);
int okexit(void);
int sysexit(int result);
void swap(void);
void dskswap(void);
void chkint(void);
int ttygetchar(void);
int forall(const unsigned char *data, int offset, int count);
void putcr(void);
int rttyi(char *out, int count);
int wttyo(const char *in, int count);

int sys_intrp(int flag);
int sys_setuid(int uid);
int sys_status(const char *dir, const char *name);
int sys_open(const char *name, int mode);
int sys_close(int fd);
int sys_read(int fd, void *out, int count);
int sys_write(int fd, const void *in, int count);
int sys_link(const char *dir, const char *name, const char *alias);
int sys_unlink(const char *name);
int sys_chdir(const char *name);
int sys_fork(void);
int sys_smes(int pid);
int sys_rmes(void);
int sys_exit(int status);

#endif
