#!/bin/bash
#==============================================================================
# gen_postgsim.sh
#   1. 按 pattern list 的最后一级名字创建目录，复制 sim_file/ 下全部文件进去，
#      并把 RUN 改写为:  run postgsim chipset <pattern> s
#   2. 每个目录开一个新的终端 tab（tab 标题 = 目录名），在该目录下执行 ./RUN
#      新 tab 继承当前 tab 的全部环境变量 (PATH / LM_LICENSE_FILE / 工具版本等):
#      脚本启动时把当前环境 dump 到每个目录的 .run_env.sh, 新 tab 先 source 它再跑 RUN,
#      RUN 用 csh -f 执行 (不读 .cshrc, 避免 .cshrc 把工具选择改掉)
#
# 用法:
#   ./gen_postgsim.sh -f pattern.list            # 从文件读 (每行一个 / 空格分隔均可, # 为注释)
#   ./gen_postgsim.sh verilog/ddr/ddr2_standard1 verilog/ddr/ddr2_standard2
#
# 选项:
#   -f <file>   pattern list 文件
#   -s <dir>    模板目录 (默认: ./sim_file)
#   -n          只建目录, 不开 tab 执行
#   -o          目录已存在时覆盖 (默认跳过已存在的目录)
#   -t <term>   指定终端: gnome | mate | konsole | xfce | xterm (默认自动检测)
#==============================================================================

SRC_DIR="./sim_file"
LIST_FILE=""
NO_RUN=0
OVERWRITE=0
TERM_TYPE=""

usage() { sed -n '2,18p' "$0" | sed 's/^# \{0,1\}//'; exit 1; }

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

# ---- 收集 pattern ----------------------------------------------------------
PATTERNS=()
if [ -n "$LIST_FILE" ]; then
    [ -f "$LIST_FILE" ] || { echo "ERROR: list file '$LIST_FILE' not found"; exit 1; }
    # 去掉注释和 \r, 支持一行多个
    for p in $(sed -e 's/#.*//' -e 's/\r//g' "$LIST_FILE"); do PATTERNS+=("$p"); done
fi
for p in "$@"; do PATTERNS+=("$p"); done
[ ${#PATTERNS[@]} -eq 0 ] && usage
[ -d "$SRC_DIR" ] || { echo "ERROR: template dir '$SRC_DIR' not found"; exit 1; }

BASE_DIR=$(pwd)
SRC_DIR=$(cd "$SRC_DIR" && pwd)
RUN_SHELL=${SHELL:-/bin/csh}
case $(basename "$RUN_SHELL") in
    csh|tcsh) RUN_CMD="$RUN_SHELL -f ./RUN" ;;   # -f: 不读 .cshrc, 保持继承的环境
    *)        RUN_CMD="./RUN" ;;
esac

# 当前环境快照 (去掉与终端/目录相关、不应继承的变量)
ENV_SNAPSHOT=$(export -p | grep -Ev '^declare -x (PWD|OLDPWD|SHLVL|_|TERM|COLORTERM|WINDOWID|VTE_VERSION|GNOME_TERMINAL_[A-Z_]*|KONSOLE_[A-Z_]*|TERMINATOR_[A-Z_]*)=')

# ---- 1. 建目录 + 复制 + 改写 RUN --------------------------------------------
DIRS=()
for pat in "${PATTERNS[@]}"; do
    pat=${pat%/}                 # 去掉末尾 /
    name=$(basename "$pat")
    dst="$BASE_DIR/$name"

    if [ -e "$dst" ] && [ $OVERWRITE -eq 0 ]; then
        echo "SKIP  : $name 已存在 (用 -o 覆盖)"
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
[ ${#DIRS[@]} -eq 0 ] && { echo "没有需要执行的目录"; exit 0; }

# ---- 2. 开 tab 执行 ----------------------------------------------------------
# tab 中执行的命令: 载入环境 -> 设置标题 -> RUN -> 跑完保留一个交互 shell, tab 不会关掉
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
    *)  # xterm 没有 tab, 每个 pattern 开一个窗口
        for name in "${DIRS[@]}"; do
            xterm -T "$name" -e bash -c "$(tab_cmd "$name")" &
        done
        ;;
esac
echo "已为 ${#DIRS[@]} 个 pattern 打开 tab"
