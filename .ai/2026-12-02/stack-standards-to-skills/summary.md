---
task: stack-standards-to-skills
date: 2026-12-02
rounds: 1
verdict: pass
---

# 任务小结:栈规范迁出模板正文,改为顶层 skills/ 下独立版本的 Agent Skills

## 改动

| 文件 | 摘要 |
|---|---|
| `AGENTS.md` | 「技术栈」整节换成项目自有的占位小节;「目录约定」删去"应用内"表与两条栈专属原则;「Skill 基线」注明栈规范 skill 的来源。318 行 → 95 行 |
| `skills/README.md` | 新增:目录用途、不会被默认加载的原因、下游安装 / 更新 / 还原命令、版本规则、skill 构成、本仓修改流程 |
| `skills/stack-worker/`、`stack-next/`、`stack-fastapi/`、`stack-scrapy/` | 新增四个栈规范,各含 `SKILL.md`、`review-focus.md`、`CHANGELOG.md`,版本 1.0.0;正文自 1.6.0 原样迁入(400 个内容单元中 386 个原样保留,14 个因指代修正改写并登记白名单) |
| `.claude/skills/rawf-stack-scrapy/SKILL.md` | 删除,正文并入 `skills/stack-scrapy/` |
| `.ai-workflow/review-standards.md` | 「技术栈评审关注点」改为说明两个读取位置:`.agents/skills/*/review-focus.md` 与 `docs/review-focus.md` |
| `.ai-workflow/prompts/review.md`、`prompts/plan-review.md` | 实现评审指向新的读取位置;plan 评审的"既有约定"加上已安装的栈规范 skill |
| `README.md` | 「开新项目」「存量项目迁移」按新做法改写;新增「栈规范 skills」一节;「机制速览」加一条;「版本与升级」的 MINOR 条件与 diff 命令调整 |
| `CHANGELOG.md`、`.ai-workflow/TEMPLATE-VERSION` | 1.7.0 条目(含升级提示与升级指引);头部归类行调整;版本号 |
| `docs/decisions/t0017-stack-standards-as-skills.md` | 新增决策;t0007、t0013 顶部加注 |
| `docs/README.md` | 「组织」表加 `review-focus.md`(可选)一行 |
| `.ai/2026-12-02/stack-standards-to-skills/assets/tests/` | 8 条用例的断言脚本(`run.sh`、`tc01_migration.py`)与迁移白名单 |

两个评审脚本、evidence 脚本、hooks、四个 rawf 流程 skill、`CLAUDE.md` 未改。

## 评审历程

plan 评审与实现评审都用用户点名的 `gpt-6-astra`、推理强度 `high`(plan.md frontmatter 的
`plan_review_*` 与 `impl_review_*` 四个字段)。

| 轮次 | 结论 | 关键问题 |
|---|---|---|
| plan 01 | pass | 1 条 minor(不装栈 skill 的项目升级时会丢通用关注点)、2 条建议(迁移检查应按去向逐文件判断;Worker 正文对 t0013 的引用要写明出处),三条都已采纳进 plan |
| impl 01 | pass | 问题清单为空;2 条测试缺口、1 条建议 |

## 范围核对

交付与「需求原文」一致:栈规范从工作流模板里抽出、放本仓顶层 `skills/`、版本与模板分开,
下游可按名安装。

- **用户在过程中的裁定**(2026-12-02 确认方案时"三点都同意"):
  1. Worker 的 RPC / API 新规范不在本轮,只搬现有文字;
  2. `skills/` 下 Markdown 的修改适用 CLAUDE.md 既有的"纯文档"例外(先声明、可不走
     rawf),脚本仍走 rawf——口径写在 `skills/README.md` 与 t0017;
  3. 模板版本号 1.7.0(MINOR)。
- **追加类偏差**:无。**其余偏差**:无。
- **plan 评审「范围核对」节的条目**(5 条,已随方案确认呈给用户):正文抽离、四个 skill、
  安装布局与独立版本直接对应需求;评审关注点读取位置与 plan 评审的 skill 约定入口是必要
  配套;发版、受管路径调整、升级说明与决策回写属于迁移配套;`skills/` 修改流程是额外的
  维护流程选择——用户已认可;Worker 新规范延期——用户已认可。
- **实现评审「范围核对」节**:无。
- **停车场条目**(见实现记录)及用户裁定(2026-12-02:"停车场 1、2、5 记入后续,3、4
  放弃"):
  1. Worker 的 RPC / HTTP API 规范——**记入后续**(下一个任务);
  2. 推送后的一次性验证:以 `senjianlu/ai-workflow-template` 为来源补跑 `npx skills add`
     与 `npx skills update`——**记入后续**;
  3. 上一任务测试里钉死 `1.5.1` 的版本号断言(历史产物,不回改)——**放弃**;
  4. 本仓自己的 `docs/review-focus.md`(未建)——**放弃**;
  5. 五个下游仓的升级与收敛(各自在自己的仓里做)——**记入后续**。
- **提交与发布**:用户 2026-12-02 同意提交、推送 master 并打 `v1.7.0` tag。

## 遗留 minor 及处置

取自 `review.sh __minors`:实现评审没有 minor。

plan 评审的 1 条 minor(plan/01/R-01)已在 plan 修订中解决,并落进 CHANGELOG 1.7.0 升级
指引的第一条。

## 评审建议及处置

取自 `review.sh __minors`(实现评审 2 条测试缺口、1 条建议):

| 编号 | 内容 | 处置 | 理由 |
|---|---|---|---|
| impl/01/T-01 | 没有覆盖"真实评审者读取已安装栈规范和项目关注点"的完整流程,静态检查与桩回归验证不了这些内容实际参与评审 | 建议记入后续 | 接缝是指令层的文字约定,这一点在 plan 风险里已列明。本仓没有关注点文件,无从在本任务里验证;第一个下游仓装上 `stack-worker` 后的首次真实评审就是验证机会,届时若评审者没读,再按 t0017 的被否备选升级为脚本注入 |
| impl/01/T-02 | 没有以本仓 GitHub 来源验证安装、更新与锁文件还原 | 建议记入后续 | 内容推送之前验证不了;即停车场第 2 条,推送后补跑。机制已用同目录布局的公开仓实测过 |
| impl/01/A-01 | 按「开新项目」删除顶层 `skills/` 后,README 里指向 `skills/README.md` 的相对链接会失效,建议改为模板仓链接 | 建议记入后续 | 说得对,但影响面小:链接在模板仓内有效,只有照搬模板 README 不改的新项目才会碰到。评审已通过,不为一个链接再开修复轮;随下一个任务(Worker 规范)把它改成模板仓的绝对链接 |
