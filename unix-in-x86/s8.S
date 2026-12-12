#include "kernel.inc"

.bss
.balign 4
.globl sysdata
sysdata: .zero 15 * 4
.globl init_image
init_image: .zero 4096

.section .rodata
init_name: .asciz "init"

/* s8.s:coldentry. Start the display, read block zero, and load init. */
fn coldentry
    frame
    call dspinit
    call movdsp
    kcall dskio, 0, READ_DISK
    kcall copy, "offset dskbuf", "offset sysdata", 15
    kcall namei, ROOT_INODE, "offset init_name"
    test eax, eax
    js .Lcold_halt
    kcall iget, eax
    kcall iread, 0, "offset init_image", 4096
    cmp eax, 1
    jne .Lcold_halt
    cmp byte ptr [init_image], 'I'
    jne .Lcold_halt

    /* The old code jumps to word 4096. We jump into the compiled init. */
    call init_entry
    jmp .Lcold_done
.Lcold_halt:
    call halt
.Lcold_done:
    unframe
endfn coldentry
.section .note.GNU-stack,"",@progbits
