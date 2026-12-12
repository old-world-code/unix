#include <stddef.h>

#include "platform.h"

enum {
    COM1 = 0x3f8,
    LINE_CONTROL = COM1 + 3,
    LINE_STATUS = COM1 + 5,
    RX_READY = 1,
    TX_EMPTY = 0x20,
    DEBUG_EXIT = 0xf4,
    GUEST_STATUS_BASE = 32,
};

/* A compiler can turn a struct assignment into this call, even here. */
void *memcpy(void *destination, const void *source, size_t count)
{
    unsigned char *out = destination;
    const unsigned char *in = source;
    for (size_t i = 0; i < count; ++i)
        out[i] = in[i];
    return destination;
}

static void outb(unsigned short port, unsigned char byte)
{
    __asm__ volatile ("outb %0, %1" : : "a" (byte), "Nd" (port));
}

static unsigned char inb(unsigned short port)
{
    unsigned char byte;
    __asm__ volatile ("inb %1, %0" : "=a" (byte) : "Nd" (port));
    return byte;
}

void console_init(void)
{
    /* COM1, 115200 8N1. One byte at a time is fine for a teletype. */
    outb(COM1 + 1, 0);
    outb(LINE_CONTROL, 0x80);
    outb(COM1, 1);
    outb(COM1 + 1, 0);
    outb(LINE_CONTROL, 3);
}

int console_getc(void)
{
    while (!(inb(LINE_STATUS) & RX_READY))
        ;
    int byte = inb(COM1);
    if (byte == '\004')
        return -1;
    return byte == '\r' ? '\n' : byte;
}

static void send(int byte)
{
    while (!(inb(LINE_STATUS) & TX_EMPTY))
        ;
    outb(COM1, byte);
}

void console_putc(int byte)
{
    if (byte == '\n')
        send('\r');
    send(byte);
}

_Noreturn void platform_exit(int status)
{
    /* QEMU returns 2*n+1. Leave the shell's 126 and up for host errors. */
    outb(DEBUG_EXIT, GUEST_STATUS_BASE + (status & 15));
    for (;;)
        __asm__ volatile ("cli; hlt");
}
