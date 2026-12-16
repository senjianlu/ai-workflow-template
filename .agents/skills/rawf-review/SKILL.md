---
name: rawf-review
description: rawf 工作流的实现评审阶段:经 review.sh 让评审方 CLI 评审当前改动,并按结果分流(通过、修复轮、交用户)。每轮 implementation-round 记录写完后使用。
---

# rawf-review:实现评审与分流

发起评审的规则(评审方、选评审账号、怎么等、评审期间不改项目文件、结果与异常)在
`.ai-workflow/workflow.md`「发起评审」,评审意见的处置在同文件「评审意见」;这里
只写本阶段的步骤。

1. 核对 plan.md 的 `developer` 是你所在的 CLI(评审方由脚本据此决定,不得自审)。
2. 按 workflow.md「发起评审」启动 `bash .ai-workflow/scripts/review.sh`。评审只能经
   此脚本,不得以自查代替。
3. 退出码 3(执行异常)按 workflow.md「结果与异常」照 stderr 处置;同一次评审合计
   只重跑一次。
4. 读新发布的 `review-round-<NN>-<pass|fail>.md`,按顺序分流:
   - 「问题清单」里有 plan-blocker → 先向用户完整转述,由用户决定退回方案还是人工
     处理(即使结论是 pass)。
   - fail,且未达实现评审轮次上限 → 回到 rawf-implement 开修复轮。
   - fail,且已达上限 → 停下,向用户汇报未决的问题清单。
   - pass → 进入 rawf-report。
5. 「范围核对」非空 → 原样转述给用户裁决。认为「问题清单」里某条阻断问题是误报 →
   不解释掉,原样交用户裁决。minor、测试缺口、建议与带〔降级〕标记的条目由你自决,
   不逐条记账、不为它们单开一轮。
