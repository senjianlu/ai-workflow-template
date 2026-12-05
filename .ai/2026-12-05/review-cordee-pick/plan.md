---
status: approved
task: review-cordee-pick
date: 2026-12-05
approved_at: 2026-12-05 18:11 (用户确认第二版:"传目录就行，实现评审也用这个模型";第一版曾于 17:50 确认,实现中途按用户意见改向;plan 评审模型由用户点名:"模型用 6-astra high")
evidence_format: v1
plan_review_model: gpt-6-astra
plan_review_effort: high
impl_review_model: gpt-6-astra
impl_review_effort: high
---

# 方案:评审账号由主会话按 cordee-codex skill 选,经 CODEX_HOME 传给评审脚本

## 需求原文

> 我需要你:
> 1. 在本机安装 cordee
> 2. 引入 cordee 的 skill 并在实际 review 的时候判断下本机是否存在 cordee,有的话就用 cordee 选择额度充沛的 CodeX 账号,没有的话就直接调用 codex
>
> 项目目录在 ../cordee,项目也已经支持 apt 安装。

对齐中的结论:

- 工作位置:**主工作区快进后做**(已执行 `git merge --ff-only origin/master`,基线为 1.7.1 /
  5387a25)。
- skill 落点:**副本入库模板**——把 cordee 的 `SKILL.md` 拷进模板的
  `.claude/skills/cordee-codex/`,随模板分发给下游。
- **选号放在主会话,不放进脚本**(用户在第一版方案实现到一半时提出,原话):

  > 等下,我觉得脚本里面内容太多了。cordee 还是个早期项目,还会经历多轮迭代。我希望 sh
  > 脚本内容更像是如果传入了 codex 调用命令,就用传入的(类似制定了目录/用户),没有的话
  > 就掉起默认的。而实际的账号池查看和 pick 在主会话中让 ai 简单进行,你觉得呢?

**本任务交付**:cordee 的 `cordee-codex` skill 原样入库;两个 rawf skill 写明"发起评审前,
本机有 cordee 就按该 skill 选号,把选出的 `CODEX_HOME` 加在启动评审脚本的命令上,没有就
直接运行脚本";两个评审脚本不含任何 cordee 逻辑,只在环境里有 `CODEX_HOME` 时回显一行;
连同 1.8.0 的发版准备。本机安装 cordee 已完成(用户执行),不产生仓库改动。

## 背景与目标

cordee(`../cordee`,v0.1.0)管理本机的多个 Codex 账号:每个账号一个独立的 CODEX_HOME,
`cordee codex pick --path` 按额度给出"现在该用哪个"的 CODEX_HOME 路径;以
`CODEX_HOME=<路径>` 运行官方 codex 即使用该账号。它随包分发一份 Agent Skills 格式的说明
`cordee-codex`(apt 安装后在 `/usr/share/cordee/skills/cordee-codex/SKILL.md`),教 AI 工具
在调用 codex 之前怎样选号、选号失败怎样回退、被限流后怎样重选。

本模板的评审只经 `review.sh` 与 `plan-review.sh` 触发(CLAUDE.md 硬规则)。两个脚本启动
codex 的代码同构:

```bash
setsid codex exec "${model_args[@]}" --json --sandbox read-only -C "$proj" \
  --output-schema <schema> --output-last-message "$raw" "$prompt" </dev/null >"$events" &
```

脚本不设置、也不清除任何登录相关的环境变量,codex 子进程原样继承脚本的环境。所以
**"传入账号就用它、没传就用默认登录"现有脚本已经具备**:codex 自己读 `CODEX_HOME`,
`CODEX_HOME=<目录> bash .ai-workflow/scripts/review.sh` 就是用该目录对应的账号评审,不带
这个变量就是 `~/.codex` 的默认登录。

**沿革。** 本方案的第一版(plan 评审第 01 轮通过、用户 17:50 确认)把选号写进两个脚本:
脚本自己检测 cordee、调用 `pick`、限时、校验输出、回退。实现到两个脚本改完、桩测试
(当时的 tc01 至 tc06)通过时,用户提出上面的意见。改向的理由:

- cordee 还在早期,命令行接口(退出码、`--path`、`--max-age`)会变。写进脚本就是把这套
  接口钉进 `.ai-workflow/`——下游整体替换的目录,cordee 每改一次,模板就要发版、下游就要
  升级。
- 放在主会话里,cordee 相关的知识只存在于它自己的 skill 中;cordee 迭代时替换那一份副本
  即可,脚本与两个 rawf skill 都不用动。
- 主会话能读报错再决定是否重选,不必像脚本那样"任何 codex 失败都重跑一次"(第 01 轮
  plan 评审的范围核对指出过这一点)。

两个脚本的第一版改动已撤回(`git checkout`),当前与 HEAD 相同。目标:装了 cordee 的机器
上,每一轮评审由主会话选号后发起;没装的机器行为与 1.7.x 相同;脚本对 cordee 一无所知。

## 改动范围

| 文件 | 改动 |
|---|---|
| `.claude/skills/cordee-codex/SKILL.md` | 新增:cordee 0.1.0 的 `skills/cordee-codex/SKILL.md` 逐字节副本(已按第一版方案拷入,保留) |
| `.claude/skills/rawf-review/SKILL.md` | 第 1 步补:发起评审前的选号;"codex exec 执行失败"时的重选 |
| `.claude/skills/rawf-plan/SKILL.md` | 第 6 步补同样两点 |
| `.ai-workflow/scripts/review.sh` | 环境里有 `CODEX_HOME` 时,启动 codex 前向 stderr 回显一行;文件头注释补一句 |
| `.ai-workflow/scripts/plan-review.sh` | 同上 |
| `README.md` | 「依赖」加可选的 cordee;「机制速览」加一条;升级 diff 命令加 `.claude/skills/cordee-codex` |
| `docs/decisions/t0018-review-cordee-account-pick.md` | 新增决策记录 |
| `CHANGELOG.md`、`.ai-workflow/TEMPLATE-VERSION` | 1.8.0 条目与升级指引;头部"可整体替换"加 `.claude/skills/cordee-codex`;版本号 |
| `.ai/2026-12-05/review-cordee-pick/assets/tests/` | 测试脚本与 codex 桩(非产品文件);第一版留下的 `run.sh` 重写,cordee 桩删除 |

不是需求直接要求、但实现必需的条目:

- 脚本的回显行:选号从"脚本强制"变成"主会话按 skill 执行",漏了不会报错,只是静默用
  默认登录。有这一行,每轮评审用的是哪个账号目录在脚本输出里看得出来。
- README 升级 diff 命令与 CHANGELOG 头部归类:新目录不匹配现有的
  `.claude/skills/rawf-*` 通配,不登记的话下游升级时拿不到这份副本。
- t0018、CHANGELOG、TEMPLATE-VERSION:关键决策回写与发版同步,按仓库约定。

明确不动:CLAUDE.md、AGENTS.md(都是下游"需人工合并"的文件,规则放进可整体替换的
skill 即可)、hooks、评审指令、评审输出 schema、评审文件格式、review-standards.md、
rawf-implement 与 rawf-report、顶层 `skills/`、`../cordee` 仓库。

**工作区里先于本任务存在的未提交改动**:
`.ai/2026-11-19/review-fingerprint-evidence-bloat/evidence/timing-workspace-hash.txt`
(追加了 5 行实测输出)。它不属于本任务,本任务不改它、提交时不带它;实现评审审的是
相对 HEAD 的全部未提交改动,它会出现在评审的 diff 里。

## 非目标

- 脚本里的任何 cordee 逻辑:检测、选号、限时、输出校验、`CORDEE_PICK_FLAGS`、
  `RAWF_CORDEE_PICK_SECONDS`(第一版的内容,已撤回)。
- 给脚本传一整条 codex 命令:脚本若执行调用方给的任意命令,"评审一定是真实 codex 加固定
  的只读沙箱与 schema 参数"这道保证就弱了。传的是账号目录。
- 脚本专用的账号变量(如 `RAWF_CODEX_HOME`)、脚本校验 `CODEX_HOME` 是否存在、脚本清除
  `CODEX_API_KEY` / `CODEX_ACCESS_TOKEN`:codex 原生的 `CODEX_HOME` 已经够用;清除那两个
  变量是 cordee-codex skill 的规则,由发起方按 skill 加在命令上。
- 在评审文件里记录本轮所用的账号(要改评审文件格式;做法同 t0016 不记录模型)。
- 替用户执行 `cordee codex add` / `login` / `remove`(cordee-codex skill 明文禁止)。
- 本机 `~/.claude/skills/` 的软链、`.agents/skills/` 下的副本(评审者不需要这份说明)。
- 副本的自动同步机制:cordee 发新版后由维护者手动替换副本(见 t0018)。
- README 与 `skills/README.md` 里"不带 `--skill` 时会把本仓的 `rawf-*` 流程 skill 也
  一并列出来"的措辞(新 skill 也会被列出,原句仍然成立),不改。
- 上文那处先于本任务存在的未提交改动的去留。
- 推送、打标签、GitHub Release:评审通过后另行请用户确认。

## 实现方案

### 一、分工

| 谁 | 做什么 | 知道 cordee 吗 |
|---|---|---|
| `cordee-codex` skill(入库副本) | 怎样选号、失败怎样回退、被限流后怎样重选、哪些事不许做 | 是,唯一的知识来源 |
| `rawf-review` / `rawf-plan` | 什么时候选号(每次启动评审脚本之前)、选出的环境加在哪条命令上、失败后什么情况下重选 | 只点名 skill,不重复它的命令与退出码 |
| `review.sh` / `plan-review.sh` | 原样继承调用方环境启动 codex;有 `CODEX_HOME` 时回显一行 | 否 |

### 二、两个评审脚本

1. 启动 codex 的命令行与环境不变:codex 子进程继承脚本的环境,脚本不设置、不清除、不校验
   `CODEX_HOME`、`CODEX_API_KEY`、`CODEX_ACCESS_TOKEN`。
2. 新增的只有一行输出:脚本环境里 `CODEX_HOME` 非空时,启动 codex 前向 stderr 写一行,
   内容含该值;未设置或为空串时不输出,stderr 与 1.7.x 逐字相同。
3. 脚本正文与注释不出现 cordee。文件头注释补一句:调用方可用环境变量 `CODEX_HOME` 指定
   本轮评审所用的 Codex 账号目录(docs/decisions/t0018)。

`CODEX_HOME` 指向的目录不可用时,codex 自己以非零退出,走既有的"codex exec 执行失败"
处理(exit 3、不发布、不消耗轮次);回显行在它前面,能看出用的是哪个目录。

### 三、两个 rawf skill

`rawf-review` 第 1 步、`rawf-plan` 第 6 步各补一段,内容相同(脚本名各自对应):

1. **发起前选号**:本机有 cordee(`command -v cordee`)时,按 `cordee-codex` skill 选号,
   并把选出的环境加在**启动评审脚本的这条命令**上——skill 里写在 `codex` 前面的环境
   (`env … CODEX_HOME=<路径>`),这里写在 `bash .ai-workflow/scripts/<脚本>` 前面;脚本
   启动的 codex 继承它。选号的命令、退出码与失败处理以 skill 为准,这里不重复。
2. **回退**:没有 cordee、没有可用账号或选号失败 → 直接运行脚本(默认登录),不为此停下、
   不提示安装。
3. **每次启动脚本都重新选号**;环境只加在这一条命令上,不 `export`、不设置会话环境里的
   `CODEX_HOME`。
4. 脚本的 stderr 会回显本轮使用的账号目录(环境里的 `CODEX_HOME`);没有这一行,说明
   本轮用的是默认目录。回显只说明用了哪个目录,不说明选号有没有执行过——选号的结果看
   发起命令自己的输出。
5. **失败后重选**:退出码 3 且 stderr 含"codex exec 执行失败"时,若本轮经 cordee 选了号,
   且任务目录里本轮事件流文件(`.review-raw-<NN>.events.jsonl` /
   `.plan-review-raw-<NN>.events.jsonl`)记下的报错是额度用尽或限流 → 按 skill"被限流后"
   的规则重选,再跑**一次**;再次失败、不是这类报错、或本轮没有经 cordee 选号 → 按原有的
   "其它"处理(把 stderr 报用户后停下)。

### 四、入库的 skill

`.claude/skills/cordee-codex/SKILL.md`:cordee 0.1.0 发布的
`skills/cordee-codex/SKILL.md` 的逐字节副本,不改写。副本对应的 cordee 版本记在模板
CHANGELOG 的条目里;cordee 发新版后由维护者手动替换(t0018)。这是模板与 cordee 之间
唯一的耦合点。

### 五、文档与发版

- README:「依赖」加一行可选依赖 cordee(装了就由主会话在发起评审前选号,不装无影响);
  「机制速览」加一条(分工、`CODEX_HOME` 传入、回显行、指向 t0018);「版本与升级」的
  diff 命令加 `.claude/skills/cordee-codex`。
- t0018:背景、决定(分工、传账号目录、回显行、副本入库与同步方式)、被否掉的备选
  (选号写进脚本——实现并用桩测通后放弃;传整条 codex 命令;脚本专用变量;本机软链)、
  影响。
- **版本号 1.8.0**:向后兼容的新增能力(新 skill 与新约定),按分级表是 MINOR。CHANGELOG
  新增 `[1.8.0]` 条目(含升级指引),头部"可整体替换"一行加
  `.claude/skills/cordee-codex`;TEMPLATE-VERSION 改为 1.8.0。

### 六、本机环境(已完成,不属仓库改动)

- cordee 0.1.0 已由用户经 APT 源安装(`cordee doctor` 无失败项),并已添加两个账号。
- `/usr/share/cordee/skills/cordee-codex/SKILL.md` 与 `../cordee` v0.1.0 的同名文件逐字节
  相同(已核对)。

### 七、测试

断言脚本放在 `.ai/2026-12-05/review-cordee-pick/assets/tests/run.sh`,夹具建在项目之外
(`mktemp -d`),拷入改后的 `.ai-workflow/`。codex 桩记下自己看到的 `CODEX_HOME`、
`CODEX_API_KEY`、`CODEX_ACCESS_TOKEN`(是否设置及取值)与启动参数,其余行为转交 1.6.0
任务已入库的桩。留证命令在仓库根执行:
`bash .ai-workflow/scripts/evidence.sh TC-NN -- bash .ai/2026-12-05/review-cordee-pick/assets/tests/run.sh tcNN`。

## 测试用例

"两个脚本"指 plan 评审夹具跑 `plan-review.sh`、实现评审夹具跑 `review.sh` 各一遍。
"固定序列"指
`exec --json --sandbox read-only -C <夹具> --output-schema <schema> --output-last-message <输出文件>`。

| 编号 | 档位 | 前置条件 | 步骤 | 预期结果 | 证据形态 |
|---|---|---|---|---|---|
| TC-01 | A | 调用方环境设了 `CODEX_HOME=<一个目录>`、`CODEX_API_KEY`、`CODEX_ACCESS_TOKEN` | 两个脚本各跑一轮评审 | codex 桩看到的三个变量都等于调用方的值(脚本不改、不清除);启动参数与固定序列逐项相同;stderr 恰有一行回显,含该目录;评审正常发布 | evidence.sh |
| TC-02 | A | 测试进程的环境里有 `CODEX_API_KEY` 与 `CODEX_ACCESS_TOKEN` | 按 cordee-codex skill 的写法发起:`env -u CODEX_API_KEY -u CODEX_ACCESS_TOKEN CODEX_HOME=<目录> bash <脚本>`,两个脚本各一轮 | codex 桩看到 `CODEX_HOME` 为该目录,另两个变量未设置;stderr 有回显行;评审正常发布 | evidence.sh |
| TC-03 | A | ① 调用方环境没有 `CODEX_HOME`;② `CODEX_HOME` 设为空串 | 两种情形下两个脚本各跑一轮评审 | ① codex 桩看到 `CODEX_HOME` 未设置;② 看到空串;两种情形 stderr 都没有回显行,启动参数与固定序列逐项相同,评审正常发布 | evidence.sh |
| TC-04 | A | `CODEX_HOME` 指向不存在的目录;codex 桩设为以非零退出且不写输出(模拟 codex 在该目录下无法运行) | 两个脚本各跑一次;去掉该变量、恢复桩后重跑 | exit 3,stderr 有含该目录的回显行与"codex exec 执行失败",没有评审文件;重跑发布的是第 01 轮 | evidence.sh |
| TC-05 | A | - | grep 两个脚本 | 两个脚本都不含 `cordee`(不区分大小写)、`CODEX_API_KEY`、`CODEX_ACCESS_TOKEN`,也没有给 `CODEX_HOME` 赋值或取消设置的语句 | evidence.sh |
| TC-06 | A | 本机已用 apt 安装 cordee 0.1.0 | `cmp` 入库副本与 `/usr/share/cordee/skills/cordee-codex/SKILL.md`;核对副本 frontmatter 的 `name` | 两者逐字节相同;`name` 为 `cordee-codex` | evidence.sh |
| TC-07 | A | 本机已装 cordee 并添加了账号,真实 codex 已登录 | 在项目外的空目录里,按 cordee-codex skill「AI 工具自己执行命令」的写法跑一句话指令:真实 `cordee codex pick --path`,选中则以 `env -u … CODEX_HOME=<路径> codex exec` 运行,否则直接 `codex exec` | `pick` 的结果只能是"0 且输出为已存在目录的绝对路径"或"4";打印走了哪一支;codex 以 0 退出 | evidence.sh |
| TC-08 | A | - | 跑 1.6.0 任务套件(review-model-override)的 tc01 至 tc05;对两个脚本跑 `bash -n` | 全部 exit 0 | evidence.sh |
| TC-09 | A | - | grep 断言 | CHANGELOG 的 `[1.8.0]` 在 `[1.7.1]` 之前、含「升级指引」并写明副本对应 cordee 0.1.0,头部"可整体替换"一行含 `.claude/skills/cordee-codex`;TEMPLATE-VERSION 为 1.8.0;README「依赖」「机制速览」提到 cordee,升级 diff 命令含 `.claude/skills/cordee-codex`;rawf-review、rawf-plan 各点名 `cordee-codex` 并提到 `CODEX_HOME`,且"失败后重选"一段都写明三种去向(额度用尽或限流时重选后再跑一次、不是这类报错不重跑、再次失败报用户后停下);t0018 存在 | evidence.sh |

C 档 0 条。非 happy-path:TC-03 ②、TC-04。

评审通过前无法留证、但会如实汇报的一项:本方案修订后的 plan 评审与本任务的实现评审,
都由主会话按 cordee-codex skill 选号后发起(真实 cordee、真实 codex);实现评审用的是
改后的 `review.sh`,它 stderr 的回显行写进汇报。TC-07 留证时若 `pick` 返回 4,"选中
账号"一支就没有得到真机验证,汇报里写明这一点。

## 风险与回滚

- **漏选号不报错**:选号靠主会话按 skill 执行,漏了只会静默用默认登录。缓解:两个 rawf
  skill 把它写成发起评审的固定一步(每次进入该步骤都会读到);脚本回显本轮使用的账号
  目录,没有回显即用的是默认目录。
- **人手动运行脚本不会自动选号**:要自己在命令前加 `CODEX_HOME=<目录>`。
- **账号 home 与默认 home 的差异**:cordee 为每个账号从 `~/.codex/config.toml` 生成
  `config.toml`(去掉登录相关的键,其余继承),会话记录各自分开。评审是一次性的
  `codex exec`,不依赖会话记录;某个账号 home 导致评审异常时,可
  `cordee codex disable <名称>` 停用后重跑。
- **副本过时**:入库副本不随 cordee 升级自动更新;cordee 改了接口而副本没换时,主会话会
  按旧说明选号,失败则回到默认登录。
- **OpenAI 条款**:cordee README 提示,轮换多个账号来延续额度有被封号的风险,由使用者
  自行判断。本机没装 cordee 就没有这个行为。
- 回滚:删除两个 rawf skill 里新增的段落即回到默认登录;脚本的回显行、入库副本与文档
  改动各自独立,可分别还原。
