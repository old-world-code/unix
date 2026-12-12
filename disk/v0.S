#include "format.h"

.section .data
.balign 4
.globl disk_image
disk_image:

/* Each block here is 64 words. See pdp7/s8.s:sysdata, inode and dnode. */
.macro end_block number, size
    .org disk_image + (\number + 1) * BLOCK_WORDS * 4
.endm

.macro inode flags, block, size, ino, next=0, uid=0
    .ifndef links_\ino
        .set links_\ino, 0
    .endif
    .long \flags, \block, \next, 0, 0, 0, 0, 0, \uid, links_\ino, \size, \ino
.endm

/* Four name words, two ASCII bytes per word in this disk image. */
.macro dent ino, name
    .long \ino
    .set chars, 0
    .irpc c,\name
        .ascii "\c"
        .set chars, chars + 1
        .if !(chars & 1)
            .zero 2
        .endif
    .endr
    .if chars & 1
        .zero 3
    .endif
    .if chars > NAME_BYTES
        .error "directory name is longer than eight bytes"
    .endif
    .fill (NAME_BYTES - chars) / 2, 4, 0
    .long \ino, 0, 0
.endm

/* Names refer to inode numbers. "system" is a directory, not a PATH. */
.macro directories entry, next
    \entry 3, ..
    \entry 5, dd
    \entry 6, system
    \entry 13, init
    \entry 8, ttyin
    \entry 9, ttyout
    \entry 10, keyboard
    \entry 11, display
    \next 6
    \entry 12, password
    \entry 17, README
    \next 7, root_words
    \entry 3, ..
    \entry 7, ken
    \next 8, dd_words
    \entry 3, ..
    \entry 14, sh
    \entry 15, ls
    \entry 16, cat
    \entry 12, password
    \entry 17, README
    \entry 18, ln
    \entry 18, link
    \next 9
    \entry 18, li
    \entry 19, rm
    \next 10, system_words
    \entry 5, ..
    \entry 17, README
    \next 11, home_words
.endm

/* Count directory sizes and negative link counts before laying out inodes. */
.set directory_words, 0
.macro count_link ino, name
    .ifndef links_\ino
        .set links_\ino, 0
    .endif
    .set links_\ino, links_\ino - 1
    .set directory_words, directory_words + DENT_WORDS
.endm

.macro count_block number, size
    .ifnb \size
        .set \size, directory_words
        .set directory_words, 0
    .endif
.endm

    directories count_link, count_block

/* s.nxfblk, s.nfblks and the rest of the little superblock. */
    .long DISK_BLOCKS, 0
    end_block 0
    end_block 1

/* Five inodes fit in a block. Inode 3 is where the cold loader starts. */
    .zero 3 * INODE_WORDS * 4
    inode F_DIR, 6, root_words, 3, 7
    inode F_DIR, 6, root_words, 4, 7
    end_block 2
    inode F_DIR, 8, dd_words, 5
    inode F_DIR, 9, system_words, 6, 10
    inode F_DIR, 11, home_words, 7, 0, 1
    inode F_DEVICE, 0, 0, 8
    inode F_DEVICE, 0, 0, 9
    end_block 3
    inode F_DEVICE, 0, 0, 10
    inode F_DEVICE, 0, 0, 11
    inode 0, 12, (password_end - password) / 4, 12
    inode 0, 13, 1, 13
    inode 0, 14, 1, 14
    end_block 4
    inode 0, 15, 1, 15
    inode 0, 16, 1, 16
    inode 0, 17, (readme_end - readme) / 4, 17
    inode 0, 18, 1, 18
    inode 0, 19, 1, 19
    end_block 5

    directories dent, end_block

/* Text is one character per word. Programs have a one-word entry tag. */
password:
    .long 'k', 'e', 'n', ':', 'k', 'e', 'n', ':', 'k', 'e', 'n', ':', '1', 10
password_end:
    end_block 12
    .long 'I'
    end_block 13
    .long 'S'
    end_block 14
    .long 'L'
    end_block 15
    .long 'C'
    end_block 16
readme:
    .irpc c,"There are no pipes here yet. Try ls /system."
        .ascii "\c"
        .zero 3
    .endr
    .long 10
readme_end:
    end_block 17
    .long 'N'
    end_block 18
    .long 'R'
    end_block 19

.section .note.GNU-stack,"",@progbits
