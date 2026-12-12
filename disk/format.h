#ifndef UNIX_V0_DISK_FORMAT_H
#define UNIX_V0_DISK_FORMAT_H

/* The PDP-7 stores 18-bit words. Our RAM disk gives each word a 32-bit slot. */
#define BLOCK_WORDS 64
#define INODE_WORDS 12
#define INODES_PER_BLOCK 5
#define DENT_WORDS 8
#define NAME_BYTES 8
#define DISK_BLOCKS 20
#define ROOT_INODE 3
#define LINK_DIRECTORY 4
#define F_DIR 020
#define F_DEVICE 040
#define FD_COUNT 10
#define PROC_COUNT 10
#define READ_DISK 06000
#define WRITE_DISK 07000

/* The first and last words of the translated inode that we use. */
#define I_FLAGS 0
#define I_BLOCKS 1
#define I_UID 8
#define I_LINKS 9
#define I_SIZE 10
#define I_UNIQ 11

#endif
