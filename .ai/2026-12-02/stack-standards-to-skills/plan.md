---
status: approved
task: stack-standards-to-skills
date: 2026-12-02
approved_at: 2026-12-02 10:59 (用户确认:"确认,三点都同意,开始实现")
evidence_format: v1
plan_review_model: gpt-6-astra
plan_review_effort: high
impl_review_model: gpt-6-astra
impl_review_effort: high
---

# 方案:栈规范迁出模板正文,改为顶层 skills/ 下独立版本的 Agent Skills

## 需求原文

> 我现在有个疑问,是关于 AI 工作流的裁剪和抽离的。
> 这个项目原本业务上应该是单纯规范一下多 ai 之间协作的,但是我为了省事,将 python3、nodejs
> 项目尤其是 cloudflare worker 的目录要求、开发测试规范也引入了进来,造成了目前项目业务意义上
> 的混乱。……我开始开发大量的 Cloudflare worker 项目,然后需要更明确的、针对目录结构、RPC 调用
> 规范、api 调用规范等的约束,而我觉得将这些约束放进 ai 工作流相当不合适。……我需要引入 skills
> 之类的东西吗?我想尽量简单地维护工作流仓库。

> 我可以在本仓建立 skills 目录吗?我是处于不想再维护更多仓库、这个 ai 工作流也就我在使用而
> 考虑的。我不知道这样的话,会不会让项目默认加载所有 skills

> 那 skills 和 ai 工作流的版本可以分开吗?你又推荐分开吗?

> 开始吧,走 /rawf-plan 出方案,plan 和改修的评审都用 6-astra high,本轮你准备把 worker 的工作
> 规范也敲定吗?

对齐中已定的结论(前三轮问答):

- 栈规范不另开仓库,放在本仓**顶层** `skills/`(不放 `.claude/skills/`,避免被默认加载)。
- 栈规范与工作流**分开版本**,每个 skill 各自编号,不打 tag,不跟 `TEMPLATE-VERSION` 走。
- 两级评审用用户点名的模型:`gpt-6-astra`、推理强度 `high`(已写入本文件 frontmatter 的
  `plan_review_*` 与 `impl_review_*` 四个字段;"6-astra"对应的模型名取自
  `.ai/2026-11-24/review-product-gate/` 与 `.ai/2026-11-09/add-workers-stack/` 的历史记录)。
- "本轮是否敲定 Worker 工作规范":本方案的答复是**不敲定**,只把现有栈内容原样搬家(理由见
  「非目标」第 1 条);用户可在确认闸改为纳入。

**本任务交付**:工作流模板的正文不再含任何技术栈内容;现有四套栈规范原样迁入顶层
`skills/stack-*`(Agent Skills 格式、各自 1.0.0),下游仓可用 skills CLI 按名安装;评审关注点
改为从已安装的栈规范与项目自有文件读取;模板发 1.7.0。

## 背景与目标

现状(均以 1.6.0 发版提交 `a861b28` 为准):

- `AGENTS.md` 共 318 行,「技术栈」一节占第 8 ~ 229 行(前端两套、后端、爬虫、Cloudflare
  Worker、部署),「目录约定」第 254 ~ 263 行的"应用内"表按应用类型分三列。`AGENTS.md` 在
  CHANGELOG 头部归类行属"需人工合并",所以栈约定每改一次,下游都要手工合并。
- `.ai-workflow/review-standards.md` 第 293 ~ 305 行「技术栈评审关注点」是四条栈条目,带
  `<!-- TEMPLATE: 按需删减。 -->`。`.ai-workflow/` 归类为"可整体替换",但 CHANGELOG 多个版本的
  升级指引都要提醒"该小节若有项目自改,先摘出再覆盖"。
- `.claude/skills/rawf-stack-scrapy/SKILL.md` 放在会被 Claude Code 自动发现的目录里,本仓每次
  会话、每个新建的下游仓都带着它。
- 引用栈内容的工作流文件只有三处:`review-standards.md` 上述小节、
  `.ai-workflow/prompts/review.md` 第 41 ~ 42 行("并对照 review-standards.md「技术栈评审
  关注点」")、`rawf-stack-scrapy`。两个评审脚本、hooks、四个 rawf 流程 skill 都不涉及栈。
- `.ai-workflow/prompts/plan-review.md` 第 24、53 行把"既有约定"列举为
  `AGENTS.md、CLAUDE.md、docs/decisions`——栈约定现在因为写在 AGENTS.md 里而被 plan 评审覆盖。

目标:

1. 模板只管流程。栈内容从 `AGENTS.md`、`review-standards.md`、`.claude/skills/` 全部移走。
2. 栈规范以 Agent Skills 格式放在顶层 `skills/`,内容与 1.6.0 等价(原样迁移,不新增规范)。
3. 下游仓按名安装所需的栈规范,落在自己的 `.agents/skills/` 并由 `skills-lock.json` 锁定。
4. 评审关注点有固定的读取位置,`.ai-workflow/` 从此真正可以整体替换。
5. 栈规范与模板各自有版本锚点,互不牵动。

已实测的前提(skills CLI 1.9.1,在项目外的临时目录,源仓含顶层 `skills/` 与
`.claude/skills/`):

- `npx skills add <源> --list` 会列出顶层 `skills/*` **以及** `.claude/skills/*` 下的 skill。
- `npx skills add <源> --skill <名> --agent claude-code codex -y` 只装点名的一个:整个目录
  (含 `SKILL.md` 以外的文件)拷到 `.agents/skills/<名>/`,建符号链接
  `.claude/skills/<名> -> ../../.agents/skills/<名>`,写 `skills-lock.json`(`source`、
  `sourceType`、`computedHash`;GitHub 来源另有 `commit`、`skillPath`)。
- 名字不存在时退出码 1、输出含 `SKILLS_NO_MATCHING_SKILLS`,不落任何文件。
- `npx skills update -p -y` 对 GitHub 来源生效(用 `cloudflare/skills` 验证:哈希不一致即重新
  下载);对本地路径来源不生效,本地来源靠重跑 `add` 更新。
- `npx skills experimental_install -a <agents>` 能按 `skills-lock.json` 还原。
- 本仓在 GitHub 上是公开仓库(匿名访问仓库主页返回 200),`npx skills add
  senjianlu/ai-workflow-template` 不需要凭据。

## 改动范围

预计触及 25 个文件(不含本任务目录),超过 10 个,走 plan 评审闸。

修改:

| 文件 | 改什么 |
|---|---|
| `AGENTS.md` | 「技术栈」整节(第 8 ~ 229 行)换成项目自有的占位小节;「目录约定」删去"应用内"表与两条栈专属原则;「Skill 基线」补一句栈规范 skill 的来源 |
| `.ai-workflow/review-standards.md` | 「技术栈评审关注点」的四条栈条目换成"关注点从哪里读"的说明;该小节之前的内容一个字节不动 |
| `.ai-workflow/prompts/review.md` | 第 41 ~ 42 行的指向改为新的两个来源 |
| `.ai-workflow/prompts/plan-review.md` | 第 24、53 行的"既有约定"列举里加上已安装的栈规范 skill(理由:栈约定搬出 AGENTS.md 后,不加就会从 plan 评审的视野里消失) |
| `README.md` | 「开新项目」第 3、5、6、7、8 步,「存量项目迁移」第 2 步,「机制速览」加一条,「版本与升级」的 MINOR 触发条件与 diff 命令,新增「栈规范 skills」一节 |
| `CHANGELOG.md` | 头部归类行调整;新增 `[1.7.0]` 条目(含升级指引) |
| `.ai-workflow/TEMPLATE-VERSION` | `version: 1.7.0` |
| `docs/README.md` | 「组织」表加一行 `review-focus.md`(可选;理由:它是本方案新引入的项目自有文件,新建项目要能从这里知道有这个位置) |
| `docs/decisions/t0007-scrapy-standard-stack.md` | 顶部加注:标准正文已迁至 `skills/stack-scrapy/`,见 t0017 |
| `docs/decisions/t0013-workers-standard-stack.md` | 顶部加注:标准正文已迁至 `skills/stack-worker/`;第 3 条"不新建栈 skill"被 t0017 取代 |

删除:`.claude/skills/rawf-stack-scrapy/SKILL.md`。

新增(14 个):

- `docs/decisions/t0017-stack-standards-as-skills.md`
- `skills/README.md`
- `skills/stack-worker/`、`skills/stack-next/`、`skills/stack-fastapi/`、`skills/stack-scrapy/`
  各三个文件:`SKILL.md`、`review-focus.md`、`CHANGELOG.md`

明确不动:两个评审脚本与 `evidence*.sh`、两个 hook、`.claude/settings.json`、四个 rawf 流程
skill、两份评审输出 schema、三份产物模板、`CLAUDE.md`、`.gitignore`、`.githooks/`、
`docs/architecture/README.md`、`docs/decisions/README.md`。

## 非目标

1. **新写 Worker 的规范(RPC 调用、HTTP API、更细的目录约束)**。本任务只搬现有文字。理由:
   新规范要用户先就几处分歧拍板(三个 Worker 仓现在是三种 RPC 写法),和"搬家 + 改评审接缝"
   是两类工作,放在一起会让方案确认卡在内容取舍上;本任务完成后,规范正文是 `skills/` 下的
   Markdown,可以单独迭代、单独升版本。留给紧接着的下一个任务。
2. 改动任何下游仓(cscheap-link / telegram / catalog / press / frontend)。它们的收敛各自
   在自己的仓里做;本任务只在 CHANGELOG 升级指引里写清做法。
3. 给栈规范写机检脚本、脚手架模板或共享运行时包。
4. 评审脚本层面的关注点注入(由 review.sh 把关注点文件内容拼进指令)。本任务用指令层的
   文字约定,不改脚本;取舍见实现方案第 3 节。
5. 重审「目录约定」里通用部分(apps/ + packages/ 晋级规则、"应用一律平铺"等)的归属——它们
   留在 AGENTS.md。
6. 给 stack-worker 补"平台通用问题查 Cloudflare 官方 skills"之类的新指引(属于新内容,随第 1 条
   一起做)。
7. 清理 `.gitignore` 里的 Workers / Python / Node 条目(无害,留着)。
8. 把 t0007、t0013 两条决策文件本身迁走或改写正文(只加顶部注记)。
9. 在 `CLAUDE.md` 增加针对 `skills/` 的流程规则(该文件会分发给下游,下游没有这个目录;
   本仓对 `skills/` 的改动流程写在 `skills/README.md`,见实现方案第 2 节)。

## 实现方案

### 1. 模板正文瘦身(AGENTS.md)

- 「技术栈」换成占位小节:一条 `TEMPLATE:` 注释说明"本节项目自有,两三行写清本仓用什么栈;
  遵循栈规范 skill 的,写明 skill 名、'出方案与写代码前先读其 SKILL.md'、偏离记在哪条决策;
  规范正文不抄进本文件",外加一行待填示例。AGENTS.md 由 `CLAUDE.md` 的 `@AGENTS.md` 常驻
  加载,这一行就是开发侧读取栈规范的固定入口,因此 rawf 流程 skill 不需要改。
- 「目录约定」保留:晋级规则、"仓库根"表、"扁平态没有前三行"一句、原则中的"应用一律平铺"
  与"新顶级目录先记 docs/decisions/"两条。"应用内"表(三列)与另两条原则(`app/` 命名、
  多 Python 应用的根 pyproject)移入对应的栈规范;原处留一句"应用内部结构由所遵循的栈规范
  给出"。
- 「Skill 基线」两类清单不变,"项目内建"一条补一句:栈规范 skill(`stack-*`)从模板仓
  `skills/` 安装,做法见模板 README「栈规范 skills」。
- 其余各节(项目说明、通用硬规则、Git 提交规范)不动。

### 2. 顶层 skills/ 与四个栈规范

目录:

```
skills/
  README.md
  stack-worker/   SKILL.md  review-focus.md  CHANGELOG.md
  stack-next/     SKILL.md  review-focus.md  CHANGELOG.md
  stack-fastapi/  SKILL.md  review-focus.md  CHANGELOG.md
  stack-scrapy/   SKILL.md  review-focus.md  CHANGELOG.md
```

命名用 `stack-` 前缀、不用 `rawf-` 前缀:模板的受管路径是 `.claude/skills/rawf-*`,下游装进去的
栈规范若叫 `rawf-stack-*`,会落进"可整体替换"的通配范围。

内容来源与去向(原样迁移):

| 1.6.0 中的来源 | 去向 |
|---|---|
| AGENTS.md「技术栈」导语(第 12 ~ 14 行,版本号口径) | 按所述对象拆开:"前端以锁文件为准"进 stack-next,"后端约束写在 pyproject.toml"进 stack-fastapi;"表格只在大版本升级时更新,括号内的注记是选型决策"一句两份都保留(「爬虫」「Cloudflare Worker」两节原本各有自己的版本口径,随节迁移) |
| 「前端」共享底座、栈 A、栈 B | `stack-next/SKILL.md` |
| 「后端」 | `stack-fastapi/SKILL.md` |
| 「爬虫」,以及 `rawf-stack-scrapy` 的初始化 / 编码 / 测试三节 | `stack-scrapy/SKILL.md` |
| 「Cloudflare Worker」 | `stack-worker/SKILL.md` |
| 「部署」两行 | stack-next 与 stack-fastapi 各留一份(爬虫、Worker 已有各自的部署约定) |
| 「目录约定」"应用内"表的三列 | 按列拆入 stack-next、stack-fastapi、stack-worker |
| 原则:`app/` 只属于 Next 路由目录、Python 包具名 | stack-next 与 stack-fastapi |
| 原则:多 Python 应用同仓的根 pyproject | stack-fastapi 与 stack-scrapy |
| review-standards.md 四条关注点 | 各 skill 的 `review-focus.md`:TypeScript 条进 stack-next 与 stack-worker,Python/FastAPI 条进 stack-fastapi,Scrapy 条进 stack-scrapy,Cloudflare Workers 条进 stack-worker |

正文直接写在 `SKILL.md` 里(四份都远低于 500 行),本任务不建 `references/`。

允许的改写只有三类,逐条登记在测试的白名单文件里(见 TC-01):

- **指代修正**:原文指向已不存在的位置时改为新位置。如 `rawf-stack-scrapy` 里的"以 AGENTS.md
  「技术栈 > 爬虫」为唯一权威"、目录表里的"口径见「技术栈 > Cloudflare Worker」工程约定"。
  正文里对模板决策的引用(如 Worker 一节的"取舍见 docs/decisions/t0013")改为写明是模板仓
  ai-workflow-template 的决策文件——skill 单独安装时不带这些文件。〔采纳 plan 评审第 01 轮
  A-02〕
- **跨栈指代改为自含**:下游是按名单独安装的,一份规范不能依赖另一份。「爬虫」里的"同后端"
  类表述,把被指代的内容(后端表的 pytest、ruff 两行)复制进 stack-scrapy,不留悬空指代。
- **模板注释**:原 `<!-- TEMPLATE: … -->` 是给"裁剪模板"的人看的,迁入后不再适用,删除。

`SKILL.md` frontmatter:`name`(与目录同名)、`description`(一句话说清是什么栈、何时使用)、
`metadata.version: "1.0.0"`。

每个 skill 自带 `CHANGELOG.md`,首条 `1.0.0 - 2026-12-02`:自 ai-workflow-template 1.6.0 原样
迁入,规范内容未变。

`skills/README.md` 写清:

- 这个目录是什么、为什么放顶层(Claude Code 只发现 `.claude/skills/`、Codex 只发现
  `.agents/skills/`,放这里不会被任何项目默认加载)。
- 下游安装与更新的命令(与实测一致):安装
  `npx skills add senjianlu/ai-workflow-template --skill <名> --agent claude-code codex -y`;
  更新 `npx skills update -p -y`;务必带 `--skill`(不带时 `--list` 会连本仓的 `rawf-*` 一起
  列出);装好后把 `.agents/skills/`、`.claude/skills/<名>` 链接、`skills-lock.json` 一并入库。
- 版本规则:每个 skill 独立的 SemVer,记在 frontmatter 与目录内 CHANGELOG;MAJOR = 已合规的
  存量仓变成不合规,MINOR = 只约束新代码的新增条款,PATCH = 措辞;推到 master 即生效,不打
  tag,与 `TEMPLATE-VERSION` 无关。
- 一个 skill 的固定构成:`SKILL.md`、`review-focus.md`、`CHANGELOG.md`;`references/`、
  `scripts/` 按需。
- 本仓改 `skills/` 的流程:Markdown 内容属于 CLAUDE.md 既有的"纯文档"例外(先向用户声明,
  可不走 rawf);脚本属于代码,走 rawf。**这一条是对既有例外条款的适用说明,需用户在确认本
  方案时一并认可。**

### 3. 评审关注点的接缝

固定两个读取位置,都是"存在才读":

| 位置 | 归属 | 说明 |
|---|---|---|
| `.agents/skills/*/review-focus.md` | 栈规范 skill 自带,随安装落入下游 | 该栈通用的代码级反模式 |
| `docs/review-focus.md` | 项目自有,可无 | 本项目特有的关注点;栈规范是项目本地 skill(不在 `.agents/skills/` 下)的,也写在这里 |

落点:

- `review-standards.md`「技术栈评审关注点」:四条栈条目换成上表的说明,并写明"关注点只提示往
  哪里看,问题是否成立、严重度如何仍按本文件其余各节判定;两处都不存在则跳过本项"。小节标题
  保留(`prompts/review.md` 与历史 CHANGELOG 都按这个名字引用)。
- `prompts/review.md` 第 41 ~ 42 行:改为"并对照技术栈评审关注点(来源见 review-standards.md
  同名小节:`.agents/skills/*/review-focus.md` 与 `docs/review-focus.md`,存在才读)"。
- `prompts/plan-review.md` 第 24、53 行:"既有约定"的列举加上"已安装的栈规范 skill
  (`.agents/skills/*/SKILL.md`)"。

取舍——为什么不改脚本:评审者运行在只读沙箱里直审仓库,两处文件它都读得到;指令现在就要求
"评审前先完整阅读 review-standards.md",新的读取要求与之同一信任级别。由脚本把文件内容拼进
指令更确定,但要动 review.sh 的指令组装、受 100000 字节上限约束,还要配夹具测试;先用文字
约定,出现"评审者没读"的实例再升级(记入 t0017 的被否备选与风险)。

文件名 `review-focus.md` 与读取位置是工作流这一侧的约定,改它算模板变更、记模板 CHANGELOG;
文件内容归各 skill 与各项目。

### 4. 版本与发布口径

- 模板发 **1.7.0**(MINOR):hook 行为、评审 schema、产物命名、流程步骤都没变;下游要做的事
  (把自改的关注点挪到新位置)写进升级指引,条目开头加一段「升级提示」。
- README「版本与升级」分级表 MINOR 一行的"新标准栈、新 skill、新评审关注点"改为不含栈的
  表述(栈规范不再随模板发版)。
- CHANGELOG 头部归类行:`.agents/skills/`、`skills-lock.json` 从"需人工合并"移到"项目自有"
  (模板从未分发过其中内容,今后由下游用 skills CLI 自己管);另加一行说明顶层 `skills/` 不属
  任何受管类别、各 skill 独立版本。README 的升级 diff 命令同步去掉这两个路径。
- `[1.7.0]` 升级指引要点:
  - 可整体替换 `.ai-workflow/`:**替换前**把自己在 review-standards.md「技术栈评审关注点」里的
    内容**全部**挪到 `docs/review-focus.md`。其中栈通用的条目,只有在对应的栈规范 skill 已经
    装好、且其 `review-focus.md` 确实覆盖了该条之后,才从 `docs/review-focus.md` 里删去;不装
    栈规范 skill 的项目一条都不删。此后 review-standards.md 不再有项目自改小节。
    〔采纳 plan 评审第 01 轮 R-01〕
  - `.claude/skills/`:仓里若还留着 `rawf-stack-scrapy`,删除(模板不再分发)。项目自建的栈
    skill 不受影响。
  - 需人工合并 `AGENTS.md`:模板删掉了栈内容;下游保留自己现有的「技术栈」即可,想改用栈
    规范 skill 的按 README「栈规范 skills」安装后把该节缩成指针。
  - 新建项目:删除随模板带来的顶层 `skills/`。

### 5. README

- 「开新项目」:第 3 步清理清单加"删除顶层 `skills/`";第 5 步的 `TEMPLATE:` 裁剪说明去掉
  "review-standards.md 评审关注点";第 6 步改为按「栈规范 skills」安装所需的栈;第 7 步改为
  "模板没有的栈,可在项目里自建 skill(不用 `rawf-` 前缀),其评审关注点写进
  `docs/review-focus.md`";第 8 步措辞随之调整。
- 「存量项目迁移」第 2 步:去掉"三处联动删除"(模板已无栈内容可删),改为"AGENTS.md「技术栈」
  按项目填写,需要的栈规范按「栈规范 skills」安装"。
- 「机制速览」加一条:技术栈评审关注点的两个读取位置。
- 新增「栈规范 skills」一节:是什么、与模板版本无关、安装 / 更新 / 还原命令、指向
  `skills/README.md`。

### 6. 决策回写

新增 `t0017-stack-standards-as-skills.md`,四段体例:

- 背景:栈内容随 AGENTS.md 分发导致的合并成本、下游版本分散与约定分叉、review-standards.md
  的项目自改小节、RPC / API 规范无处安放。
- 决定:顶层 `skills/`(新顶级目录,按 AGENTS.md"先记决策再开");`stack-` 命名;每个 skill
  独立版本;经 skills CLI 装入下游并入库;评审关注点两处读取位置与文件名约定;AGENTS.md
  「技术栈」改为项目自有占位;今后栈层面的取舍记在各 skill 的 CHANGELOG,不再新增 t 系列
  栈决策;t0013 第 3 条被取代。
- 被否备选:独立规范仓(用户不想再多维护仓库,且只有一人使用);与模板共用版本;Claude Code
  插件市场(Codex 评审看不到、不随仓库锁版本);继续放 `.claude/skills/`(默认加载并随模板
  分发);脚本层注入关注点。
- 影响:下游升级动作、新建项目多一步清理、`skills/` 改动的流程口径。

t0007、t0013 顶部各加一段注记(体例同 t0008 的"补充")。

### 7. 发布后要做的一次性验证(不属于本任务的用例)

内容推到 GitHub 之后,才能验证"以 `senjianlu/ai-workflow-template` 为来源"的安装与
`update`。本任务用本地路径来源验证安装(TC-04),GitHub 来源的 `update` 机制已用同样目录
布局的 `cloudflare/skills` 实测;推送后在临时目录补跑一次真实来源的 `add` 与 `update`,结果
写进汇报。

## 测试用例

测试脚本放 `assets/tests/run.sh`(用法 `bash run.sh tcNN`,每条断言打印 `[OK]` / `[FAIL]`,
全部成立 exit 0)。基线一律取 `git show v1.6.0:<路径>`。留证命令在仓库根执行:
`bash .ai-workflow/scripts/evidence.sh TC-NN -- bash .ai/2026-12-02/stack-standards-to-skills/assets/tests/run.sh tcNN`。
TC-04、TC-05 在项目外(`mktemp -d`)建临时目录,用 `npx --yes skills@1.9.1`,并设
`DISABLE_TELEMETRY=1 DO_NOT_TRACK=1`;前置条件是能访问 npm registry。

| 编号 | 档位 | 前置条件 | 步骤 | 预期结果 | 证据形态 |
|---|---|---|---|---|---|
| TC-01 | A | 基线:v1.6.0 的 AGENTS.md「技术栈」「目录约定」两节、`rawf-stack-scrapy/SKILL.md` 正文、review-standards.md「技术栈评审关注点」各条。白名单 `assets/tests/migration-allowlist.txt`,每行一个被改写或删除的原文单元加理由 | 把基线拆成单元:表格行按单元格拆,其余按行;跳过标题行、HTML 注释块、表格分隔行、空行;去掉列表与引用标记。每个单元按实现方案第 2 节的"来源与去向"表对应到它该去的文件(如「后端」→ `stack-fastapi/SKILL.md`;「部署」→ stack-next 与 stack-fastapi 两处都要有;"应用内"表按列对应;TypeScript 关注点 → stack-next 与 stack-worker 两份 `review-focus.md`;留在模板的 → 新 AGENTS.md),在**该去向文件**里判断,不把所有 skill 拼成一个语料。单元与文件内容都删去全部空白后做子串包含判断。另查自含:后端表 pytest、ruff 两行的各单元格在 `stack-scrapy/SKILL.md` 里能找到。〔采纳 plan 评审第 01 轮 A-01〕 | 不在白名单里的单元全部能在各自的去向文件中找到(缺失数为 0);白名单里的每一行都对应得上某个基线单元(没有失效条目);自含检查成立;输出各类计数 | `evidence.sh` 产出的 `evidence/TC-01.log` |
| TC-02 | A | 改后的工作区 | (1) 检查新 AGENTS.md;(2) 检查 `.claude/skills/`;(3) 检查 review-standards.md | (1) 没有 `### 前端`、`### 后端`、`### 爬虫`、`### Cloudflare Worker`、`### 部署` 标题,全文不含 `Next.js`、`FastAPI`、`Scrapy`、`wrangler`、`shadcn`;`## 技术栈`、`## 目录约定`、`## 通用硬规则`、`## Git 提交规范`、`## Skill 基线` 各恰好一次;"仓库根"表的 `apps/<name>/` 一行仍在。(2) `rawf-stack-scrapy` 目录不存在,四个 rawf 流程 skill 仍在。(3) 「技术栈评审关注点」小节含 `.agents/skills/*/review-focus.md` 与 `docs/review-focus.md`,不含 `Scrapy`、`FastAPI`、`TypeScript`、`Cloudflare Workers`;该小节标题之前的内容与基线逐字节相同 | `evidence/TC-02.log` |
| TC-03 | A | 改后的工作区 | 遍历 `skills/` | `skills/` 下恰有 `README.md` 与四个目录 `stack-worker`、`stack-next`、`stack-fastapi`、`stack-scrapy`;每个目录恰有 `SKILL.md`、`review-focus.md`、`CHANGELOG.md`;`SKILL.md` 首个 `---` 块里 `name` 等于目录名、`description` 非空、`metadata` 下 `version` 为 `1.0.0`;该目录的 CHANGELOG 有 `1.0.0` 条目;`review-focus.md` 非空;没有任何以 `rawf-` 开头的 skill 名 | `evidence/TC-03.log` |
| TC-04 | A | 临时目录 c1(空);源为本工作区根 | (1) `skills add <源> --list`;(2) `skills add <源> --skill stack-worker --agent claude-code codex -y`;(3) 再装 `stack-scrapy` | (1) 输出含四个 `stack-*` 名字。(2) 退出码 0;`.agents/skills/` 下只有 `stack-worker`,其内容与源目录 `diff -r` 无差异;`.claude/skills/stack-worker` 是指向 `../../.agents/skills/stack-worker` 的符号链接;`skills-lock.json` 的 `skills` 只有 `stack-worker` 一个键且带 `computedHash`;`.agents/skills/` 与 `.claude/skills/` 下没有 `rawf-*`。(3) 两个 skill 并存,锁文件两个键,`stack-worker` 的内容与哈希未变 | `evidence/TC-04.log` |
| TC-05 | A | 临时目录 c2(空);源同上 | (1) `skills add <源> --skill stack-nope --agent claude-code codex -y`;(2) 查看 TC-04 第 (1) 步同样的 `--list` 输出 | (1) 退出码非 0,输出含 `SKILLS_NO_MATCHING_SKILLS`;c2 下没有 `.agents/`、`.claude/`、`skills-lock.json`。(2) `--list` 输出同时含 `rawf-plan`(印证 README 里"务必带 `--skill`"的提醒) | `evidence/TC-05.log` |
| TC-06 | A | 改后的工作区 | 检查两份评审指令 | `prompts/review.md` 含 `.agents/skills/*/review-focus.md` 与 `docs/review-focus.md`;`prompts/plan-review.md` 的 convention 表行与全量评审第 4 维度两处都含 `.agents/skills/`;两份指令各自的 `{{…}}` 占位符(名字与出现次数)与基线完全相同;`review.md` 字节数小于 100000 | `evidence/TC-06.log` |
| TC-07 | A | 上一任务的脚本测试 `.ai/2026-11-24/snapshot-excludes-prompt-limit/assets/tests/run.sh`(夹具会拷入当前的 `.ai-workflow/`,codex 用桩)。基线上 tc01、tc02、tc03、tc04、tc06 通过;tc05 是钉死 1.5.1 版本号的文档检查,基线上已不通过,不纳入 | 依次跑 tc01、tc02、tc03、tc04、tc06 | 五条都 exit 0(改了评审指令与评审标准后,两个评审脚本的行为无回归) | `evidence/TC-07.log` |
| TC-08 | A | 改后的工作区 | 检查发版与文档 | `TEMPLATE-VERSION` 为 `version: 1.7.0`;CHANGELOG 有 `## [1.7.0]`、排在 `[1.6.0]` 之前、含 `### 升级指引`;头部归类行里 `.agents/skills/` 与 `skills-lock.json` 出现在"项目自有"一行、不在"需人工合并"一行;README 不含 `rawf-stack-`,有 `## 栈规范 skills` 一节且含 `npx skills add senjianlu/ai-workflow-template --skill`,「开新项目」第 3 步提到删除 `skills/`,升级 diff 命令不含 `skills-lock.json`;`docs/decisions/t0017-stack-standards-as-skills.md` 存在;t0007、t0013 含 `t0017`;`docs/README.md` 含 `review-focus.md` | `evidence/TC-08.log` |

## 风险与回滚

- **关注点靠评审者自己去读**:接缝是指令层的文字约定,评审者不读就等于没有关注点。与"评审前
  先完整阅读 review-standards.md"同一信任级别;若出现没读的实例,再改为脚本注入(已列非目标
  第 4 条)。
- **以本仓为 GitHub 来源的安装与更新,推送前验证不了**:本任务只能用本地路径来源验证安装;
  GitHub 来源的机制已用同布局的公开仓实测。推送后补一次真实验证(实现方案第 7 节)。
- **skills CLI 是第三方工具**:命令名(尤其 `experimental_install`)可能变。下游入库的是规范
  文件本身,运行时不依赖 CLI;CLI 不可用时,把 `skills/<名>/` 整个目录拷进下游的
  `.agents/skills/` 并建链接即可。README 写明实测版本 1.9.1。
- **下游升级时漏挪关注点**:整体替换 `.ai-workflow/` 后,原先写在 review-standards.md 里的
  项目自改条目会丢。升级指引把"替换前先挪"放在第一条,条目开头另有「升级提示」。
- **新建项目忘了删顶层 `skills/`**:留下的副本不会被任何工具加载,只是会过期。
- **`--list` 会列出本仓的 `rawf-*`**:不带 `--skill` 交互安装时可能误选;`skills/README.md` 与
  README 都写明务必带 `--skill`。
- **本仓自身的评审**:本仓没有 `.agents/skills/`,也不建 `docs/review-focus.md`,改后本仓评审
  走"两处都不存在则跳过"。
- **回滚**:`git revert` 本次提交即恢复 1.6.0 的正文;无数据迁移。已按新方式安装了栈规范的
  下游不受回滚影响(它们持有的是入库副本)。

<!-- 过程产物落点:A 档证据由 evidence.sh 落任务目录 evidence/,其它体量
     较大的验证证据(日志、截图)同放 evidence/;引用素材(Design 稿、参考图)
     放 assets/;二者须在评审前落盘。 -->
