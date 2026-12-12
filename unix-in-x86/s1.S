#include "kernel.inc"

/* s1.s:orig + 0100. The entry lives at octal 100 on the PDP-7. */
fn orig
    frame
    call coldentry
    unframe
endfn orig

/* s1.s:chkint. No PDP-7 console interrupt here. */
fn chkint
    ret
endfn chkint

/* s1.s:sysexit. Check interrupts, then return the accumulator. */
fn sysexit
    frame
    call chkint
    mov eax, [ebp+8]
    unframe
endfn sysexit

/* s1.s:okexit. Clear the accumulator before the ordinary return. */
fn okexit
    frame
    kcall sysexit, 0
    unframe
endfn okexit

/* s1.s:.intrp. Remember the process's console interrupt preference. */
fn sys_intrp
    frame
    mov eax, [current]
    mov edx, [ebp+8]
    mov [eax+P_INTRP], edx
    call okexit
    unframe
endfn sys_intrp

/* s1.s:swap. The parent's process slot is the one before the child. */
fn swap
    cmp dword ptr [current], offset ulist
    je .Lswap_done
    sub dword ptr [current], P_SIZE
.Lswap_done:
    ret
endfn swap

.section .note.GNU-stack,"",@progbits
