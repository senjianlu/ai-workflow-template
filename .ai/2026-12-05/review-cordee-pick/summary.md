---
task: review-cordee-pick
date: 2026-12-05
rounds: 1
verdict: pass
---

# 任务小结:评审账号由主会话按 cordee-codex skill 选,经 CODEX_HOME 传给评审脚本

## 改动

| 文件 | 摘要 |
|---|---|
| `.claude/skills/cordee-codex/SKILL.md` | 新增:cordee 0.1.0 随包分发的 `SKILL.md` 的逐字节副本 |
| `.claude/skills/rawf-review/SKILL.md`、`.claude/skills/rawf-plan/SKILL.md` | 发起评审前按 `cordee-codex` skill 选号、把选出的环境加在启动评审脚本的命令上;"codex exec 执行失败"且报错是额度用尽或限流时重选后再跑一次 |
| `.ai-workflow/scripts/review.sh`、`.ai-workflow/scripts/plan-review.sh` | 环境里 `CODEX_HOME` 非空时,启动 codex 前向 stderr 回显本轮使用的账号目录;文件头注释说明账号目录的传入方式。启动 codex 的命令行与环境未改,脚本不含 cordee 逻辑 |
| `README.md` | 「依赖」加可选的 cordee;「机制速览」新增评审账号一条;升级 diff 命令加 `.claude/skills/cordee-codex` |
| `docs/decisions/t0018-review-cordee-account-pick.md` | 新增决策记录 |
| `CHANGELOG.md`、`.ai-workflow/TEMPLATE-VERSION` | 1.8.0 条目与升级指引;头部"可整体替换"加 `.claude/skills/cordee-codex`;版本号 |
| `.ai/2026-12-05/review-cordee-pick/assets/tests/` | 9 条用例的断言脚本与记录环境变量的 codex 桩包装 |

本机环境(不属仓库改动):cordee 0.1.0 由用户经 APT 源安装并添加了两个账号。

## 评审历程

第一版方案(选号写进两个脚本)经 plan 评审第 01 轮通过、用户确认后实现到一半,用户要求
把选号移到主会话;两个脚本的那一版改动已撤回,方案改写为第二版并重新评审、重新确认。

评审模型:plan 第 01 轮用 Codex 默认模型(当时没有点名);此后用户点名
`gpt-6-astra` / `high`,plan 第 02 轮与实现评审都用它(plan.md frontmatter 的四个字段)。
plan 第 02 轮与实现评审都由主会话先 `cordee codex pick` 再发起,两次选中的都是同一个
账号目录;实现评审用的是改后的 `review.sh`,它在 stderr 回显了该目录。

| 轮次 | 结论 | 关键问题 |
|---|---|---|
| plan 01 | pass | 审的是第一版。无阻断问题;2 条建议;「范围核对」指出"任何 codex 失败都重跑一次"比 skill 的要求宽 |
| plan 02 | pass | 审的是第二版。无阻断问题;2 条建议(回显的表述、限流重选分流的验证) |
| impl 01 | pass | 问题清单、建议、范围核对均为空;1 条测试缺口 |

## 范围核对

交付与「需求原文」一致:引入 cordee 的 skill;评审时本机有 cordee 就选额度充沛的账号,
没有就直接调用 codex;按用户后来的要求,选号在主会话进行、脚本只接受传入的账号目录。

- **追加类偏差**:无(实现记录的偏差表为空)。
- **plan 评审「范围核对」节的条目及用户裁决**:
  - 第 01 轮(第一版):"将所有 codex exec 执行失败统一重跑一次,比引入的 skill 所要求的
    额度用尽后重跑范围更宽"——用户当时确认保留;第二版改为只在额度用尽或限流时重选,
    这一条随之消解。其余 4 条无需裁决。
  - 第 02 轮(第二版)3 条:选号迁至主会话对应新增的用户要求、配套改动均有必要性说明、
    非目标已明确排除——均无需裁决。用户在确认闸裁定:传账号目录而不是整条 codex 命令;
    实现评审沿用同一模型。
- **实现评审「范围核对」节**:无。
- **停车场条目**(见实现记录),去向待用户决定:
  - 属于 cordee 仓库:`cordee-codex` skill 没有说"要运行的是会启动 codex 的包装脚本时,
    环境加在脚本那条命令上",模板由两个 rawf skill 补了这句。
  - 每轮评审输出里 codex 的两条启动告警(未信任的项目级配置、approval 提示)。
- **不属于本任务、未随本任务提交**:工作区里先于本任务存在的
  `.ai/2026-11-19/review-fingerprint-evidence-bloat/evidence/timing-workspace-hash.txt`
  未提交改动,去留待用户决定。

## 遗留 minor 及处置

取自 `review.sh __minors`:无 minor。plan 评审两轮也没有 minor。

## 评审建议及处置

| 编号 | 内容 | 处置 | 理由 |
|---|---|---|---|
| impl/01/T-01 | 未覆盖主会话根据事件流识别限流、重选并仅重试一次的完整行为 | 不采纳 | 这条分流由主会话读 skill 文字执行,没有可自动化的被测对象,真实限流也无法按需触发;TC-09 已断言两个 rawf skill 都写明三种去向。与 plan/02/A-02 是同一件事,首次遇到真实限流时留意实际表现 |

plan 评审的 4 条建议已在实现记录「plan 评审 minor 与建议交接」逐条处置:plan/01/A-01
不再适用(脚本内的选号阶段已撤回);plan/01/A-02 已解决(TC-07 留证时真实 `pick` 选中了
账号,"选中账号"一支有真机验证);plan/02/A-01 已采纳(统一表述为"回显本轮使用的账号
目录");plan/02/A-02 部分采纳(同上表 T-01)。
