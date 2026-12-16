---
task: cli-neutral-trim
round: 01
date: 2026-12-16
---

# 实现记录:第 01 轮

本任务在 1.8.1 的规则下起草与确认,实现的正是规则本身。本记录按新模板
(`.ai-workflow/templates/implementation-round.md`)的五节书写,另保留一节 plan 评审
非阻断意见的处置(起草时生效的旧 skill 要求逐条交接,最后一次照做)。

## 本轮改动

| 文件 | 改动摘要 |
|---|---|
| `AGENTS.md` | 「通用硬规则」换成与 CLI 无关的「rawf 工作流」(10 条硬规则,指向 workflow.md);目录约定表 `.ai/` 一行改为子目录按需创建;「Skill 基线」注明 `.agents/skills/rawf-*` 由模板管理、不入 skills-lock.json |
| `CLAUDE.md` | 只留一行 `@AGENTS.md` |
| `.ai-workflow/workflow.md`(新增) | 流程正文:总览、何时走 rawf、任务目录与 plan.md 字段表、续做与跨 CLI 交接、方案、发起评审(怎么等、评审期间、评审方、选评审账号含三种身份 / 7 步 / 场景对照表 / 与 cordee 说明的三处不同、结果与异常)、评审意见、实现与偏差、留证、何时找用户、收尾与提交、各 CLI 提示 |
| `.agents/skills/rawf-{plan,implement,review,report}/SKILL.md`(新增) | 四个流程 skill 改写为只含本阶段步骤的短文,跨阶段规则引用 workflow.md |
| `.claude/skills/rawf-{plan,implement,review,report}` | 由目录改为指向 `../../.agents/skills/rawf-*` 的相对符号链接 |
| `.claude/skills/cordee-codex/` | 删除 |
| `.claude/hooks/gate-plan.sh`、`gate-review.sh`、`.claude/settings.json` | 删除 |
| `.ai-workflow/scripts/reviewer-lib.sh`(新增) | 两个评审脚本共用:frontmatter 读取、评审方解析(`resolve_reviewer` / `print_reviewer` / `require_reviewer_cli`)、模型参数翻译、评审文件头、受管进程终止、启动评审方并以事件流看门狗等待(`run_reviewer`)、失败文案(`reviewer_failed`)、结果收集(`collect_reviewer_output`;claude 取最后一个 result 事件的 `structured_output`) |
| `.ai-workflow/scripts/plan-review.sh`、`review.sh` | 接入公共库;新增 `__reviewer` 入口;评审文件标题下加评审方 / 模型 / 强度一行;异常文案统一(可原样重跑的以「请重跑评审」结尾;评审方执行失败指向事件流;锁冲突改为先看评审文件是否已发布;遗留进程由用户确认后终止);删除旧版锁目录检测;`CODEX_HOME` / `CLAUDE_CONFIG_DIR` 的回显不再打印目录。review.sh 另生成 `.review-raw-<NN>.head.diff` 并在指令里给出路径 |
| `.ai-workflow/prompts/review.md`、`plan-review.md` | 首段加评审者角色声明;不再假定评审者有 shell,去掉 `--output-schema` 等评审方专有说法;`scope_findings` 只列需要用户裁决的条目;已安装的栈规范排除 `rawf-*`;机械性更正改读偏差记录 |
| `.ai-workflow/review-standards.md` | 评审者身份与评审动作边界改为与评审方 CLI 无关;范围核对只列需裁决条目;建议与降级条目由开发 AI 自决、不逐条记账;删去 C 档 ≤ 1/3;机械性更正简化;栈规范关注点一行注明 `rawf-*` 不是栈规范 |
| `.ai-workflow/templates/plan.md`、`implementation-round.md`、`summary.md` | plan 加 `developer: ` 字段与说明,去掉 C 档配额;实现记录留五节;summary 留三节 |
| `README.md` | 首段、依赖、工作流(三层规则落点)、开新项目第 9 步、存量项目迁移第 2 ~ 4 步(基线对齐对象改为所采用的版本)、机制速览、版本分级表、升级 diff 命令、已知限制 |
| `CHANGELOG.md` | 头部受管路径归类更新;新增 2.0.0 条目(不兼容提示、Added / Changed / Removed、升级指引含旧版锁目录的人工处理说明) |
| `.ai-workflow/TEMPLATE-VERSION` | 1.8.1 → 2.0.0 |
| `skills/README.md`、`docs/README.md`、`docs/decisions/README.md` | 措辞同步(流程 skill 的位置、走不走 rawf 的统一判据、不再写 `/rawf-report`、受管文件的举例) |
| `docs/decisions/t0019`、`t0020`、`t0021`(新增) | 工作流与 CLI 解耦;取消 hook 与裁剪;cordee 只用于查询与刷新(取代 t0018) |
| `docs/decisions/t0001、t0002、t0005、t0006、t0008、t0009、t0011、t0012、t0015、t0016、t0017、t0018` | 顶部各加一段指向新决策的标注,正文未改 |
| `.codex/agents/.gitkeep`、`.ai-workflow/scripts/.gitkeep` | 删除 |
| `.ai/2026-12-16/cli-neutral-trim/assets/tests/` (新增) | `run.sh`(tc01 ~ tc21)、`stub-common.sh`、codex 与 claude 两个桩;`assets/baseline.txt` 是 TC-12 的回归清单 |

本机清理(未跟踪,不进提交,用户已授权):删除 `base/`;`git worktree remove` 5 个
工作树并 `git branch -d` 对应的 `worktree-*` 分支。删除前按 plan 第 12 节逐个核对
(无未提交内容、分支头已并入 master、被忽略的文件只有评审运行期产物)。

## 修复对照

第 1 轮,不适用。

## 测试结果

| 编号 | 档位 | 结果 | 证据 |
|---|---|---|---|
| TC-01 | A | pass | TC-01.log |
| TC-02 | A | pass | TC-02.log |
| TC-03 | A | pass | TC-03.log |
| TC-04 | A | pass | TC-04.log |
| TC-05 | A | pass | TC-05.log |
| TC-06 | A | pass | TC-06.log |
| TC-07 | A | pass | TC-07.log |
| TC-08 | A | pass | TC-08.log |
| TC-09 | A | pass | TC-09.log |
| TC-10 | A | pass | TC-10.log |
| TC-11 | A | pass | TC-11.log |
| TC-12 | A | pass | TC-12-final.log |
| TC-13 | A | pass | TC-13.log |
| TC-14 | A | pass | TC-14-final.log |
| TC-15 | A | pass | TC-15-final.log |
| TC-16 | A | pass | TC-16-final.log |
| TC-17 | A | pass | TC-17.log |
| TC-18 | A | pass | TC-18.log |
| TC-19 | A | pass | TC-19.log |
| TC-20 | A | pass | TC-20.log |
| TC-21 | A | pass | TC-21.log |

说明:

- TC-12、TC-14、TC-15、TC-16 各有两份证据(无标签的一份与 `-final`),两份都是
  exit 0。首次留证之后又做了两处小改,所以受影响的四条重新留证,表里引用后一份:
  ① 撤回了对 `evidence.sh`、`evidence-check.sh` 的两处注释改动(见「后续事项」),
  两个文件现在与 HEAD 逐字节相同;② workflow.md「选评审账号」补了三句与 plan 第 8 节
  对齐的话。其余用例的证据产生于这两处小改之前:它们的夹具拷入的 `.ai-workflow/`
  只在上述注释与 workflow.md 的文字上与最终状态不同,不影响脚本行为。
- TC-17、TC-18、TC-20 调用本机真实的 claude(haiku),TC-19 调用真实的 codex
  (`codex debug prompt-input`,只渲染输入,不发请求)。TC-17 同时验证了 plan 第 5 节
  留待验证的 `--effort`(haiku + low 可用)。
- 改动前跑既有套件取基线时,有两条旧用例会调用真实 codex(各一次评审),已如实
  告知用户;它们不在 TC-12 的清单里。

## 与方案的偏差

| 编号 | 内容 | 原因 | 用户确认 |
|---|---|---|---|
| D-01 | TC-14 的检索范围在 plan 写明的 CHANGELOG.md、docs/decisions 之外,另排除了 `skills/stack-*/`(`skills/README.md` 仍在范围内) | 栈规范不属受管路径(CHANGELOG 头部归类),各有独立版本与自己的历史 CHANGELOG,plan 也写明不动它们;其中 `skills/stack-scrapy/CHANGELOG.md` 有一行历史记录提到旧路径 `.claude/skills/rawf-stack-scrapy` | 不需要(检索口径的细化,不改交付) |
| D-02 | workflow.md「选评审账号」的步骤编为 7 步,plan 第 8 节是 8 步 | plan 的第 8 步"cordee 只用于查询与刷新"提到该节开头作为总则,内容没有增减 | 不需要 |
| D-03 | README「已知限制」在 plan 列的两条之外多写了两条:评审方只支持 Codex 与 Claude;`.claude/skills/rawf-*` 是符号链接,不支持符号链接的环境直接读 `.agents/skills/` 下的文件 | 都是本次改动带来的、使用者会遇到的事实,不是新行为 | 不需要 |
| D-04 | TC-19 核对 skill 位置时按 codex 实际的输出格式解析(根别名 `rN` = `<仓库>/.agents/skills`,skill 列为 `rN/<名>/SKILL.md`) | codex 的模型可见输入里不写全路径;断言比 plan 写的"列出四个 skill"更严 | 不需要 |
| D-05 | 评审方执行失败的文案写作"原因见上方输出与本轮事件流 <文件>" | plan 第 7 节要求"指向本轮事件流文件";评审方的 stderr 也会直接透传到上方,一并指出 | 不需要 |

plan 第 12 节两处行号引用(`review.sh:824–827`、`plan-review.sh:316–319`)指的是
改动前的旧版锁目录检测,已按 plan 删除,行号不再对应现文件。

## plan 评审非阻断意见的处置

来源:`plan-review.sh __minors`(3 轮,16 条)。

| 条目 | 处置 |
|---|---|
| plan/01/R-04、R-05 | 已在 plan 第 2 轮修订并实现:锁冲突提示改为先看评审文件是否已发布;遗留进程由用户确认后终止,开发 AI 不自行 kill |
| plan/01/R-06、plan/02/A-01、plan/03/R-01、R-02 | 已写入 plan 第 8 节与 workflow.md:只有一个账号时不刷新;并列时的取法;重选时没有有效候选就报用户、不拿已标明不可用的原生账号去试(后两条在第 3 轮 pass 之后就地采纳,已向用户说明未再评审) |
| plan/01/R-07 | 已写入 workflow.md「方案」:修订已批准的方案前先把 `status` 改回 draft 并清空 `approved_at` |
| plan/01/A-01、plan/02/A-02、plan/03/A-01 | 采纳为场景对照表(7 种情形,写入 workflow.md),TC-15 核对表存在且为 7 行;选号由开发 AI 执行,没有脚本可测,未做成可执行用例 |
| plan/01/A-02 | 采纳:TC-13 用 `-ef` 比较经链接读到的 SKILL.md 与正文;TC-14 排除 CHANGELOG.md |
| plan/01/A-03 | 采纳:AGENTS.md 目录表、t0002 与 t0005 顶部标注 |
| plan/01/A-04 | 采纳:AGENTS.md「Skill 基线」例外说明;评审指令与评审标准把 `rawf-*` 排除在栈规范之外 |
| plan/01/A-05 | 采纳:TC-17 核对 init 事件的工具集,并在夹具里放项目 CLAUDE.md 指令与 hook 验证隔离 |
| plan/02/A-03 | 采纳:本机清理前逐项核对(见「本轮改动」末段) |
| plan/02/A-04 | 采纳:CHANGELOG 2.0.0 升级指引第 4 条保留旧版锁目录的人工处理说明 |

## 后续事项

- `evidence.sh:24–25` 的注释仍写"不启动 codex,命令行不含 codex exec",
  `evidence-check.sh:9` 的注释仍写"实现者写完记录后也应自跑"。两处只是注释,与新规则
  的措辞不完全一致;plan 把这两个文件列为明确不动,本轮改过又撤回了,留给后续。
- 三个脚本仍用环境变量 `CLAUDE_PROJECT_DIR` 作为项目根的可选覆盖(没设就取 git
  仓库根,对其它 CLI 没有影响)。名字带着 Claude 的痕迹,本次未动。
- 选评审账号的规则只有文字与场景对照表,没有可执行的检查;如果以后出现选错的
  案例,可以考虑加一个只读的自查入口。
