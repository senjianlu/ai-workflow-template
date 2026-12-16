# 项目说明

<!-- TEMPLATE: 用一两句话介绍项目。 -->

本文件遵循 AGENTS.md 开放标准，向所有 AI 编码工具说明项目事实和通用约束，不分配工具角色。

## rawf 工作流（对任何 AI 工具生效）

开工前先读 `.ai-workflow/workflow.md`。四个阶段的 skill 位于 `.agents/skills/rawf-*`，项目差异写在下一节。

- **非琐碎改动一律走 rawf**，依次完成方案、plan 评审、用户确认方案、实现、实现评审和收尾。仅修正文字或拼写且不改变行为、规则或验收要求时，先向用户声明即可跳过。用户明确要求跳过的除外。
- **用户确认方案前，不改实现范围内的任何文件。**
- 每个任务都做 plan 评审。两级评审只能通过 `.ai-workflow/scripts/plan-review.sh` 和 `.ai-workflow/scripts/review.sh` 发起，不得以自查代替或绕过脚本。
- **默认评审方**与开发方使用不同的 CLI。开发方是 codex 时由 claude 评审，其余由 codex 评审。开发方在 plan.md 的 `developer` 如实填写当前 CLI，脚本据此选评审方。用户点名时以用户为准。
- 测试结果不得虚构或推测。可用命令判定的用例经 `.ai-workflow/scripts/evidence.sh` 留证。
- **末轮实现评审未通过，不得汇报完成。**
- `.ai/` 保存过程记录，历史轮次只增不改。架构或关键决策有变，须在实现轮送审前回写 `docs/`，与代码同一提交。分工见 `docs/README.md`。
- **永不主动提交或推送**。提交须用户明确确认，模板默认推送另需明确授权。
- 与用户沟通用简体中文。代码、标识符、注释和既有产物的语言不受此限。
- **评审脚本启动的评审会话只按 `.ai-workflow/review-standards.md` 评审**，不走开发流程，不改任何文件。

## 本项目的工作流约定

<!-- TEMPLATE: 项目自有。列明对模板默认做法的调整和适用范围，升级时保留。边界见工作流「项目约定」。没有差异就写「无」。 -->

无。

## 技术栈

<!-- TEMPLATE: 简述项目技术栈。采用栈规范时写明 skill 名和偏离决策，保留「出方案、写代码前先读其 SKILL.md」。正文留在 skill 中，安装见模板 README「栈规范 skills」。无对应规范时直接写项目约定。 -->

（待填。示例）本仓是 Cloudflare Worker 应用，遵循 `stack-worker`（`.agents/skills/stack-worker/`）。出方案、写代码前先读其 `SKILL.md`。本仓无偏离。

## 目录约定

<!-- TEMPLATE: 通用约定。完整目录树见 docs/architecture/README.md。 -->

单应用直接放在仓库根目录，省去下表前三项。**出现第二个可部署单元时，全仓立即改用 `apps/` 和 `packages/` 布局**，不得把原应用留在根目录。

| 目录 | 内容 |
|---|---|
| `apps/<name>/` | 可部署单元，如 web、api、agent |
| `packages/<name>/` | 跨应用共享库，按需创建 |
| `tests/` | 仅跨应用共享 fixtures，测试随应用存放 |
| `docs/`、`.ai/` | 设计文档和任务记录。任务下的 `evidence/`、`assets/` 按需创建 |
| `deploy/` | Dockerfile 之外的编排，如 compose、反向代理 |
| `scripts/` | 仓库级辅助脚本 |
| `.github/workflows/`、`.agents/skills/` | CI 和项目内建 skill |

应用内部按栈规范组织（如 Worker 使用 `src/`）。未规定时平铺，不建 `src/`。共享库可用 src-layout。新增顶级目录前先在 `docs/decisions/` 记录决策。

## Git 提交规范

每次克隆后运行一次以下命令，启用 `.githooks/commit-msg` 强制检查 Conventional Commits。

```bash
git config core.hooksPath .githooks
git config commit.template .gitmessage
```

- 首行写 `<type>(<scope>): <subject>`，不超过 72 个字符。scope 可省略，按项目约定用小写短词。subject 用祈使句，末尾不加句号。
- type 取 `feat`、`fix`、`docs`、`refactor`、`perf`、`test`、`build`、`ci`、`chore`、`style` 或 `revert`。
- 正文可选，说明动机与影响。不兼容变更在 type 后加 `!` 或附 `BREAKING CHANGE:` 页脚。
- rawf 任务附 `Rawf: <yyyy-mm-dd>/<task-slug>`。引用权威文档用 `Refs:`，结对代理保留 `Co-Authored-By:`。
- 一次提交一个主题，代码和对应的 `.ai/` 任务目录一并提交。

## Skill 基线

<!-- TEMPLATE: 分别填写两类清单，空则写「无」。 -->

- **项目内建（当前无）**。随仓库提交到 `.agents/skills/`，由 skills.sh CLI 安装或更新，`skills-lock.json` 锁定内容哈希。所有 AI 工具共用。栈规范 `stack-*` 从模板仓的 `skills/` 安装。
- **流程例外**。四个 `.agents/skills/rawf-*` 随模板整体替换，不入 `skills-lock.json`。Claude Code 通过 `.claude/skills/rawf-*` 相对符号链接发现它们。
- **每机自装（当前无）**。全局安装（如 `~/.claude/skills/`），不入库。新机器先按清单安装再开工。
