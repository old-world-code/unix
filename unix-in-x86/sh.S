.intel_syntax noprefix
#include "userland.inc"

.section .rodata
sh_prompt: .ascii "@ "
sh_erase_line: .ascii "@\n"
sh_erase_byte: .ascii "\b \b"
sh_newline: .ascii "\n"
sh_question: .ascii "?\n"
sh_system: .asciz "system"

.bss
.lcomm sh_lineb, 256
.lcomm sh_cursor, 4
.lcomm sh_args, 16 * 4
.lcomm sh_narg, 4

.text
// sh.s:getcha — read one ASCII byte instead of unpacking 9-bit pairs.
.type sh_getcha, @function
sh_getcha:
    .cfi_startproc
    reserve 4
    mov edx, esp
    call3 sys_read, 0, edx, 1
    cmp eax, 1
    jne .Lsh_char_eof
    movzx eax, BYTE PTR [esp]
    jmp .Lsh_char_return
.Lsh_char_eof:
    mov eax, -1
.Lsh_char_return:
    release 4
    ret
    .cfi_endproc
.size sh_getcha, . - sh_getcha

// sh.s:rline — keep the old # and @ editing keys.
.type sh_rline, @function
sh_rline:
    .cfi_startproc
    save esi
    reserve 4
    xor esi, esi
.Lsh_read_char:
    call sh_getcha
    test eax, eax
    js .Lsh_read_eof
    cmp eax, 10
    je .Lsh_read_finish
    cmp eax, 64
    je .Lsh_reset_line
    cmp eax, 35
    je .Lsh_remove_char
    cmp eax, 8
    je .Lsh_remove_char
    cmp eax, 127
    je .Lsh_remove_char
    cmp esi, 255
    jae .Lsh_echo_char
    mov [sh_lineb + esi], al
.Lsh_echo_char:
    cmp esi, 256
    jae .Lsh_echo
    inc esi
.Lsh_echo:
    mov [esp], al
    mov edx, esp
    call3 sys_write, 1, edx, 1
    jmp .Lsh_read_char
.Lsh_reset_line:
    xor esi, esi
    call3 sys_write, 1, "OFFSET sh_erase_line", 2
    jmp .Lsh_read_char
.Lsh_remove_char:
    test esi, esi
    jz .Lsh_read_char
    cmp esi, 256
    jae .Lsh_read_char
    dec esi
    call3 sys_write, 1, "OFFSET sh_erase_byte", 3
    jmp .Lsh_read_char
.Lsh_read_finish:
    cmp esi, 256
    jb .Lsh_terminate
    xor esi, esi
.Lsh_terminate:
    mov BYTE PTR [sh_lineb + esi], 0
    call3 sys_write, 1, "OFFSET sh_newline", 1
    mov DWORD PTR [sh_cursor], OFFSET sh_lineb
    mov eax, 1
    jmp .Lsh_read_return
.Lsh_read_eof:
    xor eax, eax
.Lsh_read_return:
    release 4
    restore esi
    ret
    .cfi_endproc
.size sh_rline, . - sh_rline

// sh.s:get — move the cursor instead of using an index register.
.type sh_get, @function
sh_get:
    .cfi_startproc
    mov ecx, [sh_cursor]
    movzx eax, BYTE PTR [ecx]
    inc ecx
    mov [sh_cursor], ecx
    ret
    .cfi_endproc
.size sh_get, . - sh_get

// sh.s:checkdlm — the characters that end a word.
.type sh_checkdlm, @function
sh_checkdlm:
    .cfi_startproc
    mov ecx, [esp + 4]
    mov eax, 1
    test ecx, ecx
    jz .Lsh_check_return
    cmp ecx, 32
    je .Lsh_check_return
    cmp ecx, 9
    je .Lsh_check_return
    cmp ecx, 59
    je .Lsh_check_return
    cmp ecx, 38
    je .Lsh_check_return
    xor eax, eax
.Lsh_check_return:
    ret
    .cfi_endproc
.size sh_checkdlm, . - sh_checkdlm

// sh.s:getparm — save an argument, then hand its delimiter back.
.type sh_getparm, @function
sh_getparm:
    .cfi_startproc
    save ebx
    mov eax, [sh_cursor]
    dec eax
    mov ecx, [sh_narg]
    mov [sh_args + ecx * 4], eax
    inc ecx
    mov [sh_narg], ecx
.Lsh_parm_char:
    call sh_get
    mov ebx, eax
    call1 sh_checkdlm, eax
    test eax, eax
    jz .Lsh_parm_char
    mov ecx, [sh_cursor]
    mov BYTE PTR [ecx - 1], 0
    mov eax, ebx
    restore ebx
    ret
    .cfi_endproc
.size sh_getparm, . - sh_getparm

// sh.s:getcom — one command at a time.
.type sh_getcom, @function
sh_getcom:
    .cfi_startproc
    mov DWORD PTR [sh_narg], 0
.Lsh_get_more:
    call sh_get
.Lsh_get_com:
    test eax, eax
    jz .Lsh_com_return
    cmp eax, 59
    je .Lsh_com_return
    cmp eax, 38
    je .Lsh_com_return
    cmp eax, 32
    je .Lsh_get_more
    cmp eax, 9
    je .Lsh_get_more
    cmp DWORD PTR [sh_narg], 16
    je .Lsh_com_overflow
    call sh_getparm
    jmp .Lsh_get_com
.Lsh_com_overflow:
    mov eax, -1
.Lsh_com_return:
    ret
    .cfi_endproc
.size sh_getcom, . - sh_getcom

// sh.s:comerr
.type sh_comerr, @function
sh_comerr:
    .cfi_startproc
    call3 sys_write, 1, "OFFSET sh_question", 2
    ret
    .cfi_endproc
.size sh_comerr, . - sh_comerr

// sh.s:cherr — name the directory that stopped ch.
.type sh_cherr, @function
sh_cherr:
    .cfi_startproc
    mov eax, [esp + 4]
    mov ecx, eax
.Lsh_ch_name_end:
    cmp BYTE PTR [ecx], 0
    je .Lsh_ch_write
    inc ecx
    jmp .Lsh_ch_name_end
.Lsh_ch_write:
    sub ecx, eax
    call3 sys_write, 1, eax, ecx
    call sh_comerr
    ret
    .cfi_endproc
.size sh_cherr, . - sh_cherr

// sh.s:doch — ch does each chdir in turn.
.type sh_doch, @function
sh_doch:
    .cfi_startproc
    save ebx
    mov ebx, 1
.Lsh_ch_next:
    cmp ebx, [sh_narg]
    jge .Lsh_ch_return
    call1 sys_chdir, "[sh_args + ebx * 4]"
    test eax, eax
    js .Lsh_ch_error
    inc ebx
    jmp .Lsh_ch_next
.Lsh_ch_error:
    call1 sh_cherr, "[sh_args + ebx * 4]"
.Lsh_ch_return:
    restore ebx
    ret
    .cfi_endproc
.size sh_doch, . - sh_doch

// sh.s:boot — read in the new program, close the file, then jump.
.type sh_boot, @function
sh_boot:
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
    jne .Lsh_bad_image
    cmp BYTE PTR [esp], 'L'
    je .Lsh_start_ls
    cmp BYTE PTR [esp], 'C'
    je .Lsh_start_cat
    cmp BYTE PTR [esp], 'N'
    je .Lsh_start_ln
    cmp BYTE PTR [esp], 'R'
    je .Lsh_start_rm
.Lsh_bad_image:
    call sh_comerr
    call1 sys_exit, 1
    jmp .Lsh_boot_return
.Lsh_start_ls:
    call2 ls_entry, [sh_narg], "OFFSET sh_args"
    jmp .Lsh_boot_return
.Lsh_start_cat:
    call2 cat_entry, [sh_narg], "OFFSET sh_args"
    jmp .Lsh_boot_return
.Lsh_start_ln:
    call2 ln_entry, [sh_narg], "OFFSET sh_args"
    jmp .Lsh_boot_return
.Lsh_start_rm:
    call2 rm_entry, [sh_narg], "OFFSET sh_args"
.Lsh_boot_return:
    release 4
    restore ebx
    restore ebp
    ret
    .cfi_endproc
.size sh_boot, . - sh_boot

// sh.s:loadcom — borrow a link from system if opening here fails.
.type sh_loadcom, @function
sh_loadcom:
    .cfi_startproc
    save ebx
    call2 sys_open, [sh_args], 0
    test eax, eax
    jns .Lsh_image_ready
    call3 sys_link, "OFFSET sh_system", [sh_args], [sh_args]
    test eax, eax
    jnz .Lsh_load_error
    call2 sys_open, [sh_args], 0
    mov ebx, eax
    call1 sys_unlink, [sh_args]
    mov eax, ebx
    test eax, eax
    jns .Lsh_image_ready
.Lsh_load_error:
    mov eax, [sh_args]
    mov ecx, eax
.Lsh_name_end:
    cmp BYTE PTR [ecx], 0
    je .Lsh_write_name
    inc ecx
    jmp .Lsh_name_end
.Lsh_write_name:
    sub ecx, eax
    call3 sys_write, 1, eax, ecx
    call sh_comerr
    call1 sys_exit, 1
    jmp .Lsh_load_return
.Lsh_image_ready:
    call1 sh_boot, eax
.Lsh_load_return:
    restore ebx
    ret
    .cfi_endproc
.size sh_loadcom, . - sh_loadcom

// sh.s:lgout — EOF tells init the session is done.
.type sh_lgout, @function
sh_lgout:
    .cfi_startproc
    call1 sys_smes, 1
    call1 sys_exit, 0
    ret
    .cfi_endproc
.size sh_lgout, . - sh_lgout

// sh.s:shell1 — go straight to the next command after a semicolon.
.type sh_shell1, @function
sh_shell1:
    .cfi_startproc
    save ebx
    save esi
.Lsh_next_command:
    call sh_getcom
    mov ebx, eax
    test eax, eax
    js .Lsh_too_many_args
    cmp DWORD PTR [sh_narg], 0
    je .Lsh_command_done
    mov eax, [sh_args]
    cmp BYTE PTR [eax], 'c'
    jne .Lsh_fork_command
    cmp BYTE PTR [eax + 1], 'h'
    jne .Lsh_fork_command
    cmp BYTE PTR [eax + 2], 0
    jne .Lsh_fork_command
    call sh_doch
    jmp .Lsh_command_done
.Lsh_fork_command:
    call sys_fork
    test eax, eax
    js .Lsh_fork_error
    mov esi, eax
    call sh_loadcom
    cmp ebx, 38
    je .Lsh_command_done
    call1 sys_smes, esi
.Lsh_command_done:
    // sh.s:comretrn
    test ebx, ebx
    jnz .Lsh_next_command
    jmp .Lsh_shell1_return
.Lsh_fork_error:
    call sh_comerr
    jmp .Lsh_command_done
.Lsh_too_many_args:
    call sh_comerr
.Lsh_shell1_return:
    restore esi
    restore ebx
    ret
    .cfi_endproc
.size sh_shell1, . - sh_shell1

// sh.s:shell — each new line gets the @ prompt.
.type sh_shell, @function
sh_shell:
    .cfi_startproc
.Lsh_prompt:
    call3 sys_write, 1, "OFFSET sh_prompt", 2
    call sh_rline
    test eax, eax
    jz .Lsh_logout
    call sh_shell1
    jmp .Lsh_prompt
.Lsh_logout:
    call sh_lgout
    ret
    .cfi_endproc
.size sh_shell, . - sh_shell

// sh.s:clear — the old entry jumps round the memory-clearing trampoline.
.globl sh_clear
.type sh_clear, @function
sh_clear:
    .cfi_startproc
    call sh_shell
    ret
    .cfi_endproc
.size sh_clear, . - sh_clear

.section .note.GNU-stack,"",@progbits
