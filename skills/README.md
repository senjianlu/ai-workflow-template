# skills:栈规范

本目录存放各技术栈的规范,每个子目录是一个 [Agent Skills](https://agentskills.io) 格式的
skill。它们不属于 rawf 工作流本身:工作流只管流程,"某类应用怎么写"放在这里,由用到它的
项目按名安装。取舍见 [t0017](../docs/decisions/t0017-stack-standards-as-skills.md)。

| skill | 适用 |
|---|---|
| `stack-worker` | Cloudflare Worker 应用 |
| `stack-next` | Next.js 前端应用(静态导出 / 全栈一体两套标准栈) |
| `stack-fastapi` | Python / FastAPI 后端应用 |
| `stack-scrapy` | Scrapy 爬虫应用 |

## 不会被默认加载

目录放在仓库顶层是有意的。Claude Code 只在 `.claude/skills/`(项目)、`~/.claude/skills/`
(本机)和已装插件里发现 skill,Codex 只看 `.agents/skills/`——顶层 `skills/` 对它们都只是
普通文件。无论在本仓还是在从模板创建的项目里,这里的内容都要显式安装才生效。

从模板新建的项目会把本目录一并带走:按 README「开新项目」第 3 步删除,需要哪个栈再安装。

## 在项目里安装

以下命令在**用它的项目**根目录执行,已用 skills CLI 1.9.1 实测:

```bash
# 安装(务必带 --skill;不带时会把本仓的 rawf-* 流程 skill 也一并列出来)
npx skills add senjianlu/ai-workflow-template --skill stack-worker --agent claude-code codex -y

# 更新到本仓 master 上的最新内容
npx skills update -p -y

# 新克隆后按锁文件还原(入库了下面三样的项目不需要这一步)
npx skills experimental_install -a claude-code codex
```

安装后项目里多出三样,**全部入库**:

| 路径 | 是什么 |
|---|---|
| `.agents/skills/<名>/` | 规范文件的副本(Codex 直接读这里) |
| `.claude/skills/<名>` | 指向上面目录的符号链接(Claude Code 读这里) |
| `skills-lock.json` | 来源与内容哈希;`update` 靠它判断有没有新内容 |

入库的理由:评审者以只读方式直审仓库,规范不在仓里它看不到;入库的副本同时就是"本项目
遵循规范哪一版"的锚点。

装好后在项目 AGENTS.md「技术栈」写一行指针:本仓遵循哪个栈规范、出方案与写代码前先读其
`SKILL.md`、偏离记在哪条决策。

CLI 不可用时的退路:把 `skills/<名>/` 整个目录拷进项目的 `.agents/skills/`,再建同名的
`.claude/skills/<名>` 符号链接。

## 版本

每个 skill **各自编号**,与模板版本(`.ai-workflow/TEMPLATE-VERSION`)互不相干:

- 版本号记在 `SKILL.md` frontmatter 的 `metadata.version`,变更记在该目录的 `CHANGELOG.md`;
  两者随安装一起落进项目,打开就能看到项目遵循的是哪一版。
- 语义:**MAJOR** = 已合规的存量仓会变成不合规;**MINOR** = 只约束新代码的新增条款;
  **PATCH** = 措辞与指代修正。
- 推到 master 即生效,不打 tag、不发 Release;项目执行 `npx skills update` 时才跟进。
- 模板的 CHANGELOG 不记录规范内容的变化。

## 一个 skill 的构成

| 文件 | 必需 | 内容 |
|---|---|---|
| `SKILL.md` | 是 | frontmatter(`name` 与目录同名、`description`、`metadata.version`)+ 规范正文 |
| `review-focus.md` | 是 | 该栈的评审关注点;评审者按 `.agents/skills/*/review-focus.md` 读取(文件名与读取位置是工作流一侧的约定,见 `.ai-workflow/review-standards.md`「技术栈评审关注点」) |
| `CHANGELOG.md` | 是 | 该 skill 的版本记录 |
| `references/`、`scripts/` | 否 | 正文过长时的分篇、可机检的检查脚本 |

命名用 `stack-` 前缀,不用 `rawf-`:模板升级时 `.agents/skills/rawf-*`(rawf 自己的流程
skill)是整体替换的范围。

一份规范要能单独安装、单独读懂:不依赖另一份规范里的内容,也不引用只存在于模板仓的
文件而不说明出处。

## 修改流程(本仓)

- **Markdown 内容**(规范正文、评审关注点、CHANGELOG):与仓库其它文件同一条规则
  (`.ai-workflow/workflow.md`「何时走 rawf」)——只修正文字、拼写且不改变规范含义的,先向
  用户声明后可不走 rawf;新增、删除或改变规范条款的走 rawf。改动同时升该 skill 的版本并记
  它的 CHANGELOG。
- **脚本**(`scripts/` 下的检查脚本等):属于代码,走 rawf 流程。
- 新增一个栈:新建 `stack-<名>/` 并补齐上表三个必需文件,在本文件顶部的表里登记。
