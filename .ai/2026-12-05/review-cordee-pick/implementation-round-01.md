---
task: review-cordee-pick
round: 01
date: 2026-12-05
---

# 实现记录:第 01 轮

本轮按第二版方案实现(用户 2026-12-05 18:11 确认)。第一版方案(17:50 确认)曾实现到
两个脚本改完、桩测试通过,用户随后要求把选号移到主会话;那一版对两个脚本的改动已用
`git checkout` 撤回,不在本轮的 diff 里,第一版留下的 cordee 桩已删除、`run.sh` 已重写。

评审模型:用户点名"模型用 6-astra high""实现评审也用这个模型",plan.md frontmatter 写有
`plan_review_model` / `impl_review_model: gpt-6-astra` 与两个 `*_effort: high`。

## 本轮改动

| 文件 | 改动摘要 |
|---|---|
| `.ai-workflow/scripts/review.sh` | 环境里 `CODEX_HOME` 非空时,启动 codex 前向 stderr 回显一行(1 行代码 + 1 行注释);文件头注释补 4 行说明账号目录的传入方式。启动 codex 的命令行与环境未改 |
| `.ai-workflow/scripts/plan-review.sh` | 同上 |
| `.claude/skills/cordee-codex/SKILL.md` | 新增:本机 apt 安装的 cordee 0.1.0 的 `/usr/share/cordee/skills/cordee-codex/SKILL.md` 的逐字节副本 |
| `.claude/skills/rawf-review/SKILL.md` | 第 1 步新增"发起前选 Codex 账号"一段;退出码 3 的处置里新增"codex exec 执行失败且本轮经 cordee 选了号"一条 |
| `.claude/skills/rawf-plan/SKILL.md` | 第 6 步新增同样的一段;退出码 3 的处置由一句话改写成三条(看门狗、codex exec 执行失败、其它),前后两条的含义未变 |
| `README.md` | 「依赖」加可选的 cordee;「机制速览」在评审模型一条之后加评审账号一条;升级 diff 命令加 `.claude/skills/cordee-codex` |
| `docs/decisions/t0018-review-cordee-account-pick.md` | 新增决策记录 |
| `CHANGELOG.md` | 头部"可整体替换"一行加 `.claude/skills/cordee-codex`;新增 `[1.8.0]` 条目与升级指引 |
| `.ai-workflow/TEMPLATE-VERSION` | 1.7.1 → 1.8.0 |
| `.ai/2026-12-05/review-cordee-pick/assets/tests/run.sh` | 测试脚本(tc01 至 tc09) |
| `.ai/2026-12-05/review-cordee-pick/assets/tests/stub-codex-bin/codex` | codex 桩的薄包装:记下看到的三个环境变量,再转交 1.6.0 任务的桩 |

工作区里另有一处先于本任务存在的未提交改动
(`.ai/2026-11-19/review-fingerprint-evidence-bloat/evidence/timing-workspace-hash.txt`),
本任务没有动它,提交时不带它(plan「改动范围」已写明)。

## plan 评审 minor 与建议交接

| 来源 | 内容 | 处置 |
|---|---|---|
| plan/01/A-01 | 扩展 TC-04:覆盖选号期间收到 TERM、选号启动子进程后的超时清理 | 不处理:它针对的是第一版里脚本内的选号阶段;第二版脚本不选号,这个阶段已不存在 |
| plan/01/A-02 | TC-08 可能只验证回退;有可用账号时补一次真实选号成功的验证,否则在汇报中写明 | 已在 plan 修订中解决:对应的用例现在是 TC-07,方案写明了汇报义务;本轮留证时真实 `pick` 以 0 退出,走的是"选中账号"一支(evidence/TC-07.log) |
| plan/02/A-01 | 回显只能证明传入了非空 CODEX_HOME,不能证明选过号;统一表述为"回显本轮使用的账号目录" | 已在 plan 修订中解决:方案、脚本回显的文字、两个 rawf skill 与 t0018 都按"本轮使用的账号目录"表述,并写明回显不说明选号是否执行过 |
| plan/02/A-02 | 补"主会话识别限流后仅重选一次"这条分流的验证 | 已在 plan 修订中解决(部分):TC-09 断言两个 rawf skill 都写明三种去向。行为级验证不处理:这条分流由主会话读 skill 文字执行,没有可自动化的被测对象,真实限流也无法按需触发 |

## 修复对照

无(第 1 轮)。

## 评审建议处置

无(第 1 轮)。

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

## 与方案的偏差

无。

| 编号 | 类型 | 内容 | 原因 | 处置 |
|---|---|---|---|---|

## 停车场

- 属于 cordee 仓库(本任务对它只读):`cordee-codex` skill 的写法都以直接运行 `codex …` 为例,
  没有说"要运行的是一个会启动 codex 的包装脚本时,环境加在脚本那条命令上"。模板这边由
  两个 rawf skill 补了这句;cordee 的 skill 若自己写明,模板的引用可以更短。
- 每轮评审的输出里都有 codex 的两条启动告警("Untrusted project-local configuration is
  disabled""This thread is configured to ask a human for approval"),默认登录与 cordee
  账号目录下都出现,不影响评审结果;是否处理留给后续。
