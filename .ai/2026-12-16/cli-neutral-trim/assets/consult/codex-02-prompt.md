你是受邀的独立核对者,只读分析本仓库(rawf 工作流模板),不修改任何文件。请对下面 7 条"把判断点改成简单规则"的提案逐条挑错,结论要落到仓库里的事实(脚本的实际行为、stderr 文案、skill 原文、docs/decisions 里的数据),不要泛泛而谈。

## 已经定下来的前提(不用再议)

- 取消两个 Claude Code hook(gate-plan.sh、gate-review.sh),不给任何 CLI 配 hook,只靠规则与脚本。
- 任何 CLI 都可以当开发方;默认评审方按开发方固定:Codex 开发→Claude 审,其余→Codex 审;评审脚本只支持 codex 与 claude 两种评审方;用户点名时覆盖默认。
- 每个 rawf 任务都跑 plan 评审(取消"预计 > 10 文件才强制")。
- 评审意见的逐条记账(「评审建议处置」表、「plan 评审 minor 与建议交接」节、summary 逐条处置)取消;C 档 ≤ 1/3 配额取消;机械性更正的单元格标注格式取消。
- 结论由脚本推导、分轮核验、轮次上限(plan 3 轮、实现 3 轮)、看门狗与锁、evidence.sh 与 evidence-check.sh、「需求原文」「非目标」、评审的范围核对,都保留;evidence-check.sh 与 A/B/C 档位列本次不改脚本。
- cordee(管理本机多个 CLI 账号的工具)升级到 0.7.0 后接口已变:`cordee codex pick` 不存在了;现在是 `cordee account list [agent] --json`(只读本地缓存,不联网)与 `cordee account refresh [agent] --json`(联网查登录与额度,不发 prompt,默认 30s 超时)。list 的输出形如
  `{"identities":[{"agent":"codex","type":"native","identity":"native","status":"signed_in","stale":false,"quotas":[{"window":"7d","remaining":66,"unit":"percent","resets_at":"…"}],"quota_status":"available","login_dir":null},{"agent":"codex","type":"managed","identity":"account:business","alias":"business","status":"signed_in","quotas":[{"window":"5h","remaining":100,…},{"window":"7d","remaining":60,…}],"quota_status":"available","login_dir":"/home/alice/.codex-work"}]}`。
  维护者的要求:cordee 只用于查询与多账号时的额度刷新;由 AI 调用并阅读返回结果,不把字段与命令写死在脚本里;list 只有原生账号、或 cordee 出错时,直接用官方 CLI 的原生登录。托管账号的登录目录取 `identities[].login_dir`,Codex 评审设为 CODEX_HOME、Claude 评审设为 CLAUDE_CONFIG_DIR,只加在启动评审脚本的那一条命令上。仓库里现有的 `.claude/skills/cordee-codex/SKILL.md` 是旧接口的副本,将被删除。

## 待核对的 7 条提案

维护者的原则:"判断整得简单点更好"。每条给出【现状】与【提案】。

1. **要不要走 rawf**
   【现状】CLAUDE.md:"例外:纯文档、拼写级改动可跳过流程,但需先向用户声明";skills/README.md 对顶层 skills/ 下的规范文件另有一套说法。
   【提案】不改变任何行为的文字、拼写修正可跳过(先声明);其余一律走;用户明确说不走才不走;拿不准就走。

2. **选评审账号(cordee)**
   【现状】rawf-review 第 1 步与 rawf-plan 第 6 步按旧 skill 的退出码分支(见原文)。
   【提案】没有 cordee → 直接跑;有 → 列出评审方 CLI 的账号:只有原生账号 → 直接跑;有多个账号 → 先 refresh 一次,选剩余额度最多的(每个账号取各窗口里最紧的那个来比),并列选原生;选中托管账号 → 取 login_dir 设到对应环境变量,取不到就用原生并说明一句;cordee 任何一步出错 → 用原生。

3. **评审脚本异常(exit 3)怎么处置**
   【现状】rawf-review 第 1 步按 stderr 关键词分 7 支("证据核验未通过""已终止""结构不合法""进行中""旧版锁目录""codex exec 执行失败"且经 cordee 选号、其它);rawf-plan 第 6 步另有一套。
   【提案】三支:证据核验未通过 → 补证据后重跑(不开新轮);评审方因额度用尽或限流失败 → 换账号重跑一次;其余 → 原样重跑一次,再失败把 stderr 报给用户。
   请特别核对:review.sh 与 plan-review.sh 里所有会 exit 3 的路径(逐一列出其 stderr 文案),哪些"原样重跑一次"是无意义甚至有害的(例如轮次上限、锁被持有、字段非法、同轮已有评审文件),这条三支规则应如何改写才既简单又不出错。

4. **偏差要不要问用户**
   【现状】rawf-implement 第 4 步:收窄 / 替代 / 追加三分类;"偏差若动到方案的核心(架构、接口),先停下来问用户";追加类不得自行实现。
   【提案】两支:交付物或对外行为比 plan 多了或少了 → 停下问用户;同一目标换做法 → 在实现记录记一行,继续。

5. **用例怎么留证**
   【现状】A/B/C 三档 + "凡可自动化者走 A 档、不降档" + blocked 协议(见 review-standards.md「测试证据档位」、rawf-implement 第 5~6 步)。
   【提案】两支:一条非交互命令能判定的 → evidence.sh 留证(A);不能的 → 写陈述加锚点(B、C 两个标记都保留,机器同等对待)。plan 里声明了用命令验证的用例,实测做不到 → 停下问用户。

6. **评审意见采不采纳**
   【现状】阻断问题必须修;「测试缺口」「建议」逐条写处置与理由。
   【提案】阻断问题必须修(认为是误报就原样交用户裁决);其余值得就顺手做,不用记账;会增减交付的建议按第 4 条处理。

7. **什么时候找用户**
   【现状】散落在四个 rawf skill 与 CLAUDE.md 各处。
   【提案】收成一张清单,清单之外不打断用户:① 确认方案;② 确认提交;③ 实现评审出现 plan-blocker;④ 评审轮次到上限仍未通过;⑤ 交付增减(第 4 条);⑥ 用例无法按 plan 的方式验证;⑦ 认为某条阻断问题是误报;⑧ 评审脚本异常且重跑后仍失败。
   请核对:现有四个 skill、CLAUDE.md、AGENTS.md 里所有"停下 / 问用户 / 交用户 / 报用户 / 用户裁决 / 用户确认"的地方,有没有这 8 项覆盖不到的。

## 输出要求

- 对每条给:结论(同意 / 需修改 / 不同意)、依据(仓库里的具体位置)、这条简单规则会出错或漏掉的具体情形、你建议的最终文字(一两句,能直接写进工作流正文)。
- 最后一节「漏掉的判断点」:开发 AI 在这个工作流里还要做判断的其它分支点(不含评审者一侧的判断),逐个给一句简单规则;没有就写"无"。
- 简体中文、Markdown,总长不超过 180 行。直接给结论,不复述文件内容。
