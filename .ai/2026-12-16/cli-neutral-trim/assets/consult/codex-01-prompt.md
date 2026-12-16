你是受邀的独立顾问,只读分析本仓库(一个 AI 开发工作流模板,rawf 工作流),不修改任何文件。

## 背景

维护者认为:随着模型能力提升(现在是 2026 年 12 月),工作流里一部分 hook 与规则已经是在补偿旧模型的弱点,不再符合当前的最佳实践,应当裁剪。同时本次还要做三件事:
1. 工作流不再绑定"Claude Code 开发、Codex 评审":任何 CLI 都可以当开发方,且都要遵循工作流(规则要能被任何 CLI 读到)。
2. 默认评审方按开发方互换:Claude 开发→Codex 审,Codex 开发→Claude 审,其它 CLI 开发→Codex 审。评审脚本只需支持 Codex 与 Claude 两种评审方。
3. hook 硬闸不再向其它 CLI 扩展(维护者已决定:不给 Codex 配 hook,只靠规则)。

## 请你做的事

通读以下文件后,独立判断哪些机制是这个工作流的**核心**(去掉就失去价值),哪些是可以裁掉或大幅简化的**脚手架**:

- AGENTS.md、CLAUDE.md、README.md
- .claude/hooks/*.sh、.claude/settings.json、.claude/skills/rawf-*/SKILL.md
- .ai-workflow/review-standards.md、.ai-workflow/prompts/*.md、.ai-workflow/templates/*.md
- .ai-workflow/scripts/*.sh(review.sh 很长,读结构与注释即可)
- docs/decisions/t0001 ~ t0018(每条机制为什么存在、当时的统计数据都在这里;特别是 t0005、t0009、t0010、t0011、t0012、t0015)

对下列每一项给出结论(保留 / 简化 / 裁掉)、一两句理由、裁掉后的主要风险。理由要落到仓库里的事实或 decisions 里的数据,不要泛泛而谈;你不同意"应该裁剪"时直接说。

1. gate-plan.sh(PreToolUse:plan 未批准时拦截写入)及 CLAUDE.md"禁止用 Bash 重定向绕过"的规则
2. gate-review.sh(Stop:最新实现轮未评审不许结束回合)
3. plan 评审触发条件"预计触及文件 > 10 才强制"
4. 评审轮次上限(plan 3 轮、实现修复 3 轮)及 frontmatter 放宽字段与"不得自行写入"的约束
5. 评审模型字段(plan_review_model 等四个)及"不得自行写入"的约束
6. 测试证据体系:A/B/C 档位、C 档 ≤ 1/3 配额、evidence.sh / rawf-evidence v1、evidence-check.sh 的十几种判定、机械性更正标注
7. 范围自省体系:需求原文/非目标必填、范围自省三问、偏差三分类(收窄/替代/追加)、追加须用户确认、停车场、两级评审的范围核对
8. 评审结论由脚本推导(路径归类降级、类别降级、失败场景/实现后果必填)
9. 分轮模式(第 1 轮全量、第 2 轮起核验;review.sh 的清单、内容快照、轮间差异)
10. review.sh 的工作区完整性指纹、"评审进行中禁止改动任何文件"、评审前后清单一致性核对
11. 看门狗、flock 锁、setsid 受管终止
12. 建议处置的记账(「评审建议处置」表、__minors 跨轮汇总、「plan 评审 minor 与建议交接」节)
13. 实现记录 / summary 模板里的各张表
14. CLAUDE.md 与 AGENTS.md 的规则分工(现在工作流细则全在 CLAUDE.md;要让任何 CLI 都遵循,应如何重排)
15. rawf-* skill 放在 .claude/skills/ 下(Codex 等只发现 .agents/skills/)——该怎么放
16. 你认为还应该裁剪或重做、但上面没列到的任何东西

最后给两段:
- **核心流程与边界**:用不超过 10 行写出你认为裁剪后应当留下的最小流程(哪些是人的闸、哪些是机器强制、哪些交给 AI 判断)。
- **Claude 充当评审方的风险**:评审脚本现在靠 `codex exec --sandbox read-only --output-schema --json`。换成 Claude Code CLI(`claude -p`)评审时,只读保证、结构化输出、事件流看门狗、项目内 hook 与 CLAUDE.md 对评审会话的干扰,各有什么需要注意的。

输出用简体中文、Markdown,总长度控制在 250 行以内。直接给结论,不要复述文件内容。
