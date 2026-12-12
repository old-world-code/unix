.intel_syntax noprefix
#include "userland.inc"

.section .rodata
cat_error_text: .ascii " ?\n"
cat_no_files: .ascii "no files\n"

.bss
.lcomm cat_inbuf, 128
.lcomm cat_outbuf, 128
.lcomm cat_ipt, 4
.lcomm cat_eipt, 4
.lcomm cat_noc, 4

.text
// cat.s:getc — refill the input buffer only when it is empty.
.type cat_getc, @function
cat_getc:
    .cfi_startproc
    mov ecx, [cat_ipt]
    cmp ecx, [cat_eipt]
    jl .Lcat_byte
    mov edx, [esp + 4]
    call3 sys_read, edx, "OFFSET cat_inbuf", 128
    mov [cat_eipt], eax
    mov DWORD PTR [cat_ipt], 0
    test eax, eax
    jle .Lcat_eof
    xor ecx, ecx
.Lcat_byte:
    movzx eax, BYTE PTR [cat_inbuf + ecx]
    inc ecx
    mov [cat_ipt], ecx
    ret
.Lcat_eof:
    mov eax, -1
    ret
    .cfi_endproc
.size cat_getc, . - cat_getc

// cat.s:putc — write the block when it fills.
.type cat_putc, @function
cat_putc:
    .cfi_startproc
    mov eax, [esp + 4]
    mov ecx, [cat_noc]
    mov [cat_outbuf + ecx], al
    inc ecx
    mov [cat_noc], ecx
    cmp ecx, 128
    jne .Lcat_put_return
    call3 sys_write, 1, "OFFSET cat_outbuf", ecx
    mov DWORD PTR [cat_noc], 0
.Lcat_put_return:
    ret
    .cfi_endproc
.size cat_putc, . - cat_putc

// cat.s:badfile
.type cat_badfile, @function
cat_badfile:
    .cfi_startproc
    mov eax, [esp + 4]
    mov ecx, eax
.Lcat_name_end:
    cmp BYTE PTR [ecx], 0
    je .Lcat_bad_write
    inc ecx
    jmp .Lcat_name_end
.Lcat_bad_write:
    sub ecx, eax
    call3 sys_write, 1, eax, ecx
    call3 sys_write, 1, "OFFSET cat_error_text", 3
    ret
    .cfi_endproc
.size cat_badfile, . - cat_badfile

// cat.s:nofiles
.type cat_nofiles, @function
cat_nofiles:
    .cfi_startproc
    call3 sys_write, 1, "OFFSET cat_no_files", 9
    call1 sys_exit, 0
    ret
    .cfi_endproc
.size cat_nofiles, . - cat_nofiles

// cat.s:done — write the last short block.
.type cat_done, @function
cat_done:
    .cfi_startproc
    mov ecx, [cat_noc]
    test ecx, ecx
    jz .Lcat_done_exit
    call3 sys_write, 1, "OFFSET cat_outbuf", ecx
.Lcat_done_exit:
    call1 sys_exit, 0
    ret
    .cfi_endproc
.size cat_done, . - cat_done

// cat.s:11–37 — open, get, put, close.
.globl cat_entry
.type cat_entry, @function
cat_entry:
    .cfi_startproc
    save ebp
    mov ebp, esp
    save ebx
    save esi
    save edi
    cmp DWORD PTR [ebp + 8], 1
    jne .Lcat_files
    call cat_nofiles
    jmp .Lcat_return
.Lcat_files:
    mov DWORD PTR [cat_noc], 0
    mov esi, 1
    mov edi, [ebp + 12]
.Lcat_next_file:
    cmp esi, [ebp + 8]
    jge .Lcat_finish
    call2 sys_open, "[edi + esi * 4]", 0
    test eax, eax
    js .Lcat_bad_file
    mov ebx, eax
    mov DWORD PTR [cat_ipt], 0
    mov DWORD PTR [cat_eipt], 0
.Lcat_copy:
    call1 cat_getc, ebx
    test eax, eax
    js .Lcat_close
    call1 cat_putc, eax
    jmp .Lcat_copy
.Lcat_close:
    call1 sys_close, ebx
    jmp .Lcat_advance
.Lcat_bad_file:
    call1 cat_badfile, "[edi + esi * 4]"
.Lcat_advance:
    inc esi
    jmp .Lcat_next_file
.Lcat_finish:
    call cat_done
.Lcat_return:
    restore edi
    restore esi
    restore ebx
    restore ebp
    ret
    .cfi_endproc
.size cat_entry, . - cat_entry

.section .note.GNU-stack,"",@progbits
