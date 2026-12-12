// cdecl. Arguments go on the stack from right to left.
.cfi_sections .debug_frame
.macro call1 fn, arg
    push \arg
    .cfi_adjust_cfa_offset 4
    call \fn
    add esp, 4
    .cfi_adjust_cfa_offset -4
.endm

.macro call2 fn, first, second
    push \second
    .cfi_adjust_cfa_offset 4
    push \first
    .cfi_adjust_cfa_offset 4
    call \fn
    add esp, 8
    .cfi_adjust_cfa_offset -8
.endm

.macro call3 fn, first, second, third
    push \third
    .cfi_adjust_cfa_offset 4
    push \second
    .cfi_adjust_cfa_offset 4
    push \first
    .cfi_adjust_cfa_offset 4
    call \fn
    add esp, 12
    .cfi_adjust_cfa_offset -12
.endm

// Keep GDB's stack walk in step with the hand-written frames.
.macro save reg
    push \reg
    .cfi_adjust_cfa_offset 4
    .cfi_rel_offset \reg, 0
.endm

.macro restore reg
    pop \reg
    .cfi_restore \reg
    .cfi_adjust_cfa_offset -4
.endm

.macro reserve bytes
    sub esp, \bytes
    .cfi_adjust_cfa_offset \bytes
.endm

.macro release bytes
    add esp, \bytes
    .cfi_adjust_cfa_offset -\bytes
.endm
