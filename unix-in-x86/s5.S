#include "kernel.inc"

.equ LAST_FD, FD_COUNT - 1

/* s5.s:dspinit. There is no display list for our serial console. */
fn dspinit
    ret
endfn dspinit

/* s5.s:movdsp. No PDP-7 display buffer to move. */
fn movdsp
    ret
endfn movdsp

/* s5.s:arg. x86's caller puts the argument on the stack. */
fn arg
    mov eax, [esp+4]
    ret
endfn arg

/* s5.s:argname. Find the name in the process's current directory. */
fn argname
    frame
    kcall arg, "dword ptr [ebp+8]"
    mov edx, [current]
    kcall walk, "dword ptr [edx+P_CWD]", eax
    unframe
endfn argname

/* s5.s:access. The seed disk has public reads and owner writes. */
fn inode_access
    frame
    xor eax, eax
    cmp dword ptr [ebp+8], 0
    je .Laccess_done
    mov edx, [current]
    mov edx, [edx+P_UID]
    test edx, edx
    js .Laccess_done
    cmp edx, [inode+I_UID*4]
    je .Laccess_done
    call error
.Laccess_done:
    unframe
endfn inode_access

/* s5.s:fget. Check the descriptor, then find its three-word entry. */
fn fget
    frame
    mov ebx, [ebp+8]
    kcall betwen, ebx, 0, LAST_FD
    test eax, eax
    jz .Lfget_done
    imul eax, ebx, 12
    add eax, [current]
    add eax, P_FILES
.Lfget_done:
    unframe
endfn fget

/* s5.s:fput. The pointer already names the entry in the process table. */
fn fput
    ret
endfn fput

/* s5.s:fassign. Give the caller the first unused descriptor. */
fn fassign
    frame
    xor ebx, ebx
.Lnext_fd:
    kcall fget, ebx
    test eax, eax
    jz .Lassign_halt
    cmp dword ptr [eax+F_INO], 0
    je .Lassign_fd
    inc ebx
    cmp ebx, FD_COUNT
    jb .Lnext_fd
    mov eax, -1
    jmp .Lassign_done
.Lassign_fd:
    mov edx, [ebp+8]
    mov [eax+F_INO], edx
    mov edx, [ebp+12]
    mov [eax+F_MODE], edx
    mov dword ptr [eax+F_OFFSET], 0
    kcall fput, eax
    mov eax, ebx
    jmp .Lassign_done
.Lassign_halt:
    call halt
.Lassign_done:
    unframe
endfn fassign

/* s5.s:dslot. Reuse an empty directory entry or extend into an empty slot. */
fn dslot
    frame
    mov esi, [inode+I_SIZE*4]
    shr esi, 3
    xor ebx, ebx
.Lscan_slot:
    cmp ebx, esi
    je .Lend_directory
    kcall dget, ebx
    cmp dword ptr [dnode], 0
    je .Lhave_slot
    inc ebx
    jmp .Lscan_slot
.Lend_directory:
    lea eax, [ebx*8]
    kcall pget, eax
    test eax, eax
    jz .Lslot_error
    kcall dget, ebx
    add dword ptr [inode+I_SIZE*4], DENT_WORDS
    call iput
.Lhave_slot:
    mov eax, ebx
    jmp .Lslot_done
.Lslot_error:
    call error
.Lslot_done:
    unframe
endfn dslot

/* s5.s:dskswap. An inline child leaves the parent in RAM. */
fn dskswap
    ret
endfn dskswap

/* s5.s:forall. Peek at a user's write buffer. */
fn forall
    mov ecx, [esp+8]
    cmp ecx, [esp+12]
    jge .Lforall_end
    mov edx, [esp+4]
    movzx eax, byte ptr [edx+ecx]
    ret
.Lforall_end:
    mov eax, -1
    ret
endfn forall

.section .note.GNU-stack,"",@progbits
