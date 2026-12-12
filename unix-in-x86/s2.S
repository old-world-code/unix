#include "kernel.inc"

/* s2.s:.status. Look in the requested directory before loading the inode. */
fn sys_status
    frame
    kcall arg, "dword ptr [ebp+8]"
    mov ebx, eax
    kcall arg, "dword ptr [ebp+12]"
    mov esi, eax
    mov eax, [current]
    kcall walk, "dword ptr [eax+P_CWD]", ebx
    test eax, eax
    js .Lstatus_error
    kcall walk, eax, esi
    test eax, eax
    js .Lstatus_error
    kcall iget, eax
    kcall sysexit, "dword ptr [inode]"
    jmp .Lstatus_done
.Lstatus_error:
    call error
.Lstatus_done:
    unframe
endfn sys_status

/* s2.s:.setuid. The login process starts with a negative UID. */
fn sys_setuid
    frame
    mov eax, [current]
    cmp dword ptr [eax+P_UID], 0
    jge .Luid_error
    mov edx, [ebp+8]
    mov [eax+P_UID], edx
    kcall sysexit, 0
    jmp .Luid_done
.Luid_error:
    call error
.Luid_done:
    unframe
endfn sys_setuid

/* s2.s:.chdir. A working directory is just an inode number. */
fn sys_chdir
    frame
    kcall argname, "dword ptr [ebp+8]"
    test eax, eax
    js .Lchdir_error
    mov ebx, eax
    kcall iget, ebx
    test dword ptr [inode], F_DIR
    jz .Lchdir_error
    mov eax, [current]
    mov [eax+P_CWD], ebx
    call okexit
    jmp .Lchdir_done
.Lchdir_error:
    call error
.Lchdir_done:
    unframe
endfn sys_chdir

/* s2.s:.open. Look up the file, check mode, and find a descriptor. */
fn sys_open
    frame
    kcall arg, "dword ptr [ebp+8]"
    mov ebx, eax
    kcall arg, "dword ptr [ebp+12]"
    mov esi, eax
    mov eax, [current]
    kcall walk, "dword ptr [eax+P_CWD]", ebx
    test eax, eax
    js .Lopen_error
    mov ebx, eax
    kcall iget, ebx
    kcall inode_access, esi
    test eax, eax
    js .Lopen_error
    test esi, esi
    jz .Lopen_assign
    test dword ptr [inode], F_DIR
    jnz .Lopen_error
.Lopen_assign:
    kcall fassign, ebx, esi
    test eax, eax
    js .Lopen_error
    kcall sysexit, eax
    jmp .Lopen_done
.Lopen_error:
    call error
.Lopen_done:
    unframe
endfn sys_open

/* s2.s:.close. Free the descriptor. */
fn sys_close
    frame
    kcall finac, "dword ptr [ebp+8]"
    test eax, eax
    jz .Lclose_error
    mov dword ptr [eax+F_INO], 0
    kcall fput, eax
    kcall sysexit, 0
    jmp .Lclose_done
.Lclose_error:
    mov eax, -1
.Lclose_done:
    unframe
endfn sys_close

/* s2.s:exitrw. Advance our place in the open file. */
fn exitrw
    frame
    mov ebx, [ebp+8]
    mov esi, [ebp+12]
    add [ebx+F_OFFSET], esi
    call iput
    kcall fput, ebx
    kcall sysexit, esi
    unframe
endfn exitrw

/* s2.s:.read. Devices branch away. Data and directories use the disk. */
fn sys_read
    frame
    sub esp, 4
    kcall arg, "dword ptr [ebp+12]"
    mov [ebp-16], eax
    kcall arg, "dword ptr [ebp+16]"
    mov edi, eax
    test edi, edi
    js .Lread_error
    kcall finac, "dword ptr [ebp+8]"
    test eax, eax
    jz .Lread_error
    mov ebx, eax
    cmp dword ptr [ebx+F_MODE], 0
    jne .Lread_error
    test dword ptr [inode], F_DEVICE
    jnz .Lread_device
    test dword ptr [inode], F_DIR
    jnz .Lread_directory
    kcall iread, "dword ptr [ebx+F_OFFSET]", "dword ptr [ebp-16]", edi
    kcall exitrw, ebx, eax
    jmp .Lread_done
.Lread_device:
    kcall rttyi, "dword ptr [ebp-16]", edi
    jmp .Lread_done
.Lread_directory:
    test edi, edi
    jz .Lread_at_end
    cmp edi, NAME_BYTES
    jb .Lread_error
    mov esi, [ebx+F_OFFSET]
.Lread_next_name:
    cmp esi, [inode+I_SIZE*4]
    jae .Lread_end_dir
    mov eax, esi
    shr eax, 3
    kcall dget, eax
    add esi, DENT_WORDS
    cmp dword ptr [dnode], 0
    je .Lread_next_name
    kcall dir_name, "dword ptr [ebp-16]"
    sub esi, [ebx+F_OFFSET]
    kcall exitrw, ebx, esi
    mov eax, NAME_BYTES
    jmp .Lread_done
.Lread_end_dir:
    sub esi, [ebx+F_OFFSET]
    kcall exitrw, ebx, esi
.Lread_at_end:
    xor eax, eax
    jmp .Lread_done
.Lread_error:
    call error
.Lread_done:
    unframe
endfn sys_read

/* s2.s:.write. Update the file, or send text to the tty. */
fn sys_write
    frame
    sub esp, 4
    kcall arg, "dword ptr [ebp+12]"
    mov [ebp-16], eax
    kcall arg, "dword ptr [ebp+16]"
    mov edi, eax
    test edi, edi
    js .Lwrite_error
    kcall finac, "dword ptr [ebp+8]"
    test eax, eax
    jz .Lwrite_error
    mov ebx, eax
    cmp dword ptr [ebx+F_MODE], 0
    je .Lwrite_error
    test dword ptr [inode], F_DEVICE
    jnz .Lwrite_device
    kcall iwrite, "dword ptr [ebx+F_OFFSET]", "dword ptr [ebp-16]", edi
    kcall exitrw, ebx, eax
    jmp .Lwrite_done
.Lwrite_device:
    kcall wttyo, "dword ptr [ebp-16]", edi
    jmp .Lwrite_done
.Lwrite_error:
    call error
.Lwrite_done:
    unframe
endfn sys_write

/* s2.s:.link. Put a new name for an existing inode in the current directory. */
fn sys_link
    frame
    kcall arg, "dword ptr [ebp+8]"
    mov ebx, eax
    kcall arg, "dword ptr [ebp+12]"
    mov edi, eax
    kcall arg, "dword ptr [ebp+16]"
    mov esi, eax
    xor ecx, ecx
.Lalias_length:
    mov al, [esi+ecx]
    test al, al
    jz .Lalias_length_known
    cmp al, '/'
    je .Llink_error
    inc ecx
    jmp .Lalias_length
.Lalias_length_known:
    test ecx, ecx
    jz .Llink_error
    cmp ecx, NAME_BYTES
    ja .Llink_error
    kcall walk, LINK_DIRECTORY, ebx
    test eax, eax
    js .Llink_error
    kcall walk, eax, edi
    test eax, eax
    js .Llink_error
    mov ebx, eax
    mov eax, [current]
    kcall walk, "dword ptr [eax+P_CWD]", esi
    test eax, eax
    jns .Llink_error
    kcall inode_access, 1
    test eax, eax
    js .Llink_error
    call dslot
    test eax, eax
    js .Llink_error
    kcall iget, ebx
    kcall dir_set, ebx, esi
    dec dword ptr [inode+I_LINKS*4]
    call iput
    call dput
    call okexit
    jmp .Llink_done
.Llink_error:
    call error
.Llink_done:
    unframe
endfn sys_link

/* s2.s:.unlink. Drop the directory entry, then adjust the link count. */
fn sys_unlink
    frame
    kcall arg, "dword ptr [ebp+8]"
    mov edx, [current]
    kcall namei, "dword ptr [edx+P_CWD]", eax
    test eax, eax
    js .Lunlink_error
    mov ebx, eax
    kcall inode_access, 1
    test eax, eax
    js .Lunlink_error
    mov dword ptr [dnode], 0
    call dput
    kcall iget, ebx
    inc dword ptr [inode+I_LINKS*4]
    call iput
    kcall sysexit, 0
    jmp .Lunlink_done
.Lunlink_error:
    call error
.Lunlink_done:
    unframe
endfn sys_unlink
.section .note.GNU-stack,"",@progbits
