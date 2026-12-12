#include "kernel.inc"

.bss
.balign 4
.globl dskbuf
dskbuf: .zero BLOCK_WORDS * 4
next_buf: .zero 4

.equ CACHE_WORDS, BLOCK_WORDS+1
.equ LAST_BLOCK, DISK_BLOCKS - 1
.data
.balign 4
dskaddr: .long -1
dskbs:
.rept 4
    .long -1
    .zero BLOCK_WORDS * 4
.endr

/* s4.s:betwen. Return one when low <= value <= high. */
fn betwen
    mov eax, [esp+4]
    xor edx, edx
    cmp eax, [esp+8]
    jl .Loutside
    cmp eax, [esp+12]
    setle dl
.Loutside:
    mov eax, edx
    ret
endfn betwen

/* s4.s:copy. Both memory regions are arrays of words. */
fn copy
    frame
    mov esi, [ebp+8]
    mov edi, [ebp+12]
    mov ecx, [ebp+16]
    cld
    rep movsd
    unframe
endfn copy

/* s4.s:laci. There are no inline PDP operands to fetch. */
fn laci
    ret
endfn laci

/* s4.s:dsktrans. The PDP DMA transfer becomes a copy in RAM. */
fn dsktrans
    frame
    call laci
    call laci
    call laci
    mov eax, [ebp+8]
    shl eax, 8
    add eax, offset disk_image
    cmp dword ptr [ebp+12], WRITE_DISK
    je .Lwrite_block
    kcall copy, eax, "offset dskbuf", BLOCK_WORDS
    jmp .Ltransfer_done
.Lwrite_block:
    kcall copy, "offset dskbuf", eax, BLOCK_WORDS
.Ltransfer_done:
    unframe
endfn dsktrans

/* s4.s:dskio. RAM blocks do without disk-head geometry. */
fn dskio
    frame
    mov eax, [ebp+8]
    mov [dskaddr], eax
    kcall dsktrans, eax, "dword ptr [ebp+12]"
    unframe
endfn dskio

/* s4.s:srcdbs. Search the four saved blocks. */
fn srcdbs
    mov eax, offset dskbs
    mov edx, [esp+4]
    mov ecx, 4
.Lsearch_buffer:
    cmp [eax], edx
    je .Lfound_buffer
    add eax, CACHE_WORDS * 4
    dec ecx
    jne .Lsearch_buffer
    xor eax, eax
.Lfound_buffer:
    ret
endfn srcdbs

/* s4.s:collapse. Save the current block in the next cache slot. */
fn collapse
    frame
    mov eax, [next_buf]
    inc dword ptr [next_buf]
    and eax, 3
    imul eax, CACHE_WORDS * 4
    add eax, offset dskbs
    mov edx, [dskaddr]
    mov [eax], edx
    add eax, 4
    kcall copy, "offset dskbuf", eax, BLOCK_WORDS
    unframe
endfn collapse

/* s4.s:dskrd. Use the active block and then the cache before doing I/O. */
fn dskrd
    frame
    mov ebx, [ebp+8]
    kcall betwen, ebx, 2, LAST_BLOCK
    test eax, eax
    jz .Lread_halt
    cmp ebx, [dskaddr]
    je .Lread_done
    mov [dskaddr], ebx
    kcall srcdbs, ebx
    test eax, eax
    jz .Lread_disk
    mov dword ptr [eax], -1
    add eax, 4
    kcall copy, eax, "offset dskbuf", BLOCK_WORDS
    jmp .Lread_cache
.Lread_disk:
    kcall dskio, ebx, READ_DISK
.Lread_cache:
    call collapse
    jmp .Lread_done
.Lread_halt:
    call halt
.Lread_done:
    unframe
endfn dskrd

/* s4.s:dskwr. Write dskbuf, then evict the stale saved copy. */
fn dskwr
    frame
    mov ebx, [ebp+8]
    kcall betwen, ebx, 2, LAST_BLOCK
    test eax, eax
    jz .Lwrite_halt
    kcall dskio, ebx, WRITE_DISK
    kcall srcdbs, ebx
    test eax, eax
    jz .Lwrite_cache
    mov dword ptr [eax], -1
.Lwrite_cache:
    call collapse
    jmp .Lwrite_done
.Lwrite_halt:
    call halt
.Lwrite_done:
    unframe
endfn dskwr

/* s4.s:halt. Let the platform stop at the fault. */
fn halt
    frame
    kcall platform_exit, 1
endfn halt
/* s4.s:getchar. The platform owns the input queue. */
fn ttygetchar
    frame
    call console_getc
    unframe
endfn ttygetchar

.section .note.GNU-stack,"",@progbits
