#!/usr/bin/env bash
# 评审与留证共用。作为库加载，不改调用方的工作目录、环境或 shell 选项。

# 由调用者捕获物理绝对路径。单独的 - 即使跟在 cd -- 后也有特殊含义。
rawf_project_root() (
  local root=${RAWF_PROJECT_DIR:-${CLAUDE_PROJECT_DIR:-}}
  if [[ -z $root ]]; then
    root=$(git rev-parse --show-toplevel 2>/dev/null) && [[ -n $root ]] || {
      echo "无法定位项目根(RAWF_PROJECT_DIR 未设置,当前目录也不在 git 仓库内)" >&2
      return 3
    }
  fi
  [[ $root == /* ]] || root=./$root
  CDPATH= cd -P -- "$root" 2>/dev/null && pwd -P || {
    echo "无法进入项目目录:$root" >&2
    return 3
  }
)

# 仅解析模板约定的行首裸字段。只读首个 --- 块，保留空值和缺字段的区别。
declare -A rawf_fields=()
read_plan_fields() {
  local plan=$1 line key value inside=0
  rawf_fields=()
  while IFS= read -r line || [[ -n $line ]]; do
    if [[ $line =~ ^---[[:space:]]*$ ]]; then
      if ((inside)); then break; fi
      inside=1
      continue
    fi
    ((inside)) && [[ $line == *:* ]] || continue
    key=${line%%:*}
    case "$key" in
      status|task|date|approved_at|evidence_format|developer|plan_reviewer|impl_reviewer|\
      plan_review_model|plan_review_effort|impl_review_model|impl_review_effort|\
      plan_review_max_rounds|impl_fix_max_rounds) ;;
      *) continue ;;
    esac
    if [[ -n ${rawf_fields[$key]+present} ]]; then
      echo "plan.md 的 frontmatter 字段重复：$key。请只保留一行，不消耗轮次。" >&2
      return 3
    fi
    value=${line#*:}
    value=${value#"${value%%[![:space:]]*}"}
    rawf_fields[$key]=${value%"${value##*[![:space:]]}"}
  done < "$plan" || { echo "无法读取 plan.md 的 frontmatter" >&2; return 3; }
  return 0
}
