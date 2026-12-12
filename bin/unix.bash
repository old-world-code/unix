# Source this file in Bash.
__pdp7_unix_root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)

_pdp7_unix_complete() {
    local current=${COMP_WORDS[COMP_CWORD]} choices path
    COMPREPLY=()
    case $COMP_CWORD in
        1) choices='build boot debug attach show source targets check clean help' ;;
        2)
            case ${COMP_WORDS[1]} in
                build|boot|debug|attach)
                    choices=$("$__pdp7_unix_root/bin/unix" targets "${COMP_WORDS[1]}")
                    ;;
                targets) choices='build boot debug attach' ;;
                show)
                    for path in "$__pdp7_unix_root"/pdp7/*.s; do
                        [[ -f $path ]] && choices+=" ${path##*/}"
                    done
                    ;;
            esac
            ;;
    esac
    while IFS= read -r current; do
        COMPREPLY+=("$current")
    done < <(compgen -W "${choices:-}" -- "$current")
}

complete -F _pdp7_unix_complete unix bin/unix ./bin/unix "$__pdp7_unix_root/bin/unix"
