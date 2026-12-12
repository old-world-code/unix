.intel_syntax noprefix
#include "userland.inc"

.section .rodata
rm_bad_name: .ascii " ?\n"

.text
// rm.s:7–25 — drop each name, leaving the inode to the kernel.
.globl rm_entry
.type rm_entry, @function
rm_entry:
    .cfi_startproc
    save ebp
    mov ebp, esp
    save ebx
    save esi
    save edi
    mov edi, [ebp + 12]
    mov esi, 1
.Lrm_next_file:
    cmp esi, [ebp + 8]
    jge .Lrm_exit
    mov ebx, [edi + esi * 4]
    call1 sys_unlink, ebx
    test eax, eax
    jns .Lrm_advance
    mov ecx, ebx
.Lrm_name_end:
    cmp BYTE PTR [ecx], 0
    je .Lrm_write
    inc ecx
    jmp .Lrm_name_end
.Lrm_write:
    sub ecx, ebx
    call3 sys_write, 1, ebx, ecx
    call3 sys_write, 1, "OFFSET rm_bad_name", 3
.Lrm_advance:
    inc esi
    jmp .Lrm_next_file
.Lrm_exit:
    call1 sys_exit, 0
    restore edi
    restore esi
    restore ebx
    restore ebp
    ret
    .cfi_endproc
.size rm_entry, . - rm_entry

.section .note.GNU-stack,"",@progbits
