#include "kernel.inc"

.bss
.balign 4
.globl inode, dnode
inode: .zero INODE_WORDS*4
dnode: .zero DENT_WORDS*4
ii: .zero 4
di_block: .zero 4
di_offset: .zero 4

/* s6.s:iget. Inode number / 5 picks a block and the remainder picks a slot. */
fn iget
    frame
    mov eax, [ebp+8]
    mov [ii], eax
    xor edx, edx
    mov ecx, INODES_PER_BLOCK
    div ecx
    imul ebx, edx, INODE_WORDS*4
    add eax, 2
    kcall dskrd, eax
    add ebx, offset dskbuf
    kcall copy, ebx, "offset inode", INODE_WORDS
    unframe
endfn iget

/* s6.s:iput. Save a changed inode in its twelve-word slot. */
fn iput
    frame
    mov eax, [ii]
    xor edx, edx
    mov ecx, INODES_PER_BLOCK
    div ecx
    imul ebx, edx, INODE_WORDS*4
    add ebx, offset dskbuf
    lea esi, [eax+2]
    kcall dskrd, esi
    mov ecx, INODE_WORDS
.Lcompare_inode:
    dec ecx
    mov eax, [inode+ecx*4]
    cmp eax, [ebx+ecx*4]
    jne .Lchanged_inode
    test ecx, ecx
    jnz .Lcompare_inode
    jmp .Lput_inode_done
.Lchanged_inode:
    kcall copy, "offset inode", ebx, INODE_WORDS
    kcall dskwr, esi
.Lput_inode_done:
    unframe
endfn iput

/* s6.s:pget. All the files on our seed disk use direct blocks. */
fn pget
    frame
    mov ebx, [ebp+8]
    shr ebx, 6
    kcall betwen, ebx, 0, 6
    test eax, eax
    jz .Lpget_halt
    mov eax, [inode+I_BLOCKS*4+ebx*4]
    jmp .Lpget_done
.Lpget_halt:
    call halt
.Lpget_done:
    unframe
endfn pget

/* s6.s:dget. The entry is eight words in the appropriate data block. */
fn dget
    frame
    mov ebx, [ebp+8]
    shl ebx, 3
    kcall pget, ebx
    mov [di_block], eax
    and ebx, BLOCK_WORDS-1
    mov [di_offset], ebx
    test eax, eax
    jz .Lempty_dnode
    kcall dskrd, eax
    lea eax, [dskbuf+ebx*4]
    kcall copy, eax, "offset dnode", DENT_WORDS
    jmp .Ldget_done
.Lempty_dnode:
    xor eax, eax
    mov ecx, DENT_WORDS
    mov edi, offset dnode
    cld
    rep stosd
.Ldget_done:
    unframe
endfn dget

/* s6.s:dput. Rewrite the slot dget fetched, even if iget moved dskbuf. */
fn dput
    frame
    kcall dskrd, "dword ptr [di_block]"
    mov eax, [di_offset]
    lea eax, [dskbuf+eax*4]
    kcall copy, "offset dnode", eax, DENT_WORDS
    kcall dskwr, "dword ptr [di_block]"
    unframe
endfn dput

/* s6.s:namei. Read the parent inode and compare each occupied entry. */
fn namei
    frame
    sub esp, NAME_BYTES
    mov esi, [ebp+12]
    kcall iget, "dword ptr [ebp+8]"
    test dword ptr [inode+I_FLAGS*4], F_DIR
    jz .Lname_miss
    xor ebx, ebx
.Lname_slot:
    mov eax, [inode+I_SIZE*4]
    shr eax, 3
    cmp ebx, eax
    jae .Lname_miss
    kcall dget, ebx
    cmp dword ptr [dnode], 0
    je .Lname_next_slot
    mov edi, esp
    kcall dir_name, edi
    xor ecx, ecx
.Lname_cmp:
    mov al, [esi+ecx]
    cmp ecx, NAME_BYTES
    je .Lname_at_end
    cmp al, [edi+ecx]
    jne .Lname_next_slot
    inc ecx
    test al, al
    jnz .Lname_cmp
    jmp .Lname_match
.Lname_at_end:
    test al, al
    jz .Lname_match
.Lname_next_slot:
    inc ebx
    jmp .Lname_slot
.Lname_match:
    mov eax, [dnode]
    jmp .Lname_done
.Lname_miss:
    mov eax, -1
.Lname_done:
    unframe
endfn namei

/* s6.s:iread. Read one data block at a time, up to the file's end. */
fn iread
    frame
    sub esp, 4
    mov esi, [ebp+8]
    mov edi, [ebp+12]
    mov ebx, [ebp+16]
    mov edx, [inode+I_SIZE*4]
    sub edx, esi
    jle .Liread_empty
    kcall betwen, ebx, 0, edx
    test eax, eax
    jnz .Liread_limit
    mov ebx, [inode+I_SIZE*4]
    sub ebx, esi
.Liread_limit:
    add ebx, esi
    mov [ebp-16], esi
.Liread_block:
    cmp esi, ebx
    jae .Liread_done
    kcall pget, esi
    test eax, eax
    jz .Liread_done
    kcall dskrd, eax
.Liread_word:
    mov edx, esi
    and edx, BLOCK_WORDS-1
    mov eax, [dskbuf+edx*4]
    mov [edi], al
    inc edi
    inc esi
    cmp esi, ebx
    jae .Liread_done
    test esi, BLOCK_WORDS-1
    jnz .Liread_word
    jmp .Liread_block
.Liread_done:
    mov eax, esi
    sub eax, [ebp-16]
    jmp .Liread_return
.Liread_empty:
    xor eax, eax
.Liread_return:
    unframe
endfn iread

/* s6.s:iwrite. Walk fixed extents. Write every block we change. */
fn iwrite
    frame
    sub esp, 4
    mov esi, [ebp+8]
    mov edi, [ebp+12]
    mov ebx, [ebp+16]
    add ebx, esi
.Liwrite_block:
    cmp esi, ebx
    jae .Liwrite_done
    kcall pget, esi
    test eax, eax
    jz .Liwrite_done
    mov [ebp-16], eax
    kcall dskrd, eax
.Liwrite_word:
    mov edx, esi
    and edx, BLOCK_WORDS-1
    movzx eax, byte ptr [edi]
    mov [dskbuf+edx*4], eax
    inc edi
    inc esi
    cmp esi, ebx
    jae .Liwrite_flush
    test esi, BLOCK_WORDS-1
    jnz .Liwrite_word
.Liwrite_flush:
    cmp [inode+I_SIZE*4], esi
    jae .Liwrite_flush_block
    mov [inode+I_SIZE*4], esi
.Liwrite_flush_block:
    kcall dskwr, "dword ptr [ebp-16]"
    jmp .Liwrite_block
.Liwrite_done:
    mov eax, esi
    sub eax, [ebp+8]
    unframe
endfn iwrite

/* s6.s:finac. Find the descriptor and load the inode it names. */
fn finac
    frame
    kcall fget, "dword ptr [ebp+8]"
    test eax, eax
    jz .Lfinac_error
    mov ebx, eax
    mov eax, [ebx+F_INO]
    test eax, eax
    jz .Lfinac_error
    kcall iget, eax
    mov eax, ebx
    jmp .Lfinac_done
.Lfinac_error:
    call error
    xor eax, eax
.Lfinac_done:
    unframe
endfn finac

/* The PDP unpacked its names inline. Our image has two bytes per word. */
fn dir_name
    mov edx, [esp+4]
    xor ecx, ecx
.Lcopy_name:
    mov ax, [dnode+4+ecx*4]
    mov [edx+ecx*2], ax
    inc ecx
    cmp ecx, NAME_BYTES/2
    jb .Lcopy_name
    ret
endfn dir_name

fn dir_set
    frame
    mov eax, [ebp+8]
    mov [dnode], eax
    mov esi, [ebp+12]
    xor ecx, ecx
.Lset_name:
    xor eax, eax
    cmp byte ptr [esi], 0
    je .Lset_pair
    mov al, [esi]
    inc esi
    cmp byte ptr [esi], 0
    je .Lset_pair
    mov ah, [esi]
    inc esi
.Lset_pair:
    mov [dnode+4+ecx*4], eax
    inc ecx
    cmp ecx, NAME_BYTES/2
    jb .Lset_name
    mov eax, [inode+I_UNIQ*4]
    mov [dnode+20], eax
    mov dword ptr [dnode+24], 0
    mov dword ptr [dnode+28], 0
    unframe
endfn dir_set

/* One namei per path component. The PDP calls took one name at a time. */
fn walk
    frame
    sub esp, NAME_BYTES+1
    mov ebx, [ebp+8]
    mov esi, [ebp+12]
    test esi, esi
    jz .Lwalk_done
    cmp byte ptr [esi], '/'
    jne .Lwalk_slashes
    mov ebx, ROOT_INODE
.Lwalk_slashes:
    cmp byte ptr [esi], '/'
    jne .Lwalk_component
    inc esi
    jmp .Lwalk_slashes
.Lwalk_component:
    cmp byte ptr [esi], 0
    je .Lwalk_done
    mov edi, esp
    xor ecx, ecx
.Lwalk_char:
    mov al, [esi]
    test al, al
    jz .Lwalklookup
    cmp al, '/'
    je .Lwalklookup
    cmp ecx, NAME_BYTES
    je .Lwalk_error
    mov [edi+ecx], al
    inc ecx
    inc esi
    jmp .Lwalk_char
.Lwalklookup:
    mov byte ptr [edi+ecx], 0
    cmp ecx, 1
    jne .Lwalk_name
    cmp byte ptr [edi], '.'
    jne .Lwalk_name
    kcall iget, ebx
    test dword ptr [inode+I_FLAGS*4], F_DIR
    jz .Lwalk_error
    jmp .Lwalk_slashes
.Lwalk_name:
    kcall namei, ebx, edi
    mov ebx, eax
    test ebx, ebx
    jns .Lwalk_slashes
.Lwalk_error:
    mov ebx, -1
.Lwalk_done:
    mov eax, ebx
    unframe
endfn walk
.section .note.GNU-stack,"",@progbits
