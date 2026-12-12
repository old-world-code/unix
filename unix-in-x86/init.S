.intel_syntax noprefix
#include "userland.inc"

.section .rodata
init_erase_line: .ascii "@\n"
init_erase_byte: .ascii "\b \b"
init_newline: .ascii "\n"
init_question: .ascii "?\n"
init_password_file: .asciz "password"
init_login_prompt: .ascii "\nlogin: "
init_password_prompt: .ascii "password: "
init_dd: .asciz "dd"
init_sh: .asciz "sh"
init_system: .asciz "system"
init_ttyin: .asciz "ttyin"
init_ttyout: .asciz "ttyout"
init_keyboard: .asciz "keyboard"
init_display: .asciz "display"

.bss
.lcomm init_password_block, 128
.lcomm init_tal, 4
.lcomm init_ebufp, 4

.text
// init.s:rline — @ starts over, # rubs out a character.
.type init_rline, @function
init_rline:
    .cfi_startproc
    save ebp
    mov ebp, esp
    save ebx
    save esi
    save edi
    reserve 4
    mov ebx, [ebp + 8]
    xor esi, esi
    mov edi, [ebp + 16]
.Linit_rchar:
    mov edx, esp
    call3 sys_read, 0, edx, 1
    cmp eax, 1
    jne .Linit_reof
    movzx eax, BYTE PTR [esp]
    cmp eax, 10
    je .Linit_rfinish
    cmp eax, 64
    je .Linit_rreset
    cmp eax, 35
    je .Linit_rremove
    cmp eax, 8
    je .Linit_rremove
    cmp eax, 127
    je .Linit_rremove
    mov ecx, [ebp + 12]
    dec ecx
    cmp esi, ecx
    jae .Linit_recho
    mov [ebx + esi], al
.Linit_recho:
    cmp esi, [ebp + 12]
    jae .Linit_rwrite
    inc esi
.Linit_rwrite:
    test edi, edi
    jz .Linit_rchar
    mov edx, esp
    call3 sys_write, 1, edx, 1
    jmp .Linit_rchar
.Linit_rreset:
    xor esi, esi
    test edi, edi
    jz .Linit_rchar
    call3 sys_write, 1, "OFFSET init_erase_line", 2
    jmp .Linit_rchar
.Linit_rremove:
    test esi, esi
    jz .Linit_rchar
    cmp esi, [ebp + 12]
    jae .Linit_rchar
    dec esi
    test edi, edi
    jz .Linit_rchar
    call3 sys_write, 1, "OFFSET init_erase_byte", 3
    jmp .Linit_rchar
.Linit_rfinish:
    cmp esi, [ebp + 12]
    jb .Linit_rterminate
    xor esi, esi
.Linit_rterminate:
    mov BYTE PTR [ebx + esi], 0
    call3 sys_write, 1, "OFFSET init_newline", 1
    mov eax, 1
    jmp .Linit_rreturn
.Linit_reof:
    xor eax, eax
.Linit_rreturn:
    release 4
    restore edi
    restore esi
    restore ebx
    restore ebp
    ret
    .cfi_endproc
.size init_rline, . - init_rline

// init.s:gchar — refill the password buffer when tal reaches the end.
.type init_gchar, @function
init_gchar:
    .cfi_startproc
    mov ecx, [init_tal]
    cmp ecx, [init_ebufp]
    jl .Linit_gbyte
    mov edx, [esp + 4]
    call3 sys_read, edx, "OFFSET init_password_block", 128
    mov [init_ebufp], eax
    mov DWORD PTR [init_tal], 0
    test eax, eax
    jle .Linit_geof
    xor ecx, ecx
.Linit_gbyte:
    movzx eax, BYTE PTR [init_password_block + ecx]
    inc ecx
    mov [init_tal], ecx
    ret
.Linit_geof:
    mov eax, -1
    ret
    .cfi_endproc
.size init_gchar, . - init_gchar

// init.s:gline — take one record from the password file.
.type init_gline, @function
init_gline:
    .cfi_startproc
    save ebp
    mov ebp, esp
    save ebx
    save esi
    mov ebx, [ebp + 12]
    xor esi, esi
.Linit_gchar:
    call1 init_gchar, "[ebp + 8]"
    test eax, eax
    js .Linit_glas_eof
    cmp eax, 10
    je .Linit_glas_finish
    mov ecx, [ebp + 16]
    dec ecx
    cmp esi, ecx
    jae .Linit_glas_next
    mov [ebx + esi], al
.Linit_glas_next:
    cmp esi, [ebp + 16]
    jae .Linit_gchar
    inc esi
    jmp .Linit_gchar
.Linit_glas_finish:
    cmp esi, [ebp + 16]
    jb .Linit_glas_terminate
    xor esi, esi
.Linit_glas_terminate:
    mov BYTE PTR [ebx + esi], 0
    mov eax, 1
    jmp .Linit_glas_return
.Linit_glas_eof:
    xor eax, eax
.Linit_glas_return:
    restore esi
    restore ebx
    restore ebp
    ret
    .cfi_endproc
.size init_gline, . - init_gline

// The PDP-7 compared through the colon. Split the fields here.
.type init_field, @function
init_field:
    .cfi_startproc
    mov eax, [esp + 4]
.Linit_field_next:
    cmp BYTE PTR [eax], 0
    je .Linit_field_missing
    cmp BYTE PTR [eax], ':'
    je .Linit_field_end
    inc eax
    jmp .Linit_field_next
.Linit_field_end:
    mov BYTE PTR [eax], 0
    inc eax
    ret
.Linit_field_missing:
    xor eax, eax
    ret
    .cfi_endproc
.size init_field, . - init_field

.type init_equal, @function
init_equal:
    .cfi_startproc
    mov eax, [esp + 4]
    mov ecx, [esp + 8]
.Linit_compare_next:
    mov dl, [eax]
    cmp dl, [ecx]
    jne .Linit_different
    test dl, dl
    jz .Linit_equal
    inc eax
    inc ecx
    jmp .Linit_compare_next
.Linit_equal:
    mov eax, 1
    ret
.Linit_different:
    xor eax, eax
    ret
    .cfi_endproc
.size init_equal, . - init_equal

// init.s:error — tell init that the line went away.
.type init_error, @function
init_error:
    .cfi_startproc
    call3 sys_write, 1, "OFFSET init_question", 2
    call1 sys_smes, 1
    call1 sys_exit, 1
    mov eax, 1
    ret
    .cfi_endproc
.size init_error, . - init_error

// init.s:boot — read the program, close it, jump to its entry.
.type init_boot, @function
init_boot:
    .cfi_startproc
    save ebp
    mov ebp, esp
    save ebx
    reserve 4
    mov edx, esp
    call3 sys_read, "[ebp + 8]", edx, 1
    mov ebx, eax
    call1 sys_close, "[ebp + 8]"
    cmp ebx, 1
    jne .Linit_bad_image
    cmp BYTE PTR [esp], 'S'
    jne .Linit_bad_image
    call sh_clear
    xor eax, eax
    jmp .Linit_boot_return
.Linit_bad_image:
    call init_error
.Linit_boot_return:
    release 4
    restore ebx
    restore ebp
    ret
    .cfi_endproc
.size init_boot, . - init_boot

// init.s:login — read the password file and step into the user's directory.
.type init_login, @function
init_login:
    .cfi_startproc
    save ebp
    mov ebp, esp
    save ebx
    save esi
    save edi
    reserve 204
    // input at ebp-112, record at ebp-212, the home directory pointer at -216.
    call1 sys_intrp, -1
    call2 sys_open, "OFFSET init_password_file", 0
    test eax, eax
    js .Linit_bad_login
    mov ebx, eax
    call3 sys_write, 1, "OFFSET init_login_prompt", 8
    lea edx, [ebp - 112]
    call3 init_rline, edx, 100, 1
    test eax, eax
    jz .Linit_login_eof
    mov DWORD PTR [init_tal], 0
    mov DWORD PTR [init_ebufp], 0
.Linit_record:
    lea edx, [ebp - 212]
    call3 init_gline, ebx, edx, 100
    test eax, eax
    jz .Linit_bad_record
    lea edx, [ebp - 212]
    call1 init_field, edx
    test eax, eax
    jz .Linit_record
    mov esi, eax
    lea ecx, [ebp - 212]
    lea edx, [ebp - 112]
    call2 init_equal, ecx, edx
    test eax, eax
    jz .Linit_record
    call1 init_field, esi
    test eax, eax
    jz .Linit_bad_record
    mov [ebp - 216], eax
    call1 init_field, eax
    test eax, eax
    jz .Linit_bad_record
    mov edi, eax
    cmp BYTE PTR [esi], 0
    je .Linit_new_uid
    call3 sys_write, 1, "OFFSET init_password_prompt", 10
    lea edx, [ebp - 112]
    call3 init_rline, edx, 100, 0
    test eax, eax
    jz .Linit_login_eof
    lea edx, [ebp - 112]
    call2 init_equal, esi, edx
    test eax, eax
    jz .Linit_bad_record
.Linit_new_uid:
    xor ecx, ecx
.Linit_uid_digit:
    movzx eax, BYTE PTR [edi]
    sub eax, '0'
    cmp eax, 7
    ja .Linit_uid_ready
    shl ecx, 3
    or ecx, eax
    and ecx, 0x3ffff
    inc edi
    jmp .Linit_uid_digit
.Linit_uid_ready:
    call1 sys_setuid, ecx
    call1 sys_chdir, "OFFSET init_dd"
    test eax, eax
    jne .Linit_bad_record
    call1 sys_chdir, "[ebp - 216]"
    test eax, eax
    jne .Linit_bad_record
    call1 sys_close, ebx
    call2 sys_open, "OFFSET init_sh", 0
    test eax, eax
    jns .Linit_shell
    call3 sys_link, "OFFSET init_system", "OFFSET init_sh", "OFFSET init_sh"
    test eax, eax
    js .Linit_bad_login
    call2 sys_open, "OFFSET init_sh", 0
    mov ebx, eax
    call1 sys_unlink, "OFFSET init_sh"
    mov eax, ebx
    test eax, eax
    js .Linit_bad_login
.Linit_shell:
    call1 init_boot, eax
    jmp .Linit_login_return
.Linit_login_eof:
    call1 sys_close, ebx
    call1 sys_exit, 0
    xor eax, eax
    jmp .Linit_login_return
.Linit_bad_record:
    call1 sys_close, ebx
.Linit_bad_login:
    call init_error
.Linit_login_return:
    release 204
    restore edi
    restore esi
    restore ebx
    restore ebp
    ret
    .cfi_endproc
.size init_login, . - init_login

// init.s:init1 — fork the Teletype session. Our child runs right here.
.type init_init1, @function
init_init1:
    .cfi_startproc
    call sys_fork
    test eax, eax
    js .Linit1_fork_error
    call2 sys_open, "OFFSET init_ttyin", 0
    call2 sys_open, "OFFSET init_ttyout", 1
    call init_login
    ret
.Linit1_fork_error:
    xor eax, eax
    ret
    .cfi_endproc
.size init_init1, . - init_init1

// init.s:init2 — the other line was a 340 display and keyboard.
.type init_init2, @function
init_init2:
    .cfi_startproc
    call sys_fork
    test eax, eax
    js .Linit2_return
    call2 sys_open, "OFFSET init_keyboard", 0
    call2 sys_open, "OFFSET init_display", 1
    // There is no graphics login on this machine.
    call1 sys_exit, 0
.Linit2_return:
    ret
    .cfi_endproc
.size init_init2, . - init_init2

// init.s:3–16 — start the two lines, then reap and restart the tty on error.
.globl init_entry
.type init_entry, @function
init_entry:
    .cfi_startproc
    save ebx
    call1 sys_intrp, -1
    call init_init1
    mov ebx, eax
    call init_init2
.Linit_reap:
    call sys_rmes
    test ebx, ebx
    jz .Linit_return
    call init_init1
    mov ebx, eax
    jmp .Linit_reap
.Linit_return:
    restore ebx
    ret
    .cfi_endproc
.size init_entry, . - init_entry

.section .note.GNU-stack,"",@progbits
