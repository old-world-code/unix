#!/usr/bin/env bash
set -euo pipefail
source bin/unix.bash

complete -p bin/unix >/dev/null
COMP_CWORD=1
COMP_WORDS=(bin/unix bo)
_pdp7_unix_complete
[[ ${COMPREPLY[*]} == boot ]]

COMP_CWORD=2
COMP_WORDS=(bin/unix boot '')
_pdp7_unix_complete
[[ ${COMPREPLY[*]} == "$(bin/unix targets | paste -sd ' ')" ]]

COMP_WORDS=(bin/unix attach c)
_pdp7_unix_complete
[[ ${COMPREPLY[*]} == c-qemu ]]

COMP_WORDS=(bin/unix show ini)
_pdp7_unix_complete
[[ ${COMPREPLY[*]} == init.s ]]
printf 'Bash completion passed\n'
