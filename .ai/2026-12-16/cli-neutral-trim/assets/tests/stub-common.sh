# 两个评审方桩共用:记录第 n 次调用的参数、环境、stdin 字节数、工作目录与 pid。
# 用法(在桩里):. stub-common.sh <cli 名> "$@"
#   $STUB_DIR/<cli>.calls          每次调用追加一行
#   $STUB_DIR/<cli>-args-<n>.bin   参数,NUL 定界(指令里有换行)
#   $STUB_DIR/<cli>-env-<n>.txt    CODEX_HOME / CLAUDE_CONFIG_DIR:已设置写 "<名>=<值>",否则 "<名>:unset"
#   $STUB_DIR/<cli>-stdin-<n>.txt  stdin 的字节数
#   $STUB_DIR/<cli>-cwd-<n>.txt、<cli>-pid-<n>.txt
stub_cli=$1; shift
d="${STUB_DIR:?STUB_DIR 未设置}"
mkdir -p "$d"
echo x >> "$d/$stub_cli.calls"
n=$(wc -l < "$d/$stub_cli.calls")
printf '%s\0' "$@" > "$d/$stub_cli-args-$n.bin"
for v in CODEX_HOME CLAUDE_CONFIG_DIR; do
  if [ -n "${!v+x}" ]; then printf '%s=%s\n' "$v" "${!v}"; else printf '%s:unset\n' "$v"; fi
done > "$d/$stub_cli-env-$n.txt"
wc -c < /dev/stdin > "$d/$stub_cli-stdin-$n.txt"
pwd > "$d/$stub_cli-cwd-$n.txt"
echo $$ > "$d/$stub_cli-pid-$n.txt"
