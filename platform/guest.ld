OUTPUT_FORMAT(elf32-i386)
ENTRY(_start)

PHDRS
{
    code PT_LOAD FLAGS(5); /* read, execute */
    data PT_LOAD FLAGS(6); /* read, write */
}

SECTIONS
{
    . = 1M;
    .text : {
        KEEP(*(.multiboot))
        *(.text.start)
        *(.text .text.*)
        *(.rodata .rodata.*)
    } :code
    . = ALIGN(4K);
    .data : { *(.data .data.*) } :data
    .bss (NOLOAD) : { *(.bss .bss.*) *(COMMON) } :data
    /DISCARD/ : { *(.eh_frame*) *(.note*) }
}
