---
name: rawf-implement
description: rawf 工作流的实现阶段:按已确认的 plan.md 实现并自测,产出 implementation-round-<NN>.md;实现评审 fail 之后的修复轮同样使用。仅在当前任务 plan 的 status 为 approved 后使用。
---

# rawf-implement：实现阶段

先读 AGENTS.md 的项目约定和 `.ai-workflow/workflow.md`。适用边界见「项目约定」，跨阶段规则以 workflow.md 为准。

1. 读 `.ai/.current-task` 定位任务并读取 plan.md。`status` 非 `approved` 时停下，回到方案确认。`developer` 与当前 CLI 不符时按「跨 CLI 交接」处理。
2. 任务目录中已有的 `implementation-round-*.md` 数量加 1 即本轮 NN，用两位数。超过 `impl_fix_max_rounds`（默认 3）时停下，告知用户。
3. 首轮按方案实施，后续轮按「评审意见」限定改动。注明触发来源，修复与裁决回退同轮时两者都写。架构或关键决策有变，送审前回写 docs。收尾发现文档缺口须单独开轮，只补缺口及直接关联文件。
4. 按「实现与偏差」处理。增减范围、改变对外行为或推翻已确认约定须先问用户。其余偏差各记一行。范围外的顺手项不做，记入「后续事项」。
5. 逐条执行方案全部用例，按「留证」记录真实结果。无法验证时记 `blocked` 并问用户，不降档。实际失败先修复再测。
6. 按 `.ai-workflow/templates/implementation-round.md` 写 `implementation-round-<NN>.md`。「测试结果」每条用例一行，照抄编号和档位。A 档写 `evidence.sh` 生成的文件名，B、C 档证据不得留空。
7. 全部 pass 后直接进入 rawf-review，无须用户确认。`review.sh` 启动前核验证据，未通过则列补交清单，不耗轮次。可用 `bash .ai-workflow/scripts/evidence-check.sh` 提前核验。
