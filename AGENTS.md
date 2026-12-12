# PDP-7 Unix

`make` fetches the pinned history checkout into ignored `pdp7/` and builds
the three modern binaries. `bin/unix` passes through to the Makefile.
Build the historical comparison with `make build TARGET=pdp7`. It uses a
separate pinned restoration and SIMH in `build/`.

Read the original before extending a port. Start at the cold jump at
`s1.s:orig+0100`. Give a PDP-7 routine its own callable symbol in each port
and keep calls in source order. Put the original file and label on the
definition so `bin/unix show` can find it. Prefix duplicate labels with the
file stem. If a piece only makes sense on the old hardware, leave its
call visible and say what the original did.

Keep paired translation files under `unix-in-c/` and `unix-in-x86/`.
Keep the boot shim and I/O in `platform/` and the shared demo disk in
`disk/`. Keep both ports debuggable and run `make check` when either
changes. Check the historical branch against the transcription, which
comes from recovered sources. Treat First Edition Unix as a future,
separate source.
