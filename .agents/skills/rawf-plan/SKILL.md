---
name: rawf-plan
description: rawf 工作流的方案阶段:为新开发任务起草 plan.md(含测试用例),经 plan 评审后请用户确认。用户提出新功能、新任务、修 bug,或明确说"出方案/开始新任务"时使用;只改文字、拼写的琐碎改动不适用。
---

# rawf-plan：方案阶段

先读 AGENTS.md 的项目约定和 `.ai-workflow/workflow.md`。适用边界见「项目约定」，跨阶段规则以 workflow.md 为准。

1. 与用户对齐需求，有歧义先问。
2. 以今天的日期和简短英文 kebab-case 名称创建 `.ai/<yyyy-mm-dd>/<task-slug>/`。同日同名目录已存在时，先问续做还是换名。将相对路径写入 `.ai/.current-task`。
3. 调研代码库，将 `.ai-workflow/templates/plan.md` 复制到任务目录。保留 `status: draft` 和 `evidence_format: v1`。`developer` 填当前 CLI 的小写名称，如 `claude`、`codex`。可选字段仅按用户明确要求填写。
4. 填写方案。
   - 「需求原文」引用原话并用一句话说明交付物。「非目标」必填，无则写「无」。额外但实现必需的改动须说明理由，顺手项移入非目标。
   - 核实现状。写清契约、数据模型、接口、验收标准和风险，足以判断对错并验收即可，不预写实现代码。
   - 用例逐条列唯一编号 TC-NN、档位、前置条件、步骤、预期结果和证据形态。至少一条覆盖异常或边界。可用非交互命令判定的走 A 档，以退出码 0 为通过。定义见 `.ai-workflow/review-standards.md`「测试证据档位」。
5. 按 workflow.md「发起评审」运行 `bash .ai-workflow/scripts/plan-review.sh`。fail 时只就地修订指出的问题，尽量一次改完再评。达上限仍未通过，停下交用户裁决。
6. 呈现摘要并明确请求确认。列出目标、范围（含额外条目及理由）、用例、主要风险、评审结论与轮次、按用户点名填写的字段。**原样转述「范围核对」条目。**
7. 用户明确同意后将 `status` 改为 `approved`，填写 `approved_at`。用户要求修改时，修订后按 workflow.md「方案」判断是否复评，再回到第 6 步。
8. 用户确认前不改实现范围内的任何文件。
