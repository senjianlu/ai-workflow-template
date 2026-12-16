---
task: cli-neutral-trim
round: 02
date: 2026-12-16
---

# 实现记录:第 02 轮

## 本轮改动

| 文件 | 改动摘要 |
|---|---|
| `.ai-workflow/scripts/reviewer-lib.sh` | `resolve_reviewer` 先校验 `developer`(字段出现就必须合法),再看本阶段点名的评审方,最后按 `developer` 取默认;文件头的规则说明同步 |
| `.ai-workflow/workflow.md` | 「评审期间」删去 `.claude/` 例外,写明 `.claude/` 下的项目文件同样不改、核对范围只不含 CLI 自动维护的 `.claude/settings.local.json`;「评审方」第 3 条注明点名了评审方时 `developer` 仍须合法 |
| `.agents/skills/rawf-implement/SKILL.md` | 第 3 步补一句:评审 pass 之后因用户裁决而开的实现轮,只做用户要求的修改(采纳 impl/01/A-01) |
| `README.md` | 「已知限制」Claude 评审方一条:区分实现评审(核对工作区)与 plan 评审(只核对 plan.md 快照)(采纳 impl/01/A-02) |
| `.ai/2026-12-16/cli-neutral-trim/assets/tests/run.sh`、`stub-claude-bin/claude` | tc02 加"没有 developer 字段但点名了评审方"的兼容情形;tc03 加"点名了合法评审方、developer 留空或非法"的拒绝情形(plan 评审三种取值、实现评审一种,含 `__reviewer`);tc06 加两种"事件流里有两个 result、最后一个不可用"的情形(桩新增两个模式);tc11 加"HEAD diff 写不出之后恢复、重跑仍是第 01 轮" |

## 修复对照

| 评审问题编号 | 严重度 | 修复方式 |
|---|---|---|
| impl/01/R-01 | major | `resolve_reviewer` 原先在读到合法的阶段评审方后立即返回,`developer` 的校验执行不到。改为先读两个字段、先校验 `developer`:出现但留空或形态非法 → 报错返回 3(发生在取锁与生成任何产物之前,不消耗轮次),与是否点名评审方无关;字段未出现(升级前的任务)保持兼容——点名了就用点名的,没点名按 codex 并提示。`plan-review.sh`、`review.sh` 与两个 `__reviewer` 入口都走这个函数。TC-03 新增 23 条断言覆盖 |
| impl/01/R-02 | major | workflow.md 第 89 ~ 90 行的"(`.claude/` 除外)"是照搬旧 CLAUDE.md 的说法,与 review.sh 的清单核对不符(`.claude/` 下除 `settings.local.json`、`worktrees` 之外的文件都在清单里,评审期间改动会让本轮作废)。删去该例外,改为与 plan 第 10 节 ⑩ 一致的"不改项目内任何文件",并说明唯一不在核对范围内的是 CLI 自动维护的 `settings.local.json` |

非阻断意见:三条测试缺口(T-01 ~ T-03)都补了用例(见上表 run.sh 一行),两条建议
(A-01、A-02)都是一句话的措辞修正,一并采纳。

## 测试结果

| 编号 | 档位 | 结果 | 证据 |
|---|---|---|---|
| TC-01 | A | pass | TC-01-r02.log |
| TC-02 | A | pass | TC-02-r02.log |
| TC-03 | A | pass | TC-03-r02.log |
| TC-04 | A | pass | TC-04-r02.log |
| TC-05 | A | pass | TC-05-r02.log |
| TC-06 | A | pass | TC-06-r02.log |
| TC-07 | A | pass | TC-07-r02.log |
| TC-08 | A | pass | TC-08-r02.log |
| TC-09 | A | pass | TC-09-r02.log |
| TC-10 | A | pass | TC-10-r02.log |
| TC-11 | A | pass | TC-11-r02.log |
| TC-12 | A | pass | TC-12-r02.log |
| TC-13 | A | pass | TC-13-r02.log |
| TC-14 | A | pass | TC-14-r02.log |
| TC-15 | A | pass | TC-15-r02.log |
| TC-16 | A | pass | TC-16-r02.log |
| TC-17 | A | pass | TC-17-r02.log |
| TC-18 | A | pass | TC-18-r02.log |
| TC-19 | A | pass | TC-19-r02.log |
| TC-20 | A | pass | TC-20-r02.log |
| TC-21 | A | pass | TC-21-r02.log |

本轮改了公共库的评审方解析,所有经评审脚本的用例都受影响,因此 21 条全部以
`-l r02` 重新留证(在本轮全部改动完成之后运行),表里引用的都是本轮的证据。

## 与方案的偏差

无新增(第 01 轮的 D-01 ~ D-05 不变)。

## 后续事项

无新增(第 01 轮的三条不变)。
