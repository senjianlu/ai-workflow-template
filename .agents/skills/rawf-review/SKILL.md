---
name: rawf-review
description: rawf 工作流的实现评审阶段:经 review.sh 让评审方 CLI 评审当前改动,并按结果分流(通过、修复轮、交用户)。每轮 implementation-round 记录写完后使用。
---

# rawf-review:实现评审与分流

先读 AGENTS.md 的项目约定，适用边界见 `.ai-workflow/workflow.md`「项目约定」。
发起评审的规则(评审方、选评审账号、怎么等、评审期间不改项目文件、结果与异常)在
`.ai-workflow/workflow.md`「发起评审」,评审意见的处置在同文件「评审意见」;这里
只写本阶段的步骤。

1. 核对 plan.md 的 `developer` 是你所在的 CLI(评审方由脚本据此决定,不得自审)。
2. 按 workflow.md「发起评审」启动 `bash .ai-workflow/scripts/review.sh`。评审只能经
   此脚本,不得以自查代替。
3. 退出码 3(执行异常)按 workflow.md「结果与异常」照 stderr 处置;同一次评审合计
   只重跑一次。
4. 读本轮新发布的评审文件。先处理 plan-blocker、范围核对与阻断误报，原样转述
   需裁决项并等用户决定，即使结论是 pass。涉及方案的先回方案阶段。
5. 按 workflow.md「评审意见」分流。fail 回 rawf-implement 修复，已裁决的范围回退可同轮执行。
   pass 且用户裁决要求改动则开新轮，否则进入 rawf-report。应开新轮但已达上限就停下交用户。
