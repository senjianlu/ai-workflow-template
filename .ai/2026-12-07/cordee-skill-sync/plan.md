---
status: approved
task: cordee-skill-sync
date: 2026-12-07
approved_at: 2026-12-07 17:33 (用户确认:"用 1.8.1 开始吧",发版号按 PATCH 定为 1.8.1)
evidence_format: v1
---

# 方案:跟进 cordee 0.2.0——替换入库的 cordee-codex 副本,rawf 选号段改引用新版写法

## 需求原文

> 这个项目的 ai 工作流随 cordee 更新也需要更新ixa

(末尾"ixa"按"一下"的输入误差理解。)

**本任务交付**:入库的 `.claude/skills/cordee-codex/SKILL.md` 换成 cordee 0.2.0 随包分发的
那一份;`rawf-review`、`rawf-plan` 的选号段改为直接引用新版 skill 为评审脚本这类场景写的
「③ 包装脚本」,并接上新版"所有账号耗尽时提示重置卡"的规则;连同 1.8.1 的发版准备。

## 背景与目标

1.8.0(docs/decisions/t0018)让主会话在每次发起评审之前按入库的 `cordee-codex` skill 选号,
把选出的 `CODEX_HOME` 加在启动评审脚本的那条命令上;两个评审脚本不含 cordee 逻辑。t0018
第 5 条规定:入库副本是 cordee 随包 SKILL.md 的逐字节副本,cordee 发新版后由模板维护者手动
替换,替换时核对两个 rawf skill 对它的引用是否仍然对得上。

本机 cordee 已经是 0.2.0(`dpkg-query` 为 0.2.0,`cordee version` 的 commit 为 22d37b4),
`/usr/share/cordee/skills/cordee-codex/SKILL.md` 与 cordee 仓库 `v0.2.0` tag 的
`skills/cordee-codex/SKILL.md` 逐字节相同(已核对)。入库副本仍是 0.1.0 的。两版 skill 的
差异(`diff` 实测):

1. 规则 3 末尾加一句:环境也可以加在一条会启动 codex 的脚本命令上,由脚本启动的 codex
   继承(见「脚本写法」③)。
2. 新增规则 6「所有账号都已耗尽时」:选号以退出码 4 失败、原因为 `all_exhausted` 时,
   可以运行 `cordee codex reset list --json` 查看哪些账号有重置卡,并告诉用户可以自己运行
   `cordee codex reset use <名称>` 用掉一张。
3. 「禁止」新增一条:不替用户执行 `cordee codex reset use`。
4. 新增「脚本写法」③ 包装脚本:要运行的脚本自己会启动 codex、且不应为 cordee 改动时(原文
   举的例子就是"一个内部运行 `codex exec` 的评审脚本"),先选号,再把
   `env -u CODEX_API_KEY -u CODEX_ACCESS_TOKEN CODEX_HOME=<路径>` 加在运行脚本的那条命令上;
   前提是脚本自己不改写 `CODEX_HOME`、不设置 `CODEX_API_KEY` 与 `CODEX_ACCESS_TOKEN`;
   被限流后由调用方判断,以 `cordee codex pick --path --max-age 0` 重新选号再运行一次脚本。
5. ①②③ 片段里选号失败时的 stderr 提示由中文改为英文。

没变的:`pick --path` 的用法、退出码 0 / 4 / 其它的含义、规则 4「被限流后」(`--max-age 0`)、
规则 1 至 3 的主体、①② 的代码结构。

1.8.0 的两个 rawf skill 是在没有 ③ 的时候写的,所以自己做了一次转述:"skill 里写在 `codex`
前面的环境(`env … CODEX_HOME=<路径>`),这里写在 `bash .ai-workflow/scripts/<脚本>` 前面"。
0.2.0 的 ③ 正是这件事的权威写法;再保留转述,同一件事就有两处描述,cordee 下次改写法时
容易对不上——t0018 第 4 条要 cordee 的知识只放在它自己的 skill 里。另外,rawf 现在写着
"没有可用账号 → 直接运行脚本,不为此停下",读起来像是盖过了新规则 6,需要一句话说明两者
怎么并存。

目标:副本与本机 cordee 0.2.0 一致;两个 rawf skill 对副本的引用全部对得上且不重复 skill 的
命令;评审脚本、闸门协议、没装 cordee 的机器的行为都不变。

## 改动范围

| 文件 | 改动 |
|---|---|
| `.claude/skills/cordee-codex/SKILL.md` | 换成 `/usr/share/cordee/skills/cordee-codex/SKILL.md`(cordee 0.2.0)的逐字节副本 |
| `.claude/skills/rawf-review/SKILL.md` | 第 1 步「发起前选 Codex 账号」段:改为引用 ③;回退一条补"所有账号耗尽时提示重置卡" |
| `.claude/skills/rawf-plan/SKILL.md` | 第 6 步同名段:同上 |
| `CHANGELOG.md` | 新增 `[1.8.1]` 条目(含升级指引,写明副本对应 cordee 0.2.0) |
| `.ai-workflow/TEMPLATE-VERSION` | `version: 1.8.1` |
| `.ai/2026-12-07/cordee-skill-sync/` | 任务产物;`assets/tests/run.sh` 测试脚本(非产品文件) |

不是需求字面要求、但实现必需的条目:

- 两个 rawf skill 的改写:见「背景与目标」末两段——副本换了,rawf 里那段转述与新版 ③ 成了
  重复描述,回退一条与新规则 6 的关系也需要写明;不改,"工作流随 cordee 更新"就只做了一半。
- CHANGELOG 与 TEMPLATE-VERSION:副本与两个 rawf skill 都属"可整体替换",下游只能经发版
  拿到;发版提交须同步这两处(README「发布纪律」)。

明确不动(并说明为何不必动):

- `review.sh`、`plan-review.sh`:③ 的前提(脚本自己不改写 `CODEX_HOME`、不设置
  `CODEX_API_KEY` / `CODEX_ACCESS_TOKEN`)1.8.0 已满足,这正是 t0018 决定 2 的约定;
  TC-04 核对它仍成立。
- `README.md`:「依赖」「机制速览」里的 cordee 描述不含版本号,在 0.2.0 下仍然准确;升级
  diff 命令已含 `.claude/skills/cordee-codex`。
- `docs/decisions/t0018-review-cordee-account-pick.md`:决定不变(选号在主会话、传
  `CODEX_HOME`、cordee 的知识只在它自己的 skill 里、副本入库并手动替换)。本任务就是其
  第 5 条规定的替换动作,副本版本按该条记在 CHANGELOG 条目里。
- CLAUDE.md、AGENTS.md、hooks、settings.json、评审指令与 schema、review-standards.md、
  rawf-implement、rawf-report、顶层 `skills/`、cordee 仓库。

## 非目标

- 评审脚本里的任何 cordee 逻辑(t0018 已否)。
- 在 README 或 doctor 类检查里写 cordee 的最低版本:下游机器仍是 0.1.0 时,只有"查看重置卡"
  一步不可用(见风险),在 1.8.1 的升级指引里提一句升级即可。
- 副本的自动同步机制(t0018 已否:不入库软链的做法下游拿不到)。
- 替用户执行 `cordee codex reset use`、`add`、`login`、`remove`(skill 明文禁止)。
- 改写上次任务(`.ai/2026-12-05/review-cordee-pick/`)的测试脚本:它的 tc06 断言副本对应
  0.1.0、tc09 断言 1.8.0,本任务之后必然不成立;那是历史任务的证据,`.ai/` 历史只增不改。
  本任务只复用它仍然成立的 tc01 至 tc05 与 tc08 作回归。
- 本机升级 cordee(已是 0.2.0,不产生仓库改动)。
- 推送、打标签、GitHub Release:评审通过后另行请用户确认。

## 实现方案

### 一、替换副本

把 `/usr/share/cordee/skills/cordee-codex/SKILL.md` 原样拷到
`.claude/skills/cordee-codex/SKILL.md`,不改写。来源三方一致:dpkg 记录的版本为 0.2.0;
与 cordee 仓库 `v0.2.0` tag 下的同名文件逐字节相同(TC-01 留证)。

### 二、两个 rawf skill 的选号段

`rawf-review` 第 1 步与 `rawf-plan` 第 6 步各有一段「发起前选 Codex 账号」,两处改法相同,
脚本名各自对应(`review.sh` / `plan-review.sh`):

1. **发起方式改为引用 ③**:删去"skill 里写在 `codex` 前面的环境(`env … CODEX_HOME=<路径>`),
   这里写在 `bash .ai-workflow/scripts/<脚本>` 前面……脚本启动的 codex 继承它"这段转述,
   改为:照 `cordee-codex` skill「脚本写法」③(包装脚本)选号并启动,③ 里的脚本就是
   `bash .ai-workflow/scripts/<脚本>`;启动评审脚本的命令照旧以后台方式运行。
   "选号的命令、退出码与失败处理以该 skill 为准,这里不重复"一句保留。
2. **回退一条补一句**:"没有 cordee、没有可用账号或选号失败 → 直接运行脚本(默认登录),
   不为此停下、不提示安装"保留;其后补:选号因所有账号都已耗尽而失败时,按该 skill 把哪些
   账号有重置卡告诉用户,用不用由用户决定;照旧直接运行脚本,不等用户回复。
3. 其余各条不变:每次启动脚本都重新选号、不 `export`、不设置会话环境里的 `CODEX_HOME`;
   脚本 stderr 的回显及其含义;"codex exec 执行失败"时按事件流判断额度用尽或限流、按
   skill"被限流后"重选后再跑一次的三种去向(新版 ③ 末尾写的做法与此一致,措辞不必改)。

rawf 两处都不出现 cordee 的具体命令(`cordee codex pick`、`reset list`、`reset use`、
`--max-age`),只点名 skill、规则与小节(t0018 第 4 条)。

### 三、发版 1.8.1

- 建议按 **PATCH** 发布:模板自己的闸门协议、脚本与评审都没变,变的是入库的依赖说明与
  两段引用它的文字;重置卡只是一条提示,不改变评审的发起、回退与分流。若用户认为"提示重置卡"
  算新增能力,改按 MINOR 发 1.9.0,其余不变——在确认闸由用户裁定。
- CHANGELOG 新增 `[1.8.1]`(在 `[1.8.0]` 之前):`### Changed` 写副本换为 cordee 0.2.0
  (要点同「背景与目标」差异 1 至 5)与两个 rawf skill 的改动;`### 升级指引` 写:
  - 可整体替换:`.ai-workflow/`(本版只改了 TEMPLATE-VERSION);`.claude/skills/rawf-plan`、
    `.claude/skills/rawf-review`、`.claude/skills/cordee-codex`。
  - 需人工合并:无。
  - 本机:装了 cordee 的机器建议升级到 0.2.0;仍是 0.1.0 时选号与回退照常,只有查看重置卡
    的命令不存在,那一步失败不影响评审。
  - 不需要迁移;未变清单(脚本、hooks、settings.json、评审指令与 schema、评审文件格式、
    review-standards.md、CLAUDE.md、AGENTS.md、README.md、rawf-implement、rawf-report)。
- 头部"可整体替换"一行已含 `.claude/skills/cordee-codex`,不改。
- TEMPLATE-VERSION 改为 `version: 1.8.1`。

### 四、测试

断言脚本 `.ai/2026-12-07/cordee-skill-sync/assets/tests/run.sh tcNN`,每条断言打印
`[OK]` / `[FAIL]`,全部成立 exit 0。夹具建在项目之外(`mktemp -d`)。cordee 仓库位置取
`CORDEE_SRC`,缺省 `$HOME/Projects/cordee`。回归复用上次任务的
`.ai/2026-12-05/review-cordee-pick/assets/tests/run.sh`(下称"1.8.0 套件")。

"③ 片段"指从入库副本里 `### ③ 包装脚本` 之后第一个 ```` ```bash ```` 代码块原样取出的
文本,测试只把其中的 `$script` 设为一个探针脚本;探针只用 shell 内建命令,把自己看到的
`CODEX_HOME`、`CODEX_API_KEY`、`CODEX_ACCESS_TOKEN`(是否设置及取值)写到文件,不调用 codex。

## 测试用例

| 编号 | 档位 | 前置条件 | 步骤 | 预期结果 | 证据形态 |
|---|---|---|---|---|---|
| TC-01 | A | 本机经 apt 装有 cordee;cordee 仓库在 `CORDEE_SRC` | 核对副本来源:`dpkg-query` 版本;`cmp` 副本与已安装文件;`cmp` 副本与 `git -C $CORDEE_SRC show v0.2.0:skills/cordee-codex/SKILL.md`;取副本 frontmatter 的 `name`;`cordee codex pick --help` 与 `cordee codex reset list --help` | 版本为 0.2.0;两次 `cmp` 都相同;`name` 为 `cordee-codex`;`pick --help` 含 `--path` 与 `--max-age`,`reset list --help` exit 0 | evidence.sh |
| TC-02 | A | - | 在副本里查 rawf 引用的锚点 | 含 `### ③ 包装脚本` 标题、规则 4「被限流后」、规则 6 的 `all_exhausted` 与 `cordee codex reset list`、禁止项 `cordee codex reset use` | evidence.sh |
| TC-03 | A | - | 对 rawf-review、rawf-plan 各取「发起前选 Codex 账号」所在步骤的文本做断言 | 两处都:点名 `cordee-codex`、含 `③` 与 `包装脚本`、含各自的 `bash .ai-workflow/scripts/<脚本>`、含 `重置卡`、`被限流后`、`额度用尽或限流`、`不是这类报错`、`再次失败`;重置卡那一句限定在 `所有账号都已耗尽` 时,并写明 `由用户决定` 与 `不等用户回复`(只是提示,不阻断评审、不代用户用卡;plan 评审 A-01);都不再含旧转述"skill 里写在 `codex` 前面的环境";全文不含 `cordee codex`(具体命令)与 `--max-age` | evidence.sh |
| TC-04 | A | - | `git diff --quiet 224b866 -- .ai-workflow/scripts/`;跑 1.8.0 套件 tc05 | 两个评审脚本相对 1.8.0 未改;tc05 通过(脚本不含 cordee、`CODEX_API_KEY`、`CODEX_ACCESS_TOKEN`,没有给 `CODEX_HOME` 赋值或取消设置的语句)——③ 的前提成立 | evidence.sh |
| TC-05 | A | 本机装有 cordee 0.2.0 并有账号 | 调用方环境设 `CODEX_API_KEY`、`CODEX_ACCESS_TOKEN` 为占位值、不设 `CODEX_HOME`,用真实 cordee 执行 ③ 片段 | 只可能两种结果之一并打印走了哪一支:① 选中——探针看到 `CODEX_HOME` 为已存在目录的绝对路径,且它是 `cordee codex list --json` 中某个账号的 `home`,两个 API 变量未设置;② 回退——stderr 含 `running the script with the caller's environment`,探针看到调用方原有的三个变量。走②时汇报里写明"选中"一支没有得到真机验证 | evidence.sh |
| TC-06 | A | - | 异常路径,执行同一 ③ 片段两次:① PATH 前置一个假 `cordee`(`codex pick` 以退出码 4 结束、无输出);② PATH 里没有 cordee(临时 bin 目录只链入片段要用的 `env`、`bash`) | ① stderr 恰含 `cordee: pick failed (exit code 4), running the script with the caller's environment`,探针看到调用方原有的三个变量;② stderr 为空,探针同样看到调用方原有的三个变量 | evidence.sh |
| TC-07 | A | - | grep 断言与范围核对 | CHANGELOG 的 `[1.8.1]` 在 `[1.8.0]` 之前,条目含 `### 升级指引` 与 `cordee 0.2.0`;头部"可整体替换"一行仍含 `.claude/skills/cordee-codex`;TEMPLATE-VERSION 为 `version: 1.8.1`;相对 224b866 改动与新增的文件(含未跟踪)只在「改动范围」表列出的路径内 | evidence.sh |
| TC-08 | A | - | 跑 1.8.0 套件的 tc01、tc02、tc03、tc04、tc08 | 全部 exit 0(脚本原样继承 `CODEX_HOME`、回显行、默认登录、目录不可用时 exit 3,以及 1.6.0 套件与 `bash -n` 的回归) | evidence.sh |

C 档 0 条。非 happy-path:TC-05 ②、TC-06。

若用户裁定按 MINOR 发 1.9.0,TC-07 中的 `1.8.1` 相应改为 `1.9.0`。

评审通过前无法留证、但会如实汇报的一项:本任务的 plan 评审与实现评审都由主会话按 0.2.0 的
skill(③ 的写法)选号后发起,真实 cordee、真实 codex;汇报里写明选号结果与脚本 stderr 的回显。

## 风险与回滚

- **下游机器仍是 cordee 0.1.0**:副本说的是 0.2.0 的接口。`pick --path`、退出码 4、
  `--max-age 0` 两版相同,选号、回退与限流重选照常;0.1.0 没有 `reset list`,规则 6 那一步
  会以"未知命令"失败,只少一条提示,不影响评审。升级指引里提示升级。
- **③ 的前提靠约定维持**:脚本若以后改写 `CODEX_HOME` 或设置 API 变量,③ 的环境就会被盖掉。
  t0018 决定 2 已把"脚本不设置、不清除登录相关变量"定为约定,1.8.0 套件 tc05 断言它;以后
  改脚本须守住。
- **整条 ③ 以后台运行时,选号结果要到评审结束才看得到**:没有可用账号时脚本照样以默认登录
  运行;"所有账号都已耗尽"的提示可能晚于评审启动才给出。它只是提示,不改变分流,可以接受。
- **查看重置卡会联网**:`reset list` 每次现读额度(cordee 0.2.0 CHANGELOG),只读,不用掉
  任何卡;用卡只由用户自己执行。
- **副本再次过时**:cordee 下一次发版后重复本任务(t0018 第 5 条)。
- **发版分级**:PATCH 与 MINOR 的取舍交用户在确认闸裁定。
- 回滚:还原副本与两段 rawf 文字即回到 1.8.0 的行为;CHANGELOG 与 TEMPLATE-VERSION 随之还原。
