# Changelog

本文件记录 ai-workflow-template 的版本历史,体例遵循
[Keep a Changelog](https://keepachangelog.com/zh-CN/1.1.0/),版本号遵循
[SemVer](https://semver.org/lang/zh-CN/)(语义分级规则见 README
「版本与升级」)。

受管路径归类(每个版本条目的升级指引按此标注文件所属类别):

- 可整体替换:.ai-workflow/、.agents/skills/rawf-*、.claude/skills/rawf-*(指向前者的四个符号链接)、.githooks/、.gitmessage、docs/decisions/t*.md
- 需人工合并：AGENTS.md、CLAUDE.md、README.md、docs/README.md、docs/decisions/README.md、.gitignore
- 项目自有,创建后即脱钩:CHANGELOG.md、logo.svg、.ai/ 下的任务目录、docs/decisions/ 纯数字系列(NNNN-*.md)、.agents/skills/、skills-lock.json
- 模板专用：scripts/rawf-tests/（跨项目回归入口）、顶层 skills/(栈规范的源目录,各 skill 独立版本,由项目用 skills CLI 按名安装,见 README「栈规范 skills」)

(需人工合并的原因:AGENTS.md、CLAUDE.md、README.md consumer 已按项目裁剪;
docs/decisions/README.md 里 consumer 维护着自己的决策索引。
项目自有类随 Use this template 带入,新建项目按 README「开新项目」第 3 步
重置或清理,此后模板升级不触碰;其中 .agents/skills/ 与 skills-lock.json 是项目
内建 skill 目录及其内容哈希锁,由项目用 skills CLI 自己管理(1.7.0 起归入此类,
此前列在"需人工合并");唯一的例外是其中的 `rawf-*`——2.0.0 起模板的四个流程 skill
放在 `.agents/skills/rawf-*`,归"可整体替换",不入 skills-lock.json。2.0.0 起模板
不再分发 .claude/hooks/、.claude/settings.json 与 .claude/skills/cordee-codex(1.x 的
条目里它们列在"可整体替换");.claude/ 下的 settings.json 与 settings.local.json 现在
都是项目或本机自己的,不受管。)

每个版本条目必须含「升级指引」小节,逐文件标注归类与迁移动作。

## [2.1.0] - 2026-12-16

**不兼容提示**：涉及架构或关键决策的文档须在实现轮送审前写回，收尾只读核对。
plan 的受管字段重复、Claude 非空事件行损坏时拒绝评审。按维护者裁量以 MINOR
发布，旧证据、评审和项目自有内容无需迁移。先收尾在途任务，或在续做时检查
当前 plan 的字段及文档状态。

### Added

- 根 AGENTS.md 预留项目工作流约定。提交和推送默认分别授权。模板不绑定任何
  项目的发布方式。评审启动前提醒根文件超过 Codex 默认合并预算的风险。
- 模板专用 `scripts/rawf-tests/` 从匹配版本的模板克隆验证目标项目，默认全程离线。
- 任务中可表达评审账号别名或额度窗口偏好，不改变指定身份和重试限制。

### Changed

- 先处理用户裁决再决定下一轮。已明确要求的范围回退可与阻断项同轮修复。
  收尾发现必要文档缺口则开新轮。实现记录写明触发来源，沿用原用例和证据约定。

### Fixed

- 四个脚本入口统一物理路径处理，覆盖带连字符的相对路径、符号链接和 CDPATH。
  两级评审、评审方查询与证据核验拒绝重复的受管字段，保留旧任务的缺字段兼容。
- Claude 事件流损坏时不再沿用较早结果。校正 t0016 的评审文件头说明和升级比较命令。

### 升级指引

1. **整体替换** `.ai-workflow/`。改动包括四个入口、reviewer-lib.sh、新增的
   rawf-lib.sh、workflow.md、review-standards.md、两份评审提示词、implementation-round.md
   和 TEMPLATE-VERSION。保留项目采用字段与确认过的路径清单定制。其他模板及 schema 未变。
2. **整体替换** `.agents/skills/` 下的 rawf-plan、rawf-implement、rawf-review、rawf-report
   四个 SKILL.md，核对原四个相对链接。更新 t0016、t0019、t0020、t0021，引入 t0022、t0023。
3. **人工合并** AGENTS.md、README.md、docs/README.md、docs/decisions/README.md。
   保留项目约定，将通用硬规则和项目差异置于技术栈之前。逐项核对定制 skill，
   已由新规则覆盖的差异可撤销。CLAUDE.md、.gitignore 无变化。
4. **模板专用** `scripts/rawf-tests/` 的 run.sh、suite.py、README.md 只在模板克隆使用。
   按 README「跨项目回归」验证。CHANGELOG.md 和任务历史不随升级覆盖项目内容。

## [2.0.0] - 2026-12-16

**不兼容提示**:本版是闸门协议的不兼容变更,升级前先读完下面的升级指引。

- 工作流不再绑定 Claude Code:规则入口从 `CLAUDE.md` 移到 `AGENTS.md` 与新文件
  `.ai-workflow/workflow.md`,四个流程 skill 从 `.claude/skills/rawf-*` 移到
  `.agents/skills/rawf-*`(原位置改为符号链接)。
- 两个 hook(方案确认前拦写入、未评审拦结束回合)与模板的 `.claude/settings.json`
  取消,不再有机器闸拦这两件事,改由规则约束。
- plan.md 新增必填字段 `developer`;评审方由脚本按它决定,不再固定是 Codex。在途
  任务的 plan.md 没有这个字段时按 Codex 评审并提示补写;字段写了但留空或不合法时
  评审脚本拒绝启动。
- 每个 rawf 任务都跑 plan 评审(原先只有预计触及文件多的任务才跑)。
- 入库的 cordee skill 副本删除;cordee 的用法改为只查询与刷新。

### Added

- **任何 AI 编码 CLI 都可以做开发**(docs/decisions/t0019)。AGENTS.md「rawf 工作流」
  列硬规则,`.ai-workflow/workflow.md` 是流程正文(何时走 rawf、plan.md 字段、发起
  评审、评审方、选评审账号、结果与异常、评审意见、偏差、留证、何时找用户、各 CLI
  提示)。
- **评审方按开发方互换**。脚本读 plan.md:本阶段写了 `plan_reviewer` /
  `impl_reviewer`(用户点名)就用它;否则按 `developer`——`codex` 由 `claude` 评审,
  其它任何值由 `codex` 评审。评审方只支持 `codex` 与 `claude`;评审方 CLI 不在本机
  时脚本以 3 退出,不换评审方、不让开发方自审。
- **Claude 可以充当评审方**(`.ai-workflow/scripts/reviewer-lib.sh`,按 Claude Code
  2.1.348 实测):`claude -p --safe-mode --tools "Read,Grep,Glob" --permission-mode
  dontAsk --json-schema … --output-format stream-json --verbose
  --no-session-persistence`,不加载项目的 hook、skill 与 CLAUDE.md,只有读取与检索
  工具;看门狗、锁、结论推导与 Codex 评审方相同。
- 两个评审脚本新增 `__reviewer` 入口:只打印本阶段将使用的评审方,不启动评审、
  不生成文件。
- 实现评审把已跟踪文件相对 HEAD 的 diff 写成 `.review-raw-<NN>.head.diff`,在指令里
  给出路径,评审方不需要自己运行 git。
- 评审文件的标题下新增一行,记录本轮的评审方、模型与强度。
- 四个评审模型字段对 Claude 评审方生效(`--model`、`--effort`)。
- 决策 t0019(工作流与 CLI 解耦)、t0020(取消 hook 与裁剪)、t0021(cordee 只用于
  查询与刷新,取代 t0018)。

### Changed

- **评审账号的选法**(docs/decisions/t0021)。本机有 cordee 时,开发 AI 在每次启动
  评审脚本前用它查询评审方 CLI 的账号,多于一个时先刷新额度,按额度选一个;选中
  托管账号就把它的登录目录设在启动评审脚本的那条命令上(`CODEX_HOME` 或
  `CLAUDE_CONFIG_DIR`)。返回里只有原生账号、cordee 出错或没装时直接运行脚本。
  cordee 只用于查询与刷新;命令与字段不写进模板,以 cordee 自带的说明为准(按
  0.7.1 的接口核对过)。环境里已经有评审方 CLI 的登录目录变量或认证覆盖变量时
  不选号。
- 评审脚本在环境里有 `CODEX_HOME`(Codex 评审)或 `CLAUDE_CONFIG_DIR`(Claude 评审)
  时的回显,改为只说明"使用了调用方指定的登录目录",不再打印目录。
- `CLAUDE.md` 只剩一行 `@AGENTS.md`。
- 五个脚本的项目根覆盖变量改名为 `RAWF_PROJECT_DIR`;旧名 `CLAUDE_PROJECT_DIR` 保留
  为回退,两个都设时以新名为准,都不设时照旧取当前 git 仓库的根。两个评审脚本取到
  项目根后规范成物理绝对路径,覆盖值可以是相对路径(按运行脚本时的当前目录解析)、
  带末尾斜杠或经过符号链接;不设覆盖变量时行为不变。
- `plan-review.sh` 定位不到项目根或进不去时以 3 退出并说明原因(原先以 git 或 `cd`
  的退出码结束,可能与表示 fail 的 1 相同)。
- 四个流程 skill 重写为只含本阶段步骤的短文,跨阶段规则统一引用 workflow.md。
- 评审脚本的异常提示改为与 CLI 无关的写法:需要原样重跑的一律以「请重跑评审」
  结尾;评审方执行失败的提示指向本轮的事件流文件。
- 两份评审指令:首段写明评审会话不走开发流程;不再假定评审者有 shell;
  `scope_findings` 只列需要用户裁决的条目;已安装的栈规范不含 `rawf-*`。
- `review-standards.md`:评审动作边界改为"能否运行只读命令取决于评审方 CLI,标准
  不要求运行任何命令";建议与降级条目由开发 AI 自决、不逐条记账;机械性更正改为
  按意图执行并在偏差里记一行。
- 模板:plan 增加 `developer` 字段;实现记录只留本轮改动、修复对照、测试结果、与
  方案的偏差、后续事项;summary 只留改动、评审历程、范围与遗留事项。
- 偏差的处理:要增减已确认的范围、改变对外行为或推翻已确认约定的先问用户,其余
  记一行;收窄 / 替代 / 追加的三分类与「停车场」取消(后者改名「后续事项」)。
- 走不走 rawf 只留一条判据(见 workflow.md「何时走 rawf」);顶层 `skills/` 的
  Markdown 不再另有例外。
- README 按上述变化重写了首段、依赖、工作流、存量项目迁移、机制速览、版本分级表、
  升级 diff 命令与已知限制;「存量项目迁移」的基线对齐对象从写死的 v1.0.0 改为
  所采用的版本。

### Removed

- `.claude/hooks/gate-plan.sh`、`.claude/hooks/gate-review.sh`、`.claude/settings.json`
  (docs/decisions/t0020)。
- `.claude/skills/cordee-codex/`(docs/decisions/t0021)。
- `.claude/skills/rawf-*` 下的四份 SKILL.md(正文迁到 `.agents/skills/rawf-*`)。
- "预计触及文件 > 10 才跑 plan 评审"的阈值;C 档 ≤ 1/3 的配额;机械性更正的单元格
  标注格式;"送审前必须先自跑 evidence-check";plan 摘要的范围自省三问;建任务时
  预建空的 `evidence/`、`assets/`;实现记录与 summary 里逐条处置非阻断意见的各节。
- 两个评审脚本里的旧版锁目录检测(1.2.x 升级用的提示)。
- 占位文件 `.codex/agents/.gitkeep`、`.ai-workflow/scripts/.gitkeep`。

### 升级指引

先收尾在途任务再升级最省事。带着在途任务升级的,在它的 plan.md frontmatter 补一行
`developer: <当前做开发的 CLI>`(如 `developer: claude`),其余产物不需要迁移。

1. **删除**(1.x 的"可整体替换"里,本版不再分发的):
   - `.claude/hooks/gate-plan.sh`、`.claude/hooks/gate-review.sh`;
   - `.claude/settings.json` 里这两个 hook 的配置——文件里只有这两条的整个删掉,
     项目自己加过别的设置的只删这两条;
   - `.claude/skills/cordee-codex/`;
   - `.claude/skills/rawf-plan`、`rawf-implement`、`rawf-review`、`rawf-report`
     四个目录(下一步换成符号链接)。
2. **可整体替换**:从模板克隆拷入 `.ai-workflow/`(新增 `workflow.md`、
   `scripts/reviewer-lib.sh`,其余文件多数有改动)与 `.agents/skills/rawf-*`(四个
   目录);然后在 `.claude/skills/` 下建四个相对符号链接:

   ```bash
   mkdir -p .claude/skills
   for s in rawf-plan rawf-implement rawf-review rawf-report; do
     ln -s "../../.agents/skills/$s" ".claude/skills/$s"
   done
   ```

   `docs/decisions/t*.md` 照常整体替换(新增 t0019 ~ t0021,十二条旧决策顶部加了
   标注)。`.githooks/`、`.gitmessage` 未变。

   `.agents/skills/rawf-*` 不在 `skills-lock.json` 里。用 skills CLI 管理栈规范的
   项目,若它的某次操作清掉了这四个目录(CLI 对锁文件之外的目录怎么处理没有实测),
   从模板克隆重新拷入即可。
3. **需人工合并**:
   - `AGENTS.md`:原「通用硬规则」一节换成模板的「rawf 工作流」一节;「目录约定」
     表里 `.ai/` 一行与「Skill 基线」里关于 `rawf-*` 的例外说明照模板同步。
   - `CLAUDE.md`:模板版只有一行 `@AGENTS.md`。原文件里模板带来的规则全部删除
     (已在 AGENTS.md 与 workflow.md);项目自己加的规则移到 AGENTS.md。
   - `README.md`:按项目自己的裁剪情况对照模板同步。
   - `docs/decisions/README.md`:两处措辞(受管文件的举例)同步,项目自己的决策
     索引不动。
4. **本机**:
   - 做开发的 CLI 之外,要有另一个 CLI 可用作评审方:用 Claude Code 开发需要
     Codex CLI,用 Codex 开发需要 Claude Code(按 2.1.348 实测;需已登录)。
   - 装了 cordee 的机器建议升级到 0.7.1 或更新。旧版没有 `cordee account list` 时,
     开发 AI 按"cordee 出错"处理,直接用原生账号,不影响评审。
   - 任务目录里若还有名为 `.review-lock` 或 `.plan-review-lock` 的**目录**(1.2.x
     及更早的脚本留下的;现在的锁是同名文件),评审脚本会报"无法打开锁文件":确认
     没有旧的评审进程后 `rmdir` 该目录即可。
5. **此后的变化**:方案确认前不动手、每轮实现都送审不再有 hook 拦,靠 AGENTS.md
   的硬规则;每个任务都会跑 plan 评审;评审文件第 3 行是评审方与模型的记录(自己
   写过解析评审文件的脚本的项目留意)。自己的包装脚本里设了 `CLAUDE_PROJECT_DIR`
   的不用改,新写的用 `RAWF_PROJECT_DIR`。
- 评审输出 schema、评审文件的其余格式、证据格式(rawf-evidence v1)、
  evidence.sh 与 evidence-check.sh 的行为、`.gitignore`、`.githooks/` 未变。

## [1.8.1] - 2026-12-07

### Changed

- `.claude/skills/cordee-codex/SKILL.md` 换成 cordee 0.2.0 随包分发的说明
  (`/usr/share/cordee/skills/cordee-codex/SKILL.md`,与 cordee 仓库 `v0.2.0` tag 的
  同名文件相同)的逐字节副本;1.8.0 带的是 0.1.0 的。新版的变化:
  - 新增「脚本写法」③ 包装脚本:要运行的脚本自己会启动 codex 时,把选出的环境加在
    运行脚本的那条命令上——本模板的两个评审脚本就是这种情况;规则 3 末尾指向它。
  - 新增规则 6:所有账号都已耗尽时,可以查看哪些账号有重置卡并告诉用户;「禁止」新增
    一条:不替用户执行 `cordee codex reset use`。
  - 片段里选号失败时的提示改为英文。
  - 选号命令、退出码与"被限流后"的规则没有变。
- `rawf-review` 第 1 步、`rawf-plan` 第 6 步的「发起前选 Codex 账号」:改为照该 skill
  的 ③ 选号并启动评审脚本,删去 1.8.0 自己写的那段转述(效果相同:选出的环境加在启动
  评审脚本的命令上);回退一条补一句——选号因所有账号都已耗尽而失败时,把哪些账号有
  重置卡告诉用户,用不用由用户决定,照旧直接运行脚本,不等回复。

### 升级指引

- 可整体替换:`.ai-workflow/`(本版只改了 TEMPLATE-VERSION);`.claude/skills/rawf-plan`、
  `.claude/skills/rawf-review`、`.claude/skills/cordee-codex`。
- 需人工合并:无。
- 本机:装了 cordee 的机器建议经 APT 源升级到 0.2.0。仍是 0.1.0 时选号、回退与限流
  重选照常,只是没有查看重置卡的 `cordee codex reset list`,那一步失败只少一条提示,
  不影响评审。
- 不需要迁移。
- 评审脚本、hooks、settings.json、`.gitignore`、评审指令、评审输出 schema、评审文件
  格式、review-standards.md、CLAUDE.md、AGENTS.md、README.md、rawf-implement 与
  rawf-report 未变。

## [1.8.0] - 2026-12-05

### Added

- 评审可以用 cordee 选出的 Codex 账号。cordee 是管理本机多个 Codex 账号的命令行
  工具(可选依赖)。本机装了它,主会话就在每次发起 plan 评审或实现评审之前按
  `cordee-codex` skill 选一个账号,把选出的 `CODEX_HOME` 加在启动评审脚本的命令上;
  没装、没有可用账号或选号失败时直接运行脚本,用默认登录。评审因额度用尽或限流而
  失败时,重选后再跑一次(docs/decisions/t0018)。
- `.claude/skills/cordee-codex/SKILL.md`:cordee 0.1.0 随包分发的说明
  (`/usr/share/cordee/skills/cordee-codex/SKILL.md`)的逐字节副本。选号的命令、
  退出码与失败处理都以它为准;cordee 发新版后由模板维护者替换这份副本。
- 两个评审脚本在环境里有 `CODEX_HOME` 时,启动 codex 前向 stderr 回显本轮使用的
  账号目录。脚本不含 cordee 逻辑,启动 codex 的命令行与环境同 1.7.x(codex 原样继承
  脚本的环境,这一点没有变)。

### 升级指引

- 可整体替换:`.ai-workflow/`(本版改了 scripts/review.sh、scripts/plan-review.sh
  与 TEMPLATE-VERSION);`.claude/skills/rawf-plan`、`.claude/skills/rawf-review`;
  `.claude/skills/cordee-codex`(新增,自本版起列入"可整体替换");
  `docs/decisions/t0018-review-cordee-account-pick.md`(新增)。consumer 若按
  `# TEMPLATE:` 注释在 review.sh 里加过项目定制(`hash_excludes`、`nonproduct_globs` /
  `product_globs`),替换后须重新处理。
- 需人工合并:
  - `README.md`——「依赖」加一行可选的 cordee;「机制速览」在评审模型一条之后新增
    评审账号一条;「版本与升级」的 diff 命令加 `.claude/skills/cordee-codex`。
- 不需要迁移:没装 cordee 的机器行为不变;装了的机器从下一次评审起由主会话选号。
- hooks、settings.json、`.gitignore`、评审指令、评审输出 schema、评审文件格式、
  review-standards.md、CLAUDE.md、AGENTS.md、rawf-implement 与 rawf-report 未变。

## [1.7.1] - 2026-12-02

### Changed

- AGENTS.md「目录约定」的原则:"应用一律平铺,不建 `src/`"改为"应用内部结构以所
  遵循的栈规范为准;栈规范没有规定时平铺,不建 `src/`"。起因是 `stack-worker` 2.0.0
  按官方脚手架改用 `src/`(栈规范的内容变化记在各 skill 自己的 CHANGELOG,不在本
  文件)。
- README「栈规范 skills」里指向 `skills/README.md` 的链接改为模板仓的绝对链接——
  从模板新建的项目会删掉顶层 `skills/`,相对链接在那里会失效。
- t0013 顶部加注:哪几条已被 `stack-worker` 2.0.0 改变。

### 升级指引

- 可整体替换:`.ai-workflow/`(本版只改了 TEMPLATE-VERSION);
  `docs/decisions/t0013-workers-standard-stack.md`。
- 需人工合并:
  - `AGENTS.md`——「目录约定」原则的第一条按上文改写。项目若保留着自己的"应用一律
    平铺"表述,且用的栈规范另有规定(如 `stack-worker` 2.0.0 的 `src/`),须改成不
    冲突的说法。
  - `README.md`——「栈规范 skills」末尾的链接。
- 不需要迁移。本版不涉及闸门、脚本与评审指令。

## [1.7.0] - 2026-12-02

**升级提示**:本版把技术栈内容全部移出模板正文。升级时**先**把自己写在
`.ai-workflow/review-standards.md`「技术栈评审关注点」里的内容挪到
`docs/review-focus.md`,**再**整体替换 `.ai-workflow/`——顺序反了,这些内容会被
覆盖掉。闸门协议(hook 行为、评审 schema、产物命名、流程步骤)没有变化。

### Changed

- 技术栈规范移出模板正文,改放顶层 `skills/`,每个栈一个 Agent Skills 格式的 skill
  (`stack-worker`、`stack-next`、`stack-fastapi`、`stack-scrapy`),内容与 1.6.0
  等价。各 skill 独立版本(自 1.0.0 起),不随模板发版,由项目用 skills CLI 按名
  安装(README「栈规范 skills」、docs/decisions/t0017)。
- AGENTS.md:「技术栈」一节改为项目自有的占位小节;「目录约定」删去"应用内"表与
  两条栈专属原则(移入对应的栈规范);「Skill 基线」注明栈规范 skill 的来源。
- 技术栈评审关注点不再写在 review-standards.md 里:评审者从
  `.agents/skills/*/review-focus.md`(栈规范 skill 自带)与 `docs/review-focus.md`
  (项目自有,可无)读取,存在才读;实现评审指令随之调整。plan 评审指令的"既有
  约定"加上已安装的栈规范 skill。两个评审脚本未改。
- README:「开新项目」「存量项目迁移」按新做法改写;新增「栈规范 skills」一节;
  「版本与升级」的 MINOR 触发条件不再含"新标准栈",升级 diff 命令去掉
  `.agents/skills`、`skills-lock.json`。
- 受管路径归类:`.agents/skills/`、`skills-lock.json` 由"需人工合并"改为"项目
  自有";顶层 `skills/` 不属受管路径。

### Removed

- `.claude/skills/rawf-stack-scrapy`(内容并入 `skills/stack-scrapy`)。

### 升级指引

- 可整体替换:`.ai-workflow/`(本版改了 review-standards.md、prompts/review.md、
  prompts/plan-review.md 与 TEMPLATE-VERSION)。**替换前**把 review-standards.md
  「技术栈评审关注点」里的内容**全部**挪到 `docs/review-focus.md`。其中栈通用的
  条目,只有在对应的栈规范 skill 已经装好、且其 `review-focus.md` 确实覆盖了该条
  之后,才从 `docs/review-focus.md` 里删去;不装栈规范 skill 的项目一条都不删。
  此后 review-standards.md 不再有项目自改小节。按 `# TEMPLATE:` 注释在 review.sh
  里加过的项目定制(`hash_excludes`、`nonproduct_globs` / `product_globs`),替换后
  照旧需要重新处理。
- 可整体替换:`docs/decisions/t0017-stack-standards-as-skills.md`(新增)、
  `docs/decisions/t0007-scrapy-standard-stack.md` 与
  `docs/decisions/t0013-workers-standard-stack.md`(顶部加注)。
- `.claude/skills/`:仓里若还留着 `rawf-stack-scrapy`,删除(模板不再分发,整目录
  拷入不会替你删)。项目自建的栈 skill 不受影响,它的评审关注点写进
  `docs/review-focus.md`。
- 需人工合并:
  - `AGENTS.md`——模板删掉了全部栈内容。保留自己现有的「技术栈」即可;想改用栈
    规范 skill 的,按 README「栈规范 skills」安装后把该节缩成指针(skill 名、"出
    方案与写代码前先读其 SKILL.md"、偏离记在哪条决策)。「Skill 基线」"项目内建"
    一条多了一句栈规范 skill 的来源说明。
  - `README.md`——「开新项目」第 3、5 ~ 8 步与「存量项目迁移」第 2 步改写;
    「机制速览」末尾新增技术栈评审关注点一条;新增「栈规范 skills」一节;「版本与
    升级」分级表 MINOR 一行与升级 diff 命令有改动。
- 不在受管路径内:`docs/README.md`「组织」表新增 `review-focus.md` 一行,存量项目
  可自行补上。
- 新建项目:删除随模板带来的顶层 `skills/`(README「开新项目」第 3 步)。
- 不需要迁移:既有任务产物。不改用栈规范 skill 的项目,除挪关注点外没有别的动作。
- hooks、settings.json、`.gitignore`、两个评审脚本、evidence 脚本、评审输出
  schema、评审文件格式、三份产物模板、CLAUDE.md、四个 rawf 流程 skill 未变。

## [1.6.0] - 2026-11-24

### Added

- 评审模型的指定入口:用户点名时,在任务 plan.md frontmatter 写
  `plan_review_model` / `plan_review_effort`(plan 评审)或 `impl_review_model` /
  `impl_review_effort`(实现评审),两个评审脚本据此给 `codex exec` 加 `-m` 与
  `-c model_reasoning_effort`。四个字段都是可选的、互相独立;都不写时用 Codex
  自身配置的默认值,脚本调用 codex 的参数与 1.5.x 逐项相同。值的写法不对时
  脚本拒绝启动;Codex 不支持该取值时按"codex exec 执行失败"处理。两种情况都
  不消耗评审轮次。字段只在用户明确点名时写入(docs/decisions/t0016)。

### Changed

- README「版本与升级」的分级表下增加"维护者裁量"条款:闸门协议的不兼容变更,
  在 consumer 按升级指引完成常规升级即可继续使用、不需要迁移存量内容时,可按
  MINOR 发布,该版 CHANGELOG 条目开头须有「不兼容提示」。分级表本身不变;
  t0008 顶部补注。

### 升级指引

- 可整体替换:`.ai-workflow/`(本版改了 scripts/review.sh、scripts/plan-review.sh
  与 TEMPLATE-VERSION);`.claude/skills/rawf-plan`、`.claude/skills/rawf-review`;
  `docs/decisions/t0016-review-model-override.md`(新增)、
  `docs/decisions/t0008-template-versioning.md`。consumer 若按 `# TEMPLATE:` 注释
  在 review.sh 里加过项目定制(`hash_excludes`、`nonproduct_globs` /
  `product_globs`),或裁剪过 review-standards.md 末尾的「技术栈评审关注点」,
  替换后须重新处理。
- 需人工合并:
  - `CLAUDE.md`——「硬规则」在"评审轮次上限默认值"一条之后新增"评审模型缺省用
    Codex 默认配置"一条。
  - `README.md`——「机制速览」在 plan 评审一条之后新增评审模型一条;「版本与
    升级」分级表下新增"维护者裁量"一段。
- 不需要迁移:既有任务的 plan.md 没有这四个字段,评审照旧用 Codex 默认模型。
- hooks、settings.json、`.gitignore`、评审指令、评审输出 schema、评审文件格式、
  review-standards.md、AGENTS.md、rawf-implement 与 rawf-report 未变。

## [1.5.1] - 2026-11-24

### Fixed

- 评审快照套用项目的排除清单:review.sh 生成每轮清单与内容快照时,未跟踪文件
  除了要未被 `.gitignore` 忽略,还要未被 `hash_excludes` 排除。此前登记在
  `hash_excludes` 里、但没有被 `.gitignore` 忽略的构建产物目录,每轮评审仍会被
  逐个算哈希并复制进任务目录。两套规则各自独立判断(排除清单里的反选模式不会
  把已忽略的文件带回快照);`.claude/` 下的未跟踪文件只看 `.gitignore`(其下的
  skill、hook 属于评审对象);已跟踪文件的改动不受影响。工作区指纹的口径不变。
- plan 评审的指令限长:两轮 plan 之间的修订 diff 超过 16 KiB 时落盘为
  `.plan-review-raw-NN.diff`,指令里只给路径与字节数;指令总长超过 100000 字节
  时拒绝启动并给出明确报错。此前修订 diff 全文内联,plan 很长且改动很大时
  codex 会以 `Argument list too long` 启动失败,原样重跑仍然失败。

### Changed

- 评审清单的 `head` 行增加第三列,记录纳入口径的摘要(`hash_excludes` 各项的
  哈希)。两轮清单的口径不同时回退为全量评审,不再逐项比对。
- 实现评审每一轮的指令都给出本轮清单的路径,评审对象以它为准:不在清单中的
  未跟踪文件不属于评审对象。实现评审指令与评审标准各补了这一句。

### 升级指引

- 可整体替换:`.ai-workflow/`(本版改了 scripts/review.sh、scripts/plan-review.sh、
  prompts/review.md、review-standards.md 与 TEMPLATE-VERSION)。consumer 若按
  `# TEMPLATE:` 注释在 review.sh 的 `hash_excludes` 里加过项目排除项,替换后须
  重新加回——加回之后它们对评审快照同样生效,不必再把同一批构建产物目录另行
  加进 `.gitignore`。review.sh 的 `nonproduct_globs` / `product_globs`、
  review-standards.md 末尾的「技术栈评审关注点」若做过裁剪,同样需要重新处理。
- 需人工合并:`README.md`——「机制速览」中 plan 评审一条,"注入修订 diff"之后
  补了"(超过 16 KiB 时落盘,指令里只给路径)"。
- 进行中的任务升级后,下一轮实现评审会回退为一次全量评审(1.5.0 写出的清单
  没有口径摘要),之后恢复修复核验;无需额外操作。
- hooks、settings.json、`.gitignore`、四个 rawf skill 未变。`.plan-review-raw-NN.diff`
  命中既有的 `.ai/**/.plan-review-raw-*` 忽略规则。

## [1.5.0] - 2026-11-24

> **不兼容提示**:本版改变了评审输出 schema、评审文件格式与证据判定规则,与
> 1.4.x 不兼容。按 README「版本与升级」的分级本属 MAJOR,经维护者裁定以中版本
> 发布。升级前先收尾全部在途任务;`.ai-workflow/` 与四个 rawf skill 必须一起
> 替换,不能只换其中一部分。

评审重定向:否决权只留给产品缺陷(实现阶段)与设计错误(plan 阶段),证据核验
交给机器,每个阶段的轮次与每轮的评审范围有明确边界(docs/decisions/t0015)。

### Changed

- **实现评审只拦产品缺陷,结论由脚本推导。**评审者不再自报 pass/fail。每条问题
  带 `file`(首要位置)与 `scenario`(失败场景);review.sh 先校验输出结构,再按
  `file` 做路径归类,把指向非产品路径(`.ai/`、`docs/`、根目录 README / CHANGELOG、
  测试目录与测试文件)或失败场景为空白的问题降为建议并带标记渲染;余下有
  blocker 或 major 即 fail。
- **证据由机器核验,评审者不核。**A 档证据统一以 exit 0 表示用例通过(预期非零
  退出的被测命令用断言包一层)。evidence-check.sh 除结构完整性外,还判定:每条
  用例结果为 `pass`、用例编号不重复、A 档证据归属本用例且退出码为 0、B / C 档
  证据栏非空。命令是否真的验证了用例、用例是否充分,由开发 AI 自证。
- **plan 评审只拦设计错误,默认上限 5 → 3 轮。**plan-blocker 与 major 须标明缺陷
  类别(`category`)并写明实现后果(`consequence`);验收与用例表、证据档位、措辞
  方面的意见是建议,不阻断;单纯的范围扩张只进范围核对。第 1 轮全量评审(调查
  按需),第 2 轮起核验评审。
- **修复轮只审修复。**review.sh 每轮保存所审改动的清单与内容快照,第 2 轮起
  生成轮间差异文件;评审者先核验上一轮的阻断问题,再审本轮变化,与本轮变化
  无关的新发现只收 blocker、其余至多 minor。
- **失败场景须在正常使用中可能出现。**blocker / major 的触发条件应是真实用户、
  真实数据或正常运行环境会遇到的情形(攻击者可控的输入算在内);只有在刻意构造的
  环境下才会出现的问题至多 minor。
- **建议由开发 AI 处置。**评审文件新增「测试缺口」「建议」两节,不计入 pass/fail、
  不触发修复轮;是否采纳由开发 AI 决定并留理由,收尾时汇总给用户。
- 评审文件格式:问题条目新增「位置」「失败场景」(实现评审)或「类别」「后果」
  (plan 评审)行;`plan-review.sh __minors` 的首列改为 `plan/NN/<编号>`,并入各轮
  的建议与降级条目。
- review-standards.md 重写;两份评审指令、三份模板、四个 rawf skill、CLAUDE.md、
  AGENTS.md、README.md 同步。

### Added

- `review.sh __minors <任务目录>`:汇总全部实现评审轮次的 minor、测试缺口、建议
  与降级条目,供 rawf-report 收尾使用(修复轮只审修复,首轮的 minor 不会在末轮
  重复出现)。
- review.sh 内的两份路径清单 `nonproduct_globs` 与 `product_globs`(标
  `# TEMPLATE:`,按项目增删)。目录按路径组件匹配,文件名规则只匹配文件名本身,
  通配符不跨目录;四种写法见清单上方的注释。
- 所审内容一致性检查:送审前与评审结束后各重算一次清单,与本轮保存的不同(含
  `.claude/` 下的 skill 与 hook)即判评审无效,不发布、不消耗轮次;内容快照的副本
  逐个核对哈希。
- 评审指令限长:变化文件列表与证据核验报告各自内联不超过 16 KiB,超出时前者在
  轮间差异文件里给出完整列表,后者落盘为 `.review-raw-NN.evidence.md`;指令总长
  超过 100000 字节时拒绝启动并给出明确报错。
- 评审输出的输入校验按 schema 核对键集合:缺字段、多字段(如旧版的 `verdict`)、
  小数行号、非字符串的枚举值都判为结构不合法。
- review.sh 的退出码 1 只表示"已发布一份 fail 评审":脚本中途异常中止而没有发布
  评审文件时,一律以 3(执行异常)结束。
- 评审清单带格式标记;上一轮清单无法按当前格式解读时回退为全量评审。变化文件
  列表与 diff 标签显示真实路径,含控制字符的路径以 `%XX` 编码显示并带标注。
- evidence-check 判定标记 `NO-FORMAT`、`DUP-ID`、`BAD-TIER`、`NOT-PASS`、
  `TC-MISMATCH`、`EXIT-NONZERO`、`NO-EVIDENCE`。
- 实现记录模板的「评审建议处置」表,小结模板的「评审建议及处置」节。
- 决策记录 docs/decisions/t0015。

### Removed

- 评审输出的 `verdict` 字段,以及"自报结论与严重度清单交叉校验"。
- 评审者逐条核验证据("对 A 档只核三件事"、B / C 档核验)。
- "exit 即被测命令退出码、非零不等于失败"的留证写法。
- "plan 未声明 `evidence_format: v1` 即跳过机器核验"的历史任务豁免:未声明时
  evidence-check 报 `NO-FORMAT`,不再退出 2。
- plan 评审的"第 1、2 轮全量穷尽、第 3 轮起收敛"分轮模式,以及"验收标准缺覆盖
  即 major""档位违规即 major"两条判据。
- rawf-review 中两条关于证据档位误报的申诉条款。

### 升级指引

- **升级前先收尾在途任务。**升级后,在途任务里"预期非零退出"的旧 A 档证据会被
  判 `EXIT-NONZERO`,未声明 `evidence_format: v1` 的旧 plan 会被判 `NO-FORMAT`,
  旧格式的评审输出也无法通过新的输入校验。确需带着在途任务升级时:给 plan
  补上 `evidence_format: v1`,对预期非零的用例用断言包一层后另起 label 重新留证。
- 可整体替换:`.ai-workflow/`、`.claude/skills/rawf-*`、`docs/decisions/t*.md`
  (新增 t0015,t0001 / t0003 / t0005 / t0006 / t0010 / t0012 顶部加了取代标注)。
  替换 `.ai-workflow/` 后做两件事:
  1. consumer 若按 `# TEMPLATE:` 注释在 review.sh 的 `hash_excludes` 里加过项目
     排除项,须重新加回;
  2. 按项目检查 review.sh 的两份路径清单:`nonproduct_globs` 缺省把 `docs/`、
     测试目录与测试文件视为非产品路径(指向它们的问题不阻断);文档即产品的
     项目(如文档站内容放在 `docs/` 下)把相应路径加入 `product_globs`
     (如 `'/docs/site/'`)。
     review-standards.md 末尾的「技术栈评审关注点」若做过裁剪,同样需要重新
     裁剪。
- 需人工合并:
  - `CLAUDE.md`:工作流第 1b 步的轮次说明(5 轮 → 3 轮,分轮方式);硬规则里
    新增"评审只拦产品缺陷与设计错误,结论由脚本推导"一条,评审轮次默认值改为
    plan 评审 3 轮,证据一条补"以 exit 0 表示用例通过""证据由机器核验"。
  - `AGENTS.md`:通用硬规则中 plan-review 的默认轮数 5 → 3。
  - `README.md`:「机制速览」中 review.sh、证据、plan 评审三条重写,新增"修复轮
    只审修复""建议由开发 AI 处置"两条;「已知限制」最后一条改写。
- hooks、settings.json、`.gitignore` 未变。评审快照(`.review-raw-NN.manifest`、
  `.review-raw-NN.snap/`、`.review-raw-NN.delta.diff`、`.review-raw-NN.evidence.md`)
  命中既有的 `.ai/**/.review-raw-*` 忽略规则,无需新增。
- 评审快照会复制"相对 HEAD 有改动的已跟踪文件 + 未被 `.gitignore` 忽略的未跟踪
  文件"(单文件不超过 1 MiB,只留最近两轮)。仓库里若有未被忽略的构建产物目录,
  先把它们加入 `.gitignore`,否则每轮评审都会把它们复制进任务目录。
- review.sh 新增对 diffutils(`diff`、`cmp`)的依赖,启动时预检,缺失即 exit 3。
- 已发布的历史评审文件不受影响:`__minors` 对旧格式评审文件只提取 minor。

## [1.4.1] - 2026-11-19

### Fixed

- review.sh 的工作区指纹不再为每个未跟踪文件单独启动一个 `shasum` 进程:内容
  哈希改为按参数容量分批交给 `sha1sum`(经 `xargs`)。未跟踪文件上万的仓库
  (典型是 `.ai/**/evidence/` 未提交)此前一次指纹要十分钟级,且每轮评审在
  Codex 前后各算一次;3000 个文件的夹具上实测由约一分钟降到 1 秒以内。指纹
  口径不变(类型 + 路径 + 可执行位 + 内容哈希,符号链接不跟随,排除清单不变;
  路径统一加 `./` 前缀交给 `sha1sum`,文件名恰为 `-` 的文件照旧按内容计入),
  指纹取值会变但只在单次运行内比对,无兼容影响。

### Changed

- review.sh 新增对 coreutils(`sha1sum`)与 findutils(`xargs`)的依赖,启动时
  预检,缺失即 exit 3。
- 指纹计算失败(工具缺失、哈希进程异常退出)时 review.sh 一律 exit 3:评审前
  失败不调用 Codex,评审后失败不发布评审文件。个别文件不可读仍按原行为容忍。

### 升级指引

- 可整体替换:`.ai-workflow/`(本版只改 scripts/review.sh 与 TEMPLATE-VERSION)。
  consumer 若按 `# TEMPLATE:` 注释在 review.sh 的 `hash_excludes` 里加过项目
  排除项,替换后须把这些排除项重新加回。
- 无需人工合并项;hooks、settings.json、`.gitignore` 未变。
- 运行环境须有 `sha1sum` 与 `xargs`(常见 Linux 发行版默认具备)。

## [1.4.0] - 2026-11-10

### Changed

- 模板决策改用 `t` 前缀独立编号:`docs/decisions/` 下的 `0001-*.md` ~ `0013-*.md`
  改名为 `t0001-*.md` ~ `t0013-*.md`(slug 不变,编号同号对应),正文互相引用与仓内全部
  `docs/decisions/NNNN` 引用同步加 `t`;纯数字 `NNNN` 整段留给派生项目。解决模板
  决策与派生仓自编决策撞号(docs/decisions/t0014)。流程脚本、gate-review.sh 与
  `.gitignore` 只改了注释里的路径,行为不变。
- AGENTS.md「技术栈 > Cloudflare Worker」:工程约定第 2 条补判定口径(横切模块 /
  外部协议 / 领域逻辑各自的定义与成目录门槛,附成目录与不成目录各一例),目录表
  Worker 列指向该口径;「参考」只点名 cscheap-telegram(cscheap-catalog 尚未推送)。

### Added

- 受管路径归类:「可整体替换」加入 `docs/decisions/t*.md`,「需人工合并」加入
  `docs/decisions/README.md`,新增第三类「项目自有,创建后即脱钩」(`CHANGELOG.md`、
  `logo.svg`、`.ai/` 下的任务目录、`docs/decisions/` 纯数字系列)。
- README「开新项目」新增第 3 步:重置 `CHANGELOG.md`、处理 `logo.svg`、删除 `.ai/`
  下模板带来的任务目录;原第 3 ~ 8 步顺延为 4 ~ 9。
- README「发布纪律」:受管文件点名的参考仓须已推送到远端且可复核。
- `docs/decisions/README.md` 写明模板决策与项目决策两个系列及旧编号对应。
- 决策记录 docs/decisions/t0014。

### 升级指引

- 可整体替换:`docs/decisions/t*.md`(本版起纳入)。在模板克隆 `/tmp/awt`(已
  `git checkout --detach v1.4.0`)就绪后,于项目仓库根执行下列命令:先删除随建仓
  带入的模板旧决策文件(只删清单里这 13 个完整文件名,项目自有的同编号决策不受
  影响),再拷入 `t` 系列。若项目改写过带入的模板决策正文,先自查 diff 再执行。

  ```bash
  AWT=${AWT:-/tmp/awt}
  for f in 0001-plan-stage-review.md 0002-task-evidence-assets-dirs.md \
    0003-configurable-review-round-caps.md 0004-review-action-boundary.md \
    0005-review-readonly.md 0006-test-evidence-tiers.md \
    0007-scrapy-standard-stack.md 0008-template-versioning.md \
    0009-review-watchdog-async.md 0010-evidence-format-v1.md \
    0011-scope-reflection.md 0012-plan-review-convergence.md \
    0013-workers-standard-stack.md; do
    rm -f "docs/decisions/$f"
  done
  cp "$AWT"/docs/decisions/t*.md docs/decisions/
  ```

  项目自有决策**不改号**:1.4.0 之前创建的项目若从 0013 起编,保持原号,前面的
  空号不补。项目文档里指向模板决策的旧编号(`docs/decisions/00NN`)改写为
  `docs/decisions/t00NN`。
- 可整体替换:`.ai-workflow/`、`.claude/hooks/`——脚本、hook 与 review-standards.md
  只改了决策路径引用(review-standards.md 的「技术栈评审关注点」若有项目自改,先
  摘出再覆盖);TEMPLATE-VERSION 随之更新为 1.4.0。
- 需人工合并:`docs/decisions/README.md`(本版起纳入)——并入两个系列的命名规则与
  「沿革:旧编号对应」一节,项目自有的决策索引、裁剪说明、取代关系原样保留。
- 需人工合并:`CLAUDE.md`——4 处 `docs/decisions/NNNN` 引用加 `t`。
- 需人工合并:`AGENTS.md`——Worker 项目并入工程约定第 2 条的判定口径与目录表
  Worker 列的指向;Worker 节里的决策引用改为 `docs/decisions/t0013`。非 Worker 项目可不合并。
- 需人工合并:`README.md`——模板自述,consumer 一般已重写;若保留了「机制速览」
  「已知限制」,其中的决策路径加 `t`。
- 项目自有(本版起明确,模板升级不触碰):存量项目若仍留着模板的 `CHANGELOG.md`
  内容、`logo.svg` 或 `.ai/` 下的模板任务目录,可按 README「开新项目」第 3 步自行
  清理,不清理不影响升级。
- 按需自取:`.gitignore` 仅一处注释里的决策路径加 `t`;`docs/README.md` 组织表的
  文件名约定同步了两个系列。
- settings.json、prompts、schemas、templates、skills 未变。

## [1.3.0] - 2026-11-09

### Added

- Cloudflare Worker 入标准栈(参考 cscheap-telegram 与 cscheap-catalog 的收敛形):
  AGENTS.md 新增「技术栈 > Cloudflare Worker」小节——标准表、四条形态级工程约定
  (`index.ts` 薄适配 + `app.ts` 组合根、目录成型规则、出站依赖注入、环境形态二选一)
  与对外契约文档三层;「目录约定 > 应用内」表新增「Worker 应用」列。模板只定形态与
  基座,D1 / RPC / HTTP 等实现纪律留给项目(docs/decisions/0013)。
- review-standards.md 技术栈评审关注点新增 `Cloudflare Workers` 条(官方通用反模式)。
- `.gitignore` 新增 Workers 本地变量与生成文件条目(`.dev.vars*`、保留
  `.dev.vars.example`、`worker-configuration.d.ts`、`.wrangler/`)。
- 决策记录 docs/decisions/0013。

### 升级指引

- 需人工合并:`AGENTS.md`——Worker 项目把「技术栈 > Cloudflare Worker」小节(位于
  「爬虫」与「部署」之间)与「应用内」表的「Worker 应用」列并入,并按项目实际裁剪其余
  栈;非 Worker 项目可不合并。
- 可整体替换:`.ai-workflow/`(review-standards.md 的「技术栈评审关注点」若有项目自改,
  先摘出再覆盖;TEMPLATE-VERSION 随之更新为 1.3.0)。
- 按需自取:`.gitignore` 不在受管路径,Worker 项目把新增的 Workers 块并入即可;
  `docs/decisions/0013` 作为模板历史随新建项目带入,存量项目可不拷。
- hooks、scripts、prompts、schemas、templates 与 settings.json 未变。

## [1.2.1] - 2026-10-22

### Fixed

- review.sh 注入证据报告(`{{EVIDENCE_REPORT}}`)前关闭 bash 5.2 默认开启的
  `patsub_replacement`:此前 B/C 档证据格原文中的 `&` 会被改写为占位字样、
  A 档 cmd 列 `%q` 转义的 `\&` 会丢反斜杠,注入给评审者的报告与 evidence-check
  原始输出不一致(A 档机器核验结论不受影响)。

### Changed

- 流程脚本 shellcheck 全级别零条:review.sh / plan-review.sh 删去 `lock_holders`
  中未用的局部变量;主流程与 `kill_codex_tree` 中未用的循环变量改为 `_`(并删去
  对应的 `local i`);evidence.sh 为经 trap 调用的 `on_sig` 加
  `shellcheck disable=SC2329` 注释。行为不变。

### 升级指引

- 可整体替换:`.ai-workflow/`(scripts 与 TEMPLATE-VERSION;consumer 若在
  review-standards.md 有项目自改小节,本版未改该文件,可只替换 scripts)。
- 无需人工合并项;hooks、settings.json、`.gitignore` 未变。

## [1.2.0] - 2026-10-22

### Added

- plan 评审分轮模式:第 1、2 轮全量穷尽评审(五个固定维度、一次列全、含
  minor,`overall` 逐维度一句结论),第 3 轮起收敛评审(先核上一轮
  plan-blocker/major,修订部分完整评审,未修订部分只报 plan-blocker)。
- plan-review.sh 每轮把 plan.md 快照为 `.plan-review-raw-NN.plan.md`,把模式行、
  上一轮评审文件与两轮快照间的修订 diff 注入 prompt 新占位 `{{ROUND_CONTEXT}}`;
  评审结束后核对 plan.md 与快照一致,不一致则本轮作废(exit 3,不发布、不消耗
  轮次)。注入前关闭 bash 5.2 默认开启的 `patsub_replacement`,diff 中的 `&`
  不会被改写。
- plan-review.sh 只读入口 `__minors <任务目录>`:汇总全部轮次的 minor;实现记录
  模板新增「plan 评审 minor 交接」节。
- review-standards.md:plan 阶段返工判据、分轮模式、实现层"机械性更正"条款。
- 决策记录 docs/decisions/0012。

### Changed

- plan 评审默认上限 3 → 5 轮(实现层修复默认 3 轮不变)。
- prompts/plan-review.md 按分轮模式与返工判据重写。
- rawf-plan:plan 写作粒度、修订纪律、评审运行期间不得修改 plan.md、默认 5 轮。
- rawf-implement:第 1 轮前经 `__minors` 做跨轮 minor 交接;机械性更正须回写
  plan 测试表并记"替代"偏差。
- CLAUDE.md、AGENTS.md:plan 评审默认 5 轮。

### 升级指引

- 可整体替换:`.ai-workflow/`(scripts、prompts、templates、review-standards.md——
  consumer 若在 review-standards.md 有项目自改小节,先摘出再覆盖)、
  `.claude/skills/rawf-*`。
- 需人工合并:`CLAUDE.md`(第 1b 步与轮次上限硬规则)、`AGENTS.md`(通用硬规则
  中的 plan 评审默认轮数)、`README.md`(机制速览)。
- 进行中的任务:plan 评审已跑过的轮次没有快照,第 3 轮起走全量回退分支,行为
  不劣于 1.1.0;frontmatter 已写 `plan_review_max_rounds` 的以其为准。
- `.gitignore`、hooks 与 settings.json 未变。

## [1.1.0] - 2026-10-22

### Added

- `evidence.sh`:A 档证据留证器,包住命令产出 rawf-evidence v1 文件
  (头部命令/cwd/git_head/时间,完整 stdout+stderr,尾部退出码/bytes);
  同名拒绝覆盖,中断仍写尾部,无锁无共享状态,与评审脚本的查杀无交集。
- `evidence-check.sh`:以 plan 用例表为基准机器核验实现记录(漏行、档位
  不符、空表、blocked)与每个 A 档证据文件的结构完整性(头部必填字段、
  退出码合法、bytes 与正文一致);不通过打印补交清单。review.sh 启动前
  调用,不通过直接 exit 3、codex 不启动、不消耗评审轮次;通过的报告注入
  评审 prompt。plan 无 `evidence_format: v1`(历史任务)则跳过。
- 范围自省(不量化、只提醒):plan 模板必填「需求原文」「非目标」;实现
  记录模板的偏差表分收窄/替代/追加三类并新增「停车场」;summary 模板新增
  「范围核对」;两级评审 prompt 各加一个固定范围问题,输出 schema 新增必填
  字段 `scope_findings`,渲染为评审文件的「范围核对」节(不计入 pass/fail)。
- 决策记录 docs/decisions/0010(证据格式 v1 与机器核验,部分取代 0006 的
  A 档条款)、0011(范围自省)。

### Changed

- review-standards.md:A 档证据形态改为 rawf-evidence v1;逐档核验规则中
  A 档的格式判定移交机器,评审只核命令对应、退出码与正文是否符合预期、
  记录与证据一致;新增「两种留证写法」(非零退出码不等于失败)、「阅读
  建议」与「范围核对」小节。
- prompts/review.md、prompts/plan-review.md:按上述职责重写;review.md 新增
  `{{EVIDENCE_REPORT}}` 占位。
- rawf-plan / rawf-implement / rawf-review / rawf-report skill:承接需求原文
  与非目标、范围自省三问、evidence.sh 留证与 evidence-check 自跑、追加类
  偏差须用户确认或入停车场、范围核对条目与停车场的裁决流程。
- CLAUDE.md 硬规则新增两条(A 档证据经 evidence.sh;追加类偏差不得自行
  实现)。

### 升级指引

- 可整体替换:`.ai-workflow/`(scripts、prompts、schemas、templates、
  review-standards.md——consumer 若在 review-standards.md「技术栈评审关注点」
  或项目特有小节有自改,先摘出再覆盖)、`.claude/skills/rawf-*`。
- 需人工合并:`CLAUDE.md`(硬规则增两条)、`README.md`(机制速览)。
- 进行中的任务:plan 无 `evidence_format: v1` 走历史路径,行为与 1.0.1
  相同;要启用新机制,在其 plan.md frontmatter 加该字段并把 A 档证据改由
  evidence.sh 产出。
- hooks 与 settings.json 未变。

## [1.0.1] - 2026-10-04

### Changed

- 评审脚本(review.sh / plan-review.sh)互斥锁由 mkdir 目录改为 flock
  文件(`.review-lock` / `.plan-review-lock`,常驻任务目录、永不删除,
  随持有进程退出自动释放);codex 以 `--json` 事件流落盘作进度信号,
  静默 15 分钟或总时长 60 分钟由看门狗按会话 + 进程组终止并 exit 3
  (`RAWF_REVIEW_IDLE_SECONDS` / `RAWF_REVIEW_MAX_SECONDS` /
  `RAWF_REVIEW_POLL_SECONDS` 可调);codex 的 stdin 固定接 /dev/null。
  运行环境要求 Linux 的 util-linux(flock、setsid)与 procps(pgrep)。
- gate-review.sh(Stop hook):当前任务的 `.review-lock` 被 flock 持有
  (评审进行中)时放行;其它情形维持原拦截。**hook 行为变更**(仅放宽:
  评审进行中不再拦截),按修复发布为 PATCH。
- rawf-review / rawf-plan skill:评审改为后台启动后直接结束回合,由完成
  通知唤回再分流;删除手工 pgrep / 删锁流程。
- 决策记录 docs/decisions/0009。

### Fixed

- codex 在 stdin 为管道/套接字时阻塞等待 EOF 导致评审永不开始;codex
  内部卡死(0% CPU)时评审无任何兜底;评审脚本被杀后残留锁目录。

### 升级指引

- 可整体替换:`.ai-workflow/scripts/review.sh`、
  `.ai-workflow/scripts/plan-review.sh`、`.claude/hooks/gate-review.sh`、
  `.claude/skills/rawf-review/SKILL.md`、`.claude/skills/rawf-plan/SKILL.md`。
- 需人工合并:`.gitignore`(增 `.ai/**/.review-lock`、
  `.ai/**/.plan-review-lock` 两行)、`README.md`(前置依赖与机制速览)。
- **旧版锁目录迁移**:升级前若有评审被杀而遗留 `.review-lock/` 或
  `.plan-review-lock/` **目录**,新脚本会报"旧版锁目录"并 exit 3;确认
  `pgrep -f 'codex exec'` 无旧评审进程后 `rmdir` 该目录再重跑,一次性操作。
- 新增环境要求:util-linux(flock、setsid)、procps(pgrep);macOS 需
  自行补齐。

## [1.0.0] - 2026-07-25

首个版本,当前形态:rawf 开发工作流(plan 与实现两级 Codex 评审、
测试证据协议、hooks 硬闸门)、标准技术栈(前端两套 / 后端 FastAPI /
爬虫 Scrapy)、版本与升级机制(TEMPLATE-VERSION + 本文件 + README
升级流程)。

### 升级指引

基线版本,无升级来源。
