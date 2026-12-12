.intel_syntax noprefix
#include "userland.inc"

.section .rodata
ls_current: .asciz "."
ls_error_text: .ascii " ?\n"

.bss
.lcomm ls_names, 256 * 9
.lcomm ls_ndir, 4

.text
// ls.s:putc — the original packed two characters per word.
.type ls_putc, @function
ls_putc:
    .cfi_startproc
    lea eax, [esp + 4]
    call3 sys_write, 1, eax, 1
    ret
    .cfi_endproc
.size ls_putc, . - ls_putc

// ls.s:putfn
.type ls_putfn, @function
ls_putfn:
    .cfi_startproc
    save esi
    mov esi, [esp + 8]
.Lls_print_char:
    movzx eax, BYTE PTR [esi]
    test eax, eax
    jz .Lls_printed
    call1 ls_putc, eax
    inc esi
    jmp .Lls_print_char
.Lls_printed:
    restore esi
    ret
    .cfi_endproc
.size ls_putfn, . - ls_putfn

// ls.s:readdir — each entry carries the old eight-byte name.
.type ls_readdir, @function
ls_readdir:
    .cfi_startproc
    save ebx
    save esi
    save edi
    mov ebx, [esp + 16]
    xor esi, esi
    mov edi, OFFSET ls_names
.Lls_read_entry:
    cmp esi, 256
    je .Lls_read_end
    call3 sys_read, ebx, edi, 8
    cmp eax, 8
    jne .Lls_read_end
    inc esi
    add edi, 9
    jmp .Lls_read_entry
.Lls_read_end:
    mov [ls_ndir], esi
    restore edi
    restore esi
    restore ebx
    ret
    .cfi_endproc
.size ls_readdir, . - ls_readdir

// ls.s:findf — scan for the first remaining name.
.type ls_findf, @function
ls_findf:
    .cfi_startproc
    save esi
    save edi
    save ebx
    xor eax, eax
    mov ebx, OFFSET ls_names
    mov ecx, [ls_ndir]
.Lls_next_name:
    test ecx, ecx
    jz .Lls_found
    cmp BYTE PTR [ebx], 0
    je .Lls_skip_name
    test eax, eax
    jz .Lls_keep_name
    mov esi, ebx
    mov edi, eax
.Lls_compare:
    mov dl, [esi]
    cmp dl, [edi]
    jb .Lls_keep_name
    ja .Lls_skip_name
    test dl, dl
    jz .Lls_skip_name
    inc esi
    inc edi
    jmp .Lls_compare
.Lls_keep_name:
    mov eax, ebx
.Lls_skip_name:
    add ebx, 9
    dec ecx
    jmp .Lls_next_name
.Lls_found:
    restore ebx
    restore edi
    restore esi
    ret
    .cfi_endproc
.size ls_findf, . - ls_findf

// ls.s:badfile
.type ls_badfile, @function
ls_badfile:
    .cfi_startproc
    call1 ls_putfn, "[esp + 4]"
    call3 sys_write, 1, "OFFSET ls_error_text", 3
    ret
    .cfi_endproc
.size ls_badfile, . - ls_badfile

// ls.s:loop, done
.globl ls_entry
.type ls_entry, @function
ls_entry:
    .cfi_startproc
    save ebp
    mov ebp, esp
    save ebx
    save esi
    save edi
    mov esi, 1
.Lls_next_directory:
    mov edi, OFFSET ls_current
    cmp esi, [ebp + 8]
    jl .Lls_path_arg
    cmp esi, 1
    jne .Lls_done
    jmp .Lls_check_path
.Lls_path_arg:
    mov eax, [ebp + 12]
    mov edi, [eax + esi * 4]
.Lls_check_path:
    call2 sys_status, 0, edi
    test eax, eax
    js .Lls_bad_path
    test eax, 16
    jz .Lls_bad_path
    call2 sys_open, edi, 0
    test eax, eax
    js .Lls_bad_path
    mov ebx, eax
    call1 ls_readdir, ebx
    call1 sys_close, ebx
.Lls_print_name:
    call ls_findf
    test eax, eax
    jz .Lls_advance
    mov ebx, eax
    call1 ls_putfn, ebx
    call1 ls_putc, 10
    mov BYTE PTR [ebx], 0
    jmp .Lls_print_name
.Lls_bad_path:
    call1 ls_badfile, edi
.Lls_advance:
    inc esi
    jmp .Lls_next_directory
.Lls_done:
    call1 sys_exit, 0
    restore edi
    restore esi
    restore ebx
    restore ebp
    ret
    .cfi_endproc
.size ls_entry, . - ls_entry

.section .note.GNU-stack,"",@progbits
