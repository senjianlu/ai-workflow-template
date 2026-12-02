---
task: stack-standards-to-skills
round: 01
date: 2026-12-02
---

# 实现记录:第 01 轮

评审模型声明:用户 2026-12-02 点名两级评审都用 6-astra、推理强度 high,plan.md frontmatter
已写 `impl_review_model: gpt-6-astra` / `impl_review_effort: high`(plan 评审同此)。

## 本轮改动

| 文件 | 改动摘要 |
|---|---|
| `AGENTS.md` | 「技术栈」整节(1.6.0 的第 8 ~ 229 行)换成项目自有的占位小节(`TEMPLATE:` 注释 + 一行待填示例);「目录约定」删去"应用内"表与 `app/` 命名、多 Python 应用根 pyproject 两条原则,原处留一句"应用内部结构由所遵循的栈规范给出";「Skill 基线」"项目内建"一条补一句栈规范 skill 的来源。318 行 → 95 行 |
| `.ai-workflow/review-standards.md` | 「技术栈评审关注点」的四条栈条目换成两个读取位置的说明表;小节标题保留,标题之前的内容未动 |
| `.ai-workflow/prompts/review.md` | "并对照 review-standards.md「技术栈评审关注点」"改为指向两个读取位置(存在才读) |
| `.ai-workflow/prompts/plan-review.md` | convention 表行与全量评审第 4 维度的"既有约定"列举,各加上已安装的栈规范 skill(`.agents/skills/*/SKILL.md`) |
| `.claude/skills/rawf-stack-scrapy/SKILL.md` | 删除(正文并入 `skills/stack-scrapy/SKILL.md`) |
| `skills/README.md` | 新增:目录用途、为什么不会被默认加载、下游安装 / 更新 / 还原命令、版本规则、一个 skill 的构成、本仓修改流程 |
| `skills/stack-worker/` | 新增三个文件。`SKILL.md` = 1.6.0 AGENTS.md「Cloudflare Worker」一节 + "应用内"表的 Worker 应用列;`review-focus.md` = TypeScript 与 Cloudflare Workers 两条关注点;`CHANGELOG.md` 首条 1.0.0 |
| `skills/stack-next/` | 新增三个文件。`SKILL.md` = 导语前端半句 +「前端」(共享底座、栈 A、栈 B)+ "应用内"表的前端应用列 + `app/` 命名原则 +「部署」;`review-focus.md` = TypeScript 一条 |
| `skills/stack-fastapi/` | 新增三个文件。`SKILL.md` = 导语后端半句 +「后端」+ "应用内"表的后端应用列 + 两条 Python 相关原则 +「部署」;`review-focus.md` = Python/FastAPI 一条 |
| `skills/stack-scrapy/` | 新增三个文件。`SKILL.md` =「爬虫」一节 + 原 `rawf-stack-scrapy` 的初始化 / 编码 / 测试三节 + 从后端表复制来的 pytest、ruff 两行 + 根 pyproject 原则;`review-focus.md` = Scrapy 一条 |
| `README.md` | 「开新项目」第 3 步加"删除顶层 `skills/`",第 5 ~ 8 步按新做法改写;「存量项目迁移」第 2 步去掉"三处联动删除";「机制速览」加技术栈评审关注点一条;新增「栈规范 skills」一节;「版本与升级」MINOR 一行不再含"新标准栈",升级 diff 命令去掉 `.agents/skills skills-lock.json` |
| `CHANGELOG.md` | 头部归类行:`.agents/skills/`、`skills-lock.json` 由"需人工合并"移到"项目自有",另加"顶层 skills/ 不属受管路径"一行;新增 `[1.7.0]` 条目(开头有「升级提示」,含升级指引) |
| `.ai-workflow/TEMPLATE-VERSION` | `version: 1.7.0` |
| `docs/README.md` | 「组织」表加 `review-focus.md`(可选)一行 |
| `docs/decisions/t0017-stack-standards-as-skills.md` | 新增决策记录 |
| `docs/decisions/t0007-scrapy-standard-stack.md`、`t0013-workers-standard-stack.md` | 顶部各加一段"补充":标准正文的新位置;t0013 第 3 条被 t0017 取代 |

说明:

- **迁移做法**:四份 `SKILL.md` 与 `review-focus.md` 的正文由一次性装配脚本从
  `git show v1.6.0:<文件>` 按行号抽取拼成(脚本不入库),再手工做指代修正。改写共 14 个原文
  单元,逐条登记在 `assets/tests/migration-allowlist.txt`,明细见 `evidence/TC-01.log`。其余
  386 个单元原样保留。
- **"同后端"的处理**:「爬虫」表里 5 个单元格与两行文字原来写"同后端"。被指代的内容(pytest、
  ruff 两行与根 pyproject 原则)已复制进 stack-scrapy;这些注记本身改成"与 stack-fastapi
  一致"——每一行的技术与版本都写在该行里,注记只是说明出处,不构成对另一份规范的依赖。
- **测试实现**:TC-01 的判定逻辑写在 `assets/tests/tc01_migration.py`,由 `run.sh tc01`
  调用;其余用例在 `run.sh` 里。TC-01 除 plan 要求的两项外,还会把"白名单里登记了、但原文
  其实原样保留"的条目判为失败,并先核对 12 处基线行号锚点。

## plan 评审 minor 与建议交接

| 来源 | 内容 | 处置 |
|---|---|---|
| plan/01/R-01 | minor:升级路径未保留"不安装栈 skill"项目的通用评审关注点 | 已在 plan 修订中解决;CHANGELOG 1.7.0 升级指引第一条照此写:关注点全部挪到 `docs/review-focus.md`,栈通用条目只有在对应 skill 装好且覆盖后才删,不装 skill 的项目一条都不删 |
| plan/01/A-01 | 建议:TC-01 把全部 skill 合并为语料,不能证明归属正确或单独安装后内容完整;建议按迁移映射分别检查,尤其是 Scrapy 的后端工具配置 | 已在 plan 修订中解决;`tc01_migration.py` 按"来源 → 去向"表逐文件判断(如「部署」须同时在 stack-next 与 stack-fastapi 里),并另查后端表 pytest、ruff 两行的 6 个单元格都在 stack-scrapy 里 |
| plan/01/A-02 | 建议:Worker 正文对 docs/decisions/t0013 的引用,在单独安装的 skill 里会成为悬空引用 | 已在 plan 修订中解决;`stack-worker/SKILL.md` 写成"取舍见模板仓 ai-workflow-template 的 docs/decisions/t0013",已登记白名单 |

## 修复对照

本轮为第 1 轮,不适用。

| 评审问题编号 | 严重度 | 修复方式 |
|---|---|---|

## 评审建议处置

本轮为第 1 轮,不适用。

| 编号 | 处置 | 理由 |
|---|---|---|

## 测试结果

留证命令(仓库根):
`bash .ai-workflow/scripts/evidence.sh TC-NN -- bash .ai/2026-12-02/stack-standards-to-skills/assets/tests/run.sh tcNN`。
各用例的断言数:TC-01 5 条、TC-02 29 条、TC-03 27 条、TC-04 19 条、TC-05 8 条、TC-06 7 条、
TC-07 93 条(上一任务的 5 条用例合计)、TC-08 19 条,全部成立。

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

## 与方案的偏差

无。

| 编号 | 类型 | 内容 | 原因 | 处置 |
|---|---|---|---|---|

## 停车场

- **Worker 的 RPC / HTTP API 规范**:plan 非目标第 1 条,用户已同意作为紧接着的下一个任务。
  要先就几处分歧拍板(入口导出方式、入参形态、返回与错误语义),落点是
  `skills/stack-worker/`。plan 非目标第 6 条("平台通用问题查 Cloudflare 官方 skills"的指引)
  随它一起做。
- **推送后的一次性验证**(plan 实现方案第 7 节):内容推到 GitHub 后,在临时目录用
  `senjianlu/ai-workflow-template` 作来源补跑一次 `npx skills add` 与 `npx skills update`。
  本轮只验证了本地路径来源的安装;实测发现 `update` 对本地路径来源不生效(输出
  "No project skills to update"),本地来源靠重跑 `add` 更新。
- **上一任务测试里的版本号断言**:`.ai/2026-11-24/snapshot-excludes-prompt-limit/assets/tests/run.sh`
  的 tc05 钉死了 `version: 1.5.1`,自 1.6.0 起就不再通过。它是历史任务的产物,不回改;本任务
  的回归用例(TC-07)没有纳入它。
- **本仓自己的 `docs/review-focus.md`**:本仓没有建。若想给模板仓自身的评审加关注点(例如
  Bash 脚本的常见问题),可另开任务。
- **下游仓的收敛**:五个下游仓升级到 1.7.0、Worker 仓改用 `stack-worker`、cscheap-link 对齐
  标准形态,各自在自己的仓里做(plan 非目标第 2 条)。
