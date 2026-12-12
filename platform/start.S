/* The x86 door. QEMU reads this Multiboot header and jumps to _start. */
.section .multiboot,"a",@progbits
.balign 4
.set MAGIC, 0x1badb002
.set FLAGS, 0
.long MAGIC, FLAGS, -(MAGIC + FLAGS)

.section .text.start,"ax",@progbits
.global _start
.type _start, @function
_start:
    cli
    cld
    mov $stack_top, %esp
    xor %ebp, %ebp
    call console_init
    call orig
    sub $12, %esp
    push $0
    call platform_exit
.size _start, . - _start

.section .bss.stack,"aw",@nobits
.balign 16
stack_bottom:
    .skip 65536
stack_top:

.section .note.GNU-stack,"",@progbits
