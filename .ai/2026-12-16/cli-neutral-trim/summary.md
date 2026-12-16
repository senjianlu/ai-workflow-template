---
task: cli-neutral-trim
date: 2026-12-16
rounds: 4
verdict: pass
---

# 任务小结:工作流与 CLI 解耦、评审方互换、cordee 只查询与刷新、裁剪 hook 与过细规则(2.0.0)

## 改动

| 文件 | 摘要 |
|---|---|
| `AGENTS.md`、`CLAUDE.md` | 硬规则移到 AGENTS.md「rawf 工作流」(10 条,与 CLI 无关);CLAUDE.md 只剩 `@AGENTS.md` |
| `.ai-workflow/workflow.md`(新增) | 流程正文,跨阶段规则的唯一落点:何时走 rawf、plan.md 字段、发起评审、评审方、选评审账号、结果与异常、评审意见、偏差、留证、何时找用户、各 CLI 提示 |
| `.agents/skills/rawf-*`(新增)、`.claude/skills/rawf-*` | 四个流程 skill 迁到 `.agents/skills/` 并改写为只含本阶段步骤;原位置改为相对符号链接 |
| `.ai-workflow/scripts/reviewer-lib.sh`(新增)、`plan-review.sh`、`review.sh` | 评审方按 plan.md 决定(`developer` 先校验;`plan_reviewer` / `impl_reviewer` 点名优先,否则 `developer` 为 codex 时 claude 评审、其余 codex 评审);新增 Claude 评审方适配(只读工具集、`--safe-mode`);`__reviewer` 入口;评审文件头记录评审方与模型;实现评审生成 HEAD diff 文件;异常文案统一;登录目录不再回显;删除旧版锁目录检测 |
| `.ai-workflow/scripts/` 全部五个脚本 | 项目根覆盖变量改为 `RAWF_PROJECT_DIR` 优先、旧名 `CLAUDE_PROJECT_DIR` 回退、都没有取 git 仓库根;两个评审脚本进入项目根后规范成物理绝对路径(相对路径、末尾斜杠、符号链接都能用),`plan-review.sh` 定位失败改为 exit 3;`evidence.sh`、`evidence-check.sh` 另改两处注释(核验规则、证据格式、退出码未动) |
| `.ai-workflow/prompts/*`、`review-standards.md`、`templates/*` | 与评审方 CLI 无关的措辞、评审者角色声明;范围核对只列需裁决条目;非阻断意见不记账;模板删节并新增 `developer` 字段 |
| `.claude/hooks/*`、`.claude/settings.json`、`.claude/skills/cordee-codex/`、`.codex/agents/.gitkeep`、`.ai-workflow/scripts/.gitkeep` | 删除 |
| `README.md`、`CHANGELOG.md`、`.ai-workflow/TEMPLATE-VERSION`、`skills/README.md`、`docs/README.md`、`docs/decisions/README.md` | 按新流程重写过时部分;2.0.0 条目含不兼容提示与升级指引;版本 1.8.1 → 2.0.0 |
| `docs/decisions/t0019`、`t0020`、`t0021`(新增);t0001 等 12 条旧决策 | 三条新决策;旧决策顶部加指向新决策的标注,正文未改 |
| `.ai/2026-12-16/cli-neutral-trim/assets/tests/` | 23 条用例的测试脚本与 codex、claude 两个桩 |

本机清理(未跟踪,不进提交):`base/` 与 5 个旧工作树及其 `worktree-*` 分支。

## 评审历程

| 阶段 / 轮次 | 评审方 | 结论 | 关键问题 |
|---|---|---|---|
| plan / 01 | codex(gpt-6.3-astra,high) | fail | 3 条 major:评审方绑定起草者(跨 CLI 续做会自审);原生账号回退的身份不确定;"pass 后不得改代码"与用户裁决冲突 |
| plan / 02 | 同上 | fail | 1 条 major:环境里有认证覆盖变量时,"原生账号"可能是另一个身份 |
| plan / 03 | 同上 | pass | 2 条 minor(只有一个账号时不该刷新;重选时无有效候选不该再试原生账号),pass 后就地采纳 |
| impl / 01 | 同上 | fail | 2 条 major:点名评审方时跳过了 `developer` 校验;workflow.md 误写"评审期间 `.claude/` 除外" |
| impl / 02 | 同上 | pass | 无问题;1 条测试缺口、1 条记录措辞建议 |
| plan / 04 | 同上 | pass | 用户追加三项后的方案修订(第 13 节);1 条 minor(覆盖变量须是绝对路径)、2 条建议,pass 后就地采纳 |
| impl / 03 | 同上 | pass | 1 条 minor(项目根末尾带斜杠时的路径归类,旧逻辑就有);1 条测试缺口、1 条建议 |
| plan / 05 | 同上 | pass | 用户要求把剩下的遗留做完后的方案修订(第 14 节);1 条 minor(`cd` 要用 `-P`)、3 条建议,pass 后就地采纳 |
| impl / 04 | 同上 | pass | 1 条 minor(以连字符开头的相对项目根);1 条测试缺口 |

两个上限经用户同意各放宽过:plan 评审到 5 轮,实现评审到 4 轮,都已用满。

## 范围与遗留事项

交付即「需求原文」的五点,加上用户先后追加的四项:裁剪 hook 与过细规则;清理过时
内容;第 02 轮通过后做掉三条遗留(注释、项目根变量改名、补用例);第 03 轮通过后
做掉余下四条遗留(项目根规范化)。

- **经用户确认的范围事项**:
  - plan 评审第 1、2 轮「范围核对」的三项,用户均已裁决——保留按阶段点名评审方的字段;
    保留"只改文字、拼写可声明后跳过 rawf";本机的 `base/` 与 5 个工作树一并删除。
  - 第 02 轮 pass 之后的四条遗留,用户裁决"1、2、4 都做",第 3 条(选评审账号规则的
    可执行检查)放弃,已写入 plan「非目标」;方案第 13 节经 plan 评审第 04 轮并由用户
    重新确认。
  - 第 03 轮 pass 之后的四条遗留,用户要求本次做完、由开发 AI 判断哪些该做(判断为
    四条都做);方案第 14 节经 plan 评审第 05 轮并由用户重新确认,同时同意两个上限
    各放宽一轮。
  - 实现评审四轮的「范围核对」均为空。
- **与方案的偏差**:D-01 ~ D-05(见第 01 轮实现记录),都是口径细化,不改交付;第 02 ~
  04 轮无新增。
- **更正一处记录**:第 02 轮实现记录写"`developer` 校验发生在取锁与生成任何产物之前",
  实际是先取锁、再校验;准确的说法是"发生在生成本轮任何产物之前,不消耗轮次"
  (impl/02/A-01,第 03 轮记录里也已更正)。
- **遗留(未做,开发 AI 的判断是不值得再开一轮)**:
  1. minor impl/04/R-01:覆盖变量是以连字符开头的相对路径(如 `RAWF_PROJECT_DIR=-repo`)
     时,两个评审主流程能进入该目录,`__reviewer`、`evidence.sh`、`evidence-check.sh` 会
     把它当成选项而报"无进行中任务"。要同时满足"目录名以 `-` 开头""用相对路径""不写
     `./`"才会遇到,写成 `./-repo` 或绝对路径即可。
  2. 测试缺口 impl/04/T-01:调用方导出了 `CDPATH` 且其中有同名目录的情形没有用例。
     两个脚本已用 `CDPATH= cd -P --`,行为是对的,只是没测。
- **发布**:本次改动未提交。提交之后的推送、打 `v2.0.0` tag 与创建 GitHub Release
  另需用户授权。
