#define _POSIX_C_SOURCE 200809L

#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <termios.h>
#include <unistd.h>

#include "platform.h"

extern void orig(void);

static struct termios saved_terminal;
static volatile sig_atomic_t terminal_changed;

static void restore_terminal(void)
{
    if (terminal_changed)
        tcsetattr(STDIN_FILENO, TCSANOW, &saved_terminal);
}

static void leave_terminal(int signal_number)
{
    restore_terminal();
    _Exit(128 + signal_number);
}

static void start_terminal(void)
{
    if (!isatty(STDIN_FILENO))
        return;

    if (tcgetattr(STDIN_FILENO, &saved_terminal) == -1) {
        perror("unix: tcgetattr");
        exit(EXIT_FAILURE);
    }

    struct termios terminal = saved_terminal;
    /* Give the PDP-7 line reader each key and let it do its own echo. */
    terminal.c_lflag &= ~(ICANON | ECHO);
    terminal.c_cc[VMIN] = 1;
    terminal.c_cc[VTIME] = 0;

    atexit(restore_terminal);
    signal(SIGINT, leave_terminal);
    signal(SIGQUIT, leave_terminal);
    signal(SIGTERM, leave_terminal);
    signal(SIGHUP, leave_terminal);
    terminal_changed = 1;
    if (tcsetattr(STDIN_FILENO, TCSANOW, &terminal) == -1) {
        perror("unix: tcsetattr");
        exit(EXIT_FAILURE);
    }
}

int console_getc(void)
{
    int byte = getchar();
    if (byte == EOF || byte == '\004')
        return -1;
    return byte == '\r' ? '\n' : byte;
}

void console_putc(int byte)
{
    putchar(byte);
}

_Noreturn void platform_exit(int status)
{
    exit(status);
}

int main(void)
{
    setvbuf(stdout, NULL, _IONBF, 0);
    start_terminal();
    orig();
    return 0;
}
