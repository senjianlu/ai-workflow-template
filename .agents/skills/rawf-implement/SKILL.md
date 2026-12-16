---
name: rawf-implement
description: rawf 工作流的实现阶段:按已确认的 plan.md 实现并自测,产出 implementation-round-<NN>.md;实现评审 fail 之后的修复轮同样使用。仅在当前任务 plan 的 status 为 approved 后使用。
---

# rawf-implement:实现阶段

先读 AGENTS.md 的项目约定，适用边界见 `.ai-workflow/workflow.md`「项目约定」。
跨阶段的规则在 `.ai-workflow/workflow.md`(偏差、留证、何时找用户),这里只写本阶段
的步骤。

1. 读 `.ai/.current-task` 定位任务目录,读 plan.md。`status` 不是 `approved` → 停,
   回到方案确认。`developer` 不是你所在的 CLI → 按 workflow.md「跨 CLI 交接」处理。
2. 轮次 NN = 任务目录里已有的 `implementation-round-*.md` 数量 + 1(两位数)。上限取
   plan.md frontmatter 的 `impl_fix_max_rounds`,没有该字段按 3;NN 超过上限 → 停下,
   向用户说明已达上限。
3. 首轮按方案实施。后续轮按 workflow.md「评审意见」限定改动，记录触发来源。
   修复与用户裁决回退同轮时，两种来源都要写。架构或关键决策有变化，在实现轮
   送审前写回 docs。收尾发现的文档缺口单独开轮，只补该缺口及直接关联文件。
4. 与 plan 的偏差按 workflow.md「实现与偏差」处理:要增减范围、改变对外行为或推翻
   已确认约定的先问用户;其余记一行;范围外的顺手项不做,记入「后续事项」。
5. 自测:逐条执行 plan 的全部用例,按 workflow.md「留证」记录真实结果。无法按 plan
   验证的记 `blocked` 并问用户,不自行降档;实际失败先修复再测。
6. 按 `.ai-workflow/templates/implementation-round.md` 写 `implementation-round-<NN>.md`:
   「测试结果」表每条 plan 用例一行,编号与档位照抄 plan;A 档证据栏写 `evidence.sh`
   产出的文件名,B、C 档证据栏不得为空。
7. 全部用例为 pass 后直接进入 rawf-review,不需要用户确认(评审不改代码)。
   `review.sh` 启动前会机器核验证据,不通过就给出补交清单、不消耗轮次;想提前自查
   可运行 `bash .ai-workflow/scripts/evidence-check.sh`。
