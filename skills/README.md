# skills：栈规范

每个子目录是一份 [Agent Skills](https://agentskills.io) 格式的技术栈规范。rawf 管流程，项目按需安装应用开发规范。取舍见 [t0017](../docs/decisions/t0017-stack-standards-as-skills.md)。

| skill | 适用 |
|---|---|
| `stack-worker` | Cloudflare Worker 应用 |
| `stack-next` | Next.js 前端（静态导出或全栈一体） |
| `stack-fastapi` | Python / FastAPI 后端 |
| `stack-scrapy` | Scrapy 爬虫 |

## 不会被默认加载

Claude Code 从 `.claude/skills/`、`~/.claude/skills/` 和已装插件发现 skill，Codex 读取 `.agents/skills/`。两者都不自动加载顶层 `skills/`。模板仓和派生项目均须显式安装。

新项目按 README「开新项目」第 3 步删除随模板带入的源目录，再按需安装。

## 在项目里安装

在使用规范的项目根目录运行，已用 skills CLI 1.9.1 实测。

```bash
# 安装(务必带 --skill;不带时会把本仓的 rawf-* 流程 skill 也一并列出来)
npx skills add senjianlu/ai-workflow-template --skill stack-worker --agent claude-code codex -y

# 更新到本仓 master 上的最新内容
npx skills update -p -y

# 新克隆后按锁文件还原(入库了下面三样的项目不需要这一步)
npx skills experimental_install -a claude-code codex
```

以下三项**全部入库**，供只读评审查阅并确定项目采用的版本。

| 路径 | 用途 |
|---|---|
| `.agents/skills/<名>/` | 规范副本，供 Codex 读取 |
| `.claude/skills/<名>` | 指向上述目录的符号链接，供 Claude Code 读取 |
| `skills-lock.json` | 来源和内容哈希，供 `update` 判断更新 |

在 AGENTS.md「技术栈」写明规范名、出方案和写代码前先读其 `SKILL.md`、偏离记录所在决策。

CLI 不可用时，将 `skills/<名>/` 整体复制到项目的 `.agents/skills/`，再建 `.claude/skills/<名>` 同名符号链接。

## 版本

各 skill 独立编号，与 `.ai-workflow/TEMPLATE-VERSION` 无关。`SKILL.md` 的 frontmatter 用 `metadata.version` 记版本，同目录 `CHANGELOG.md` 记变更，两者随安装进入项目。模板 CHANGELOG 不记规范内容变化。

- **MAJOR** 使原来合规的存量仓不再合规。
- **MINOR** 新增只约束新代码的条款。
- **PATCH** 修正措辞和指代。

推到 master 即生效，不打 tag、不发 Release。项目执行 `npx skills update` 时跟进。

## 一个 skill 的构成

| 文件 | 必需 | 内容 |
|---|---|---|
| `SKILL.md` | 是 | frontmatter（`name` 与目录同名、`description`、`metadata.version`）及正文 |
| `review-focus.md` | 是 | 评审关注点。按 `.agents/skills/*/review-focus.md` 读取，见 `.ai-workflow/review-standards.md`「技术栈评审关注点」 |
| `CHANGELOG.md` | 是 | 该 skill 的版本记录 |
| `references/`、`scripts/` | 否 | 分篇文档、检查脚本 |

名称用 `stack-` 前缀。`.agents/skills/rawf-*` 属于模板整体替换范围，禁止使用该前缀。每份规范须可独立安装和阅读，不依赖其他规范。引用模板仓专有文件时说明出处。

## 修改流程（本仓）

- Markdown 正文、评审关注点和 CHANGELOG 遵循 `.ai-workflow/workflow.md`「何时走 rawf」。仅修正文字或拼写且不改变规范含义时，先向用户声明即可跳过。增删或改变条款须走 rawf。修改时同步升该 skill 版本并记入其 CHANGELOG。
- `scripts/` 等脚本属于代码，走 rawf。
- 新增栈时创建 `stack-<名>/`，补齐三个必需文件并在页首表格登记。
