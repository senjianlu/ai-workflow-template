#!/usr/bin/env bash
# 执行 plan.md 的测试用例。用法:bash run.sh tcNN
# tc01 读本机经 apt 安装的 cordee 与 cordee 仓库($CORDEE_SRC,缺省 ~/Projects/cordee);
# tc05 用真实 cordee 选号(不调用 codex);tc04、tc08 复用 1.8.0 任务的套件;其余只读本仓文件
# 或在项目外(mktemp -d)用假 cordee 与探针脚本。
# 每条断言打印 [OK] / [FAIL];全部成立 exit 0,否则 exit 1。
set -uo pipefail

TESTS=$(cd "$(dirname "$0")" && pwd)
PROJ=$(cd "$TESTS/../../../../.." && pwd)
SUITE_180="$PROJ/.ai/2026-12-05/review-cordee-pick/assets/tests/run.sh"
COPY="$PROJ/.claude/skills/cordee-codex/SKILL.md"
INST=/usr/share/cordee/skills/cordee-codex/SKILL.md
CORDEE_SRC=${CORDEE_SRC:-$HOME/Projects/cordee}
BASE=224b866                      # 1.8.0 发版提交
TASK_DIR=.ai/2026-12-07/cordee-skill-sync
FALLBACK_MSG="running the script with the caller's environment"
WORK=$(mktemp -d)
cleanup() { if [ "${RAWF_TEST_KEEP:-}" = 1 ]; then echo "夹具保留在:$WORK"; else rm -rf "$WORK"; fi; }
trap cleanup EXIT

FAILS=0
ok() { echo "[OK] $*"; }
ng() { echo "[FAIL] $*"; FAILS=$((FAILS + 1)); }
check() { local d=$1; shift; if "$@"; then ok "$d"; else ng "$d"; fi; }
has() { grep -qF -- "$2" <<< "$1"; }       # has <文本> <子串>
hasnt() { ! grep -qF -- "$2" <<< "$1"; }

# step_of <SKILL.md> <标记>:取含该标记的编号步骤("N. " 开头到下一个 "M. " 之前),
# 各行去掉行首空白后无分隔拼接,使跨行折断的中文词组仍可匹配
step_of() {
  awk -v mark="$2" '
    /^[0-9]+\. / { if (blk ~ mark) { print blk; found = 1; exit } blk = "" }
    { line = $0; sub(/^[[:space:]]+/, "", line); blk = blk line }
    END { if (!found && blk ~ mark) print blk }' "$1"
}

# snippet3:副本里 "### ③ " 之后第一个 ```bash 代码块的原文
snippet3() {
  awk '/^### ③ / { s = 1; next }
       s == 1 && /^```bash[[:space:]]*$/ { s = 2; next }
       s == 2 && /^```[[:space:]]*$/ { exit }
       s == 2 { print }' "$COPY"
}

# make_probe <名字>:生成探针脚本,只用 shell 内建命令把看到的三个变量写到 $WORK/<名字>.env
make_probe() {
  local p="$WORK/$1.sh" o="$WORK/$1.env"
  cat > "$p" <<EOF
{
  for v in CODEX_HOME CODEX_API_KEY CODEX_ACCESS_TOKEN; do
    if [ -n "\${!v+x}" ]; then printf '%s=%s\n' "\$v" "\${!v}"; else printf '%s:unset\n' "\$v"; fi
  done
} > '$o'
EOF
  echo "$p"
}

# run_snippet <名字> [env 前缀参数...]:script=<探针> 加 ③ 片段写成运行器,在调用方环境
# (无 CODEX_HOME,两个 API 变量为占位值)下执行;stderr 写到 $WORK/<名字>.err,退出码入 RC
run_snippet() {
  local name=$1; shift
  local probe runner="$WORK/$name.runner.sh"
  probe=$(make_probe "$name")
  { printf "script='%s'\n" "$probe"; snippet3; } > "$runner"
  env -u CODEX_HOME CODEX_API_KEY=caller-key CODEX_ACCESS_TOKEN=caller-token "$@" \
    bash "$runner" >"$WORK/$name.out" 2>"$WORK/$name.err"
  RC=$?
}

caller_env_seen() {   # 探针看到的是调用方原有的环境
  local e="$WORK/$1.env"
  grep -qxF 'CODEX_HOME:unset' "$e" && grep -qxF 'CODEX_API_KEY=caller-key' "$e" &&
    grep -qxF 'CODEX_ACCESS_TOKEN=caller-token' "$e"
}

# --- 用例 -------------------------------------------------------------------
tc01() {
  local name help
  check "本机经 apt 安装的 cordee 版本为 0.2.0" \
    [ "$(dpkg-query -W -f='${Version}' cordee 2>/dev/null)" = 0.2.0 ]
  check "已安装的 SKILL.md 存在" [ -f "$INST" ]
  check "入库副本与已安装的文件逐字节相同" cmp -s "$COPY" "$INST"
  if git -C "$CORDEE_SRC" show v0.2.0:skills/cordee-codex/SKILL.md > "$WORK/tag-skill.md" 2>/dev/null; then
    ok "读到 cordee 仓库 v0.2.0 tag 的 skills/cordee-codex/SKILL.md"
    check "入库副本与 v0.2.0 tag 的同名文件逐字节相同" cmp -s "$COPY" "$WORK/tag-skill.md"
  else
    ng "读到 cordee 仓库 v0.2.0 tag 的 skills/cordee-codex/SKILL.md($CORDEE_SRC)"
  fi
  name=$(awk '/^---[[:space:]]*$/ { n++; next }
              n == 1 && /^name:/ { sub(/^name:[[:space:]]*/, ""); print; exit }' "$COPY")
  check "副本 frontmatter 的 name 为 cordee-codex" [ "$name" = cordee-codex ]
  help=$(cordee codex pick --help 2>&1)
  check "pick --help 含 --path" has "$help" '--path'
  check "pick --help 含 --max-age" has "$help" '--max-age'
  check "reset list --help 以 0 退出" bash -c 'cordee codex reset list --help >/dev/null 2>&1'
}

tc02() {
  local s
  check "副本含「### ③ 包装脚本」小节" grep -q '^### ③ 包装脚本' "$COPY"
  check "副本含规则 4「被限流后」" grep -q '^4\. \*\*被限流后\*\*' "$COPY"
  check "副本规则 6 含 all_exhausted" grep -qF 'all_exhausted' "$COPY"
  check "副本规则 6 含 cordee codex reset list" grep -qF 'cordee codex reset list' "$COPY"
  check "副本「禁止」含不替用户执行 cordee codex reset use" grep -qF -- '- 不替用户执行 `cordee codex reset use`' "$COPY"
  s=$(snippet3)
  check "③ 的代码块可取出且以 bash \"\$script\" 运行脚本" has "$s" 'bash "$script"'
}

tc03() {
  local f script b k
  for f in rawf-review:review.sh rawf-plan:plan-review.sh; do
    script=${f#*:}; f=${f%%:*}
    b=$(step_of "$PROJ/.claude/skills/$f/SKILL.md" '发起前选 Codex 账号')
    check "$f 取到含「发起前选 Codex 账号」的步骤" [ -n "$b" ]
    for k in cordee-codex '③' '包装脚本' "bash .ai-workflow/scripts/$script" '重置卡' \
             '被限流后' '额度用尽或限流' '不是这类报错' '再次失败' \
             '所有账号都已耗尽' '由用户决定' '不等用户回复'; do
      check "$f 该步骤含「$k」" has "$b" "$k"
    done
    check "$f 该步骤不再含旧转述「skill 里写在 \`codex\` 前面的环境」" \
      hasnt "$b" 'skill 里写在 `codex` 前面的环境'
    check "$f 全文不再含旧转述(逐行查)" \
      bash -c '! grep -qF "skill 里写在 \`codex\` 前面的环境" "$1"' _ "$PROJ/.claude/skills/$f/SKILL.md"
    check "对照:改动前的 $f(1.8.0)含旧转述,本断言能识别它" \
      bash -c 'git -C "$1" show "$2:.claude/skills/$3/SKILL.md" | grep -qF "skill 里写在 \`codex\` 前面的环境"' \
      _ "$PROJ" "$BASE" "$f"
    check "$f 全文不含 cordee 的具体命令「cordee codex」" \
      bash -c '! grep -qF "cordee codex" "$1"' _ "$PROJ/.claude/skills/$f/SKILL.md"
    check "$f 全文不含「--max-age」" \
      bash -c '! grep -qF -- "--max-age" "$1"' _ "$PROJ/.claude/skills/$f/SKILL.md"
  done
}

tc04() {
  local out rc
  cd "$PROJ" || { ng "进入项目目录"; return; }
  check "两个评审脚本相对 1.8.0($BASE)没有改动" git diff --quiet "$BASE" -- .ai-workflow/scripts/
  check ".ai-workflow/scripts/ 下没有新增的未跟踪文件" \
    [ -z "$(git ls-files --others --exclude-standard -- .ai-workflow/scripts/)" ]
  out=$(env -u CODEX_HOME -u CODEX_API_KEY -u CODEX_ACCESS_TOKEN bash "$SUITE_180" tc05 2>&1); rc=$?
  printf '%s\n' "$out" | sed 's/^/    | /'
  check "1.8.0 套件 tc05 以 0 退出" [ "$rc" -eq 0 ]
  check "1.8.0 套件 tc05 没有失败断言" hasnt "$out" '[FAIL]'
}

tc05() {
  local e home homes
  command -v cordee >/dev/null 2>&1 || { ng "本机有 cordee"; return; }
  run_snippet real
  e="$WORK/real.env"
  echo "    | 运行器 exit $RC;stderr:"; sed 's/^/    | /' "$WORK/real.err"
  echo "    | 探针看到:"; sed 's/^/    | /' "$e"
  check "③ 片段以 0 退出" [ "$RC" -eq 0 ]
  if grep -qxF 'CODEX_HOME:unset' "$e"; then
    echo "走的是:② 回退(选号失败,未得到选中一支的真机验证)"
    check "stderr 含回退提示" grep -qF -- "$FALLBACK_MSG" "$WORK/real.err"
    check "探针看到调用方原有的三个变量" caller_env_seen real
  else
    echo "走的是:① 选中"
    home=$(sed -n 's/^CODEX_HOME=//p' "$e")
    check "CODEX_HOME 为绝对路径" bash -c '[[ "$1" == /* ]]' _ "$home"
    check "CODEX_HOME 指向已存在的目录" [ -d "$home" ]
    homes=$(cordee codex list --json 2>/dev/null | jq -r '.accounts[].home')
    check "CODEX_HOME 是 cordee codex list --json 中某个账号的 home" grep -qxF -- "$home" <<< "$homes"
    check "探针看不到 CODEX_API_KEY" grep -qxF 'CODEX_API_KEY:unset' "$e"
    check "探针看不到 CODEX_ACCESS_TOKEN" grep -qxF 'CODEX_ACCESS_TOKEN:unset' "$e"
  fi
}

tc06() {
  local fake="$WORK/fakebin" noc="$WORK/nocordee-bin" bash_bin
  # ① 假 cordee:codex pick 以退出码 4 结束、无输出
  mkdir -p "$fake"
  printf '#!/bin/sh\n[ "$1 $2" = "codex pick" ] && exit 4\nexit 99\n' > "$fake/cordee"
  chmod +x "$fake/cordee"
  run_snippet exhausted PATH="$fake:$PATH"
  echo "    | ① 运行器 exit $RC;stderr:"; sed 's/^/    | /' "$WORK/exhausted.err"
  check "① 运行器以 0 退出" [ "$RC" -eq 0 ]
  check "① stderr 恰为一行回退提示(退出码 4)" bash -c \
    '[ "$(wc -l < "$1")" -eq 1 ] && grep -qxF "cordee: pick failed (exit code 4), $2" "$1"' \
    _ "$WORK/exhausted.err" "$FALLBACK_MSG"
  check "① 探针看到调用方原有的三个变量" caller_env_seen exhausted
  # ② PATH 里没有 cordee:临时 bin 只链入片段要用的 env 与 bash
  mkdir -p "$noc"
  ln -s "$(command -v env)" "$noc/env"
  bash_bin=$(command -v bash); ln -s "$bash_bin" "$noc/bash"
  check "② 临时 PATH 里找不到 cordee" bash -c '! PATH="$1" command -v cordee >/dev/null' _ "$noc"
  local probe runner="$WORK/nocordee.runner.sh"
  probe=$(make_probe nocordee)
  { printf "script='%s'\n" "$probe"; snippet3; } > "$runner"
  env -u CODEX_HOME CODEX_API_KEY=caller-key CODEX_ACCESS_TOKEN=caller-token PATH="$noc" \
    "$bash_bin" "$runner" >"$WORK/nocordee.out" 2>"$WORK/nocordee.err"
  RC=$?
  echo "    | ② 运行器 exit $RC;stderr:"; sed 's/^/    | /' "$WORK/nocordee.err"
  check "② 运行器以 0 退出" [ "$RC" -eq 0 ]
  check "② stderr 为空" [ ! -s "$WORK/nocordee.err" ]
  check "② 探针看到调用方原有的三个变量" caller_env_seen nocordee
}

tc07() {
  local l181 l180 entry f changed extra=0
  cd "$PROJ" || { ng "进入项目目录"; return; }
  l181=$(grep -n '^## \[1\.8\.1\]' CHANGELOG.md | head -n 1 | cut -d: -f1)
  l180=$(grep -n '^## \[1\.8\.0\]' CHANGELOG.md | head -n 1 | cut -d: -f1)
  if [ -n "$l181" ] && [ -n "$l180" ] && [ "$l181" -lt "$l180" ]; then
    ok "CHANGELOG 的 [1.8.1] 在 [1.8.0] 之前"
    entry=$(sed -n "${l181},$((l180 - 1))p" CHANGELOG.md)
  else
    ng "CHANGELOG 的 [1.8.1] 在 [1.8.0] 之前"; entry=
  fi
  check "[1.8.1] 条目含「### 升级指引」" has "$entry" '### 升级指引'
  check "[1.8.1] 条目写明 cordee 0.2.0" has "$entry" 'cordee 0.2.0'
  check "CHANGELOG 头部「可整体替换」一行仍含 .claude/skills/cordee-codex" \
    bash -c 'grep -m 1 "^- 可整体替换:" CHANGELOG.md | grep -qF ".claude/skills/cordee-codex"'
  check "TEMPLATE-VERSION 为 1.8.1" [ "$(head -n 1 .ai-workflow/TEMPLATE-VERSION)" = "version: 1.8.1" ]
  changed=$( { git diff --name-only "$BASE"; git ls-files --others --exclude-standard; } | sort -u)
  echo "    | 相对 $BASE 改动与新增的文件:"; printf '%s\n' "$changed" | sed 's/^/    | /'
  for f in .claude/skills/cordee-codex/SKILL.md .claude/skills/rawf-review/SKILL.md \
           .claude/skills/rawf-plan/SKILL.md CHANGELOG.md .ai-workflow/TEMPLATE-VERSION; do
    check "范围内的 $f 已改动" grep -qxF -- "$f" <<< "$changed"
  done
  while IFS= read -r f; do
    [ -z "$f" ] && continue
    case "$f" in
      .claude/skills/cordee-codex/SKILL.md|.claude/skills/rawf-review/SKILL.md|\
      .claude/skills/rawf-plan/SKILL.md|CHANGELOG.md|.ai-workflow/TEMPLATE-VERSION|\
      "$TASK_DIR"/*) ;;
      *) ng "范围外的改动:$f"; extra=1 ;;
    esac
  done <<< "$changed"
  [ "$extra" -eq 0 ] && ok "没有范围外的改动"
}

tc08() {
  local t out rc
  for t in tc01 tc02 tc03 tc04 tc08; do
    out=$(env -u CODEX_HOME -u CODEX_API_KEY -u CODEX_ACCESS_TOKEN bash "$SUITE_180" "$t" 2>&1); rc=$?
    printf '%s\n' "$out" | sed "s/^/    | [$t] /"
    check "1.8.0 套件 $t 以 0 退出" [ "$rc" -eq 0 ]
    check "1.8.0 套件 $t 没有失败断言" hasnt "$out" '[FAIL]'
  done
}

case "${1:-}" in
  tc0[1-8]) "$1" ;;
  *) echo "用法:bash run.sh tc01..tc08" >&2; exit 2 ;;
esac
echo "失败断言数:$FAILS"
[ "$FAILS" -eq 0 ]
