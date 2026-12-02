#!/usr/bin/env bash
# 执行 plan.md 的测试用例。用法:bash run.sh tcNN
# 基线一律取 git show v1.6.0:<路径>。tc04 / tc05 在项目外(mktemp -d)建临时目录,
# 用 npx skills@1.9.1(需能访问 npm registry),并关闭遥测。
# 每条断言打印 [OK] / [FAIL];全部成立 exit 0,否则 exit 1。
set -uo pipefail

TESTS=$(cd "$(dirname "$0")" && pwd)
PROJ=$(cd "$TESTS/../../../../.." && pwd)
BASE=v1.6.0
SKILLS_CLI='skills@1.9.1'
STACKS=(stack-worker stack-next stack-fastapi stack-scrapy)
WORK=$(mktemp -d)
cleanup() {
  if [ "${RAWF_TEST_KEEP:-}" = 1 ]; then echo "临时目录保留在:$WORK"; else rm -rf "$WORK"; fi
}
trap cleanup EXIT
export DISABLE_TELEMETRY=1 DO_NOT_TRACK=1
cd "$PROJ" || exit 1

FAILS=0
ok() { echo "[OK] $*"; }
ng() { echo "[FAIL] $*"; FAILS=$((FAILS + 1)); }
check() { local d=$1; shift; if "$@"; then ok "$d"; else ng "$d"; fi; }
has() { grep -qF -- "$2" <<< "$1"; }       # has <文本> <子串>
hasnt() { ! grep -qF -- "$2" <<< "$1"; }
base() { git show "$BASE:$1"; }
same_nonempty() { [ -n "$1" ] && [ "$1" = "$2" ]; }          # 两值相等且非空
lt_nonempty() { [ -n "$1" ] && [ -n "$2" ] && [ "$1" -lt "$2" ]; }
# fm_version_ok <frontmatter 文本>:metadata 下有 version: "1.0.0"
fm_version_ok() {
  awk '/^metadata:$/ { m = 1; next }
       m && /^  version: "1\.0\.0"$/ { f = 1 }
       m && /^[^ ]/ { m = 0 }
       END { exit !f }' <<< "$1"
}
strip_ansi() { sed 's/\x1b\[[0-9;?]*[a-zA-Z]//g'; }
# section <文件> <标题行>:从该标题行到下一个同级或更高级标题之前(不含)
section() {
  awk -v h="$2" '
    $0 == h { on = 1; lvl = match($0, /[^#]/) - 1; print; next }
    on && /^#+ / { l = match($0, /[^#]/) - 1; if (l <= lvl) exit }
    on' "$1"
}
# skills_cli <目录> <参数...>:在该目录里跑 CLI,输出(去 ANSI)进 OUT,退出码进 RC
skills_cli() {
  local dir=$1; shift
  OUT=$(cd "$dir" && npx --yes "$SKILLS_CLI" "$@" 2>&1 | strip_ansi; exit "${PIPESTATUS[0]}")
  RC=$?
}
consumer() {   # consumer <名字>:项目外的空 git 仓,模拟下游项目
  local d="$WORK/$1"
  mkdir -p "$d" && (cd "$d" && git init -q . ) >/dev/null 2>&1 || return 1
  echo "$d"
}

# --- TC-01 迁移无丢失 ---------------------------------------------------------
tc01() {
  python3 "$TESTS/tc01_migration.py" "$PROJ"
  check "tc01_migration.py 退出码为 0" [ $? -eq 0 ]
}

# --- TC-02 模板正文不再含栈内容 -------------------------------------------------
tc02() {
  local h w n sec
  # (1) AGENTS.md
  for h in '### 前端' '### 后端' '### 爬虫' '### Cloudflare Worker' '### 部署'; do
    check "AGENTS.md 没有标题「$h」" bash -c '! grep -qxF -- "$1" AGENTS.md' _ "$h"
  done
  for w in 'Next.js' 'FastAPI' 'Scrapy' 'wrangler' 'shadcn'; do
    check "AGENTS.md 全文不含 $w" bash -c '! grep -qF -- "$1" AGENTS.md' _ "$w"
  done
  for h in '## 技术栈' '## 目录约定' '## 通用硬规则' '## Git 提交规范' '## Skill 基线'; do
    n=$(grep -c -- "^$h" AGENTS.md)
    check "AGENTS.md 的「$h」恰好一次(实际 $n)" [ "$n" -eq 1 ]
  done
  check "「仓库根」表的 apps/<name>/ 一行仍在" grep -qF '| `apps/<name>/` | 可部署单元' AGENTS.md
  # (2) .claude/skills
  check "rawf-stack-scrapy 目录不存在" [ ! -e .claude/skills/rawf-stack-scrapy ]
  for h in rawf-plan rawf-implement rawf-review rawf-report; do
    check "流程 skill $h 仍在" [ -f ".claude/skills/$h/SKILL.md" ]
  done
  # (3) review-standards.md
  sec=$(section .ai-workflow/review-standards.md '## 技术栈评审关注点')
  check "「技术栈评审关注点」小节存在" [ -n "$sec" ]
  check "小节含 .agents/skills/*/review-focus.md" has "$sec" '.agents/skills/*/review-focus.md'
  check "小节含 docs/review-focus.md" has "$sec" 'docs/review-focus.md'
  for w in 'Scrapy' 'FastAPI' 'TypeScript' 'Cloudflare Workers'; do
    check "小节不含 $w" hasnt "$sec" "$w"
  done
  check "小节标题之前的内容与基线逐字节相同" cmp -s \
    <(base .ai-workflow/review-standards.md | sed -n '1,/^## 技术栈评审关注点$/p') \
    <(sed -n '1,/^## 技术栈评审关注点$/p' .ai-workflow/review-standards.md)
  n=$(base .ai-workflow/review-standards.md | sed -n '1,/^## 技术栈评审关注点$/p' | wc -l)
  echo "    (逐字节比较的范围:基线前 $n 行)"
}

# --- TC-03 skills 结构校验 ------------------------------------------------------
tc03() {
  local s fm actual expect
  actual=$(ls -A skills | LC_ALL=C sort | tr '\n' ' ')
  expect=$(printf '%s\n' README.md "${STACKS[@]}" | LC_ALL=C sort | tr '\n' ' ')
  check "skills/ 下恰有 README.md 与四个目录(实际:$actual)" [ "$actual" = "$expect" ]
  for s in "${STACKS[@]}"; do
    actual=$(ls -A "skills/$s" | LC_ALL=C sort | tr '\n' ' ')
    check "$s 恰有三个文件(实际:$actual)" [ "$actual" = "CHANGELOG.md SKILL.md review-focus.md " ]
    fm=$(awk 'NR == 1 && $0 != "---" { exit } NR > 1 && $0 == "---" { exit } NR > 1' "skills/$s/SKILL.md")
    check "$s 的 frontmatter name 等于目录名" grep -qx "name: $s" <<< "$fm"
    check "$s 的 description 非空" grep -qE '^description: .+' <<< "$fm"
    check "$s 的 metadata.version 为 1.0.0" fm_version_ok "$fm"
    check "$s 的 CHANGELOG 有 1.0.0 条目" grep -qE '^## 1\.0\.0( |$)' "skills/$s/CHANGELOG.md"
    check "$s 的 review-focus.md 非空" [ -s "skills/$s/review-focus.md" ]
  done
  check "skills/ 下没有 rawf- 开头的 skill" bash -c '! ls -A skills | grep -q "^rawf-"'
  check "没有任何 SKILL.md 的 name 以 rawf- 开头" bash -c '! grep -lE "^name: rawf-" skills/*/SKILL.md'
}

# --- TC-04 skills CLI 按名安装 ---------------------------------------------------
tc04() {
  local c s keys h1 h2
  c=$(consumer c1) || { ng "临时目录 c1"; return; }
  # (1) --list
  skills_cli "$c" add "$PROJ" --list
  LIST_OUT=$OUT
  check "(1) --list 退出码 0(实际 $RC)" [ "$RC" -eq 0 ]
  for s in "${STACKS[@]}"; do check "(1) --list 输出含 $s" has "$LIST_OUT" "$s"; done
  # (2) 只装 stack-worker
  skills_cli "$c" add "$PROJ" --skill stack-worker --agent claude-code codex -y
  check "(2) 安装退出码 0(实际 $RC)" [ "$RC" -eq 0 ]
  [ "$RC" -eq 0 ] || printf '%s\n' "$OUT" | sed 's/^/    | /'
  check "(2) .agents/skills/ 下只有 stack-worker" [ "$(ls -A "$c/.agents/skills" 2>/dev/null | tr '\n' ' ')" = "stack-worker " ]
  check "(2) 安装内容与源目录 diff -r 无差异" diff -r "$PROJ/skills/stack-worker" "$c/.agents/skills/stack-worker"
  check "(2) .claude/skills/stack-worker 是符号链接" [ -L "$c/.claude/skills/stack-worker" ]
  check "(2) 链接指向 ../../.agents/skills/stack-worker" [ "$(readlink "$c/.claude/skills/stack-worker" 2>/dev/null)" = "../../.agents/skills/stack-worker" ]
  keys=$(jq -r '.skills | keys | join(",")' "$c/skills-lock.json" 2>/dev/null)
  check "(2) skills-lock.json 只有 stack-worker 一个键(实际:$keys)" [ "$keys" = "stack-worker" ]
  h1=$(jq -r '.skills["stack-worker"].computedHash // empty' "$c/skills-lock.json" 2>/dev/null)
  check "(2) 锁文件带 computedHash" [ -n "$h1" ]
  check "(2) .agents/skills 与 .claude/skills 下没有 rawf-*" bash -c \
    '! ls -A "$1/.agents/skills" "$1/.claude/skills" 2>/dev/null | grep -q "^rawf-"' _ "$c"
  # (3) 再装 stack-scrapy
  skills_cli "$c" add "$PROJ" --skill stack-scrapy --agent claude-code codex -y
  check "(3) 安装退出码 0(实际 $RC)" [ "$RC" -eq 0 ]
  check "(3) 两个 skill 并存" [ "$(ls -A "$c/.agents/skills" 2>/dev/null | LC_ALL=C sort | tr '\n' ' ')" = "stack-scrapy stack-worker " ]
  keys=$(jq -r '.skills | keys | join(",")' "$c/skills-lock.json" 2>/dev/null)
  check "(3) 锁文件两个键(实际:$keys)" [ "$keys" = "stack-scrapy,stack-worker" ]
  h2=$(jq -r '.skills["stack-worker"].computedHash // empty' "$c/skills-lock.json" 2>/dev/null)
  check "(3) stack-worker 的哈希未变" same_nonempty "$h1" "$h2"
  check "(3) stack-worker 的内容未变" diff -r "$PROJ/skills/stack-worker" "$c/.agents/skills/stack-worker"
  check "(3) stack-scrapy 的内容与源目录一致" diff -r "$PROJ/skills/stack-scrapy" "$c/.agents/skills/stack-scrapy"
  echo "    锁文件:"; sed 's/^/    | /' "$c/skills-lock.json" 2>/dev/null
}

# --- TC-05 异常路径 --------------------------------------------------------------
tc05() {
  local c
  c=$(consumer c2) || { ng "临时目录 c2"; return; }
  # (1) 名字不存在
  skills_cli "$c" add "$PROJ" --skill stack-nope --agent claude-code codex -y
  check "(1) 退出码非 0(实际 $RC)" [ "$RC" -ne 0 ]
  check "(1) 输出含 SKILLS_NO_MATCHING_SKILLS" has "$OUT" 'SKILLS_NO_MATCHING_SKILLS'
  check "(1) 没有落 .agents/" [ ! -e "$c/.agents" ]
  check "(1) 没有落 .claude/" [ ! -e "$c/.claude" ]
  check "(1) 没有落 skills-lock.json" [ ! -e "$c/skills-lock.json" ]
  # (2) 不带 --skill 的 --list 会连 rawf-* 一起列出
  skills_cli "$c" add "$PROJ" --list
  check "(2) --list 退出码 0(实际 $RC)" [ "$RC" -eq 0 ]
  check "(2) --list 输出同时含 rawf-plan" has "$OUT" 'rawf-plan'
  check "(2) --list 输出含 stack-worker" has "$OUT" 'stack-worker'
}

# --- TC-06 评审指令的接缝文案 -----------------------------------------------------
tc06() {
  local f row dim n
  check "review.md 含 .agents/skills/*/review-focus.md" grep -qF '.agents/skills/*/review-focus.md' .ai-workflow/prompts/review.md
  check "review.md 含 docs/review-focus.md" grep -qF 'docs/review-focus.md' .ai-workflow/prompts/review.md
  row=$(grep -- '^| convention |' .ai-workflow/prompts/plan-review.md)
  check "plan-review.md 的 convention 表行含 .agents/skills/" has "$row" '.agents/skills/'
  dim=$(grep -A1 -- '^4\. 与既有约定的冲突' .ai-workflow/prompts/plan-review.md)
  check "plan-review.md 全量评审第 4 维度含 .agents/skills/" has "$dim" '.agents/skills/'
  for f in review.md plan-review.md; do
    check "$f 的 {{…}} 占位符(名字与次数)与基线相同" cmp -s \
      <(base ".ai-workflow/prompts/$f" | grep -o '{{[A-Za-z_]*}}' | LC_ALL=C sort | uniq -c) \
      <(grep -o '{{[A-Za-z_]*}}' ".ai-workflow/prompts/$f" | LC_ALL=C sort | uniq -c)
    echo "    $f 占位符:$(grep -o '{{[A-Za-z_]*}}' ".ai-workflow/prompts/$f" | LC_ALL=C sort | uniq -c | tr -s ' ' | tr '\n' ';')"
  done
  n=$(wc -c < .ai-workflow/prompts/review.md)
  check "review.md 字节数小于 100000(实际 $n)" [ "$n" -lt 100000 ]
}

# --- TC-07 评审脚本回归 -----------------------------------------------------------
tc07() {
  local prev="$PROJ/.ai/2026-11-24/snapshot-excludes-prompt-limit/assets/tests/run.sh" tc rc
  check "上一任务的脚本测试存在" [ -f "$prev" ]
  for tc in tc01 tc02 tc03 tc04 tc06; do
    echo "--- 上一任务 $tc ---"
    bash "$prev" "$tc"
    rc=$?
    check "上一任务 $tc exit 0(实际 $rc)" [ "$rc" -eq 0 ]
  done
}

# --- TC-08 发版与文档一致性 --------------------------------------------------------
tc08() {
  local entry merge own step3 diffcmd sec a b
  check "TEMPLATE-VERSION 为 1.7.0" grep -qx 'version: 1.7.0' .ai-workflow/TEMPLATE-VERSION
  check "CHANGELOG 有 [1.7.0] 条目" grep -q '^## \[1\.7\.0\]' CHANGELOG.md
  a=$(grep -n '^## \[1\.7\.0\]' CHANGELOG.md | cut -d: -f1)
  b=$(grep -n '^## \[1\.6\.0\]' CHANGELOG.md | cut -d: -f1)
  check "1.7.0 条目排在 1.6.0 之前" lt_nonempty "$a" "$b"
  entry=$(awk '/^## \[1\.7\.0\]/ { on = 1; next } /^## \[/ { on = 0 } on' CHANGELOG.md)
  check "1.7.0 条目含「升级指引」" has "$entry" '### 升级指引'
  merge=$(grep -- '^- 需人工合并:' CHANGELOG.md | head -1)
  own=$(grep -- '^- 项目自有' CHANGELOG.md | head -1)
  check "归类行:「项目自有」含 .agents/skills/" has "$own" '.agents/skills/'
  check "归类行:「项目自有」含 skills-lock.json" has "$own" 'skills-lock.json'
  check "归类行:「需人工合并」不含 .agents/skills/" hasnt "$merge" '.agents/skills/'
  check "归类行:「需人工合并」不含 skills-lock.json" hasnt "$merge" 'skills-lock.json'
  check "README 不含 rawf-stack-" bash -c '! grep -qF "rawf-stack-" README.md'
  sec=$(section README.md '## 栈规范 skills')
  check "README 有「栈规范 skills」一节" [ -n "$sec" ]
  check "该节含按名安装命令" has "$sec" 'npx skills add senjianlu/ai-workflow-template --skill'
  step3=$(section README.md '## 开新项目' | awk '/^3\. / { on = 1 } /^4\. / { on = 0 } on')
  check "「开新项目」第 3 步提到删除 skills/" has "$step3" '删除顶层 `skills/`'
  diffcmd=$(awk '/^git diff "v\$OLD\.\.v\$NEW"/ { on = 1 } on && /^```/ { exit } on' README.md)
  check "升级 diff 命令存在" [ -n "$diffcmd" ]
  check "升级 diff 命令不含 skills-lock.json" hasnt "$diffcmd" 'skills-lock.json'
  check "升级 diff 命令不含 .agents/skills" hasnt "$diffcmd" '.agents/skills'
  check "t0017 决策文件存在" [ -f docs/decisions/t0017-stack-standards-as-skills.md ]
  check "t0007 含 t0017" grep -qF 't0017' docs/decisions/t0007-scrapy-standard-stack.md
  check "t0013 含 t0017" grep -qF 't0017' docs/decisions/t0013-workers-standard-stack.md
  check "docs/README.md 含 review-focus.md" grep -qF 'review-focus.md' docs/README.md
}

case "${1:-}" in
  tc01|tc02|tc03|tc04|tc05|tc06|tc07|tc08) "$1" ;;
  *) echo "用法:bash run.sh tc01..tc08" >&2; exit 2 ;;
esac
echo "失败断言数:$FAILS"
[ "$FAILS" -eq 0 ]
