"""Run the same terminal session on each port."""
import os
import subprocess
import sys

session = (
    b"ken\nwrong\nken\nken\n"
    b"lx#s\nls\ncat README\nls /system; cat README\n"
    b"link system README note\nls\ncat note\nrm note\ncat note\n"
    b"ch /system\nls\n"
    b"missing\n\x04"
)
system_names = b"..\nREADME\ncat\nli\nlink\nln\nls\npassword\nrm\nsh\n"

environment = dict(os.environ, QEMU=sys.argv[1])
reference = None
for target in ("c", "c-qemu", "x86"):
    result = subprocess.run(
        ["bin/unix", "boot", target],
        input=session,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        timeout=20,
        env=environment,
    )
    transcript = result.stdout.replace(b"\r\n", b"\n")
    if result.returncode:
        raise SystemExit(f"{target} exited {result.returncode}\n{result.stderr.decode()}\n{transcript!r}")

    for line in (
        b"password: \n?\n",
        b"@ lx\b \bs\n..\nREADME\n",
        b"@ ls\n..\nREADME\n",
        b"@ cat README\nThere are no pipes here yet.",
        b"@ ls /system; cat README\n" + system_names,
        b"@ link system README note\n@ ls\n..\nREADME\nnote\n",
        b"@ cat note\nThere are no pipes here yet.",
        b"@ rm note\n@ cat note\nnote ?\n",
        b"@ ch /system\n@ ls\n" + system_names,
        b"@ missing\nmissing?\n",
    ):
        if line not in transcript:
            raise SystemExit(f"{target} missed {line!r}\n{transcript!r}")

    if reference is None:
        reference = transcript
    elif transcript != reference:
        raise SystemExit(f"{target} differs from hosted C\n{transcript!r}\n{reference!r}")
    print(f"{target}: boot, login retry, shell, files, logout")
