#include "kernel.inc"

.data
.balign 4
.globl ulist
ulist:
    .long 1, -1, ROOT_INODE, 1, 0
    .zero FD_COUNT * 12 + (PROC_COUNT-1) * P_SIZE
.globl current
current: .long ulist
uniqpid: .long 1

/* s3.s:searchu. Walk the process slots and compare PIDs. */
fn searchu
    mov edx, [esp+4]
    mov ecx, PROC_COUNT
    mov eax, offset ulist
.Lsearch_process:
    cmp [eax+P_PID], edx
    je .Lprocess_match
    add eax, P_SIZE
    dec ecx
    jnz .Lsearch_process
    xor eax, eax
.Lprocess_match:
    ret
endfn searchu

/* s3.s:lookfor. An unused slot has PID zero in this table. */
fn lookfor
    frame
    kcall searchu, 0
    unframe
endfn lookfor

/* s3.s:.fork. Copy the live process slot, then run the child inline. */
fn sys_fork
    frame
    call lookfor
    test eax, eax
    jz .Lfork_fail
    mov ebx, eax
    call dskswap
    kcall copy, "dword ptr [current]", ebx, "P_SIZE / 4"
    mov [current], ebx
    mov eax, [uniqpid]
    inc eax
    mov [uniqpid], eax
    mov [ebx+P_PID], eax
    mov dword ptr [ebx+P_MESSAGE], 0
    mov dword ptr [ebx+P_INTRP], 0
    kcall sysexit, eax
    jmp .Lfork_done
.Lfork_fail:
    call error
.Lfork_done:
    unframe
endfn sys_fork

/* s3.s:awake. The parent is already ready in this inline run. */
fn awake
    ret
endfn awake

/* s3.s:.exit. Release the child's slot and report its PID to the parent. */
fn sys_exit
    frame
    mov eax, [current]
    cmp eax, offset ulist
    je .Lexit_status
    call awake
    mov eax, [current]
    mov ebx, [eax+P_PID]
    mov dword ptr [eax+P_PID], 0
    call swap
    mov eax, [current]
    mov [eax+P_MESSAGE], ebx
.Lexit_status:
    kcall sysexit, "dword ptr [ebp+8]"
    unframe
endfn sys_exit

/* s3.s:.rmes. Take the pending completion message. */
fn sys_rmes
    frame
    call awake
    mov eax, [current]
    mov edx, [eax+P_MESSAGE]
    mov dword ptr [eax+P_MESSAGE], 0
    kcall sysexit, edx
    unframe
endfn sys_rmes

/* s3.s:.smes. Deliver to a live process if it hasn't exited yet. */
fn sys_smes
    frame
    mov eax, [ebp+8]
    test eax, eax
    jle .Lsmes_done
    kcall searchu, eax
    test eax, eax
    jz .Lsmes_done
    mov edx, [current]
    mov edx, [edx+P_PID]
    mov [eax+P_MESSAGE], edx
.Lsmes_done:
    kcall sysexit, 0
    unframe
endfn sys_smes

/* s3.s:error. Return the old all-ones accumulator on failure. */
fn error
    frame
    kcall sysexit, -1
    unframe
endfn error

/* s3.s:chkint1. Check before touching the console. */
fn chkint1
    frame
    call chkint
    unframe
endfn chkint1

/* s3.s:passone. Return a single character to the data buffer. */
fn passone
    frame
    mov eax, [ebp+12]
    test eax, eax
    js .Lpassone_empty
    mov edx, [ebp+8]
    mov [edx], al
    kcall sysexit, 1
    jmp .Lpassone_done
.Lpassone_empty:
    call okexit
.Lpassone_done:
    unframe
endfn passone

/* s3.s:rttyi. Ask the serial line for a character. */
fn rttyi
    frame
    call chkint1
    cmp dword ptr [ebp+12], 0
    jz .Lread_empty
    call ttygetchar
    kcall passone, "dword ptr [ebp+8]", eax
    jmp .Ltty_read_done
.Lread_empty:
    call okexit
.Ltty_read_done:
    unframe
endfn rttyi

/* s3.s:wttyo. Work through the user's write buffer. */
fn wttyo
    frame
    call chkint1
    mov edi, [ebp+8]
    mov esi, [ebp+12]
    xor ebx, ebx
.Ldevice_write:
    kcall forall, edi, ebx, esi
    test eax, eax
    js .Ldevice_write_done
    kcall console_putc, eax
    cmp byte ptr [edi+ebx], 10
    jne .Ldevice_write_next
    call putcr
.Ldevice_write_next:
    inc ebx
    jmp .Ldevice_write
.Ldevice_write_done:
    kcall sysexit, esi
    unframe
endfn wttyo

.section .note.GNU-stack,"",@progbits
