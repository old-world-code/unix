# unix

Follow the old machine from octal 100 to the `@ ` prompt. Stop at a
call and put Ken's assembly next to the port.

```sh
make
bin/unix boot c
```

At `login:` and `password:`, type `ken`. Try `ls`, `cat README`,
`ls /system`, and `ch /system`. Type `#` to rub out a character,
`@` to erase the line, and Ctrl-D to leave. Use
`source bin/unix.bash` for Bash completion.

| Target | What runs |
| --- | --- |
| `c` | The C port in your terminal |
| `c-qemu` | The same C files, booted on an i386 guest |
| `x86` | The assembly port, booted on the same guest |
| `pdp7` | The restored PDP-7 Unix under SIMH |

Use `bin/unix build x86` or `make build TARGET=x86` to build without
booting. Run `make clean` for a fresh rebuild of the ports.
The modern builds use Bash, Git, GNU Make, an x86 C toolchain
and GNU binutils on Linux. The two guest builds link freestanding code
with the 32-bit assembler and linker, so they need no 32-bit libc. To run
them, install `qemu-system-i386`. `make check` also uses Python 3.

## Follow a call

```sh
bin/unix show s8:coldentry
bin/unix show s2:.open
bin/unix debug c
```

GDB stops at `orig`. Type `step` to get to `coldentry`, then set a
breakpoint on `namei`. The cold loader reads the disk, finds `init`
in directory 3, fetches its inode, and reads it before jumping to it.
In the C and x86 files, the original file and label sit by the routine.
To do the same on bare x86, run these in two terminals.

```sh
bin/unix debug x86
bin/unix attach x86
```

QEMU waits on localhost port 1234. Set `GDB_PORT` to the same value in
both terminals to change it. In the assembly port, use `stepi` to follow
calls one instruction at a time. Use `c-qemu` in both terminals to debug
the C code on the guest. The QEMU console stays in the first terminal.

## What the ports carry across

The first route through the source is cold boot, `init`, login, the shell,
and the `ls`, `cat`, `ln`, and `rm` paths. Both ports use the same little
disk. Watch `namei` walk directory records and `iget` fetch an inode.
Watch the shell try to open `ls` locally, borrow a
link from `system`, open it, and remove the link. To change the disk,
edit a directory entry or the text and run `make` again. [Disk source](disk/v0.S)

Try `link system README note; ls; cat note; rm note` in Ken's home
directory. The two names point to the same inode. Set a breakpoint on
`sys_link` to watch the kernel write the new directory entry.

For the ports, a program's disk entry leads to a linked routine. The
child runs inline while its parent waits. The display calls are visible
return stubs. The ports have one console, a small RAM disk, and a small
set of system calls. The PDP-7 run below has the restored kernel and
utilities, including disk swapping.

## Boot the PDP-7

```sh
bin/unix build pdp7
bin/unix boot pdp7
```

This builds the restoration with Perl and its `DateTime` module, and
Open SIMH with a C compiler. The runner uses `script` from util-linux
for the SIMH console. On Debian the module is `libdatetime-perl`.
On NixOS the build can run in a Perl environment with the module.

```sh
nix-shell -I nixpkgs=flake:nixpkgs -p 'perl.withPackages (p: [ p.DateTime ])' \
  --run 'bin/unix build pdp7'
```

Log in as `ken` with password `ken` and run `ls`. Ctrl-E returns to
the SIMH prompt. Use `show cpu history` there to inspect the last
instructions, `cont` to resume, or `quit` to leave. Each boot starts
with a fresh copy of the built disk.

The recovered listings are a later snapshot of the PDP-7 system, with
work by Ken Thompson, Dennis Ritchie, and others. `make source` checks
out the pinned Unix History Repository transcription in `pdp7/`.
The `pdp7` boot uses Warren Toomey's restoration and its build tools in
`build/pdp7-restoration/`. See the copyright notices in the checkouts.
[The UNIX Heritage Society scans and listings](https://www.tuhs.org/cgi-bin/utree.pl?file=PDP7-Unix)
· [Unix History Repository](https://github.com/dspinellis/unix-history-repo)
· [PDP-7 restoration](https://github.com/DoctorWkt/pdp7-unix)
· [Open SIMH](https://github.com/open-simh/simh)
