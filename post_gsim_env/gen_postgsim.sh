#!/bin/bash
#==============================================================================
# gen_postgsim.sh
#   1. For each pattern, create a directory named after its last path level,
#      copy everything in sim_file/ into it, and rewrite RUN as:
#          run postgsim chipset <pattern> s
#   2. Open one new terminal tab per directory (tab title = directory name)
#      and execute ./RUN inside it.
#      New tabs inherit all environment variables of the current tab
#      (PATH, LM_LICENSE_FILE, tool versions, ...): the current environment is
#      dumped to <dir>/.run_env.sh, each tab sources it before running RUN,
#      and RUN is executed with "csh -f" so .cshrc cannot override the tool setup.
#
# Usage:
#   ./gen_postgsim.sh -f pattern.list    # one or more patterns per line, '#' starts a comment
#   ./gen_postgsim.sh verilog/ddr/ddr2_standard1 verilog/ddr/ddr2_standard2
#
# Options:
#   -f <file>   pattern list file
#   -s <dir>    template directory (default: ./sim_file)
#   -n          only create directories, do not open tabs / run
#   -o          overwrite existing directories (default: skip them)
#   -t <term>   terminal: gnome | mate | konsole | xfce | xterm (default: auto-detect)
#==============================================================================

SRC_DIR="./sim_file"
LIST_FILE=""
NO_RUN=0
OVERWRITE=0
TERM_TYPE=""

# Print the header comment block as help text
usage() { sed -n '3,/^#====/p' "$0" | sed -e '$d' -e 's/^# \{0,1\}//'; exit 1; }

while getopts "f:s:t:noh" opt; do
    case $opt in
        f) LIST_FILE=$OPTARG ;;
        s) SRC_DIR=$OPTARG ;;
        t) TERM_TYPE=$OPTARG ;;
        n) NO_RUN=1 ;;
        o) OVERWRITE=1 ;;
        *) usage ;;
    esac
done
shift $((OPTIND - 1))

# ---- Collect patterns -------------------------------------------------------
PATTERNS=()
if [ -n "$LIST_FILE" ]; then
    [ -f "$LIST_FILE" ] || { echo "ERROR: list file '$LIST_FILE' not found"; exit 1; }
    # Strip comments and \r; multiple patterns per line are allowed
    for p in $(sed -e 's/#.*//' -e 's/\r//g' "$LIST_FILE"); do PATTERNS+=("$p"); done
fi
for p in "$@"; do PATTERNS+=("$p"); done
[ ${#PATTERNS[@]} -eq 0 ] && usage
[ -d "$SRC_DIR" ] || { echo "ERROR: template dir '$SRC_DIR' not found"; exit 1; }

BASE_DIR=$(pwd)
SRC_DIR=$(cd "$SRC_DIR" && pwd)
RUN_SHELL=${SHELL:-/bin/csh}
case $(basename "$RUN_SHELL") in
    csh|tcsh) RUN_CMD="$RUN_SHELL -f ./RUN" ;;   # -f: skip .cshrc to keep the inherited env
    *)        RUN_CMD="./RUN" ;;
esac

# Snapshot of the current environment (drop terminal/directory specific vars)
ENV_SNAPSHOT=$(export -p | grep -Ev '^declare -x (PWD|OLDPWD|SHLVL|_|TERM|COLORTERM|WINDOWID|VTE_VERSION|GNOME_TERMINAL_[A-Z_]*|KONSOLE_[A-Z_]*|TERMINATOR_[A-Z_]*)=')

# ---- 1. Create directories, copy files, rewrite RUN --------------------------
DIRS=()
for pat in "${PATTERNS[@]}"; do
    pat=${pat%/}                 # strip trailing '/'
    name=$(basename "$pat")
    dst="$BASE_DIR/$name"

    if [ -e "$dst" ] && [ $OVERWRITE -eq 0 ]; then
        echo "SKIP  : $name already exists (use -o to overwrite)"
        continue
    fi
    mkdir -p "$dst"
    cp -rp "$SRC_DIR"/. "$dst"/
    echo "run postgsim chipset $pat s" > "$dst/RUN"
    chmod +x "$dst/RUN"
    echo "$ENV_SNAPSHOT" > "$dst/.run_env.sh"
    echo "CREATE: $name  ->  $(cat "$dst/RUN")"
    DIRS+=("$name")
done

[ $NO_RUN -eq 1 ] && exit 0
[ ${#DIRS[@]} -eq 0 ] && { echo "Nothing to run"; exit 0; }

# ---- 2. Open tabs and run ---------------------------------------------------
# Command run in each tab: load env -> set title -> RUN -> keep an interactive
# shell afterwards so the tab stays open
tab_cmd() {
    local d="$BASE_DIR/$1"
    echo "bash -c 'source $d/.run_env.sh; cd $d; printf \"\\033]0;$1\\007\"; $RUN_CMD; exec $RUN_SHELL'"
}

if [ -z "$TERM_TYPE" ]; then
    if   command -v gnome-terminal >/dev/null 2>&1; then TERM_TYPE=gnome
    elif command -v mate-terminal  >/dev/null 2>&1; then TERM_TYPE=mate
    elif command -v konsole        >/dev/null 2>&1; then TERM_TYPE=konsole
    elif command -v xfce4-terminal >/dev/null 2>&1; then TERM_TYPE=xfce
    else TERM_TYPE=xterm; fi
fi
echo "Terminal: $TERM_TYPE"

case $TERM_TYPE in
    gnome|mate|xfce)
        case $TERM_TYPE in
            gnome) T=gnome-terminal ;; mate) T=mate-terminal ;; xfce) T=xfce4-terminal ;;
        esac
        args=()
        for name in "${DIRS[@]}"; do
            args+=(--tab -t "$name" --working-directory="$BASE_DIR/$name" -e "$(tab_cmd "$name")")
        done
        "$T" "${args[@]}" >/dev/null 2>&1 &
        ;;
    konsole)
        for name in "${DIRS[@]}"; do
            konsole --new-tab -p tabtitle="$name" --workdir "$BASE_DIR/$name" \
                    -e bash -c "$(tab_cmd "$name")" >/dev/null 2>&1 &
            sleep 0.5
        done
        ;;
    *)  # xterm has no tabs: one window per pattern
        for name in "${DIRS[@]}"; do
            xterm -T "$name" -e bash -c "$(tab_cmd "$name")" &
        done
        ;;
esac
echo "Opened ${#DIRS[@]} tab(s)"
