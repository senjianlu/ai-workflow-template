# 项目说明

<!-- TEMPLATE: 一两句话描述本项目。 -->

本文件面向进入本仓库的任何 AI 编码工具(AGENTS.md 开放标准),只描述
项目事实与通用约束,不为任何工具指派角色。

## rawf 工作流(对任何 AI 工具生效)

本仓库的开发走 rawf 工作流,与用哪个 AI 编码工具(CLI)无关。流程正文在
`.ai-workflow/workflow.md`,开工前先读;四个阶段的 skill 在 `.agents/skills/rawf-*`。
项目差异写在下一节，适用范围见工作流「项目约定」。

- **非琐碎改动一律走 rawf**:方案 → plan 评审 → 用户确认方案 → 实现 → 实现评审 →
  收尾。仅修正文字、拼写且不改变行为、规则或验收要求的,先向用户声明后可跳过;
  用户明确要求跳过的除外。
- **用户确认方案之前,不改实现范围内的任何文件。**
- **评审只能经 `.ai-workflow/scripts/plan-review.sh` 与 `review.sh` 发起**:
  不得以自查代替,不得绕过脚本另行评审;每个任务都跑 plan 评审。
- **默认评审方**:开发方与评审方不是同一个 CLI——开发方是 codex 时由 claude 评审,
  其它情况(含 claude)由 codex 评审;用户点名时以用户为准。开发方在 plan.md 的
  `developer` 字段如实填写自己所在的 CLI,评审方由脚本据此决定。
- **不虚构、不推测测试结果**;能用命令判定的用例经 `.ai-workflow/scripts/evidence.sh`
  留证。
- **最后一轮实现没有通过评审,不得汇报完成。**
- `.ai/` 下是开发过程产物(方案、实现记录、评审记录),历史轮次文件只增不改;
  `docs/` 下是持久设计真相(架构、决策),任务影响架构或决策时在实现轮送审前回写，与代码同一
  提交(分工见 docs/README.md)。
- **永不主动提交或推送**。提交须用户明确确认。模板默认推送另需明确授权。
- 与用户沟通用简体中文;代码、标识符、注释与既有产物的语言不受此限。
- **被评审脚本拉起的评审会话不走上述开发流程**:只按
  `.ai-workflow/review-standards.md` 评审,不改任何文件。

## 本项目的工作流约定

<!-- TEMPLATE: 项目自有。明确列出对模板默认做法的调整及适用范围，升级时保留。
     适用边界见 .ai-workflow/workflow.md「项目约定」。没有差异就写「无」。 -->

无。

## 技术栈

<!-- TEMPLATE: 本节项目自有。两三行写清本仓用什么栈即可;遵循栈规范 skill 的,
     写明 skill 名与偏离记在哪条决策,并保留"出方案、写代码前先读其 SKILL.md"
     一句——本文件每次会话都会加载,这一行是开发侧读取栈规范的固定入口。规范
     正文不抄进本文件;栈规范的安装见模板 README「栈规范 skills」。没有对应栈规范
     的项目,在此直接写本仓的栈与约定。 -->

(待填。示例:本仓是 Cloudflare Worker 应用,遵循栈规范 `stack-worker`
(`.agents/skills/stack-worker/`);出方案、写代码前先读其 `SKILL.md`。
本仓偏离:无。)

## 目录约定

<!-- TEMPLATE: 约定通用,无需裁剪;仅列承重目录,项目完整树见
docs/architecture/README.md。 -->

单应用仓库用扁平根布局(主流默认形)。**晋级规则**:出现第二个可
部署单元的那一刻,全仓升级为 apps/ + packages/,不允许"根上一个、
角落塞一个"的中间态。

仓库根:

| 目录 | 放什么 |
|---|---|
| `apps/<name>/` | 可部署单元(web、api、agent……) |
| `packages/<name>/` | 跨应用共享库;没有则不建 |
| `tests/` | 仅跨应用共享 fixtures;测试本体随各应用 |
| `docs/`、`.ai/` | 持久真相 / 过程痕迹(分工见 docs/README.md;`.ai/` 任务目录下的 `evidence/` 证据与 `assets/` 资源子目录用到时再建) |
| `deploy/` | Dockerfile 之外的编排(compose、反代配置) |
| `scripts/` | 仓库级辅助脚本 |
| `.github/workflows/`、`.agents/skills/` | CI / 项目内建 skill |

扁平态没有前三行,唯一应用的内部结构直接坐在根上;其余目录两态皆同。

应用内部结构由所遵循的栈规范给出(见「技术栈」)。

原则:

- 应用内部结构以所遵循的栈规范为准(如 Worker 栈按官方脚手架用 `src/`);
  栈规范没有规定时平铺,不建 `src/`。packages/ 共享库可用 src-layout
  (打包最佳实践)
- 新顶级目录先记 docs/decisions/ 再开

## Git 提交规范

遵循 Conventional Commits,由 `.githooks/commit-msg` 钩子本地强制。
启用(克隆后执行一次):

```bash
git config core.hooksPath .githooks
git config commit.template .gitmessage
```

- header:`<type>(<scope>): <subject>`;scope 可选(小写短词,按项目
  约定);subject 祈使句、≤72 字符、不以句号结尾
- type 取 feat | fix | docs | refactor | perf | test | build | ci |
  chore | style | revert
- 正文(如有)说明动机与影响;不兼容变更用 `BREAKING CHANGE:` footer
  或 type 后加 `!`
- footer 约定:rawf 任务附 `Rawf: <yyyy-mm-dd>/<task-slug>`;引用权威
  文档用 `Refs:`;结对代理保留 `Co-Authored-By:`
- 一次提交一个主题;代码与其决策痕迹(.ai/ 任务目录)同一提交

## Skill 基线

<!-- TEMPLATE: 按项目填两份清单,空则写"(无)"。 -->

Agent skills 分两类管理:

- **项目内建**:随仓库提交在 `.agents/skills/`,由 `skills-lock.json`
  按内容哈希锁定(skills.sh CLI 安装/更新),对进入本仓库的任何 AI
  工具生效。栈规范 skill(`stack-*`)属于这一类,从模板仓的 `skills/`
  安装,做法见模板 README「栈规范 skills」。当前:(无)
  **例外**:`.agents/skills/rawf-*` 是 rawf 工作流自己的四个流程 skill,由模板管理、
  随模板升级整体替换,不入 `skills-lock.json`;
  `.claude/skills/rawf-*` 是指向它们的符号链接(Claude Code 只发现 `.claude/skills/`)。
- **每机自装**:装在本机全局(如 `~/.claude/skills/`),不入库;新
  机器先按清单安装再开工。当前:(无)
