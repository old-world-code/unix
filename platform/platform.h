#ifndef UNIX_PLATFORM_H
#define UNIX_PLATFORM_H

/* Both machines give Unix ASCII with LF as newline and -1 at end of input. */
int console_getc(void);
void console_putc(int byte);
_Noreturn void platform_exit(int status);

#endif
