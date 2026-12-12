.intel_syntax noprefix
#include "userland.inc"

.section .rodata
ln_space: .ascii " "
ln_question: .ascii "?\n"
ln_bad_name: .ascii " ?\n"
ln_system: .asciz "system"

.text
.type ln_putname, @function
ln_putname:
    .cfi_startproc
    mov eax, [esp + 4]
    mov ecx, eax
.Lln_name_end:
    cmp BYTE PTR [ecx], 0
    je .Lln_put
    inc ecx
    jmp .Lln_name_end
.Lln_put:
    sub ecx, eax
    call3 sys_write, 1, eax, ecx
    ret
    .cfi_endproc
.size ln_putname, . - ln_putname

// ln.s:error
.type ln_error, @function
ln_error:
    .cfi_startproc
    call3 sys_write, 1, "OFFSET ln_question", 2
    ret
    .cfi_endproc
.size ln_error, . - ln_error

// ln.s:dlink — give one inode a new name.
.type ln_dlink, @function
ln_dlink:
    .cfi_startproc
    save ebp
    mov ebp, esp
    call3 sys_link, "[ebp + 8]", "[ebp + 12]", "[ebp + 16]"
    test eax, eax
    jns .Lln_dlink_return
    call1 ln_putname, "[ebp + 8]"
    call3 sys_write, 1, "OFFSET ln_space", 1
    call1 ln_putname, "[ebp + 12]"
    call3 sys_write, 1, "OFFSET ln_space", 1
    call1 ln_putname, "[ebp + 16]"
    call3 sys_write, 1, "OFFSET ln_bad_name", 3
.Lln_dlink_return:
    restore ebp
    ret
    .cfi_endproc
.size ln_dlink, . - ln_dlink

// ln.s:clink, arg1, arg2, arg3 — link has three ways to supply the names.
.type ln_clink, @function
ln_clink:
    .cfi_startproc
    mov eax, [esp + 4]
    mov ecx, [esp + 8]
    cmp eax, 2
    je .Lln_arg1
    cmp eax, 3
    je .Lln_arg2
    cmp eax, 4
    je .Lln_arg3
    call ln_error
    ret
.Lln_arg1:
    call3 ln_dlink, "OFFSET ln_system", "[ecx + 4]", "[ecx + 4]"
    ret
.Lln_arg2:
    call3 ln_dlink, "[ecx + 4]", "[ecx + 8]", "[ecx + 8]"
    ret
.Lln_arg3:
    call3 ln_dlink, "[ecx + 4]", "[ecx + 8]", "[ecx + 12]"
    ret
    .cfi_endproc
.size ln_clink, . - ln_clink

// ln.s:3–36 — ln and link are names for the same program.
.globl ln_entry
.type ln_entry, @function
ln_entry:
    .cfi_startproc
    save ebp
    mov ebp, esp
    save ebx
    save esi
    save edi
    mov edi, [ebp + 12]
    mov eax, [edi]
    mov edx, eax
.Lln_basename:
    cmp BYTE PTR [edx], 0
    je .Lln_basename_ready
    cmp BYTE PTR [edx], '/'
    jne .Lln_basename_next
    lea eax, [edx + 1]
.Lln_basename_next:
    inc edx
    jmp .Lln_basename
.Lln_basename_ready:
    cmp DWORD PTR [ebp + 8], 2
    jl .Lln_entry_error
    cmp BYTE PTR [eax], 'l'
    jne .Lln_list
    cmp BYTE PTR [eax + 1], 'i'
    jne .Lln_list
    call2 ln_clink, "[ebp + 8]", edi
    jmp .Lln_exit
.Lln_entry_error:
    call ln_error
    jmp .Lln_exit
.Lln_list:
    mov esi, 2
.Lln_loop:  // ln.s:loop
    cmp esi, [ebp + 8]
    jge .Lln_exit
    mov ebx, [edi + esi * 4]
    call3 sys_link, "[edi + 4]", ebx, ebx
    test eax, eax
    jns .Lln_next_file
    call1 ln_putname, ebx
    call3 sys_write, 1, "OFFSET ln_bad_name", 3
.Lln_next_file:
    inc esi
    jmp .Lln_loop
.Lln_exit:
    call1 sys_exit, 0
    restore edi
    restore esi
    restore ebx
    restore ebp
    ret
    .cfi_endproc
.size ln_entry, . - ln_entry

.section .note.GNU-stack,"",@progbits
