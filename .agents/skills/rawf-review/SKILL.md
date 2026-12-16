---
name: rawf-review
description: rawf 工作流的实现评审阶段:经 review.sh 让评审方 CLI 评审当前改动,并按结果分流(通过、修复轮、交用户)。每轮 implementation-round 记录写完后使用。
---

# rawf-review：实现评审与分流

先读 AGENTS.md 的项目约定和 `.ai-workflow/workflow.md`。适用边界见「项目约定」，跨阶段规则以 workflow.md 为准。

1. 确认 plan.md 的 `developer` 为当前 CLI。脚本据此选评审方，不得自审。
2. 按「发起评审」选账号并运行 `bash .ai-workflow/scripts/review.sh`。只能经此脚本评审，不得以自查代替。等待期间不改项目文件。
3. 退出码 3 表示执行异常，按「结果与异常」和 stderr 处置。同一次评审合计只重跑一次。
4. 读本轮新发布的评审文件。即使 pass，也先原样转述 plan-blocker、范围核对和疑似阻断误报，等用户裁决。涉及方案先回方案阶段。
5. 按「评审意见」分流。fail 回 rawf-implement 修复，可同轮执行已裁决的范围回退。pass 后若用户裁决要求改动则开新轮，否则进入 rawf-report。需新轮但已达上限时停下交用户。
