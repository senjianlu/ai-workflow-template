---
status: approved
task: cli-neutral-trim
date: 2026-12-16
approved_at: 2026-12-16 17:30
evidence_format: v1
developer: claude
plan_review_max_rounds: 5
impl_fix_max_rounds: 4
plan_review_model: gpt-6.3-astra
plan_review_effort: high
impl_review_model: gpt-6.3-astra
impl_review_effort: high
---

# 方案:工作流与 CLI 解耦、评审方互换、cordee 新接口,并裁剪 hook 与过细规则(2.0.0)

## 需求原文

> 1. AI 工作流不再局限于 Claude 开发、CodeX 审核,任何 cli 都可以、也都需要遵循 ai 工作流(除非用户明确不走 ai 工作流)
> 2. 默认仍然是 Claude 和 CodeX 两个 cli 参与,如果你是 Claude 那就默认 CodeX 审核,你是 CodeX 则默认 Claude 审核。这两个以外的默认则默认仍然是 CodeX 审核。
> 3. 兼容的 cordee 需要升级到最新。如果本机有 cordee 的话,那就默认使用 cordee 列下 (list) 审核模型的 accounts,选择额度合适的那个。多账户的情况下,按需对额度进行刷新 (refresh)
> 4. 我希望对 cordee 的使用,依然尽量灵活,用 ai 去调用并分析返回结果,不要写死,那边的项目一直在更新。
> 5. 如果 cordee list 返回的只有原生账号的话,那就直接用普通的、官方的 cli 进行调用。cordee 总是只起查询和多账号下额度刷新的功能。cordee 出错的时候也直接调用本机的原生账号(无视 cordee)。

> 随着 AI 能力的提升,类似 hook 之类的我觉得可以进行裁剪,包括我们的 AI 工作流中的一些规则,在 2026 年 12 月这个时间点可能也不符合最佳实践了。我希望你能重新梳理我们的核心流程与边界,然后提裁剪方案,和这次的更新一起做。

> 该删的、该清理的、过时的，本次都一并做。

对齐中的结论(用户原话或选项):

- 托管账号的登录目录:"就用 identities[].login_dir",形如 `/home/alice/.codex-work`。
- 评审方范围:"只做 Codex 与 Claude"。
- Codex 充当开发方时的 hook 硬闸:"不做,只靠规则"。
- "plan 评审每个 rawf 都审,判断整的简单点更好"。
- 评审模型:用户点名 "CodeX 6.3 astra high"(已写入本 plan frontmatter 的四个字段)。
- "cordee 已经更新了":本机现为 0.7.1,托管账号的 `login_dir` 已有值。
- plan 评审第 1 轮「范围核对」交用户裁决的两条,用户答复"两条都保留":可按阶段
  点名评审方的两个字段(含点名与开发方相同的 CLI);纯文字、拼写修正声明后可跳过
  rawf 的例外。
- plan 评审「范围核对」要求单独裁决的本机清理(`base/`、5 个工作树及其本地分支),
  用户答复"本机那些也删"。
- 裁剪清单与 7 条判断规则经 Codex(gpt-6.3-astra / high)两次独立核对,问答原文在
  `assets/consult/`;本方案采用核对后的文字。

> 遗留事项本次是否可以处理?

(2026-12-16,实现评审第 02 轮 pass 之后。)四条遗留事项见 summary.md;用户在选项里
选了"1、2、4 都做"——① 改 `evidence.sh`、`evidence-check.sh` 两处与新规则不一致的
注释;② 把项目根覆盖变量 `CLAUDE_PROJECT_DIR` 改为 `RAWF_PROJECT_DIR`,旧名保留为
回退;④ 补一条 Claude 结果事件缺 `is_error` 的用例。该选项同时写明:第 ③ 条(选评审
账号规则的可执行检查)放弃;② 属接口变更,先修订方案、把 plan 评审上限放宽到 4 轮
(frontmatter 的 `plan_review_max_rounds: 4`)并由用户重新确认。本次修订见实现方案
第 13 节,此前已确认的第 1 ~ 12 节不变。

> 遗留任务你觉得哪些需要做?本次再做,继续完成。

(2026-12-16,实现评审第 03 轮 pass 之后。)summary.md 列了四条新的遗留:项目根覆盖
变量末尾带斜杠时的路径归类、相对路径在各入口解析不一致、`plan-review.sh` 项目根
不存在时的退出码、workflow.md 里 `evidence.sh` 的一句说明。开发 AI 的判断是四条都做
(前三条同一个根因),见实现方案第 14 节。汇报时已说明"本次继续做需放宽实现评审
上限",用户要求本次做完,据此把两个上限各放宽一轮:`plan_review_max_rounds: 5`、
`impl_fix_max_rounds: 4`。第 1 ~ 13 节除 13.1 被第 14 节取代的两条外不变。

**本任务交付**:模板 2.0.0——任何 CLI 都能读到并遵循的 rawf 规则与 skill;按开发方
决定默认评审方、可由 Claude 充当评审方的两个评审脚本;只做查询与刷新、由开发 AI
读输出选账号的 cordee 用法;取消两个 hook 并裁掉过细的规则与记账;清掉仓库里已经
过时的文件与文字;项目根覆盖变量改用与 CLI 无关的名字(旧名仍有效)。

## 背景与目标

现状(1.8.1)有三处与需求不符:

1. **规则只有 Claude Code 读得全。**流程细则在 CLAUDE.md(12 条硬规则),四个流程
   skill 在 `.claude/skills/rawf-*`(Codex 只发现 `.agents/skills/`),两道闸是
   Claude Code 的 hook(`.claude/hooks/gate-plan.sh`、`gate-review.sh`,经
   `.claude/settings.json` 挂载)。
2. **评审方写死为 Codex。**`review.sh:1038` 与 `plan-review.sh:485` 固定启动
   `codex exec`,`review.sh:803`、`plan-review.sh:294` 固定检查 `codex` 在 PATH。
3. **cordee 接口已变。**本机 cordee 0.7.1 没有 `cordee codex pick`,入库的
   `.claude/skills/cordee-codex/SKILL.md`(0.2.0 的副本)与两个 skill 里的选号步骤
   全部失效。新接口是 `cordee account list|refresh [agent] --json`:`identities[]`
   每项带 `status`、`quota_status`、`quotas[]`、`stale` 与 `login_dir`(托管账号为
   登录目录的绝对路径,原生账号为 null)。cordee 随包给 AI 读的说明也换了位置
   (`/usr/share/cordee/skills/cordee/SKILL.md`),并新增"不要把登录目录写进日志"。

裁剪的依据:hook 只对 Claude Code 生效且本身有洞(gate-plan 不拦 Bash 写入,README
「已知限制」已承认;gate-review 第二次 Stop 即放行),真正的保护是提交前的人工闸;
评审意见逐条记账、C 档配额、范围自省三问等是开发侧的重复文字,不产生机器可核的
结果。评审收敛(t0015)、看门狗(t0009)、标准留证(t0010)、范围核对(t0011)有
各自决策里的统计支撑,保留。

目标:裁剪后的边界是——**人的闸**只有确认方案与确认提交;**机器强制**全部在两个
评审脚本与 evidence-check 里,对任何 CLI 一样生效;其余交给开发 AI 按少量规则判断。

## 改动范围

| 类别 | 路径 | 动作 |
|---|---|---|
| 规则入口 | `AGENTS.md` | 「通用硬规则」改写为与 CLI 无关的「rawf 工作流」节;目录约定表 `.ai/` 一行改为子目录按需创建;「Skill 基线」注明 `.agents/skills/rawf-*` 由模板管理、不入 `skills-lock.json`;其余不动 |
| | `CLAUDE.md` | 只留 `@AGENTS.md` |
| | `.ai-workflow/workflow.md` | 新增:流程正文(唯一权威) |
| skill | `.agents/skills/rawf-{plan,implement,review,report}/SKILL.md` | 新增(自 `.claude/skills/` 迁入并改写) |
| | `.claude/skills/rawf-{plan,implement,review,report}` | 由目录改为指向上面目录的相对符号链接 |
| | `.claude/skills/cordee-codex/` | 删除 |
| hook | `.claude/hooks/gate-plan.sh`、`.claude/hooks/gate-review.sh`、`.claude/settings.json` | 删除(settings.json 只含这两条 hook) |
| 脚本 | `.ai-workflow/scripts/reviewer-lib.sh` | 新增:两个评审脚本共用的评审方解析、启动、看门狗与结果收集 |
| | `.ai-workflow/scripts/review.sh`、`plan-review.sh` | 改:接入公共库、评审文件头、异常文案;review.sh 另生成 HEAD diff 文件 |
| 评审契约 | `.ai-workflow/prompts/review.md`、`plan-review.md`、`.ai-workflow/review-standards.md` | 改:与评审方 CLI 无关的措辞、评审者角色声明、裁剪项同步 |
| 模板 | `.ai-workflow/templates/plan.md`、`implementation-round.md`、`summary.md` | 改:`developer` 字段、删节 |
| 文档 | `README.md`、`CHANGELOG.md`、`skills/README.md`、`docs/README.md`、`docs/decisions/README.md`、`.ai-workflow/TEMPLATE-VERSION` | 改 |
| 决策 | `docs/decisions/t0019`、`t0020`、`t0021` | 新增 |
| | `docs/decisions/t0001、t0002、t0005、t0006、t0008、t0009、t0011、t0012、t0015、t0016、t0017、t0018` | 文件顶部加"已被 … 取代/部分取代"一行,正文不改(t0002:子目录改为按需创建;t0005:Claude 评审方的只读靠工具裁剪;t0008:基线对齐的对照版本) |
| 测试 | `.ai/2026-12-16/cli-neutral-trim/assets/tests/` | 新增:run.sh 与 codex、claude 两个桩 |
| 清理 | `.codex/agents/.gitkeep`、`.ai-workflow/scripts/.gitkeep` | 删除(见 12) |
| 本机清理(未跟踪,不进提交) | `base/`;`.claude/worktrees/` 下 5 个工作树及其 `worktree-*` 本地分支 | 删除(见 12) |
| 追加(见 13) | `.ai-workflow/scripts/evidence.sh`、`evidence-check.sh` | 改:项目根的取法(各一行)与提示文案;两处注释。核验规则、证据格式、退出码不变 |
| | `.ai-workflow/scripts/review.sh`、`plan-review.sh`、`reviewer-lib.sh` | 改:项目根的取法(共 4 处)、相关注释与提示文案 |
| | `.ai-workflow/workflow.md`、`CHANGELOG.md`、`docs/decisions/t0019` | 改:写明项目根覆盖变量;CHANGELOG 升级指引另补一句 skills CLI 清掉流程 skill 时的处理(「风险与回滚」已承诺,前两轮漏写) |
| | `assets/tests/` | 改:run.sh 改用新变量名并新增 tc22;claude 桩加两个模式 |
| 追加(见 14) | `.ai-workflow/scripts/review.sh`、`plan-review.sh` | 改:取到项目根后规范成物理绝对路径;review.sh 把它显式传给证据核验;plan-review.sh 定位或进入项目根失败时改为 exit 3 |
| | `.ai-workflow/scripts/evidence.sh`、`evidence-check.sh` | 改:13.1 加的那行注释去掉"(绝对路径)"三个字(各一处),不动代码 |
| | `.ai-workflow/workflow.md`、`CHANGELOG.md`、`docs/decisions/t0019` | 改:覆盖变量不再要求绝对路径;workflow.md 另加一句 `evidence.sh` 的说明 |
| | `assets/tests/run.sh` | 改:新增 tc23 |

不是需求直接要求、但实现必需的条目:

- **公共库**:加第二种评审方时,启动、看门狗、受管终止在两个脚本里各有一份(合计
  四处要改),抽出一份才不会出现四套不一致的实现。
- **评审文件头记录评审方与模型**:评审方不再固定,事后须能从评审文件看出是谁审的
  (t0016 已记录"评审文件不记录所用模型"这一缺口)。
- **HEAD diff 文件**:Claude 评审方没有 shell(见实现方案 5),无法自己运行
  `git diff HEAD`。
- **`__reviewer` 只读入口**:选账号要先知道本阶段的评审方,由脚本给出,开发 AI 与
  脚本的判断才不会不一致。
- **异常文案统一**:两个 skill 现有的"按 stderr 关键词分 7 支"随 skill 重写而删除,
  替代它的"照 stderr 处置"要求 stderr 自己把可否重跑说清。

明确不动:`evidence.sh` 与 `evidence-check.sh` 的核验规则、证据格式与退出码(这两个
文件只做第 13 节列出的两处改动)、两份 schema、`.githooks/`、
`.gitmessage`、`.gitignore`、顶层 `skills/stack-*`、review.sh 的指纹、清单、快照
与轮间差异、路径归类与结论推导(清点后保留的其它项及理由见 12)。

## 非目标

- 给 Codex 或其它 CLI 配 hook(用户决定只靠规则)。
- Codex、Claude 以外的评审方适配。
- 精简 review.sh 的快照、轮间差异与工作区指纹(Codex 建议长期合并为一套一致性
  检查;t0015 的实现评审第 2 轮起 11 条阻断全部出在这段代码上,且 Claude 评审方
  刚引入,指纹是只读失效时的兜底)。
- Codex 提出的其它新增项:实现评审的 `needs-human` 结论状态、路径清单移到项目
  配置文件、显式任务目录参数、`jq` 预检、plan-review.sh 的 EXIT 兜底、证据与代码
  版本的绑定核验、单一的 `review_model` 字段、plan 评审 `overall` 取消逐维度结论。
- 改 evidence-check.sh 的核验规则、证据格式或 A/B/C 档位标记(保持在途产物兼容)。
- 选评审账号规则的可执行检查(用户裁决放弃:脚本化的检查要把 cordee 的输出格式
  写死,与需求第 4 点相悖)。
- 删除旧变量名 `CLAUDE_PROJECT_DIR`:保留为回退(见 13),不设弃用期限。
- 升级任何下游仓库。
- 删除或改写历史:`.ai/` 下的旧任务目录(含其中已不通过的旧测试用例)、CHANGELOG
  的历史条目、被取代的决策文件——只加标注,不删(见 12)。
- 每次评审输出里的两条 codex 启动告警(用户此前已决定不处理)。

## 实现方案

### 1. 规则入口

- **AGENTS.md「rawf 工作流」节**只写不可违反的规则,每条一两句,约 10 条:非琐碎
  改动走 rawf,开工前读 `.ai-workflow/workflow.md`;用户确认方案前不改实现范围内的
  文件;评审只能经两个评审脚本,不得以自查代替;默认评审方(见 4);不虚报测试;
  `.ai/` 历史轮次只增不改;docs 回写;用户明确同意前不 commit,push 另需明确授权;
  与用户沟通用简体中文;被评审脚本拉起的评审会话不走开发流程。AGENTS.md 属"需人工
  合并",所以易变的细则不放这里。
- **`.ai-workflow/workflow.md`** 是流程正文,随 `.ai-workflow/` 整体替换。内容:
  流程总览、何时走 rawf、任务目录与 plan.md frontmatter 字段表、发起评审(等待方式、
  评审方、选账号、结论与异常处置)、评审意见与偏差、留证、何时找用户、各 CLI 提示。
  具体规则见 9、10。
- **CLAUDE.md** 只留 `@AGENTS.md`。

### 2. skill 位置与内容

四个流程 skill 的正文放 `.agents/skills/rawf-*/SKILL.md`,`.claude/skills/rawf-*`
是指向 `../../.agents/skills/rawf-*` 的相对符号链接(与 `npx skills add` 给栈规范
生成的结构相同)。正文与 CLI 无关,只写本阶段的步骤与产物;跨阶段的规则(发起
评审、选账号、异常处置、何时找用户)只在 workflow.md 写一处,skill 引用它。
CHANGELOG 头部的受管路径归类相应改为:`.agents/skills/rawf-*` 与
`.claude/skills/rawf-*` 可整体替换,`.agents/skills/` 其余内容仍归项目自有。

### 3. 取消 hook

删除两个 hook 脚本与 `.claude/settings.json`。原由 hook 保证的两件事改为 AGENTS.md
的规则:方案未确认不改实现范围内的文件;最后一轮实现没有评审结论不得汇报完成
(rawf-report 第一步核对评审文件)。plan.md 的 `status` 与 `approved_at` 保留为批准
记录。CLAUDE.md"禁止用 Bash 重定向绕过 gate-plan"随 hook 一并删除。

### 4. 评审方选择(脚本契约)

plan.md frontmatter 新增三个字段,解析口径与现有字段相同(首个 `---` 块内行首、
裸值):

| 字段 | 写入方 | 取值 |
|---|---|---|
| `developer` | **当前承担开发的 CLI**。起草 plan 时填写;接手已有任务时、每次发起评审前核对,与自己不符就改成自己 | `claude`、`codex` 或其它 CLI 名(小写字母开头,只含小写字母、数字、`-`、`_`) |
| `plan_reviewer` / `impl_reviewer` | 仅用户明确点名时写 | `codex` 或 `claude` |

两个脚本按同一规则定本轮评审方:

1. 对应阶段的 `*_reviewer` 字段出现 → 用它;取值不是 `codex` / `claude` → exit 3。
2. 否则按 `developer`:`codex` → `claude`;其它任何值 → `codex`。
3. `developer` 字段出现但为空或形态非法 → exit 3。模板 plan.md 带一行空的
   `developer: `,所以新任务不填就过不了。
4. `developer` 字段未出现(升级前的在途任务)→ 按 `codex` 评审,stderr 提示一句。
5. 选定的评审方 CLI 不在 PATH → exit 3,文案说明不会改由另一方或开发方自审。

以上 exit 3 都发生在生成本轮任何产物之前,不消耗轮次。四个模型字段不变,由适配器
翻译:codex 为 `-m <值>` 与 `-c model_reasoning_effort="<值>"`(同现状),claude 为
`--model <值>` 与 `--effort <值>`;取值是否受支持仍由评审方 CLI 判定。

**跨 CLI 交接**(任务由一个 CLI 起草或实现到一半、换另一个 CLI 接手):接手方按上表
把 `developer` 改成自己,并在实现记录里注明;默认评审方随之按规则 2 重新确定,
用户点名的 `*_reviewer` 不动。若默认评审方因此变了,此前为原评审方点名的
`*_review_model` / `*_review_effort` 不再适用(模型名是按评审方 CLI 点名的):删掉
这些字段、在实现记录里注明并告知用户,由用户决定是否为新评审方重新点名。

两个脚本各加一个只读入口 `__reviewer`(同 `__minors` 的先例):按上述规则打印本阶段
将使用的评审方后退出,不启动评审、不生成产物。开发 AI 选账号(见 8)时用它取
评审方,保证选号与脚本用的是同一个身份。

### 5. Claude 评审适配

以下参数组合已在本机 Claude Code 2.1.348、订阅登录下实测(`--effort` 除外,留待
TC-17 验证):

```
claude -p <指令> --output-format stream-json --verbose --json-schema <schema 文件内容>
  --safe-mode --tools "Read,Grep,Glob" --permission-mode dontAsk --no-session-persistence
```

- **只读**:实测工具集只有 Read、Grep、Glob 与 StructuredOutput,没有 shell 与写
  文件工具。review.sh 的工作区指纹与清单一致性核对不变,作为兜底。
- **不受项目定制影响**:`--safe-mode` 下项目的 CLAUDE.md、skill、hook、MCP 不加载,
  订阅登录照常。评审者按指令自行读取 review-standards.md 与需要核对的约定文件。
- **结果**:取事件流里最后一个 `type` 为 `result` 的事件,`is_error` 为 false 且
  `structured_output` 是对象时,把该对象写入本轮原始输出文件,之后走现有的结构
  校验、结论推导与发布。缺 `result` 事件、`is_error` 为 true、缺
  `structured_output` 或进程非零退出,一律按评审方执行失败处理(exit 3,不发布、
  不消耗轮次),不得补默认值。
- **看门狗**:事件流同样逐行落盘(实测思考期间有 `thinking_tokens` 事件),沿用
  按文件字节数判活的现有逻辑与阈值。
- **指令与工作目录**:指令仍经单个参数传入(沿用现有 100000 字节上限),stdin 接
  `/dev/null`,工作目录为项目根。
- **HEAD diff 文件**:review.sh 在写完本轮清单后,把清单口径内已跟踪文件相对 HEAD
  的 diff 写到 `<任务目录>/.review-raw-<NN>.head.diff`(命中既有的忽略与指纹排除
  模式),并在轮次上下文里给出路径;对两种评审方都生成。未跟踪的新文件按清单直接
  读。写不出 → exit 3,不消耗轮次。plan 评审不需要它。
- **评审者角色**:两份评审指令开头加一句——你是被评审脚本拉起的独立评审者,仓库
  里 AGENTS.md 与 workflow.md 的开发流程不适用于你。指令与 review-standards.md 里
  "已安装的栈规范 skill(`.agents/skills/*/SKILL.md`)"的说法改为排除 `rawf-*`:
  流程 skill 迁入该目录后,不能被当成栈规范读。review-standards.md「评审动作
  边界」改为:能否运行只读命令取决于评审方 CLI,标准本身不要求运行任何命令。
- **账号目录**:脚本对 `CODEX_HOME`(Codex 评审方)与 `CLAUDE_CONFIG_DIR`(Claude
  评审方)只继承,不设置、不清除、不校验。环境里有对应变量时在 stderr 回显一句
  "本轮评审方使用调用方环境指定的登录目录",**不打印目录本身**。现状(1.8.x)的
  回显带目录,这里是有意改变:cordee 0.7.1 的说明要求不要把登录目录写进日志,而
  脚本的 stderr 会进入后台任务输出与 A 档证据文件,证据随任务入库。

### 6. 公共库 `reviewer-lib.sh`

由两个脚本 `source`。收进来的是现在两边各有一份的部分:frontmatter 字段读取、
评审方解析(4)、模型参数、受管进程集合与终止、启动评审方并以事件流看门狗等待、
结果收集(codex 由 `--output-last-message` 直接写出,claude 见 5)。看门狗触发时由
库打印现有文案并让脚本 exit 3;否则把评审方退出码交回脚本,review.sh 仍按现有顺序
先做指纹与清单一致性核对、再看退出码。Codex 评审方的命令行参数序列与 1.8.1 逐项
相同。锁、轮次、快照、校验、推导、渲染、发布留在各自脚本里不动。

评审文件标题下新增一行:`> 评审方:<cli>;模型:<值或"默认">;强度:<值或"默认">`。
`__minors` 只按 `## ` 节与条目行解析,不受影响。

### 7. 异常文案

规则是"照 stderr 说的做"(见 10-③),为此统一三处文案,其余文案不动:

- 可原样重跑的情形,stderr 一律以「请重跑评审」结尾:看门狗两种终止、评审方退出 0
  但没有输出、输出不是合法 JSON、输出结构不合法。其中"不是合法 JSON"现无此结尾,
  补上。
- 评审方进程失败:保留现有前缀(Codex 为 `codex exec 执行失败(退出码 N)`,Claude
  为 `claude 执行失败(退出码 N)`),后半句改为指向本轮事件流文件,并写明"确认是
  额度用尽或限流时换一个账号后重跑一次,其它原因报用户"。
- 锁冲突的三种提示(「评审刚结束,锁已释放;请重跑」「未定位到持有进程,可能刚
  结束;请重跑」「待其结束后重跑」,两个脚本各有一组)统一改为:等其结束后先核对
  本轮评审文件是否已经发布,已发布就读结果,没有再重跑——plan 评审按已发布文件数
  加一计轮,盲目重跑会多耗一轮。
- 脚本被强杀后遗留评审进程的提示(stderr 里带 kill 命令的那一条)补一句"由用户
  确认后执行"。开发 AI 不自行终止这些进程,原样报用户(t0009 的用户裁定不变);
  脚本看门狗自己的受管终止不在此列。

### 8. 评审账号(cordee)

脚本里没有 cordee 逻辑(同 t0018)。workflow.md「选评审账号」只写目标与边界,不抄
命令:命令与字段以 cordee 自己的说明为准——它随包安装一份给 AI 读的说明(本机在
`/usr/share/cordee/skills/cordee/SKILL.md`),读不到就看 `cordee --help`。下面括号
里的命令与字段是 0.7.1 的写法,只作为本方案的核对依据,不写进规则。

身份分三种,规则按它们分开写:

- **用户指定的身份**:调用方环境里已经有这个评审方 CLI 的登录目录变量或认证覆盖
  变量(Codex 如 `CODEX_HOME`、`CODEX_API_KEY`、`CODEX_ACCESS_TOKEN`;Claude 如
  `CLAUDE_CONFIG_DIR`、`ANTHROPIC_API_KEY`、`ANTHROPIC_AUTH_TOKEN`、
  `CLAUDE_CODE_OAUTH_TOKEN`;完整清单以该 CLI 的官方文档为准,拿不准某个变量是否
  影响登录时按"有"处理)。
- **原生账号**:环境里没有上述变量时,官方 CLI 用默认目录解析出的登录,也就是
  cordee 列出的 native。
- **托管账号**:cordee 列出的其它账号,各有自己的登录目录。

"直接运行脚本"指不增不减任何环境变量地启动评审脚本。

开发 AI 每次启动评审脚本前:

1. 用脚本的 `__reviewer` 入口取本阶段的评审方。
2. **不选号、直接运行脚本**的两种情形:本机没有 `cordee`;环境里有用户指定的身份
   (评审就用它,规则不替用户清除或改写这些变量)。
3. 其余情形环境里没有身份变量,直接运行脚本用的就是原生账号。查这个 CLI 的账号
   (`cordee account list <agent> --json`):返回里没有托管账号 → 直接运行脚本。
4. 返回里有托管账号:账号总数多于一个 → 先刷新一次额度(`cordee account refresh
   <agent> --json`);只有一个账号 → 不刷新,直接用查询结果。然后定**有效候选**:
   已登录、额度可用、数据有效,且不在本次评审的排除名单里(见第 7 步)的账号。
   每个候选取它各窗口剩余百分比里最小的那个,选最大的;并列时只在并列的候选里
   优先原生账号,否则取返回顺序靠前的。
5. 选中原生账号 → 直接运行脚本。选中托管账号 → 取它的登录目录
   (`identities[].login_dir`),只在启动评审脚本的这一条命令上设 `CODEX_HOME`
   (Codex 评审)或 `CLAUDE_CONFIG_DIR`(Claude 评审),不 `export`——此时环境里
   没有认证覆盖变量,不需要再清除什么;取不到目录 → 把它记入排除名单,在已有的
   候选里再选(不重新刷新),并向用户说明一句。目录不打印、不写进任何文件;说明
   选了哪个账号时只说别名。没有有效候选 → 首次启动时直接运行脚本(原生账号
   兜底);第 7 步的重选时不运行,报用户。
6. cordee 任何一步出错或输出读不懂 → 无视 cordee,直接运行脚本。
7. **排除名单**只在同一次评审内有效。评审因额度用尽或限流失败(见上文 7「异常
   文案」)时,把这次用的身份记进去(原生账号、用户指定的身份也算),然后从第 2 步
   重新走一遍、再跑一次。名单里的身份这次评审不再用:第 2、3、5、6 步里任何"直接
   运行脚本"的分支,只要它将用到的身份已在名单里,就不运行,报用户。重选时查询
   成功而没有有效候选,同样不运行、报用户——不拿查询结果已标明不可用的原生账号
   去试。
8. cordee 只用于查询与刷新:不经它运行评审,不登录、登出、增删账号。

选号只在环境里没有身份变量时发生,所以额度比较的对象、排除名单里记的身份与评审
实际使用的身份总是同一个。没有采用"选中原生账号时清掉环境里的认证变量"的做法:
那会覆盖用户自己设的身份,而规则无从判断它是不是有意的。

场景对照(与上面的步骤等价,一并写入 workflow.md):

| 情形 | 首次启动 | 因额度失败之后 |
|---|---|---|
| 没装 cordee | 直接运行脚本 | 报用户 |
| 环境里有用户指定的身份 | 直接运行脚本,用该身份 | 报用户 |
| cordee 出错,或没有托管账号 | 直接运行脚本,用原生账号 | 原生账号入排除名单;重新查询后没有有效候选,或 cordee 仍出错 → 报用户 |
| 只有一个账号,且是托管账号 | 不刷新;查询结果里它有效就用它,否则直接运行脚本 | 报用户 |
| 原生账号与托管账号都是有效候选 | 刷新后按额度选一个 | 失败的入排除名单,在剩下的候选里选一个再跑一次;再失败 → 报用户 |
| 托管账号有效,原生账号查询结果为不可用 | 用托管账号 | 托管账号入排除名单;重新查询后没有有效候选 → 报用户,不拿原生账号重试 |
| 选中的托管账号取不到登录目录 | 该账号入排除名单,在已有的候选里再选;没有剩下的 → 直接运行脚本,用原生账号 | 重选时没有剩下的 → 报用户 |

**与 cordee 自带说明不一致的三处,以本工作流为准**(依据是用户的第 3、5 条要求,
写入 t0021 与 workflow.md):

| cordee 0.7.1 的说明 | 本工作流 |
|---|---|
| 只在用户点名别名时用托管账号,不轮换账号 | 评审可在用户自己的各账号间按额度选(工作流规则即用户的长期授权) |
| 别名失败或取不到目录时,不回退原生登录 | cordee 出错、托管账号都用不了时回退原生登录 |
| 发提示优先用 `cordee agent run` | 评审由评审脚本直接调用官方 CLI,cordee 只做查询与刷新 |

其余照 cordee 的说明做:不打印登录目录、不为探测额度发请求、不改用户的全局设置、
不复制登录文件。

README「依赖」写 cordee 可选、本版按 0.7.1 的接口核对过。

### 9. 裁剪项

| 裁掉 | 落点 |
|---|---|
| 两个 hook 及相关规则 | 见 3 |
| "预计触及文件 > 10 才跑 plan 评审"及"实际超阈按偏差处理" | 每个 rawf 任务都跑 plan 评审 |
| `cordee-codex` skill 副本 | 见 8 |
| 实现记录「plan 评审 minor 与建议交接」「评审建议处置」两节;summary「遗留 minor 及处置」「评审建议及处置」逐条处置 | 实现记录留:本轮改动、修复对照(第 2 轮起)、测试结果、与方案的偏差、后续事项;summary 留:改动、评审历程、范围与遗留事项。两个 `__minors` 入口保留,收尾时按需查 |
| C 档 ≤ 1/3 配额;机械性更正的单元格标注格式;"送审前必须先自跑 evidence-check" | 机械性更正改为"按意图更正并在偏差里记一行",评审的范围核对改读偏差记录;evidence-check 仍由 review.sh 在启动前执行 |
| plan 摘要的范围自省三问;评审「范围核对」里的正面确认 | 摘要照常说明范围;两份评审指令写明 `scope_findings` 只列需要用户裁决的条目 |
| 建任务时强制建空的 `evidence/`、`assets/` 与 `.gitkeep` | 用到时再建(`evidence.sh:56` 自己 `mkdir -p`) |
| 轮次、模型字段各处重复的"不得自行写入" | workflow.md 字段表下写一句:这些字段只在用户明确要求时写入并在摘要或实现记录中声明 |
| "后台启动后直接结束回合、不轮询"(Claude Code 专属,且服务于已删的 Stop hook) | 见 10-⑨ |

"实现层修复默认最多 3 轮"的实际含义是实现评审最多 3 轮(首轮加两次修复),
workflow.md 按此写明,行为不变。

### 10. 判断点的规则(写入 workflow.md,skill 引用)

① **走不走 rawf**:仅修正文字、拼写,且不改变程序行为、工作流规则、规范含义或
验收要求的,先声明后可跳过;其余一律走,用户明确要求跳过的除外;拿不准就走。
`skills/README.md` 对顶层 `skills/` 的 Markdown 另写的例外同步为这一条(收紧 t0017
第 7 项)。

② **选评审账号**:见 8。

③ **评审结果与异常**:结论以脚本 stdout 打印的评审文件名为准,exit 0 或 1 但没有
新评审文件按异常处理。exit 3 照 stderr 处置:写明「请重跑评审」的原样重跑一次;
证据核验未通过的按补交清单补正当前轮后重跑;评审方执行失败的先看事件流,确认是
额度问题才按 8 的第 7 步换一个身份重跑一次(没有可换的就报用户);其余按 stderr 写的做,做不了就把 stderr 报用户。同一次
评审合计只重跑一次。stderr 让终止进程的,不自行执行,原样报用户。

④ **偏差**:要增减已确认的交付范围、改变对外行为,或推翻已确认的架构与接口约定,
先问用户;其余等价的实现变化在实现记录记一行;范围外的顺手项不做,记入后续事项。

⑤ **留证**:能用非交互命令或脚本判定的用例走 A 档,经 evidence.sh 留证,以退出码 0
为通过;其余写真实结论与锚点,静态事实标 B、人工交互标 C,档位照抄 plan。任何用例
无法按 plan 验证 → 记 blocked 并问用户;实际失败 → 先修复再测。修复轮里受改动影响
的用例重新留证(新标签)。

⑥ **评审意见**:「问题清单」里实际阻断的条目全部修;认为是误报的原样交用户裁决。
实现评审出现 plan-blocker 时先交用户,即使结论是 pass。「范围核对」非空时交用户
裁决。minor、测试缺口、建议与降级条目由开发 AI 自决,不逐条记账、不为它们单开
一轮,只在已有的修订或修复轮里顺带处理。评审 pass 之后开发 AI 不**自行**再改产品
代码(summary 与 docs 回写除外);用户裁决要求修改时(处理 plan-blocker、回退范围
外改动、把某条意见改判为本次修)开新的实现轮:改动、受影响用例重新留证、再评审,
照常计入轮次上限;修改涉及方案的,先按 ⑧ 改方案。

⑦ **只在这些情况找用户**(能合并的在方案确认或收尾时一次问完):需求有歧义或同日
同名任务已存在;确认方案;④ 的三种变更;用例无法按 plan 验证或反复修不过;实现
评审出现 plan-blocker;阻断问题的误报争议与范围核对条目;需要下一轮但已达轮次
上限;处置不了的脚本异常;收尾与提交授权(不提交时问保留还是放弃任务;push 另需
授权)。遗留 minor 与后续事项在收尾时统一说明,不逐条询问。

⑧ **方案确认或评审通过后又改方案**:只改文字 → 重新确认即可;改了设计、范围或
验收 → 再跑一轮 plan 评审后重新确认。已是 approved 的方案,动手修订前先把
`status` 改回 draft 并清空 `approved_at`,重新确认后再写回——修订中途会话中断时,
续做的一方不会把旧批准当成对新方案的批准。

⑨ **怎么等评审**:评审最长 60 分钟。所在 CLI 有可靠的后台任务完成通知就后台运行
并等通知;否则前台运行,把命令超时设到 65 分钟以上。workflow.md「各 CLI 提示」给
Claude Code 的具体写法(后台运行、超时不低于 4000000 ms),其它 CLI 只给这条原则。

⑩ **评审期间**:plan 评审运行时不改 plan.md;实现评审运行时不改项目内任何文件。

⑪ **续做**:先看 `.ai/.current-task`、plan 的 status、最新实现记录及其评审文件,
接着没做完的那一步做,不覆盖已有轮次。

其余现有规则(需求原文与非目标必填、plan 写到能判断对错能验收为止、修复轮只修
上一轮阻断问题、docs 回写、提交规范)保留原意,文字从 CLAUDE.md 与旧 skill 迁入。

### 11. 文档与发布

- 决策:t0019(工作流与 CLI 解耦,评审方按开发方互换)、t0020(取消 hook,裁剪
  过细规则与记账,plan 评审每任务必跑)、t0021(cordee 只做查询与刷新,取代
  t0018)。被取代的旧决策在文件顶部加一行指向。
- README:首段、依赖(Claude Code 与 Codex CLI 互为开发方与评审方;Claude 充当
  评审方的实测版本 2.1.348)、工作流、开新项目、存量迁移、机制速览、版本分级表、
  升级 diff 命令的路径、已知限制。
- 版本 2.0.0:取消 hook、skill 迁移、新增必填字段都属闸门协议不兼容。CHANGELOG
  条目含不兼容提示与升级指引(先收尾在途任务,或在其 plan.md 补 `developer`;删除
  hook、settings.json 里的两条 hook 配置、`cordee-codex` 与旧 `rawf-*` 目录;拷入
  `.ai-workflow/` 与 `.agents/skills/rawf-*` 并建四个符号链接;人工合并 AGENTS.md、
  CLAUDE.md、README.md)。

### 12. 清理过时内容

清点范围是全部已跟踪文件(`.ai/` 历史任务除外)与工作区里的未跟踪项。判断只用
一条:**没有任何东西引用它,或它描述的是已不存在的机制 → 删或改;它是历史记录 →
留着,必要时在顶部加一行标注。**前面各节已覆盖的(hook、`cordee-codex`、CLAUDE.md
规则、过细的记账)不重复列。

| 清理项 | 依据 | 动作 |
|---|---|---|
| `.codex/agents/.gitkeep` | 首次提交(2026-07-02)留下的空目录占位,仓库内没有任何引用 | 删除 |
| `.ai-workflow/scripts/.gitkeep` | 目录里早已有脚本 | 删除 |
| 两个评审脚本里的"旧版锁目录"检测(`review.sh:824–827`、`plan-review.sh:316–319`) | t0009(2026-10)把锁从目录改成 flock 文件时留给升级用的提示;残留目录还在时,紧随其后的"无法打开锁文件"报错已能兜住 | 删除;CHANGELOG 2.0.0 升级指引保留一句人工处理说明(任务目录里若还有名为 `.review-lock` 或 `.plan-review-lock` 的目录,确认没有旧评审进程后 `rmdir`) |
| 两个脚本里提到 hook、Claude Code 主会话、`cordee-codex`、实现阶段逐条交接的注释与提示文案 | 所指机制本次取消 | 改写,不改行为 |
| README「存量项目迁移」第 3 步与 t0008 里写死的"对 v1.0.0 全量基线对齐" | 写于只有 1.0.0 的时候;现在迁入的项目拷入的是当前版本,对照物应是所采用的那个版本 | README 改为"所采用的版本";t0008 顶部加一行补注 |
| README「版本与升级」分级表的"hook 行为""脚本/hook 的 bug fix" | hook 已取消 | 改为评审脚本行为 |
| README「已知限制」里关于 hook 的条目 | 同上 | 换成现在的两条限制:没有机器闸拦提前动手与漏审;Claude 评审方的只读靠工具裁剪 |
| `docs/decisions/README.md`"受管文件(CLAUDE.md、…)引用的都是 t 系列";`docs/README.md`"收尾(/rawf-report)" | CLAUDE.md 不再含规则;斜杠写法是 Claude Code 专有 | 措辞同步 |
| 未跟踪目录 `base/`(只有一个 1.6.0 的 `TEMPLATE-VERSION`,2026-12-07 遗留) | 不属于任何任务,没有引用 | 删除前核对目录里仍只有这一个文件,然后删除(本机,不进提交) |
| `.claude/worktrees/` 下 5 个工作树及其 `worktree-*` 本地分支 | 对应任务均已发布;2026-12-16 核对:5 个工作树都没有未提交内容,分支头都已并入 master | 删除前逐个核对:没有未提交内容、分支头已并入 master、被忽略的文件只有评审运行期产物(`.review-raw-*`、`.plan-review-raw-*` 与两个锁文件;2026-12-16 核对如此)——有出入就停下报用户;然后 `git worktree remove`、`git branch -d`(本机,不进提交;`-d` 遇到未并入的分支会拒绝) |

清点后**保留**的:

- `.ai/` 下 27 个历史任务目录,含其中 6 条因断言旧文档文字而已不通过的旧测试用例
  ——过程痕迹只增不改。
- CHANGELOG 历史条目、被取代的决策文件(如 t0004)——docs/decisions/README.md 约定
  "不删除历史",只在顶部标注。
- `docs/decisions/README.md`「沿革:旧编号对应」——历史任务记录与旧 CHANGELOG 条目
  仍按旧编号引用决策。
- `.github/workflows/.gitkeep`、`.ai/.gitkeep`——模板的目录占位,AGENTS.md 目录表与
  README 仍引用。
- `.githooks/commit-msg`——git 自己的提交信息钩子,与 AI 工具无关,对任何 CLI 一样
  生效。
- `.gitignore` 的 Python、Node、Workers 条目——给派生项目的缺省忽略项。
- review.sh 里"上一轮清单不可读则本轮改为全量评审"的分支——它是清单格式校验的
  一部分,不是只为旧版本写的。
- 顶层 `skills/stack-*`——栈规范独立版本、独立维护(t0017)。

### 13. 评审通过后的追加(用户裁决,2026-12-16)

实现评审第 02 轮 pass 之后,用户要求把 summary.md 里的三条遗留事项本次做掉。按 10-⑥、
⑧:方案先改回 draft,修订后再跑一轮 plan 评审并重新确认,然后开第 03 轮实现。

**13.1 项目根覆盖变量改名。**五个脚本现在都用
`"${CLAUDE_PROJECT_DIR:-$(git rev-parse --show-toplevel)}"` 取项目根(共 6 处:
`evidence.sh:50`、`evidence-check.sh:40`、`plan-review.sh:242`、`review.sh:94` 与
`:747`、`reviewer-lib.sh:80`)。这个变量名是 Claude Code 的,工作流与 CLI 解耦后不该
再由它命名。

- 新契约:项目根取 `RAWF_PROJECT_DIR`;为空或未设置时取 `CLAUDE_PROJECT_DIR`;仍为空
  时取当前目录所在 git 仓库的根。六处统一写成
  `"${RAWF_PROJECT_DIR:-${CLAUDE_PROJECT_DIR:-$(git rev-parse --show-toplevel …)}}"`,
  各处原有的 `2>/dev/null` 与失败处理不动。两个变量都设置时以 `RAWF_PROJECT_DIR`
  为准。
- **覆盖变量须是项目根的绝对路径**(plan 评审第 04 轮 R-01):两个评审脚本先
  `cd "$proj"` 再用 `"$proj/…"` 拼路径,相对路径在各入口的解析结果不一致。这是旧
  变量就有的行为,本次不改脚本,只在 workflow.md 与 CHANGELOG 写明这一要求。
  **(本条已由第 14 节取代:改为在脚本里规范化,不再要求绝对路径。)**
- 旧名保留为回退的理由:Claude Code 在部分上下文里会设置它;仓库 `.ai/` 下历史任务的
  测试套件(TC-12 的回归清单)用它指向夹具;下游若有自己的包装脚本也可能在用。
  保留回退使本项**不是不兼容变更**,不需要迁移。
- 不新增校验:变量指向的目录不存在或不是 rawf 项目时,各脚本按现有路径报错
  (`无法定位项目根`、`无法进入项目目录`、`无进行中任务`),与旧变量的行为相同。
  这些文案不是五个入口的统一契约:`plan-review.sh:242–243` 在 `set -e` 下由 `cd`
  失败直接结束,退出码是 `cd` 的(第 04 轮 A-02),本次不动;TC-22 的"不存在目录"
  一步因此只测 review.sh 与 evidence.sh。**(plan-review.sh 的这一行为已由第 14 节
  改为 exit 3,由 TC-23 覆盖。)**
- 提示文案里点名旧变量的两处(`evidence.sh:51`、`review.sh:748`)改为点名
  `RAWF_PROJECT_DIR`;`review.sh:91` 的注释同步。
- 文档:workflow.md「任务目录与 plan.md 字段」加一句(脚本默认以当前 git 仓库根为
  项目根,需要指定时设 `RAWF_PROJECT_DIR`,旧名仍有效);CHANGELOG 2.0.0 的 Changed
  与升级指引各一句;t0019 的决定里补一条。README 不提这个变量(现在也没提)。
- 测试脚本 `run.sh` 的夹具改用 `RAWF_PROJECT_DIR`;旧名的兼容由 TC-22 与 TC-12
  (历史套件仍用旧名)覆盖。

**13.2 两处注释。**`evidence.sh:24–25` 的"不启动 codex,命令行不含 "codex exec",与
评审脚本的会话/进程组查杀及 pgrep 模式无交集"改为"不启动评审方 CLI,与评审脚本按
会话/进程组做的查杀无交集";`evidence-check.sh:9` 的"实现者写完记录后也应自跑"改为
"实现者想提前自查时也可以直接运行"(9 的裁剪项已取消"送审前必须先自跑")。只改
注释。

**13.3 补用例。**实现评审第 02 轮的测试缺口 T-01:`collect_reviewer_output` 以
`.is_error == false` 判断,结果事件缺 `is_error` 或它不是布尔值 false(如字符串
`"false"`)时会拒绝,但没有用例。claude 桩加两个模式,并入 TC-06。实现评审第 01 轮
三条测试缺口在第 02 轮补的用例(点名评审方加非法 `developer`、多个结果事件只认
最后一个、HEAD diff 写不出后可恢复)同时写进下表 TC-03、TC-06、TC-11 的描述,使
用例表与测试脚本一致。

**不做**:遗留事项第 3 条(见「非目标」)。

### 14. 项目根规范化(用户裁决,2026-12-16,第 03 轮 pass 之后)

第 03 轮 pass 之后留下四条,前三条同一个根因:两个评审脚本取到项目根后直接使用,
没有规范化。

| 遗留 | 现象 | 成因 |
|---|---|---|
| impl/03/R-01 | 覆盖变量末尾带斜杠(`/work/repo/`)且评审方返回仓库内的绝对路径时,文档类问题不被降级 | `review.sh:146` 的 `normalize_issue_path` 用 `"$proj"/*` 匹配前缀 |
| plan/04/R-01 | 覆盖变量给相对路径时,两个评审脚本找不到任务目录 | `review.sh:751`、`plan-review.sh:245` 先 `cd "$proj"`,之后仍用 `"$proj/…"` 拼路径;review.sh 启动的证据核验又按新的当前目录解析同一个相对值 |
| plan/04/A-02 | `plan-review.sh` 在项目根定位失败或不存在时,以 git 或 `cd` 的退出码结束(可能是 1,与"fail"的退出码相同) | `plan-review.sh:244–245` 没有显式的失败处理 |

**14.1 两个评审脚本把项目根规范成物理绝对路径。**

- `review.sh`(主流程,`:749–751`):现有的两步(取值失败 → `无法定位项目根`;`cd`
  失败 → `无法进入项目目录`,都是 exit 3)不变,`cd` 成功后加一步 `proj=$(pwd -P)`。
- 两个脚本的这一步 `cd` 都写成 `CDPATH= cd -P -- "$proj"`(plan 评审第 05 轮 R-01):
  `-P` 让 `..` 按文件系统解析(先解析符号链接),与不 `cd` 的三个入口直接访问文件时
  的解析一致——bash 默认的逻辑 `cd` 会先按字面消掉 `..`,覆盖值经过符号链接又含
  `..` 时会进到另一个目录;`CDPATH=` 避免调用方的 `CDPATH` 干扰相对路径;`--` 防止
  以 `-` 开头的值被当成选项。`cd -P` 之后 `$PWD` 也是物理路径,评审方进程继承到的
  工作目录与 `$proj` 是同一个串。
- `plan-review.sh`(`:244–245`):改成与 review.sh 相同的三步——取值失败 → stderr
  `无法定位项目根(RAWF_PROJECT_DIR 未设置,当前目录也不在 git 仓库内)`,exit 3;
  `cd` 失败 → `无法进入项目目录:<值>`,exit 3;成功后 `proj=$(pwd -P)`。
- 用 `pwd -P`(解析符号链接):与 `git rev-parse --show-toplevel` 给出的形态一致,也
  与评审方进程自己看到的工作目录一致——覆盖变量指向符号链接时,评审方返回的绝对
  路径才对得上前缀。规范化之后的值不带末尾斜杠、不含 `.` 与 `..`。
- **不设覆盖变量时没有任何变化**:git 给出的仓库根本来就是物理绝对路径,`pwd -P`
  得到同一个串;评审方收到的参数(TC-08 的固定序列)逐项不变。
- `review.sh` 调用证据核验的那一行(`:825`)改为显式传入规范化后的项目根:
  `RAWF_PROJECT_DIR="$proj" bash "$proj/.ai-workflow/scripts/evidence-check.sh" "$nn"`。
  否则相对的覆盖值会被子进程按 `cd` 之后的当前目录再解析一次。评审方 CLI 的环境
  不动(不 `export`),仍原样继承调用方的环境。
- 不改的入口:`evidence.sh`、`evidence-check.sh`、两个 `__reviewer` 入口(都不 `cd`,
  相对路径按调用时的当前目录解析,本来就是对的;末尾斜杠只多一个 `/`,不影响它们)、
  `review.sh` 的测试入口 `__workspace_hash`(`cd` 之后不再使用该值)。于是五个入口对
  覆盖变量的解释一致:**相对路径一律按运行脚本时的当前目录解析**。
- 13.1 里"覆盖变量须是绝对路径"的要求随之取消:workflow.md、CHANGELOG 2.0.0 与
  t0019 第 7 条的对应文字改为"可以是相对路径,按运行脚本时的当前目录解析"。四个
  脚本里 13.1 加的注释"RAWF_PROJECT_DIR(绝对路径)优先"去掉括号里的三个字
  (`evidence.sh`、`evidence-check.sh` 各一处,只是注释)。

**14.2 workflow.md 加一句**(impl/03/A-01):`evidence.sh` 的覆盖变量只决定证据落到
哪个项目的任务目录,以及证据头里 `git_head` 取自哪个仓库(plan 评审第 05 轮 A-02);
被包住的命令仍在调用方的当前目录执行,跨仓库的包装脚本要自己先 `cd` 到被测项目。

实现评审已用满默认的 3 轮,本节的实现是第 04 轮(`impl_fix_max_rounds: 4`)。

## 测试用例

A 档证据一律为
`evidence.sh TC-NN -- bash .ai/2026-12-16/cli-neutral-trim/assets/tests/run.sh tcNN`
产出的 `evidence/TC-NN.log`,脚本内全部断言成立才 exit 0。TC-01 ~ TC-12、TC-16、TC-21 在
项目外的临时 git 夹具里运行,评审方用桩(桩记录收到的参数与环境);TC-17 ~ TC-20
调用真实 CLI。TC-22 为第 13 节新增、TC-23 为第 14 节新增,同样在夹具里用桩运行。

| 编号 | 档位 | 前置条件 | 步骤 | 预期结果 | 证据形态 |
|---|---|---|---|---|---|
| TC-01 | A | 夹具,两个桩都在 PATH | 分别以 developer 为 claude、grok、codex 及不写该字段运行 plan-review.sh | 前两种与不写字段启动 codex 桩,codex 启动 claude 桩;不写字段时 stderr 有提示;各自发布评审文件;每种情形下 `__reviewer` 入口打印的评审方与实际被启动的桩一致,且该入口不产生任何文件 | evidence/TC-01.log |
| TC-02 | A | 同上 | developer=claude 且 `impl_reviewer: claude` 运行 review.sh;developer=codex 且 `plan_reviewer: codex` 运行 plan-review.sh | 分别启动 claude 桩、codex 桩 | evidence/TC-02.log |
| TC-03 | A | 同上 | developer 为空值、含大写或空格;`plan_reviewer: gemini`;developer 为空值或非法、同时本阶段点名了合法的评审方 | 均 exit 3,两个桩都未被调用,无评审文件;`__reviewer` 入口同样 exit 3 | evidence/TC-03.log |
| TC-04 | A | PATH 中只有 codex 桩 | developer=codex 运行 plan-review.sh | exit 3,stderr 说明评审方 claude 不可用且不改为自审;codex 桩未被调用 | evidence/TC-04.log |
| TC-05 | A | 夹具,claude 桩输出含 `result.structured_output` 的事件流 | developer=codex 运行 plan-review.sh 与 review.sh | 桩收到的参数含 `-p`、`stream-json`、`--verbose`、`--safe-mode`、`--tools` 为 `Read,Grep,Glob`、`--permission-mode dontAsk`,`--json-schema` 的值等于对应 schema 文件内容,stdin 为空;评审文件按该输出发布 | evidence/TC-05.log |
| TC-06 | A | claude 桩分别输出:`is_error` 为 true、缺 `structured_output`、无 `result` 事件、非零退出;先一个成功的 `result` 再一个 `is_error` 为 true 或缺 `structured_output` 的 `result`;`result` 带 `structured_output` 但缺 `is_error`,或 `is_error` 是字符串 `"false"` | 运行 plan-review.sh | 每种都 exit 3,不发布评审文件、不写出原始输出文件;随后换回正常桩重跑,轮次号仍为 01 | evidence/TC-06.log |
| TC-07 | A | 夹具 | 写与不写四个模型字段,各以两种评审方运行 | codex 桩收到 `-m` 与 `-c model_reasoning_effort="…"`,claude 桩收到 `--model` 与 `--effort`;未写字段时都不带这些参数 | evidence/TC-07.log |
| TC-08 | A | developer=claude,不写任何可选字段 | 运行两个脚本 | codex 桩收到的参数序列与 1.8.1 逐项相同(`exec --json --sandbox read-only -C <根> --output-schema <schema> --output-last-message <raw> <指令>`) | evidence/TC-08.log |
| TC-09 | A | 夹具 | 设与不设 `CODEX_HOME`、`CLAUDE_CONFIG_DIR`,各以对应评审方运行 | 设了的原样传到桩,stderr 有一行回显且全部输出里不出现该目录;没设不回显;两个脚本与公共库里没有给这两个变量赋值或取消设置的语句,也不含 `cordee` 字样 | evidence/TC-09.log |
| TC-10 | A | claude 桩启动后不输出也不退出;`RAWF_REVIEW_IDLE_SECONDS=3` | 运行 plan-review.sh | exit 3,stderr 以「请重跑评审」结尾,桩进程已被清理,无评审文件 | evidence/TC-10.log |
| TC-11 | A | 夹具含已跟踪文件的改动与一个未跟踪新文件 | 运行 review.sh;另一个夹具里先把 HEAD diff 文件的路径占成目录再运行,然后移除该目录重跑 | `.review-raw-01.head.diff` 的内容等于按清单口径执行 `git diff HEAD` 的输出;指令里出现该路径;评审文件标题下一行含评审方与模型;路径被占用时 exit 3、评审方未被调用、无评审文件,恢复后重跑发布的仍是第 01 轮 | evidence/TC-11.log |
| TC-12 | A | 改动前跑四套既有套件(`.ai/2026-11-24/` 下 review-product-gate、review-model-override、snapshot-excludes-prompt-limit 与 `.ai/2026-12-05/review-cordee-pick` 的 `assets/tests/run.sh`),把通过的、只用桩且只断言脚本行为的用例记入 `assets/baseline.txt`;断言本仓库文档、skill 或版本号文字的用例、调用真实 codex 或 cordee 的用例,以及断言本方案有意改变的两处行为(回显带目录、回显语句所在文件)的用例不计入,逐条注明排除理由 | 改动后逐个重跑清单内的用例 | 全部仍通过 | evidence/TC-12.log |
| TC-13 | A | 实现完成 | 检查本仓库结构 | `.claude/hooks/`、`.claude/settings.json`、`.claude/skills/cordee-codex`、`.codex/`、`.ai-workflow/scripts/.gitkeep`、`base/` 不存在;`git worktree list` 只有主工作区,没有 `worktree-*` 本地分支;四个 `.claude/skills/rawf-*` 是符号链接,解析后与 `.agents/skills/rawf-*/SKILL.md` 是同一文件 | evidence/TC-13.log |
| TC-14 | A | 实现完成 | 在受管文件里检索(CHANGELOG.md 与 docs/decisions 除外:前者的升级指引要点名被删除的旧路径;顶层 `skills/stack-*/` 不属受管路径,同样不在范围内) | 无 `gate-plan`、`gate-review`、`cordee-codex`、`cordee codex pick`、`> 10` 文件门槛、`旧版锁目录`、`.claude/skills/rawf` 作为正文位置的残留;README「存量项目迁移」一节不再出现 `v1.0.0`;`evidence.sh` 的注释不再出现 `codex exec`,`evidence-check.sh` 不再出现"也应自跑"(13.2) | evidence/TC-14.log |
| TC-15 | A | 实现完成 | 检查规则落点 | CLAUDE.md 去掉空行后只有 `@AGENTS.md`;AGENTS.md 含默认评审方规则并指向 workflow.md;workflow.md 含 10-①~⑪ 各条的关键句,以及选账号的三种身份、排除名单与场景对照表;模板 plan.md 含 `developer:`;TEMPLATE-VERSION 为 2.0.0;CHANGELOG 有 2.0.0 条目与升级指引 | evidence/TC-15.log |
| TC-16 | A | 夹具,按新 implementation-round 模板写记录 | 运行 evidence-check.sh;再把一条结果改为 fail 后运行 | 第一次 exit 0;第二次 exit 1 且报 NOT-PASS | evidence/TC-16.log |
| TC-17 | A | 本机真实 claude CLI 已登录;夹具 developer=codex,`plan_review_model: haiku`、`plan_review_effort: low` | 运行 plan-review.sh | 发布 `plan-review-round-01-<pass 或 fail>.md`,通过脚本的结构校验,文件头评审方为 claude;本轮事件流的 init 事件里工具集只有 Read、Grep、Glob、StructuredOutput,且夹具里故意放的项目 CLAUDE.md 指令与 Stop hook 都没有生效;夹具里除任务目录外 `git status` 无变化 | evidence/TC-17.log |
| TC-18 | A | 同上,夹具含一处产品改动、实现记录与 A 档证据,`impl_review_model: haiku` | 运行 review.sh | 发布 `review-round-01-<pass 或 fail>.md`(脚本自带的指纹与清单一致性核对通过才会发布) | evidence/TC-18.log |
| TC-19 | A | 实现完成,本机真实 codex CLI | 在本仓库运行 `codex debug prompt-input`(只渲染模型可见输入,不发请求) | 输出含 AGENTS.md 的默认评审方规则,且列出 rawf-plan、rawf-implement、rawf-review、rawf-report 四个 skill | evidence/TC-19.log |
| TC-20 | A | 实现完成,本机真实 claude CLI | 在本仓库运行 `claude -p` 一次(haiku,stream-json,不带 `--safe-mode`) | 首个 init 事件列出的 skill 含四个 rawf-*(经符号链接发现);回答里的默认评审方为 codex | evidence/TC-20.log |
| TC-21 | A | 夹具;任务目录里预先建一个名为 `.plan-review-lock` 的目录(旧版残留的形态) | 运行 plan-review.sh | exit 3,stderr 含「无法打开锁文件」;评审方桩未被调用,无评审文件 | evidence/TC-21.log |
| TC-22 | A | 两个夹具 A、B(各有自己的当前任务;A 的 developer 为 claude、B 为 codex,A 没有实现记录、B 有通过核验的实现记录,使 `__reviewer` 与 evidence-check.sh 的输出能区分读的是哪个项目——第 04 轮 A-01);桩在 PATH | 在 A 的目录里运行五个入口(plan-review.sh、plan-review.sh `__reviewer`、review.sh、evidence.sh、evidence-check.sh),分别:只设 `RAWF_PROJECT_DIR=B`;同时设 `RAWF_PROJECT_DIR=B` 与 `CLAUDE_PROJECT_DIR=A`;只设 `CLAUDE_PROJECT_DIR=B`;两个都不设;`RAWF_PROJECT_DIR` 设为空串且 `CLAUDE_PROJECT_DIR=B`。另把 `RAWF_PROJECT_DIR` 指向不存在的目录运行 review.sh 与 evidence.sh。并检索五个脚本 | 前两种与第三、第五种都作用于 B(产物落在 B 的任务目录,A 没有任何变化);都不设时作用于 A;指向不存在的目录时 exit 3 且不产生文件;五个脚本里 `CLAUDE_PROJECT_DIR` 只出现在 `${RAWF_PROJECT_DIR:-${CLAUDE_PROJECT_DIR:-` 这一种写法里(注释除外) | evidence/TC-22.log |

| TC-23 | A | 两个同级夹具 A、B(A 的 developer 为 claude、没有实现记录;B 的 developer 为 codex、有通过核验的实现记录与一处产品改动);每一步各用一对新夹具(同一轮已有评审文件时 review.sh 拒绝重评——第 05 轮 A-03);桩在 PATH;评审方桩返回一条 `file` 为 B 内绝对路径 `<B>/docs/design.md` 的 major | ① 在 A 的子目录里以相对路径(`../../<B 的目录名>`)指向 B,运行 plan-review.sh、review.sh、两个 `__reviewer`、evidence.sh、evidence-check.sh;② `RAWF_PROJECT_DIR=<B>/`(末尾带斜杠)运行 review.sh;③ 覆盖变量指向一个指到 B 的符号链接,运行 review.sh;④ 覆盖变量指向不存在的目录运行 plan-review.sh;在不属于任何 git 仓库的目录里、不设覆盖变量运行 plan-review.sh 与 review.sh;⑤ 不设覆盖变量在 B 里运行 review.sh | ① 六个入口都作用于 B(评审文件与证据落在 B,A 无变化;review.sh 的证据核验通过);②③ 该 major 被归为非产品路径并降级,结论 pass,评审方桩收到的 `-C`(codex)或工作目录(claude)是不带末尾斜杠的物理路径;④ 都 exit 3,stderr 分别含「无法进入项目目录」「无法定位项目根」,评审方桩未被调用、不产生文件;⑤ 评审方收到的项目根与夹具路径逐字相同,该 major 同样被降级 | evidence/TC-23.log |

异常与边界路径:TC-03、TC-04、TC-06、TC-10、TC-21,TC-16 的第二步,TC-11 的路径被
占用一步,TC-22 的不存在目录一步,以及 TC-23 的 ②③④。

## 风险与回滚

- **Claude 评审方的只读靠工具裁剪,不是操作系统沙箱。**实测工具集里没有可写工具;
  review.sh 的指纹与清单核对兜底;plan 评审只有 plan.md 快照核对(同现状)。
  `--safe-mode`、`--tools` 的行为随 Claude Code 版本变化的可能由 TC-17、TC-18 在
  升级后复测发现。
- **没有 hook 后,漏审与提前动手不再被机器拦。**靠 AGENTS.md 规则、rawf-report 的
  评审文件核对与提交前的人工闸;这是用户明确接受的取舍。
- **本会话的 hook 配置是启动时读入的。**实现中删除 hook 脚本后,本会话后续的写入
  可能出现 hook 命令找不到的非阻断报错,不影响结果。
- **符号链接**在不支持的环境(部分 Windows 克隆)失效;README 写明此时直接读
  `.agents/skills/rawf-*/SKILL.md`。skills CLI 对 `.agents/skills/` 下不在
  `skills-lock.json` 里的目录的处理未实测,升级指引提示被清理时从模板重新拷入。
- **自举**:本任务的实现评审由改动后的 review.sh 执行(developer=claude → codex)。
  若新脚本自身的缺陷导致无法送审,把 stderr 报用户,不绕过脚本另行评审。
- **本机清理不可由 `git revert` 恢复。**`base/` 与 5 个工作树删除后不在提交里;
  工作树都没有未提交内容、分支都已并入 master,被忽略的文件只有评审运行期产物
  (删除前按 12 的三项再核对一次,有出入就停下报用户),不丢任何提交。
- **项目根变量改名(13.1)**动到全部五个脚本的同一行。旧名保留为回退,历史套件
  (TC-12)仍用旧名跑通即证明兼容;新名的优先级由 TC-22 覆盖。实现评审默认 3 轮,
  第 03 轮是最后一轮:若不通过,停下交用户决定是否放宽。
- **项目根规范化(14)**改的是两个评审脚本最前面的定位逻辑,所有评审都经过它。
  不设覆盖变量时规范化前后是同一个串(TC-08、TC-12 的参数与回归断言不变即证明);
  新行为只在覆盖变量是相对路径、带末尾斜杠或经符号链接时出现,由 TC-23 覆盖。
- **回滚**:单次提交,`git revert` 即回到 1.8.1;下游未升级前不受影响。
