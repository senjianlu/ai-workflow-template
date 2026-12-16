---
name: rawf-report
description: rawf 工作流的收尾阶段:实现评审 pass 后向用户汇报改动、评审历程与遗留事项,经用户确认后提交并关闭任务;用户中止任务时的收尾也使用。
---

# rawf-report:汇报与收尾

先读 AGENTS.md 的项目约定，适用边界见 `.ai-workflow/workflow.md`「项目约定」。
跨阶段的规则在 `.ai-workflow/workflow.md`(「收尾与提交」「何时找用户」),这里只写
本阶段的步骤。

1. 核对评审:最后一轮实现记录须有对应的 `review-round-<NN>-pass.md`。没有 → 不得
   汇报完成,回到 rawf-review。(用户中止任务时的收尾不受此限,但要如实说明没有
   通过评审。)
2. 只读检查 docs 回写。发现缺口则回 rawf-implement 开新轮补齐并重新评审，通过后再收尾。
3. 按 `.ai-workflow/templates/summary.md` 写任务目录下的 `summary.md`:改动、评审
   历程、范围与遗留事项。需要回看全部评审轮次的非阻断意见时,运行
   `bash .ai-workflow/scripts/review.sh __minors <任务目录>`。
4. 向用户汇报:改动摘要、评审结论与轮次;需要用户决定的事一次问完(尚未裁决的范围
   核对条目、后续事项的去留、是否提交);遗留的 minor 统一说明,不逐条询问。
5. 用户明确同意之前不执行任何 git 提交;"没有反对"不算同意。
6. 用户同意后:`git add` 本任务的改动与任务目录,单次提交。提交信息按 AGENTS.md
   「Git 提交规范」,footer 附 `Rawf: <yyyy-mm-dd>/<task-slug>`。默认只提交。推送授权按 workflow.md「项目约定」处理。
7. 提交完成后删除 `.ai/.current-task`,任务关闭。
8. 用户不提交 → 问任务是保持打开(保留 `.current-task`)还是放弃(删除
   `.current-task`,工作区改动的去留由用户处置)。
