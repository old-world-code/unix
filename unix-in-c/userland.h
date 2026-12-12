#ifndef UNIX_USERLAND_H
#define UNIX_USERLAND_H

void sh_clear(void);
void ls_entry(int argc, char **argv);
void cat_entry(int argc, char **argv);
void ln_entry(int argc, char **argv);
void rm_entry(int argc, char **argv);

#endif
