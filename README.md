<p align="center">
  <img src="./logo.svg" alt="ai-workflow-template logo" width="240">
</p>

# ai-workflow-template

一个 AI 编码 CLI 做开发、另一个 CLI 做交叉评审的 AI 工作流模板(rawf)。工作流不
绑定某个 CLI:任何 AI 编码工具进入仓库都读同一份规则、走同一套流程;默认由
Claude Code 与 OpenAI Codex 互为开发方与评审方。方案与评审全程文件留痕,评审结论由
脚本推导。常规流程由用户确认方案和提交，范围争议等例外交用户裁决。

## 依赖

- 两个 AI 编码 CLI,**开发方与评审方不是同一个**:开发方是 Codex 时由 Claude 评审,
  其它情况(Claude Code 或任何别的 CLI 做开发)由 Codex 评审;用户可以按阶段点名
  评审方。评审方目前只支持这两个:
  - OpenAI Codex CLI:需已 `codex login`,版本需支持 `codex exec --output-schema`
    与 `--json`
  - Claude Code:充当评审方时需支持 `claude -p` 的 `--json-schema`、`--safe-mode`、
    `--tools` 与 `--output-format stream-json`(按 2.1.348 实测)
- jq(评审结论解析与渲染用)
- Linux 的 util-linux(flock、setsid)与 procps(pgrep):评审脚本的锁与看门狗依赖
  它们,缺失时明确报错退出
- cordee(可选,管理本机多个账号的命令行工具):装了,开发 AI 就在每次发起评审前
  用它查询评审方 CLI 的账号、按额度选一个;不装没有任何影响。按 0.7.1 的接口
  核对过,具体命令以 cordee 自带的说明为准

## 工作流

```
方案(rawf-plan)→ plan 评审 → 【人工确认方案】→ 实现(rawf-implement)→ 实现评审(rawf-review)
  → 先处理需要用户裁决的事项，再按结论分流
  → fail 时修复，已裁决的范围回退可同轮执行
  → pass 后收尾(rawf-report)→ 【人工确认提交】→ 任务关闭
```

实现评审默认最多 3 轮，用户可明确放宽。架构与关键决策文档随实现送审。
收尾只读核对，发现必要缺口或用户裁决要求改动时开新轮。

规则分三层,各写一处:

| 位置 | 内容 |
|---|---|
| `AGENTS.md` | 通用硬规则和项目明确约定，`CLAUDE.md` 只有一行 `@AGENTS.md` |
| `.ai-workflow/workflow.md` | 流程正文:何时走 rawf、发起评审、评审方与评审账号、异常处置、何时找用户 |
| `.agents/skills/rawf-*` | 四个阶段各自的步骤;Claude Code 经 `.claude/skills/` 下的符号链接发现 |

产物:.ai/<yyyy-mm-dd>/<task-slug>/ 下的 plan.md、
plan-review-round-NN-<pass|fail>.md、implementation-round-NN.md、
review-round-NN-<pass|fail>.md、summary.md,全部随代码提交;运行时状态
.ai/.current-task 不入库。

## 开新项目

1. GitHub 上 Use this template,克隆到本地
2. 在 `.ai-workflow/TEMPLATE-VERSION` 填写 adopted 采用日期(新建
   项目内容即模板全量,天然处于基线)
3. 清理模板带来的项目自有文件(创建后即与模板脱钩,模板升级不再触碰):
   `CHANGELOG.md` 重置为项目自己的版本历史;`logo.svg` 替换或删除,并同步
   处理本文件顶部对它的引用;删除 `.ai/` 下模板带来的任务目录(模板历史在
   模板仓可查)。删除模板专用的 `scripts/rawf-tests/`，保留自己的其他脚本。删除顶层 `skills/`(栈规范的源目录,只在模板仓维护,用到的栈
   按第 6 步安装)。`docs/decisions/` 里的 `t` 系列(模板决策)保留,项目决策用
   纯数字、自 0001 起编
4. 启用提交约束(每克隆一次):`git config core.hooksPath .githooks
   && git config commit.template .gitmessage`
5. 全局搜索 `TEMPLATE:`,按各处注释裁剪或填写(AGENTS.md 技术栈与 Skill
   基线、docs/ 骨架)。把项目约定放进根 AGENTS.md 的「本项目的工作流约定」，保留
   该节与通用规则在技术栈之前。建议控制在 24–28 KiB 以内，细节放到 docs 并给出入口。
   [Codex 项目指令](https://developers.openai.com/codex/guides/agents-md)默认合计 32 KiB，
   两个评审入口只对超出该值的根文件给出警告
6. 安装栈规范:按「栈规范 skills」一节安装本项目用到的栈(入库
   `.agents/skills/` + skills-lock.json),并在 AGENTS.md「技术栈」写指针;
   其它项目内建 skill 同样入库,每机自装的记入 AGENTS.md「Skill 基线」清单
7. 模板没有的栈:可在项目里自建栈 skill(不用 `rawf-` 前缀;SKILL.md 写
   初始化、编码与测试约定),该栈的评审关注点写进 `docs/review-focus.md`。
   .github/workflows/ 为空目录,按需添加 CI
8. 生成应用骨架(栈规范有"初始化"一节的,按其执行),架构
   落入 docs/architecture/;其中 README.md 只做汇总和导航,细节下沉
   到同目录其他文件
9. 在任一 AI 编码 CLI 里开会话,说出第一个任务:它按 AGENTS.md 走 rawf,从方案
   阶段(rawf-plan)开始

## 存量项目迁移

把既有项目切到本模板时分层处理,顺序不可倒:

1. **迁知识层(逐条搬家,不可随文件替换丢弃)**:老 CLAUDE.md 里的
   已确认决策、硬约束、现状描述,先搬入 docs/architecture/ 与
   docs/decisions/;老项目已有 docs/ 的,模板骨架并入而非覆盖。
2. **换工作流层(可整体替换)**:拷入 .ai-workflow/、`.agents/skills/rawf-*`、
   .githooks/、.gitmessage,并在 `.claude/skills/` 下建四个指向它们的相对符号链接
   (建链接:`ln -s ../../.agents/skills/rawf-plan .claude/skills/rawf-plan`,其余三个同理);
   CLAUDE.md 换为模板版(只有一行 `@AGENTS.md`),老 CLAUDE.md 里仍要保留的项目
   规则并入 AGENTS.md;AGENTS.md 按模板结构重写。模板正文不含技术栈:AGENTS.md
   「技术栈」按本项目实际填写,用到的栈规范按「栈规范 skills」安装,项目特有的评审
   关注点写进 `docs/review-focus.md`;模板仓顶层的 `skills/` 不要拷进来。退役旧的
   代理治理文档(如 docs/agent-governance/)与旧 AGENTS.md 中的角色/流程章节;历史
   阶段产物(如 docs/phases/)原样保留。
3. **版本认领(基线对齐前不得写版本)**:既有(无版本记录的)项目必须先完成对
   **所采用的那个模板版本**的全量基线对齐——工作流层(可整体替换类)整体拷入 +
   需人工合并类逐文件对照模板核对——之后才可在 `.ai-workflow/TEMPLATE-VERSION`
   写入 version 与 adopted;对齐完成前 version 一律记 `unknown`,升级继续走全量
   比较,**不得直接认领**某个版本(对照物取模板克隆里该版本的 checkout,见「版本与
   升级」)。
4. **前置依赖**:见「依赖」;并执行「开新项目」第 4 步的两条 git config。
5. **提交规范衔接**:模板规范是 Conventional Commits 的超集,存量
   历史无需改写;此后新提交按 AGENTS.md 执行。

## 机制速览

- **机器强制只在三个脚本里,对任何 CLI 一样生效**:`plan-review.sh`、`review.sh`
  (评审与结论推导)、`evidence-check.sh`(证据核验)。没有 hook:方案确认前不动手、
  每轮实现都送审这类纪律写在 AGENTS.md 与 workflow.md 里,由开发 AI 遵守
  (docs/decisions/t0019、t0020)
- 评审方由脚本按 plan.md 决定:本阶段写了 `plan_reviewer` / `impl_reviewer`(用户
  点名)就用它;否则按 `developer`——`codex` 由 `claude` 评审,其它由 `codex` 评审。
  `developer` 写错或留空、评审方 CLI 不在本机时脚本拒绝启动,不换评审方、不让
  开发方自审;`plan-review.sh __reviewer` / `review.sh __reviewer` 只打印将使用的
  评审方
- 两个评审方适配在 `.ai-workflow/scripts/reviewer-lib.sh`:Codex 用
  `codex exec --json --sandbox read-only --output-schema`;Claude 用
  `claude -p --safe-mode --tools "Read,Grep,Glob" --json-schema`(不加载项目的
  hook、skill 与 CLAUDE.md,只有读取与检索工具)。两者的 stdin 都接 /dev/null,
  事件流作进度信号,静默 15 分钟 / 总时长 60 分钟的看门狗按会话终止评审方并 exit 3
  (环境变量 RAWF_REVIEW_IDLE_SECONDS / RAWF_REVIEW_MAX_SECONDS 可调);互斥锁为
  flock 文件,随进程退出自动释放(docs/decisions/t0009)
- **评审只拦产品缺陷,结论由脚本推导**——评审者不自报 pass/fail,脚本先校验输出
  结构,再按问题的文件路径归类,把指向测试、任务记录、文档或写不出失败场景的问题
  降为建议,余下有 blocker/major 即 fail(docs/decisions/t0015);JSON 渲染为评审
  文件,文件头记录本轮的评审方与模型;同轮已有评审文件则拒绝重评(历史只增不改)
- 评审以只读方式直审原仓库(无副本,零复制开销;见 docs/decisions/t0005);已跟踪
  文件相对 HEAD 的 diff 由 review.sh 写成文件交给评审者,评审者不需要 shell。
  评审者不运行任何测试,也不核证据(档位制见 docs/decisions/t0006):A 档证据由
  evidence.sh 包住命令产出 rawf-evidence v1 文件(命令 + 完整输出 + 退出码),以
  exit 0 表示用例通过;review.sh 启动前先跑 evidence-check.sh 以 plan 用例表为基准
  机器核验——记录与用例逐条对应、结果为 pass、A 档证据完整且归属本用例且退出码为
  0、B/C 档证据栏非空,不通过直接拒绝启动并开出补交清单(不消耗评审轮次);命令
  是否真的验证了用例、用例是否充分由开发侧自证(docs/decisions/t0010、t0015);
  完整性哈希(含未跟踪文件内容/类型/可执行位)保留为双保险,评审期间主工作区被
  动过即判评审无效
- 架构与决策文档在实现轮送审，收尾只读核对。需要裁决时先交用户，明确要求的范围
  回退可以和阻断问题同轮修复。触发来源写入实现记录，受影响的用例重新留证。
- 修复轮核对阻断项和本轮变化。review.sh 每轮保存所审改动的清单与内容快照,第 2 轮起生成轮间
  差异并注入指令;评审者先核验上一轮的阻断问题,再审本轮变化,与本轮变化无关的
  新发现只收 blocker、其余至多 minor
- **每个任务都跑 plan 评审**,只拦设计错误,分轮进行:第 1 轮全量评审(设计层问题
  一次列全,调查按需),第 2 轮起核验评审(只核上一轮阻断问题与修订部分,未修订
  部分只有 plan-blocker 可阻断);验收与用例表方面的意见是建议,不阻断;脚本每轮
  快照 plan.md 并注入修订 diff(超过 16 KiB 时落盘,指令里只给路径),评审期间
  plan.md 被改则本轮作废;默认上限 3 轮;major 按"留到实现阶段是否返工"判定
  (docs/decisions/t0012、t0015、t0020)
- 评审模型缺省用评审方 CLI 自身配置的默认值;用户点名时在任务 plan.md frontmatter
  写 `plan_review_model` / `plan_review_effort`(plan 评审)或 `impl_review_model` /
  `impl_review_effort`(实现评审),脚本按评审方翻译成参数(Codex:`-m` 与
  `-c model_reasoning_effort`;Claude:`--model` 与 `--effort`);字段只在用户明确
  点名时写入,只对该任务有效(docs/decisions/t0016)
- 评审账号由开发 AI 选、经环境变量传给脚本:本机装有 cordee 时,每次发起评审前
  用它查询评审方 CLI 的账号(多于一个时先刷新额度),选额度合适的那个;选中托管
  账号就把它的登录目录设在启动评审脚本的那条命令上(`CODEX_HOME` 或
  `CLAUDE_CONFIG_DIR`),选中原生账号、只有原生账号、cordee 出错或没装就直接运行
  脚本。cordee 只用于查询与刷新;两个评审脚本不含 cordee 逻辑,原样继承环境,
  环境里有上述变量时只回显"使用了调用方指定的登录目录",不打印目录。规则全文在
  workflow.md「选评审账号」，包括本次任务的别名或额度窗口偏好（t0021、t0022）
- 非阻断意见由开发 AI 自决:评审文件的 minor、「测试缺口」「建议」与降级条目不计入
  pass/fail、不触发修复轮、不逐条记账;需要回看全部轮次时用
  `plan-review.sh __minors` / `review.sh __minors`
- 范围自省不量化、只提醒:plan 必填「需求原文」「非目标」;实现中要增减已确认的
  范围须先问用户,其余偏差在实现记录记一行,范围外的顺手项记入「后续事项」;两级
  评审各有一个固定的范围核对问题,只列需要用户裁决的条目,单列「范围核对」节、
  不计入 pass/fail(docs/decisions/t0011)
- 严重度定义唯一权威在 .ai-workflow/review-standards.md;评审输出契约在
  .ai-workflow/schemas/ 与 prompts/ 的字段语义说明(二者与脚本的解析/渲染逻辑绑定
  演化)
- 技术栈评审关注点不写在 review-standards.md 里:评审者从
  `.agents/skills/*/review-focus.md`(已安装的栈规范 skill 自带)与
  `docs/review-focus.md`(项目自有,可无)读取,存在才读;plan 评审把已安装的
  栈规范一并视为既有约定(docs/decisions/t0017)

## 栈规范 skills

模板正文不含任何技术栈内容。各技术栈"怎么写"的规范放在本仓顶层 `skills/`,每个
子目录是一个 Agent Skills 格式的 skill,由用到它的项目按名安装(取舍见
docs/decisions/t0017):

| skill | 适用 |
|---|---|
| `stack-worker` | Cloudflare Worker 应用 |
| `stack-next` | Next.js 前端应用 |
| `stack-fastapi` | Python / FastAPI 后端应用 |
| `stack-scrapy` | Scrapy 爬虫应用 |

在**用它的项目**根目录执行(skills CLI 1.9.1 实测):

```bash
npx skills add senjianlu/ai-workflow-template --skill stack-worker --agent claude-code codex -y
npx skills update -p -y                                # 跟进本仓 master 上的更新
npx skills experimental_install -a claude-code codex   # 新克隆后按 skills-lock.json 还原
```

- 务必带 `--skill`:不带时会把本仓的 `rawf-*` 流程 skill 也一并列出来。
- 安装结果是 `.agents/skills/<名>/`、符号链接 `.claude/skills/<名>` 与
  `skills-lock.json`,三样都入库;随后在 AGENTS.md「技术栈」写一行指针。
- 栈规范与模板**各自有版本**:每个 skill 的版本记在它的 `SKILL.md` 与目录内
  `CHANGELOG.md`,推到 master 即生效、不打 tag;`TEMPLATE-VERSION` 与下文的升级
  流程都不涉及它们。
- 顶层 `skills/` 不会被任何工具默认加载(Claude Code 只发现 `.claude/skills/`,
  Codex 只发现 `.agents/skills/`);从模板新建的项目按「开新项目」第 3 步删掉它。

目录构成、版本规则与本仓的修改流程见模板仓的
[skills/README.md](https://github.com/senjianlu/ai-workflow-template/blob/master/skills/README.md)。

## 版本与升级

模板按 [SemVer](https://semver.org/lang/zh-CN/) 发版,版本语义按
**闸门兼容性**分级:

| 位 | 触发条件 |
|---|---|
| MAJOR | 闸门协议不兼容变更:评审脚本行为、评审 schema/产物命名、流程步骤 |
| MINOR | 向后兼容的新增能力:新的流程 skill、脚本与评审的新增能力 |
| PATCH | 向后兼容的缺陷修复(含脚本的 bug fix 与文案修正) |

**维护者裁量**:上表是默认分级。闸门协议有不兼容变更,但 consumer 收尾在途
任务后、按该版升级指引完成常规升级(整体替换与人工合并)即可继续使用,
不需要迁移存量任务产物或项目自有内容的,维护者可裁定按 MINOR 发布;该版
CHANGELOG 条目开头必须有「不兼容提示」,写明不兼容之处与升级前提。先例:1.5.0。

**发布纪律**:发版提交须同步更新 CHANGELOG.md 与
`.ai-workflow/TEMPLATE-VERSION`,随后打 `v<版本>` tag 并创建同名
GitHub Release(notes 取 CHANGELOG 对应条目)。受管文件(AGENTS.md 等)
点名的参考仓,发版时须已推送到远端,且被引用的内容可在远端复核;不满足
的不点名。

### 升级流程

从项目的 `.ai-workflow/TEMPLATE-VERSION` 取旧版。版本未知时先按「存量项目迁移」
做全量对齐。项目与模板的 Git 历史独立。请在**单独的模板克隆**运行下列命令，
不向项目添加模板 remote 或标签。示例用已有的两个版本，实操时换成目标标签。

```bash
git clone https://github.com/senjianlu/ai-workflow-template /tmp/awt
cd /tmp/awt
OLD=v1.8.1 NEW=v2.0.0
git checkout --detach "$NEW"
# 两次比较都把重命名拆成删除和新增，避免同内容的占位文件被误配。
git diff --name-status --no-renames "$OLD" "$NEW"
# 聚焦工作流与会影响项目的参考文件，跨 1.x 时也包含旧占位文件。
git diff --name-status --no-renames "$OLD" "$NEW" -- .ai-workflow .agents/skills .claude \
  .codex .githooks .gitmessage 'docs/decisions/t*' docs/decisions/README.md \
  CLAUDE.md AGENTS.md README.md docs/README.md .gitignore
# 清点新版全树。ls-tree 先按目录取文件，再过滤模板决策。
git ls-tree -r --name-only "$NEW"
git ls-tree -r --name-only "$NEW" -- docs/decisions/ | grep -E '^docs/decisions/t[0-9]{4}-.*\.md$'
```

1. 通读跨过的各版 CHANGELOG「升级指引」。全树逐项归类，按全量差异另核删除与可能的重命名。
   参考文件有差异不一定要带入。检查项目工作区，把整体替换项和 `git show "$OLD:路径"`
   对照，链接比较目标。已分叉的逐项决定跟随上游还是保留差异，记录决定。
2. 按下表处理。有模板删除项时先核对项目所有权，不能整目录覆盖本地设置或自有 skill。
   保留项目的 `adopted` 等采用记录，用 `version` 记模板版本，在升级决策记新标签和提交。
3. 在模板克隆用匹配目标版本的套件验证项目，再完成项目自有测试。续做在途任务时
   按工作流核对 `developer`。不要给归档或中止任务批量补字段。

| 归属 | 默认做法 |
|---|---|
| 整体替换 | `.ai-workflow/`、四个流程 skill 与四个相对链接、`.githooks/`、`.gitmessage`、模板决策 `tNNNN-*.md`。合并版本采用记录，重放已确认的 `review.sh` 路径清单定制 |
| 人工合并 | AGENTS.md、CLAUDE.md、README.md、docs/README.md、docs/decisions/README.md、.gitignore。保留项目约定和决策索引 |
| 项目自有 | 项目的历史任务、纯数字决策、架构正文、业务文档、CHANGELOG、logo、CI、应用配置、其他 skill 和锁文件。模板变动仅供参考 |
| 模板专用 | 顶层 `skills/` 及 `scripts/rawf-tests/`。从模板克隆使用，升级不拷进项目 |

### 跨项目回归

自 2.1.0 起，在对应版本的模板克隆对**受信任**的本地目标执行。只运行本节时不需要
添加任何 Git remote。Linux 上另需 Python 3.9+，使用标准库。保留模板克隆中已入库的
历史测试资产，目标项目不用拷贝或改写它们。

```bash
bash scripts/rawf-tests/run.sh --project /path/to/project
```

默认执行结构检查和离线桩回归。可加 `--structure` 或 `--offline` 单独运行。
套件只读检查项目，在临时目录中执行目标的工作流脚本，不提供恶意代码沙箱。
返回非零表示检查失败。离线基线按模板缺省的路径分类和忽略规则设计，项目有意
改过清单时，逐项核对失败原因并另做项目验收。

仅在明确需要真实端到端测试时加 `--live claude` 或 `--live codex`，
可同时传 `--model`、`--effort`。先按 workflow.md 选好评审身份。
这会在合成任务上各调用一次真实的方案和实现评审，使用登录态并消耗额度。
成功指评审文件发布且结论与退出状态一致，含评审结论为 fail 的情况。详见
[套件说明](scripts/rawf-tests/README.md)。

## 已知限制

- 没有机器闸拦"方案确认前动手"与"实现后不送审":这两条靠 AGENTS.md 硬规则与
  开发 AI 自觉,任务目录里的评审文件留有审计痕迹(取舍见 docs/decisions/t0020)
- Claude 充当评审方时,只读靠工具裁剪(只给 Read、Grep、Glob)而不是操作系统沙箱。
  兜底的核对分阶段不同:实现评审前后各核对一次工作区(清单与指纹),plan 评审只
  核对 plan.md 与本轮快照;核对不一致的那一轮作废
- 评审方只支持 Codex 与 Claude;开发方不限
- `.claude/skills/rawf-*` 是符号链接:不支持符号链接的环境(部分 Windows 克隆)里
  Claude Code 发现不了这四个 skill,直接读 `.agents/skills/rawf-*/SKILL.md`
- plan 的 approved 状态由开发 AI 在用户确认后翻转,存在理论上的
  误翻可能(approved_at 留有审计痕迹)
- 评审者不复跑测试、不核证据,也不评价测试是否充分:机器只确认用例留了证
  且退出码为 0,测试质量依赖开发侧纪律与用户抽查;若出现证据造假或测试
  空转的案例,可新增决策引入抽查机制(取舍见 docs/decisions/t0005、t0015)
