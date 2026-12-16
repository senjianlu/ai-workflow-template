---
name: rawf-report
description: rawf 工作流的收尾阶段:实现评审 pass 后向用户汇报改动、评审历程与遗留事项,经用户确认后提交并关闭任务;用户中止任务时的收尾也使用。
---

# rawf-report：汇报与收尾

先读 AGENTS.md 的项目约定和 `.ai-workflow/workflow.md`。适用边界见「项目约定」，跨阶段规则以 workflow.md 为准。

1. 末轮实现记录须有对应的 `review-round-<NN>-pass.md`。缺失时回到 rawf-review，不得汇报完成。用户中止任务时可收尾，须如实说明未通过评审。
2. 只读核对 docs 回写。发现缺口则回 rawf-implement 开新轮补齐，通过评审后再收尾。
3. 按 `.ai-workflow/templates/summary.md` 写任务目录的 `summary.md`，涵盖改动、评审历程、范围和遗留事项。可用 `bash .ai-workflow/scripts/review.sh __minors <任务目录>` 查看历轮非阻断意见。
4. 汇报改动、评审结论和轮次，统一说明遗留 minor。未裁决的范围条目、后续事项去留和是否提交一次问完。
5. 用户明确同意前不提交，沉默不算同意。
6. 获准后用 `git add` 暂存本任务改动和任务目录，一次提交。遵循 AGENTS.md「Git 提交规范」，附 `Rawf: <yyyy-mm-dd>/<task-slug>` 页脚。默认只提交，推送授权按「项目约定」处理。
7. 提交后删除 `.ai/.current-task`，关闭任务。
8. 用户不提交时，询问保持打开（保留 `.current-task`）还是放弃（删除 `.current-task`，工作区改动由用户处置）。
