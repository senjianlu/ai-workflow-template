#!/usr/bin/env bash
# 执行 plan.md 的测试用例。用法:bash run.sh tcNN
# 基线取 tag v1.7.0。tc04 在项目外(mktemp -d)建临时目录,用 npx skills@1.9.1
# (需能访问 npm registry),并关闭遥测。
# 每条断言打印 [OK] / [FAIL];全部成立 exit 0,否则 exit 1。
set -uo pipefail

TESTS=$(cd "$(dirname "$0")" && pwd)
PROJ=$(cd "$TESTS/../../../../.." && pwd)
BASE=v1.7.0
SKILLS_CLI='skills@1.9.1'
SK=skills/stack-worker
RPC=$SK/references/rpc.md
HTTP=$SK/references/http.md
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
has() { grep -qF -- "$2" <<< "$1"; }                  # has <文本> <子串>
hasnt() { ! grep -qF -- "$2" <<< "$1"; }
fhas() { grep -qF -- "$2" "$1"; }                     # fhas <文件> <子串>
fhasnt() { ! grep -qF -- "$2" "$1"; }
lt_nonempty() { [ -n "$1" ] && [ -n "$2" ] && [ "$1" -lt "$2" ]; }
strip_ansi() { sed 's/\x1b\[[0-9;?]*[a-zA-Z]//g'; }
# section <文件> <标题行>:从该标题行到下一个同级或更高级标题之前(不含)
section() {
  awk -v h="$2" '
    $0 == h { on = 1; lvl = match($0, /[^#]/) - 1; print; next }
    on && /^#+ / { l = match($0, /[^#]/) - 1; if (l <= lvl) exit }
    on' "$1"
}
# without_section <标题行>:从 stdin 去掉该节(到下一个同级或更高级标题之前)
without_section() {
  awk -v h="$1" '
    $0 == h { skip = 1; lvl = match($0, /[^#]/) - 1; next }
    skip && /^#+ / { l = match($0, /[^#]/) - 1; if (l <= lvl) skip = 0 }
    !skip'
}
# check_status_table <文件>:解析「状态码与通用错误码」一节的表格。
# 每个错误码只能对应一个状态码,且通用错误码齐全;不满足则打印原因并返回非 0。
check_status_table() {
  section "$1" '## 状态码与通用错误码' | awk -F'|' '
    /^\| *[0-9][0-9][0-9] *\|/ {
      st = $2; gsub(/ /, "", st)
      cell = $3
      if (match(cell, /`[A-Z_]+`/)) {
        code = substr(cell, RSTART + 1, RLENGTH - 2)
        rows++
        if (code in seen && seen[code] != st) { dup[code] = seen[code] "、" st }
        else seen[code] = st
      }
    }
    END {
      bad = 0
      for (c in dup) { printf "错误码 %s 对应了多个状态码:%s\n", c, dup[c]; bad = 1 }
      n = split("INVALID_INPUT UNAUTHORIZED FORBIDDEN NOT_FOUND METHOD_NOT_ALLOWED RATE_LIMITED INTERNAL_ERROR UNAVAILABLE CONFIG_MISSING", need, " ")
      for (i = 1; i <= n; i++) if (!(need[i] in seen)) { printf "缺少通用错误码 %s\n", need[i]; bad = 1 }
      if (rows == 0) { print "没有解析到任何带错误码的行"; bad = 1 }
      printf "解析到 %d 行带错误码的记录\n", rows
      exit bad
    }'
}
fm() { awk 'NR == 1 && $0 != "---" { exit } NR > 1 && $0 == "---" { exit } NR > 1' "$1"; }

# --- TC-01 结构与版本 ----------------------------------------------------------
tc01() {
  local f a b p
  f=$(fm "$SK/SKILL.md")
  check "frontmatter name 为 stack-worker" grep -qx 'name: stack-worker' <<< "$f"
  check "description 非空" grep -qE '^description: .+' <<< "$f"
  check "metadata.version 为 2.0.0" grep -qx '  version: "2.0.0"' <<< "$f"
  for p in references/rpc.md references/http.md; do
    check "$p 存在且非空" [ -s "$SK/$p" ]
    check "SKILL.md 有指向 $p 的相对链接" fhas "$SK/SKILL.md" "]($p)"
  done
  a=$(grep -n '^## 2\.0\.0' "$SK/CHANGELOG.md" | cut -d: -f1)
  b=$(grep -n '^## 1\.0\.0' "$SK/CHANGELOG.md" | cut -d: -f1)
  check "CHANGELOG 的 2.0.0 条目排在 1.0.0 之前" lt_nonempty "$a" "$b"
  for p in skills/stack-next skills/stack-fastapi skills/stack-scrapy skills/README.md; do
    check "$p 相对 $BASE 没有差异" git diff --quiet "$BASE" -- "$p"
  done
  check "其余三个栈规范下没有未跟踪的新文件" bash -c \
    '[ -z "$(git ls-files --others --exclude-standard -- skills/stack-next skills/stack-fastapi skills/stack-scrapy)" ]'
}

# --- TC-02 决策与鉴权落到文本 ---------------------------------------------------
tc02() {
  local s row idem
  # ① RPC 入口
  for s in 'extends WorkerEntrypoint<Env>' '<Name>Rpc' '<Name>AdminRpc' '"entrypoint"'; do
    check "① rpc.md 含 $s" fhas "$RPC" "$s"
  done
  row=$(grep -- '^| 入口 |' "$SK/SKILL.md")
  check "① SKILL.md 入口一行含 <Name>Rpc" has "$row" '<Name>Rpc'
  check "① SKILL.md 入口一行含 queue" has "$row" 'queue'
  check "① SKILL.md 入口一行不含「只承载」" hasnt "$row" '只承载'
  # ② 入参
  check "② rpc.md 含「入参是单个对象」" fhas "$RPC" '入参是单个对象'
  # ③ 结果
  for s in 'RpcResult<T, C extends string = never>' '{ ok: true; data: T }' 'INVALID_INPUT' 'UNAVAILABLE'; do
    check "③ rpc.md 含 $s" fhas "$RPC" "$s"
  done
  # ④ HTTP 错误体
  check '④ http.md 含 { "error": { "code"' fhas "$HTTP" '{ "error": { "code"'
  check "④ http.md 含「不采用 RFC 9457」" fhas "$HTTP" '不采用 RFC 9457'
  # ⑤ 目录
  for s in 'src/index.ts' 'src/rpc.ts'; do check "⑤ SKILL.md 含 $s" fhas "$SK/SKILL.md" "$s"; done
  check "⑤ SKILL.md 不含「平铺于根」" fhasnt "$SK/SKILL.md" '平铺于根'
  # ⑥ 类型共享
  check "⑥ rpc.md 含多配置类型生成命令" fhas "$RPC" 'wrangler types -c ./wrangler.jsonc -c'
  # 鉴权
  for s in '/admin/' 'ctx.access' 'ctx.access.aud' 'getIdentity()' 'CF-Access-Client-Id' 'Service Auth' \
           'access.dev' 'timingSafeEqual' 'WWW-Authenticate: Bearer' '不得退化为不鉴权'; do
    check "鉴权:http.md 含 $s" fhas "$HTTP" "$s"
  done
  # 协议归属、耗时操作、版本、路由
  check "协议归属:http.md 含「自有接口」" fhas "$HTTP" '自有接口'
  check "协议归属:http.md 含「遵循上游协议」" fhas "$HTTP" '遵循上游协议'
  idem=$(section "$HTTP" '## 幂等')
  check "幂等一节写明第三方回调不适用" has "$idem" '第三方回调不适用'
  check "耗时操作:http.md 含 202" fhas "$HTTP" '202'
  check "耗时操作:http.md 含「已受理」" fhas "$HTTP" '已受理'
  check "版本:http.md 含「不是让调用方选择旧行为的机制」" fhas "$HTTP" '不是让调用方选择旧行为的机制'
  check "路由:http.md 含「框架应用沿用框架自己的路由机制」" fhas "$HTTP" '框架应用沿用框架自己的路由机制'
  # 修正项
  check '修正:SKILL.md 含「不写 `nodejs_compat` 标志」' fhas "$SK/SKILL.md" '不写 `nodejs_compat` 标志'
  check "修正:SKILL.md 不含「默认不开」" fhasnt "$SK/SKILL.md" '默认不开'
  check '修正:SKILL.md 写明经 exports 访问 Worker' fhas "$SK/SKILL.md" '的 `exports` 访问 Worker'
}

# --- TC-03 规范内部自洽 ---------------------------------------------------------
tc03() {
  local out rc s codes fx
  # (1) 状态码表
  out=$(check_status_table "$HTTP"); rc=$?
  printf '%s\n' "$out" | sed 's/^/    | /'
  check "(1) 状态码表:每个错误码只对应一个状态码,通用错误码齐全" [ "$rc" -eq 0 ]
  # (2) 两篇与 review-focus 之间的一致性
  codes=$(grep -ohE '`INTERNAL[A-Z_]*`' "$RPC" "$HTTP" "$SK/SKILL.md" "$SK/review-focus.md" | LC_ALL=C sort -u | tr '\n' ' ')
  check "(2) 兜底错误码只有 INTERNAL_ERROR(实际出现:$codes)" [ "$codes" = '`INTERNAL_ERROR` ' ]
  out=$(section "$HTTP" '## 状态码与通用错误码')
  for s in 'INVALID_INPUT' 'UNAVAILABLE'; do
    check "(2) rpc.md 的通用码 $s 在 http.md 的表里同名存在" has "$out" "\`$s\`"
    check "(2) rpc.md 确实定义了通用码 $s" fhas "$RPC" "\"$s\""
  done
  for s in '/admin/' 'ctx.access' 'Retry-After' 'Allow'; do
    check "(2) review-focus 提到 $s" fhas "$SK/review-focus.md" "$s"
    check "(2) $s 在 http.md 里有出处" fhas "$HTTP" "$s"
  done
  for s in '幂等键' '默认分支'; do
    check "(2) review-focus 提到「$s」" fhas "$SK/review-focus.md" "$s"
    check "(2) 「$s」在 rpc.md 里有出处" fhas "$RPC" "$s"
  done
  # (3) 夹具:让 UNAVAILABLE 同时对应 503 与 500,检查函数应失败
  fx="$WORK/http-broken.md"
  awk '{ print } /^\| 503 \| `CONFIG_MISSING` \|/ { print "| 500 | `UNAVAILABLE` | x |" }' "$HTTP" > "$fx"
  check "(3) 夹具比原文多一行" [ "$(wc -l < "$fx")" -eq "$(( $(wc -l < "$HTTP") + 1 ))" ]
  out=$(check_status_table "$fx"); rc=$?
  printf '%s\n' "$out" | sed 's/^/    | /'
  check "(3) 检查函数对夹具以非 0 退出(实际 $rc)" [ "$rc" -ne 0 ]
  check "(3) 输出指出 UNAVAILABLE 对应了多个状态码" has "$out" '错误码 UNAVAILABLE 对应了多个状态码'
}

# --- TC-04 skills CLI 按名安装 ---------------------------------------------------
tc04() {
  local c="$WORK/c1" out rc files keys
  mkdir -p "$c" && (cd "$c" && git init -q .) >/dev/null 2>&1 || { ng "临时目录"; return; }
  out=$(cd "$c" && npx --yes "$SKILLS_CLI" add "$PROJ" --skill stack-worker --agent claude-code codex -y 2>&1 | strip_ansi; exit "${PIPESTATUS[0]}")
  rc=$?
  check "安装退出码 0(实际 $rc)" [ "$rc" -eq 0 ]
  [ "$rc" -eq 0 ] || printf '%s\n' "$out" | sed 's/^/    | /'
  files=$(cd "$c/.agents/skills/stack-worker" 2>/dev/null && find . -type f | LC_ALL=C sort | tr '\n' ' ')
  check "恰有 5 个文件(实际:$files)" [ "$files" = "./CHANGELOG.md ./SKILL.md ./references/http.md ./references/rpc.md ./review-focus.md " ]
  check "安装内容与源目录 diff -r 无差异" diff -r "$PROJ/$SK" "$c/.agents/skills/stack-worker"
  check ".claude/skills/stack-worker 是符号链接" [ -L "$c/.claude/skills/stack-worker" ]
  check "链接指向 ../../.agents/skills/stack-worker" [ "$(readlink "$c/.claude/skills/stack-worker" 2>/dev/null)" = "../../.agents/skills/stack-worker" ]
  keys=$(jq -r '.skills | keys | join(",")' "$c/skills-lock.json" 2>/dev/null)
  check "skills-lock.json 只有 stack-worker 一个键(实际:$keys)" [ "$keys" = "stack-worker" ]
}

# --- TC-05 模板侧 ----------------------------------------------------------------
tc05() {
  local a b entry changed expect extra
  check "TEMPLATE-VERSION 为 1.7.1" grep -qx 'version: 1.7.1' .ai-workflow/TEMPLATE-VERSION
  a=$(grep -n '^## \[1\.7\.1\]' CHANGELOG.md | cut -d: -f1)
  b=$(grep -n '^## \[1\.7\.0\]' CHANGELOG.md | cut -d: -f1)
  check "CHANGELOG 有 [1.7.1] 且排在 [1.7.0] 之前" lt_nonempty "$a" "$b"
  entry=$(awk '/^## \[1\.7\.1\]/ { on = 1; next } /^## \[/ { on = 0 } on' CHANGELOG.md)
  check "1.7.1 条目含「升级指引」" has "$entry" '### 升级指引'
  check "AGENTS.md 不含「应用一律平铺」" fhasnt AGENTS.md '应用一律平铺'
  check "AGENTS.md 含「以所遵循的栈规范为准」" fhas AGENTS.md '以所遵循的栈规范为准'
  check "AGENTS.md「目录约定」之外的各节与 $BASE 逐字节相同" cmp -s \
    <(git show "$BASE:AGENTS.md" | without_section '## 目录约定') \
    <(without_section '## 目录约定' < AGENTS.md)
  check "README.md 不含相对链接 ](skills/README.md)" fhasnt README.md '](skills/README.md)'
  check "README.md 含模板仓的绝对链接" fhas README.md \
    'https://github.com/senjianlu/ai-workflow-template/blob/master/skills/README.md'
  check "t0013 含 stack-worker" fhas docs/decisions/t0013-workers-standard-stack.md 'stack-worker'
  check "t0013 含 2.0.0" fhas docs/decisions/t0013-workers-standard-stack.md '2.0.0'
  changed=$(git diff --name-only "$BASE" | LC_ALL=C sort | tr '\n' ' ')
  expect=$(printf '%s\n' .ai-workflow/TEMPLATE-VERSION AGENTS.md CHANGELOG.md README.md \
    docs/decisions/t0013-workers-standard-stack.md "$SK/CHANGELOG.md" "$SK/SKILL.md" "$SK/review-focus.md" \
    | LC_ALL=C sort | tr '\n' ' ')
  echo "    相对 $BASE 有改动的已跟踪文件:$changed"
  check "有改动的已跟踪文件恰为方案列出的 8 个" [ "$changed" = "$expect" ]
  extra=$(git ls-files --others --exclude-standard | grep -v '^\.ai/' | LC_ALL=C sort | tr '\n' ' ')
  echo "    新增的未跟踪文件(本任务目录除外):$extra"
  check "新增的未跟踪文件恰为 references/ 下两个" [ "$extra" = "$HTTP $RPC " ]
}

case "${1:-}" in
  tc01|tc02|tc03|tc04|tc05) "$1" ;;
  *) echo "用法:bash run.sh tc01..tc05" >&2; exit 2 ;;
esac
echo "失败断言数:$FAILS"
[ "$FAILS" -eq 0 ]
