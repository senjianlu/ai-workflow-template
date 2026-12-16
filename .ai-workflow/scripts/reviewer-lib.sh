#!/usr/bin/env bash
# rawf 评审脚本的公共库:由 review.sh 与 plan-review.sh source,不单独执行。
# 收的是两个脚本共用的部分——plan.md frontmatter 读取、评审方解析、模型参数、
# 受管进程的终止、启动评审方并以事件流看门狗等待、结果收集。锁、轮次、快照、
# 结构校验、结论推导、渲染与发布留在各自脚本里。
#
# 评审方(docs/decisions/t0019):开发方与评审方不是同一个 CLI。
#   1. developer(当前承担开发的 CLI)字段出现但为空或形态非法 → 报错,本阶段点名了
#      评审方也一样:它是必填字段,模板里带一行空值,新任务不填就过不了。
#   2. plan.md frontmatter 有本阶段的 plan_reviewer / impl_reviewer(仅用户明确
#      点名时写)→ 用它;只支持 codex 与 claude。
#   3. 否则按 developer:codex → claude;其它任何值 → codex。字段未出现(升级前
#      起草的任务)→ 按 codex 评审并在 stderr 提示。
#   4. 选定的评审方 CLI 不在 PATH → 报错,不改由另一方评审,也不让开发方自审。
# 以上报错都发生在生成本轮任何产物之前,不消耗轮次。
#
# 两种评审方都只读:
#   codex   codex exec --sandbox read-only(只读沙箱),结果由 --output-last-message 写出
#   claude  claude -p --safe-mode --tools "Read,Grep,Glob" --permission-mode dontAsk
#           (工具集里没有 shell 与写文件工具;--safe-mode 不加载项目的 CLAUDE.md、
#           skill、hook 与 MCP),结果取事件流里最后一个 result 事件的 structured_output
# 评审账号:评审方原样继承脚本的环境。调用方可在启动脚本的那一条命令上用
# CODEX_HOME / CLAUDE_CONFIG_DIR 指定登录目录;脚本只继承,不设置、不清除、不校验,
# 有值时回显一句但不打印目录本身(docs/decisions/t0021)。
#
# 调用方须已 set -euo pipefail,并在调用 run_reviewer 之前设好全局变量
# proj、idle_limit、max_limit、poll。

# frontmatter_field <plan.md> <字段名>:取 frontmatter(首个 --- 块)内行首
# "<字段名>:" 的值,去掉首尾空白。命中输出 "F=<值>"(值可为空串),未出现则无
# 输出——"F=" 前缀用来区分"字段出现但值为空"与"字段未出现"。
frontmatter_field() {
  awk -v key="$2:" '/^---[[:space:]]*$/ { n++; next }
       n == 1 && index($0, key) == 1 {
         v = substr($0, length(key) + 1)
         gsub(/^[[:space:]]+|[[:space:]]+$/, "", v)
         print "F=" v; exit }
       n >= 2 { exit }' "$1"
}

# resolve_reviewer <plan.md> <阶段评审方字段>:按文件头的规则定本轮评审方,写入
# 全局 reviewer(codex | claude)。非法 → 报错并返回 3。
reviewer=
resolve_reviewer() {
  local LC_ALL=C plan=$1 rkey=$2 rhit dhit val dev=
  reviewer=
  rhit=$(frontmatter_field "$plan" "$rkey") \
    || { echo "无法读取 plan.md 的 frontmatter;评审未启动、不消耗轮次" >&2; return 3; }
  dhit=$(frontmatter_field "$plan" developer) \
    || { echo "无法读取 plan.md 的 frontmatter;评审未启动、不消耗轮次" >&2; return 3; }
  # developer 先校验:字段出现就必须合法,与本阶段有没有点名评审方无关
  if [ -n "$dhit" ]; then
    dev=${dhit#F=}
    if ! [[ "$dev" =~ ^[a-z][a-z0-9_-]*$ ]]; then
      echo "plan.md 的 developer 非法(填当前承担开发的 CLI 名,不带引号:小写字母开头,只含小写字母、数字、- 与 _,如 claude、codex;实际为:${dev:-空});评审未启动、不消耗轮次" >&2
      return 3
    fi
  fi
  if [ -n "$rhit" ]; then
    val=${rhit#F=}
    case "$val" in
      codex|claude) reviewer=$val; return 0 ;;
    esac
    echo "plan.md 的 $rkey 非法(只支持 codex 或 claude,不带引号;实际为:${val:-空});评审未启动、不消耗轮次" >&2
    return 3
  fi
  if [ -z "$dhit" ]; then
    reviewer=codex
    echo "plan.md 没有 developer 字段(升级前起草的任务),本轮按 codex 评审;新任务须填写当前承担开发的 CLI" >&2
    return 0
  fi
  if [ "$dev" = codex ]; then reviewer=claude; else reviewer=codex; fi
}

# print_reviewer <阶段评审方字段>:只读入口 __reviewer 的实现——打印当前任务本阶段
# 将使用的评审方后返回,不启动评审、不取锁、不生成任何文件。开发 AI 选评审账号时
# 用它取评审方,保证与脚本的判断一致。
print_reviewer() {
  local root rel
  root="${RAWF_PROJECT_DIR:-${CLAUDE_PROJECT_DIR:-$(git rev-parse --show-toplevel 2>/dev/null)}}" \
    || { echo "无法定位项目根(当前目录不在 git 仓库内)" >&2; return 3; }
  rel=$(cat "$root/.ai/.current-task" 2>/dev/null) \
    || { echo "无进行中任务(.ai/.current-task 不存在)" >&2; return 3; }
  [ -f "$root/$rel/plan.md" ] || { echo "plan.md 不存在:$rel/plan.md" >&2; return 3; }
  resolve_reviewer "$root/$rel/plan.md" "$1" || return 3
  echo "$reviewer"
}

# require_reviewer_cli:评审方 CLI 须在 PATH。不在 → 报错返回 3,不换评审方。
require_reviewer_cli() {
  command -v "$reviewer" >/dev/null && return 0
  echo "$reviewer CLI 未安装或不在 PATH(它是本轮的评审方);评审未启动、不消耗轮次。不会改由另一方评审,也不会让开发方自审:装好后重跑,或由用户在 plan.md 点名评审方" >&2
  return 3
}

# resolve_model_args <plan.md> <模型字段> <强度字段>:把用户点名的评审模型与推理
# 强度转成评审方 CLI 的参数,写入全局数组 model_args;原值记在 model_name /
# model_effort(评审文件头用),生效的指定记在 model_note(启动前打印)。须在
# resolve_reviewer 之后调用。字段未出现 → 不传对应参数,用评审方 CLI 自身配置的
# 默认值;两个字段互相独立。
# 只校验形态(首字符限定同时避免值被当成命令行选项),不维护模型名与强度的枚举:
# 取值是否受支持由评审方 CLI 判定,不支持时它以非零退出,按"执行失败"处理
# (exit 3、不发布、不消耗轮次)。字段只在用户明确点名时写入(docs/decisions/t0016)。
model_args=(); model_note=; model_name=; model_effort=
resolve_model_args() {
  local LC_ALL=C plan=$1 mkey=$2 ekey=$3 hit val
  model_args=(); model_note=; model_name=; model_effort=
  hit=$(frontmatter_field "$plan" "$mkey") \
    || { echo "无法读取 plan.md 的 frontmatter;评审未启动、不消耗轮次" >&2; return 3; }
  if [ -n "$hit" ]; then
    val=${hit#F=}
    if ! [[ "$val" =~ ^[A-Za-z0-9][A-Za-z0-9._:/-]*$ ]]; then
      echo "plan.md 的 $mkey 非法(须为不带引号的模型名:以字母或数字开头,只含字母、数字与 . _ : / -;实际为:${val:-空});评审未启动、不消耗轮次" >&2
      return 3
    fi
    case "$reviewer" in
      claude) model_args+=(--model "$val") ;;
      *)      model_args+=(-m "$val") ;;
    esac
    model_name=$val; model_note="$mkey=$val"
  fi
  hit=$(frontmatter_field "$plan" "$ekey") \
    || { echo "无法读取 plan.md 的 frontmatter;评审未启动、不消耗轮次" >&2; return 3; }
  if [ -n "$hit" ]; then
    val=${hit#F=}
    if ! [[ "$val" =~ ^[a-z]+$ ]]; then
      echo "plan.md 的 $ekey 非法(须为不带引号的小写字母,如 low、medium、high;实际为:${val:-空});评审未启动、不消耗轮次" >&2
      return 3
    fi
    case "$reviewer" in
      claude) model_args+=(--effort "$val") ;;
      *)      model_args+=(-c "model_reasoning_effort=\"$val\"") ;;
    esac
    model_effort=$val; model_note="${model_note:+$model_note,}$ekey=$val"
  fi
  return 0
}

# set_review_header:评审文件标题下的一行,记录本轮由谁评审、用的什么模型。未调用
# (如 __publish_round 测试入口)时 review_header 为空,渲染时不出这一行。
review_header=
set_review_header() {
  review_header="> 评审方:$reviewer;模型:${model_name:-默认};强度:${model_effort:-默认}"
}

# --- 受管进程集合与终止 ---------------------------------------------------
# 评审方经 setsid 启动,成为新会话与新进程组首进程;受管集合 = 同会话 ∪
# 同进程组 ∪ 自身。中间进程退出、后代改挂 init 后 sid/pgid 不变,仍能命中。
managed_pids() {
  { pgrep -s "$1" || true; pgrep -g "$1" || true; echo "$1"; } 2>/dev/null \
    | sort -un | while read -r p; do kill -0 "$p" 2>/dev/null && echo "$p" || true; done
}
# kill_reviewer_tree <sid>:TERM 整组 + 逐 pid,等至多 10 s;仍存活则 KILL 升级
# (按当时重新取得的集合),再等 3 s;残留只告警不阻断退出。
kill_reviewer_tree() {
  local sid=$1 p alive
  kill -TERM -- "-$sid" 2>/dev/null || true
  for p in $(managed_pids "$sid"); do kill -TERM "$p" 2>/dev/null || true; done
  for _ in $(seq 1 20); do
    alive=$(managed_pids "$sid"); [ -z "$alive" ] && return 0; sleep 0.5
  done
  kill -KILL -- "-$sid" 2>/dev/null || true
  for p in $(managed_pids "$sid"); do kill -KILL "$p" 2>/dev/null || true; done
  for _ in $(seq 1 6); do
    alive=$(managed_pids "$sid"); [ -z "$alive" ] && return 0; sleep 0.5
  done
  echo "警告:以下受管进程仍存活:$(echo "$alive" | tr '\n' ' ')" >&2
}

# run_reviewer <schema 文件> <原始输出文件> <事件流文件> <指令>:启动评审方并等待
# 其结束。评审方的 stdin 接 /dev/null,事件流逐行落盘作进度信号:静默超过
# idle_limit 秒或总时长超过 max_limit 秒即按会话 + 进程组终止并 exit 3
# (docs/decisions/t0009)。正常结束则返回 0,评审方的退出码在 reviewer_rc——由调用
# 方决定何时看它(review.sh 先核工作区指纹与清单,再看退出码)。
# reviewer_pid 非空表示评审方仍受管,调用方的 EXIT trap 据此清理。
# codex 的参数序列(model_args 为空时)与 1.8.x 逐项相同。
reviewer_pid=; reviewer_rc=0
run_reviewer() {
  local schema=$1 raw=$2 events=$3 prompt=$4
  local schema_json sid_ok=0 start last_size last_change reason='' size
  reviewer_rc=0
  case "$reviewer" in
    codex)
      [ -z "${CODEX_HOME:-}" ] \
        || echo "本轮评审方 codex 使用调用方环境指定的登录目录(CODEX_HOME 已设置,目录不回显)" >&2 ;;
    claude)
      [ -z "${CLAUDE_CONFIG_DIR:-}" ] \
        || echo "本轮评审方 claude 使用调用方环境指定的登录目录(CLAUDE_CONFIG_DIR 已设置,目录不回显)" >&2
      schema_json=$(cat "$schema") \
        || { echo "无法读取评审输出 schema:$schema;评审未启动、不消耗轮次" >&2; exit 3; } ;;
    *) echo "未知的评审方:${reviewer:-空}" >&2; exit 3 ;;
  esac
  [ -z "$model_note" ] || echo "评审模型按 plan.md frontmatter 的指定:$model_note" >&2
  if [ "$reviewer" = codex ]; then
    setsid codex exec "${model_args[@]}" --json --sandbox read-only -C "$proj" \
      --output-schema "$schema" --output-last-message "$raw" "$prompt" </dev/null >"$events" &
  else
    setsid claude -p "$prompt" "${model_args[@]}" --output-format stream-json --verbose \
      --json-schema "$schema_json" --safe-mode --tools "Read,Grep,Glob" \
      --permission-mode dontAsk --no-session-persistence </dev/null >"$events" &
  fi
  reviewer_pid=$!
  # 子进程要先执行到 setsid(2) 才成为会话首进程,最多等 2 s;已退出(极快完成)
  # 则无需受管,直接放过。
  for _ in $(seq 1 20); do
    if ! kill -0 "$reviewer_pid" 2>/dev/null; then sid_ok=1; break; fi
    if [ "$(ps -o sid= -p "$reviewer_pid" 2>/dev/null | tr -d ' ')" = "$reviewer_pid" ]; then sid_ok=1; break; fi
    sleep 0.1
  done
  if [ "$sid_ok" != 1 ]; then
    echo "setsid 未按预期生效($reviewer pid $reviewer_pid 不是会话首进程),无法受管终止" >&2
    exit 3
  fi

  # 看门狗:以事件文件字节数为进度信号;醒来先查存活,已结束则不做超时判定
  start=$SECONDS; last_size=0; last_change=$SECONDS
  while kill -0 "$reviewer_pid" 2>/dev/null; do
    sleep "$poll" 9>&-   # 不让 sleep 继承锁 fd:脚本被强杀时它不应再持锁
    kill -0 "$reviewer_pid" 2>/dev/null || break
    size=$(wc -c < "$events" 2>/dev/null || echo 0)
    if [ "$size" != "$last_size" ]; then last_size=$size; last_change=$SECONDS; fi
    if [ $((SECONDS - last_change)) -ge "$idle_limit" ]; then reason=idle; break; fi
    if [ $((SECONDS - start)) -ge "$max_limit" ]; then reason=max; break; fi
  done

  if [ -n "$reason" ]; then
    kill_reviewer_tree "$reviewer_pid"
    wait "$reviewer_pid" 2>/dev/null || true
    reviewer_pid=
    case "$reason" in
      idle) echo "评审 ${idle_limit} 秒无新事件,判定卡死,已终止;请重跑评审" >&2 ;;
      max)  echo "评审超过墙钟上限 ${max_limit} 秒,已终止;请重跑评审" >&2 ;;
    esac
    exit 3
  fi
  wait "$reviewer_pid" || reviewer_rc=$?
  # 评审方主进程已退出但受管后代仍存活(继承锁 fd 会一直持锁)→ 一并清理
  if [ -n "$(managed_pids "$reviewer_pid")" ]; then
    echo "警告:$reviewer 已退出但受管后代仍存活,清理中" >&2
    kill_reviewer_tree "$reviewer_pid"
  fi
  reviewer_pid=
  return 0
}

# reviewer_failed <事件流的相对路径>:评审方以非零退出时的统一报错。额度用尽、
# 限流、登录失效、模型不受支持都走这里,脚本不替调用方判断是哪一种:原因在事件流
# 与上方评审方自己的 stderr 里。
reviewer_failed() {
  local what=$reviewer
  [ "$reviewer" = codex ] && what='codex exec'
  echo "$what 执行失败(退出码 $reviewer_rc),评审未完成;原因见上方输出与本轮事件流 $1:确认是额度用尽或限流时换一个账号后重跑一次,其它原因报用户" >&2
}

# collect_reviewer_output <原始输出文件> <事件流文件> <事件流的相对路径>:评审方以
# 0 退出之后,确认原始输出文件就绪。codex 已由 --output-last-message 写出;claude
# 取事件流里最后一个 result 事件——is_error 为 false 且 structured_output 是对象
# 才写出,其余情形一律失败,不补任何默认值。失败 → 报错并返回 3。
collect_reviewer_output() {
  local raw=$1 events=$2 events_rel=$3 res
  if [ "$reviewer" = codex ]; then
    [ -f "$raw" ] && return 0
    echo "codex 退出 0 但未产出评审输出文件,评审未完成;请重跑评审" >&2
    return 3
  fi
  res=$(jq -cR 'fromjson? | select(type == "object" and .type == "result")' "$events" 2>/dev/null | tail -n 1) || res=
  if [ -z "$res" ]; then
    echo "claude 退出 0 但事件流里没有结果事件,评审未完成;请重跑评审" >&2
    return 3
  fi
  if ! jq -e '.is_error == false' <<< "$res" >/dev/null 2>&1; then
    echo "claude 执行失败(结果事件报告错误),评审未完成;原因见本轮事件流 $events_rel:确认是额度用尽或限流时换一个账号后重跑一次,其它原因报用户" >&2
    return 3
  fi
  if ! jq -e '(.structured_output | type) == "object"' <<< "$res" >/dev/null 2>&1; then
    echo "claude 退出 0 但未产出结构化评审输出,评审未完成;请重跑评审" >&2
    return 3
  fi
  jq '.structured_output' <<< "$res" > "$raw" \
    || { echo "无法写出评审原始输出 $raw" >&2; return 3; }
}
