#!/usr/bin/env bash
# 执行 plan.md 的测试用例。用法:bash run.sh tcNN
# 在项目外(mktemp -d)构造 git 夹具并拷入改后的 .ai-workflow/。codex 桩用同目录
# stub-codex-bin/codex:记下自己看到的 CODEX_HOME / CODEX_API_KEY / CODEX_ACCESS_TOKEN,
# 再转交 1.6.0 任务已入库的桩。tc06 读本机已安装的 cordee 文件,tc07 调用真实的
# cordee 与 codex;其余用例只用桩,不依赖本机是否装了 cordee。
# 每条断言打印 [OK] / [FAIL];全部成立 exit 0,否则 exit 1。
set -uo pipefail

TESTS=$(cd "$(dirname "$0")" && pwd)
PROJ=$(cd "$TESTS/../../../../.." && pwd)
STUB_CODEX="$TESTS/stub-codex-bin"
SUITE_160="$PROJ/.ai/2026-11-24/review-model-override/assets/tests/run.sh"
WORK=$(mktemp -d)
# RAWF_TEST_KEEP=1 时保留夹具目录供排查(路径打印在末尾)
cleanup() {
  chmod -R u+rw "$WORK" 2>/dev/null
  if [ "${RAWF_TEST_KEEP:-}" = 1 ]; then echo "夹具保留在:$WORK"; else rm -rf "$WORK"; fi
}
trap cleanup EXIT
export RAWF_REVIEW_POLL_SECONDS=1
unset CLAUDE_PROJECT_DIR STUB_OUT STUB_OUT_SEQ STUB_DIR STUB_TOUCH STUB_EXIT
TASK=.ai/2026-01-01/t
ACCT="$WORK/acct-home"            # 调用方指定的账号目录
mkdir -p "$ACCT"
ECHO_MARK='CODEX_HOME 指定的账号目录'   # 脚本回显行里的固定字样

FAILS=0
ok() { echo "[OK] $*"; }
ng() { echo "[FAIL] $*"; FAILS=$((FAILS + 1)); }
check() { local d=$1; shift; if "$@"; then ok "$d"; else ng "$d"; fi; }
has() { grep -qF -- "$2" <<< "$1"; }       # has <文本> <子串>
hasnt() { ! grep -qF -- "$2" <<< "$1"; }
expect_rc() {
  if [ "$RC" -eq "$2" ]; then ok "$1(exit $2)"; else ng "$1:期望 exit $2,实际 $RC"; printf '%s\n' "$OUT" | sed 's/^/    | /'; fi
}

# --- 夹具 -------------------------------------------------------------------
# base_repo <名字>:项目外 git 夹具,基线已提交
base_repo() {
  local fx="$WORK/$1"
  mkdir -p "$fx"
  (
    cd "$fx" || exit 1
    git init -q . && git config user.email t@example.invalid && git config user.name t || exit 1
    cp -r "$PROJ/.ai-workflow" . && cp "$PROJ/.gitignore" . || exit 1
    mkdir -p src
    printf 'def f():\n    return 1\n' > src/app.py
    git add -A && git commit -qm init || exit 1
    mkdir -p "$TASK/evidence" "$TASK/assets"
    echo "$TASK" > .ai/.current-task
  ) >/dev/null 2>&1 || { echo "夹具 $1 构造失败" >&2; return 1; }
  echo "$fx"
}
# write_plan <夹具> <status>
write_plan() {
  local fx=$1 st=$2
  {
    printf -- '---\nstatus: %s\ntask: t\ndate: 2026-01-01\nevidence_format: v1\n' "$st"
    cat <<'EOF'
---

# 方案

## 需求原文
> demo

## 非目标
无

## 实现方案
初稿。

## 测试用例
| 编号 | 档位 | 前置条件 | 步骤 | 预期结果 | 证据形态 |
|---|---|---|---|---|---|
| TC-01 | A | - | - | - | evidence.sh |
EOF
  } > "$fx/$TASK/plan.md"
}
# plan_fixture <名字>:base_repo + draft plan
plan_fixture() {
  local fx
  fx=$(base_repo "$1") || return 1
  write_plan "$fx" draft
  echo "$fx"
}
# impl_fixture <名字>:base_repo + approved plan + 第 01 轮实现记录 + TC-01 证据 + 一处产品改动
impl_fixture() {
  local fx
  fx=$(base_repo "$1") || return 1
  write_plan "$fx" approved
  cat > "$fx/$TASK/implementation-round-01.md" <<'EOF'
# 实现记录:第 01 轮

## 测试结果
| 编号 | 档位 | 结果 | 证据 |
|---|---|---|---|
| TC-01 | A | pass | TC-01.log |
EOF
  ( cd "$fx" && CLAUDE_PROJECT_DIR="$fx" bash .ai-workflow/scripts/evidence.sh TC-01 -- true \
      && echo '# changed' >> src/app.py ) >/dev/null 2>&1 || return 1
  echo "$fx"
}
# fixture <plan|impl> <名字>
fixture() { if [ "$1" = plan ]; then plan_fixture "$2"; else impl_fixture "$2"; fi; }

# --- 评审 JSON ---------------------------------------------------------------
impl_pass="$WORK/impl-pass.json"; plan_pass="$WORK/plan-pass.json"
jq -n '{issues: [], test_gaps: [], advisories: [], scope_findings: [], overall: "ok"}' > "$impl_pass"
jq -n '{issues: [], advisories: [], scope_findings: [], overall: "ok"}' > "$plan_pass"

# --- 运行与取证 ---------------------------------------------------------------
stubdir() { echo "$WORK/stub-${1##*/}"; }
script_of() { if [ "$1" = plan ]; then echo plan-review.sh; else echo review.sh; fi; }
# one_run <plan|impl> <夹具> [env 的参数...]:以 `env <参数...> bash <脚本>` 跑一轮评审,
# 结果存 RC / OUT(stdout 与 stderr 合并)。env 的参数就是"调用方环境":
# 赋值(CODEX_HOME=...)或 -u <变量>。
one_run() {
  local kind=$1 fx=$2; shift 2
  if [ "$kind" = plan ]; then export STUB_OUT="$plan_pass"; else export STUB_OUT="$impl_pass"; fi
  OUT=$(cd "$fx" && PATH="$STUB_CODEX:$PATH" CLAUDE_PROJECT_DIR="$fx" STUB_DIR="$(stubdir "$fx")" \
        env "$@" bash ".ai-workflow/scripts/$(script_of "$kind")" 2>&1); RC=$?
}
lines_of() { if [ -f "$1" ]; then wc -l < "$1"; else echo 0; fi; }
calls() { lines_of "$(stubdir "$1")/calls"; }      # codex 桩被调用的次数
argsf() { echo "$(stubdir "$1")/args-$2.txt"; }    # codex 桩第 n 次调用的参数
envf() { echo "$(stubdir "$1")/env-$2.txt"; }      # codex 桩第 n 次调用看到的环境
echoes() { grep -cF -- "$ECHO_MARK" <<< "$1"; }    # 输出里回显行的行数
reviews() {   # reviews <夹具> <plan|impl>:已发布的评审文件个数
  local n=0 f pre=review-round-
  [ "$2" = plan ] && pre=plan-review-round-
  for f in "$1/$TASK"/"$pre"*.md; do [ -e "$f" ] && n=$((n + 1)); done
  echo "$n"
}
published() {   # published <plan|impl> <夹具>:第 01 轮评审已发布(pass)
  if [ "$1" = plan ]; then [ -f "$2/$TASK/plan-review-round-01-pass.md" ]
  else [ -f "$2/$TASK/review-round-01-pass.md" ]; fi
}
# fixed_args <plan|impl> <夹具> <codex 桩记下的参数文件>:启动参数与固定序列逐项相同
fixed_args() {
  local kind=$1 fx=$2 got=$3 schema raw
  if [ "$kind" = plan ]; then schema=plan-review.schema.json; raw=.plan-review-raw-01.json
  else schema=review.schema.json; raw=.review-raw-01.json; fi
  printf '%s\n' exec --json --sandbox read-only -C "$fx" \
    --output-schema "$fx/.ai-workflow/schemas/$schema" \
    --output-last-message "$fx/$TASK/$raw" | cmp -s - "$got"
}
absent() { ! grep -qE -- "$1" "$2"; }      # absent <扩展正则> <文件>
absent_i() { ! grep -qiE -- "$1" "$2"; }   # 同上,不区分大小写

# =============================================================================
# TC-01:调用方环境里的三个变量原样到达 codex,脚本回显所用的账号目录
tc01() {
  local kind fx e
  for kind in plan impl; do
    fx=$(fixture "$kind" "pass-$kind") || { ng "($kind) 夹具"; continue; }
    one_run "$kind" "$fx" CODEX_HOME="$ACCT" CODEX_API_KEY=caller-key CODEX_ACCESS_TOKEN=caller-token
    expect_rc "($kind) $(script_of "$kind")" 0
    e=$(envf "$fx" 1)
    check "($kind) codex 桩被调用一次" [ "$(calls "$fx")" -eq 1 ]
    check "($kind) codex 看到调用方的 CODEX_HOME" grep -qxF "CODEX_HOME=$ACCT" "$e"
    check "($kind) codex 看到调用方的 CODEX_API_KEY(脚本没有清除)" grep -qxF "CODEX_API_KEY=caller-key" "$e"
    check "($kind) codex 看到调用方的 CODEX_ACCESS_TOKEN(脚本没有清除)" grep -qxF "CODEX_ACCESS_TOKEN=caller-token" "$e"
    check "($kind) 启动参数与固定序列逐项相同" fixed_args "$kind" "$fx" "$(argsf "$fx" 1)"
    check "($kind) stderr 恰有一行回显" [ "$(echoes "$OUT")" -eq 1 ]
    check "($kind) 回显行含该目录" has "$OUT" "$ECHO_MARK:$ACCT"
    check "($kind) 评审正常发布" published "$kind" "$fx"
  done
}

# TC-02:按 cordee-codex skill 的写法发起(env -u … CODEX_HOME=… bash <脚本>)
tc02() {
  local kind fx e
  # 测试进程自己的环境里有这两个变量;发起评审的那条命令用 env -u 去掉它们
  export CODEX_API_KEY=ambient-key CODEX_ACCESS_TOKEN=ambient-token
  for kind in plan impl; do
    fx=$(fixture "$kind" "skill-$kind") || { ng "($kind) 夹具"; continue; }
    one_run "$kind" "$fx" -u CODEX_API_KEY -u CODEX_ACCESS_TOKEN CODEX_HOME="$ACCT"
    expect_rc "($kind) $(script_of "$kind")" 0
    e=$(envf "$fx" 1)
    check "($kind) codex 看到的 CODEX_HOME 是所指定的目录" grep -qxF "CODEX_HOME=$ACCT" "$e"
    check "($kind) codex 没有 CODEX_API_KEY" grep -qxF "CODEX_API_KEY:unset" "$e"
    check "($kind) codex 没有 CODEX_ACCESS_TOKEN" grep -qxF "CODEX_ACCESS_TOKEN:unset" "$e"
    check "($kind) stderr 有回显行,含该目录" has "$OUT" "$ECHO_MARK:$ACCT"
    check "($kind) 评审正常发布" published "$kind" "$fx"
  done
  check "对照:测试进程自己的环境里这两个变量仍在" [ "${CODEX_API_KEY:-}" = ambient-key ]
  unset CODEX_API_KEY CODEX_ACCESS_TOKEN
}

# TC-03:没有传账号目录 → 没有回显,行为不变
tc03() {
  local kind fx
  for kind in plan impl; do
    # ① 调用方环境没有 CODEX_HOME
    fx=$(fixture "$kind" "unset-$kind") || { ng "(①$kind) 夹具"; continue; }
    one_run "$kind" "$fx" -u CODEX_HOME
    expect_rc "(①$kind) $(script_of "$kind")" 0
    check "(①$kind) codex 看到 CODEX_HOME 未设置" grep -qxF "CODEX_HOME:unset" "$(envf "$fx" 1)"
    check "(①$kind) stderr 没有回显行" [ "$(echoes "$OUT")" -eq 0 ]
    check "(①$kind) 启动参数与固定序列逐项相同" fixed_args "$kind" "$fx" "$(argsf "$fx" 1)"
    check "(①$kind) 评审正常发布" published "$kind" "$fx"

    # ② CODEX_HOME 设为空串
    fx=$(fixture "$kind" "empty-$kind") || { ng "(②$kind) 夹具"; continue; }
    one_run "$kind" "$fx" CODEX_HOME=
    expect_rc "(②$kind) $(script_of "$kind")" 0
    check "(②$kind) codex 看到的 CODEX_HOME 是空串(脚本没有改它)" grep -qxF "CODEX_HOME=" "$(envf "$fx" 1)"
    check "(②$kind) stderr 没有回显行" [ "$(echoes "$OUT")" -eq 0 ]
    check "(②$kind) 启动参数与固定序列逐项相同" fixed_args "$kind" "$fx" "$(argsf "$fx" 1)"
    check "(②$kind) 评审正常发布" published "$kind" "$fx"
  done
}

# TC-04:账号目录不可用、codex 失败 → exit 3,不消耗轮次
tc04() {
  local kind fx bad="$WORK/no-such-home"
  for kind in plan impl; do
    fx=$(fixture "$kind" "bad-$kind") || { ng "($kind) 夹具"; continue; }
    export STUB_EXIT=7
    one_run "$kind" "$fx" CODEX_HOME="$bad"
    unset STUB_EXIT
    expect_rc "($kind) 目录不存在、codex 以非零退出" 3
    check "($kind) 该目录确实不存在" [ ! -e "$bad" ]
    check "($kind) stderr 有含该目录的回显行" has "$OUT" "$ECHO_MARK:$bad"
    check "($kind) stderr 含「codex exec 执行失败」" has "$OUT" 'codex exec 执行失败'
    check "($kind) 没有评审文件" [ "$(reviews "$fx" "$kind")" -eq 0 ]
    one_run "$kind" "$fx" -u CODEX_HOME
    expect_rc "($kind) 去掉该变量、恢复桩后重跑" 0
    check "($kind) 重跑发布的是第 01 轮" published "$kind" "$fx"
    check "($kind) 评审文件只有这一份" [ "$(reviews "$fx" "$kind")" -eq 1 ]
  done
}

# TC-05:两个脚本不含 cordee,也不改动登录相关的环境变量
tc05() {
  local f p
  for f in review.sh plan-review.sh; do
    p="$PROJ/.ai-workflow/scripts/$f"
    check "$f 不含 cordee(不区分大小写)" absent_i 'cordee' "$p"
    check "$f 不含 CODEX_API_KEY" absent 'CODEX_API_KEY' "$p"
    check "$f 不含 CODEX_ACCESS_TOKEN" absent 'CODEX_ACCESS_TOKEN' "$p"
    check "$f 没有给 CODEX_HOME 赋值的语句" absent 'CODEX_HOME[[:space:]]*=' "$p"
    check "$f 没有取消设置 CODEX_HOME 的语句" absent '(unset|-u)[[:space:]]+([^#]*[[:space:]])?CODEX_HOME' "$p"
    check "对照:$f 里确有读取 CODEX_HOME 的回显" grep -qF -- "$ECHO_MARK" "$p"
  done
}

# TC-06:入库副本与本机已安装的 cordee 0.1.0 的 SKILL.md 逐字节相同
tc06() {
  local inst=/usr/share/cordee/skills/cordee-codex/SKILL.md
  local copy="$PROJ/.claude/skills/cordee-codex/SKILL.md" name
  check "本机经 apt 安装的 cordee 版本为 0.1.0" \
    [ "$(dpkg-query -W -f='${Version}' cordee 2>/dev/null)" = 0.1.0 ]
  check "已安装的 SKILL.md 存在" [ -f "$inst" ]
  check "入库副本存在" [ -f "$copy" ]
  check "入库副本与已安装的文件逐字节相同" cmp -s "$copy" "$inst"
  name=$(awk '/^---[[:space:]]*$/ { n++; next }
              n == 1 && /^name:/ { sub(/^name:[[:space:]]*/, ""); print; exit }' "$copy" 2>/dev/null)
  check "副本 frontmatter 的 name 为 cordee-codex" [ "$name" = cordee-codex ]
}

# TC-07:真实 cordee 与真实 codex,按 cordee-codex skill「AI 工具自己执行命令」的写法走一遍
tc07() {
  local d="$WORK/real" home rc
  mkdir -p "$d"
  if command -v cordee >/dev/null 2>&1; then ok "本机 PATH 里有 cordee"; else ng "本机 PATH 里没有 cordee"; return; fi
  home=$(cd "$d" && cordee codex pick --path </dev/null 2>"$WORK/pick.err"); rc=$?
  if [ "$rc" -eq 0 ] && [[ "$home" == /* ]] && [ -d "$home" ]; then
    ok "真实 pick 以 0 退出,输出是一个已存在目录的绝对路径"
    echo "[INFO] 走「选中账号」一支:codex 以所选账号的 CODEX_HOME 运行"
  elif [ "$rc" -eq 4 ]; then
    ok "真实 pick 以 4 退出(没有可用账号)"
    echo "[INFO] 走「回退」一支:codex 以调用方原有的环境运行"
    home=
  else
    ng "真实 pick 的结果不在契约内:退出码 $rc"
    printf '%s\n' "$home" | sed 's/^/    | stdout: /'
    sed 's/^/    | stderr: /' "$WORK/pick.err"
    return
  fi
  if [ -n "$home" ]; then
    OUT=$(cd "$d" && timeout 300 env -u CODEX_API_KEY -u CODEX_ACCESS_TOKEN CODEX_HOME="$home" \
          codex exec --ephemeral --skip-git-repo-check --sandbox read-only -C "$d" \
          "Reply with the single word ok." </dev/null 2>&1); RC=$?
  else
    OUT=$(cd "$d" && timeout 300 codex exec --ephemeral --skip-git-repo-check --sandbox read-only -C "$d" \
          "Reply with the single word ok." </dev/null 2>&1); RC=$?
  fi
  expect_rc "真实 codex 一句话指令" 0
}

# TC-08:回归——1.6.0 任务套件照常通过;两个脚本语法正确
tc08() {
  local t f
  for t in tc01 tc02 tc03 tc04 tc05; do
    OUT=$(env -u CODEX_HOME bash "$SUITE_160" "$t" 2>&1); RC=$?
    expect_rc "1.6.0 任务套件 $t" 0
    check "1.6.0 $t 没有失败断言" hasnt "$OUT" "[FAIL]"
  done
  for f in review.sh plan-review.sh; do
    OUT=$(bash -n "$PROJ/.ai-workflow/scripts/$f" 2>&1); RC=$?
    expect_rc "bash -n $f" 0
  done
}

# TC-09:文档与版本
# section <文件> <二级标题整行>:该标题到下一个二级标题之间的内容
section() { awk -v h="$2" '$0 == h { on = 1; next } on && /^## / { exit } on' "$1"; }
tc09() {
  local l180 l171 entry k f
  cd "$PROJ" || { ng "进入项目目录"; return; }
  l180=$(grep -n '^## \[1\.8\.0\]' CHANGELOG.md | head -n 1 | cut -d: -f1)
  l171=$(grep -n '^## \[1\.7\.1\]' CHANGELOG.md | head -n 1 | cut -d: -f1)
  if [ -n "$l180" ] && [ -n "$l171" ] && [ "$l180" -lt "$l171" ]; then
    ok "CHANGELOG 的 [1.8.0] 在 [1.7.1] 之前"
    entry=$(sed -n "${l180},$((l171 - 1))p" CHANGELOG.md)
  else
    ng "CHANGELOG 的 [1.8.0] 在 [1.7.1] 之前"; entry=
  fi
  check "[1.8.0] 条目含「升级指引」" has "$entry" '### 升级指引'
  check "[1.8.0] 条目写明副本对应 cordee 0.1.0" has "$entry" 'cordee 0.1.0'
  check "CHANGELOG 头部「可整体替换」一行含 .claude/skills/cordee-codex" \
    bash -c 'grep -m 1 "^- 可整体替换:" CHANGELOG.md | grep -qF ".claude/skills/cordee-codex"'
  check "TEMPLATE-VERSION 为 1.8.0" [ "$(head -n 1 .ai-workflow/TEMPLATE-VERSION)" = "version: 1.8.0" ]
  check "README「依赖」提到 cordee" has "$(section README.md '## 依赖')" cordee
  check "README「机制速览」提到 cordee" has "$(section README.md '## 机制速览')" cordee
  check "README 升级 diff 命令含 .claude/skills/cordee-codex" \
    has "$(section README.md '## 版本与升级')" '.claude/skills/cordee-codex'
  for f in rawf-review rawf-plan; do
    for k in cordee-codex CODEX_HOME '额度用尽或限流' '不是这类报错' '再次失败'; do
      check "$f 含「$k」" grep -qF -- "$k" ".claude/skills/$f/SKILL.md"
    done
  done
  check "t0018 存在" [ -f docs/decisions/t0018-review-cordee-account-pick.md ]
}

case "${1:-}" in
  tc01|tc02|tc03|tc04|tc05|tc06|tc07|tc08|tc09) "$1" ;;
  *) echo "用法:bash run.sh tc01..tc09" >&2; exit 2 ;;
esac
echo "失败断言数:$FAILS"
[ "$FAILS" -eq 0 ]
