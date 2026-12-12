#include "disk/format.h"

.intel_syntax noprefix
.code32
.cfi_sections .debug_frame

/* These are offsets into the C port's Process and File structs. */
.equ P_PID, 0
.equ P_UID, 4
.equ P_CWD, 8
.equ P_INTRP, 12
.equ P_MESSAGE, 16
.equ P_FILES, 20
.equ P_SIZE, P_FILES + FD_COUNT * 12
.equ F_INO, 0
.equ F_MODE, 4
.equ F_OFFSET, 8

/* cdecl: arguments go on the stack, in reverse. Leave labels for GDB. */
.macro kcall name, a, b, c
    .ifnb \c
        push \c
    .endif
    .ifnb \b
        push \b
    .endif
    .ifnb \a
        push \a
    .endif
    call \name
    .ifnb \c
        add esp, 12
    .else
        .ifnb \b
            add esp, 8
        .else
            .ifnb \a
                add esp, 4
            .endif
        .endif
    .endif
.endm

.macro fn name
    .text
    .globl \name
    .type \name, @function
\name:
    .cfi_startproc
.endm

.macro endfn name
    .cfi_endproc
    .size \name, . - \name
.endm

/* Keep callee saves in the same place in each assembly stack frame. */
.macro frame
    push ebp
    .cfi_def_cfa_offset 8
    .cfi_offset ebp, -8
    mov ebp, esp
    .cfi_def_cfa_register ebp
    push ebx
    .cfi_offset ebx, -12
    push esi
    .cfi_offset esi, -16
    push edi
    .cfi_offset edi, -20
.endm

.macro unframe
    lea esp, [ebp-12]
    pop edi
    .cfi_restore edi
    pop esi
    .cfi_restore esi
    pop ebx
    .cfi_restore ebx
    pop ebp
    .cfi_restore ebp
    .cfi_def_cfa esp, 4
    ret
.endm
