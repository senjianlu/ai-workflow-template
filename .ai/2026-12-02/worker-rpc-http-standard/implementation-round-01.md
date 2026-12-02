---
task: worker-rpc-http-standard
round: 01
date: 2026-12-02
---

# 实现记录:第 01 轮

评审模型声明:用户指出本任务的评审模型应为 6-astra、推理强度 high(2026-12-02:"刚刚的模型
有问题不是 6-astra high"),plan.md frontmatter 已写 `plan_review_model` / `impl_review_model`
为 `gpt-6-astra`,两个 effort 字段为 `high`。

实施顺序说明:本任务的大部分文件是在补建任务目录之前、按"纯文档例外"写成的;plan 评审
两轮之后,本轮只把评审修订落到这些文件上。下表描述的是相对 `v1.7.0` 的全部改动。

## 本轮改动

| 文件 | 改动摘要 |
|---|---|
| `skills/stack-worker/SKILL.md` | 版本 2.0.0。新增「怎么用这份规范」:分篇索引、适用范围(框架应用、仅调用方)、存量处理、与官方文档和官方 skills 的分工。标准栈改三行:运行时(不写 `nodejs_compat` 标志)、入口(默认导出承载 `fetch`、`scheduled`、`queue` 等平台事件处理器,业务 RPC 方法放具名类 `<Name>Rpc`)、测试(经 `exports` 访问 Worker);加选型说明两条。「目录」改为 `src/` 布局。工程约定:入口一条改写,判定口径里的"根"改为"`src/` 根",新增结构化日志一条。契约文档一节指向两篇 |
| `skills/stack-worker/references/rpc.md` | 新增。提供方:具名入口类、单个对象入参、`RpcResult` 结果形态与各情形的返回方式、入参校验、数据形态、幂等。调用方:绑定、官方多配置类型生成、封装模块。契约演进、测试、契约文档表头 |
| `skills/stack-worker/references/http.md` | 新增。什么时候提供 HTTP;协议归属(约定只约束自有接口,第三方回调遵循上游协议);路由;响应体;状态码与通用错误码表;响应头;入参;健康检查;版本;鉴权(先选通道、共同规则、Cloudflare Access 含 AUD 校验、Bearer 密钥、第三方回调、不采用的方式);幂等;测试;契约文档表头 |
| `skills/stack-worker/review-focus.md` | 新增 RPC、HTTP、鉴权三组关注点 |
| `skills/stack-worker/CHANGELOG.md` | 新增 2.0.0 条目:不兼容(目录、RPC 入口,各附迁移做法)、新增、修正(`nodejs_compat`)、取舍记录、待实测、官方来源表 |
| `AGENTS.md` | 「目录约定」原则第一条:"应用一律平铺,不建 `src/`"改为"应用内部结构以所遵循的栈规范为准;栈规范没有规定时平铺" |
| `README.md` | 「栈规范 skills」末尾指向 `skills/README.md` 的相对链接改为模板仓绝对链接 |
| `docs/decisions/t0013-workers-standard-stack.md` | 顶部补注:哪几条已被 stack-worker 2.0.0 改变 |
| `CHANGELOG.md` | 新增 `[1.7.1]` 条目与升级指引 |
| `.ai-workflow/TEMPLATE-VERSION` | `version: 1.7.1` |

plan 评审修订在本轮落到文件上的部分:

- SKILL.md 与 rpc.md:默认导出由"只承载 `fetch` 与 `scheduled`"改为承载所需的平台事件处理器;
  RPC 类上不放平台事件处理器。
- http.md:新增「协议归属」一节并在幂等、第三方回调两处呼应;路由注明框架应用沿用框架
  路由;版本头改述为"声明而非选择机制,不兼容变更新开端点";耗时操作区分"已受理"与
  "已完成";Access 一节加 AUD 配置与三步检查表,并把 `ctx.access.aud` 的形态列为待实测。
- review-focus.md 与 skill 的 CHANGELOG 随之更新;CHANGELOG 加官方来源表。

## plan 评审 minor 与建议交接

`plan-review.sh __minors` 的输出只有正式第 01 轮的三条建议(第 02 轮没有 minor 与建议)。
默认模型那一次评审按用户指示不计入轮次,它的条目不在脚本输出里,另列于后。

| 来源 | 内容 | 处置 |
|---|---|---|
| plan/01/A-01 | 建议明确框架应用沿用自身路由机制,手写分发与 Hono 的选型规则只适用于纯 Worker | 已在 plan 修订中解决;http.md「路由」写明框架应用沿用框架自己的路由机制 |
| plan/01/A-02 | 建议补充耗时操作"已受理"与"已完成"的区别,以及后台执行方式的选择边界 | 已在 plan 修订中解决;http.md 鉴权共同规则区分"持久化后返回 202"与"`ctx.waitUntil` 只用于允许丢失的短时工作" |
| plan/01/A-03 | 建议给关键平台结论保留官方来源及调研日期 | 已在 plan 修订中解决;来源表写进 plan 与 skill 的 CHANGELOG |

正式第 01 轮的 major(R-01:第三方回调被统一的请求格式与幂等键规则覆盖)已在 plan 修订中
解决,第 02 轮核验通过。

默认模型那一次(`assets/plan-review-default-model-voided.md`)的条目,用户裁定全部并入:

| 来源 | 内容 | 处置 |
|---|---|---|
| D:R-01(major) | Access 鉴权只检查 `ctx.access` 是否存在,没有限定管理应用的 audience | 已在 plan 修订中解决;http.md 加 AUD 配置与检查顺序(503 / 401 / 403) |
| D:R-02(major) | 默认入口只允许 `fetch` 与 `scheduled`,与队列消费冲突 | 已在 plan 修订中解决;默认导出承载平台事件处理器 |
| D:A-01 | 耗时操作区分短时后台工作与需要可靠完成的任务 | 同 plan/01/A-02 |
| D:A-02 | 明确 `X-Contract-Version` 是版本说明还是选择机制 | 已在 plan 修订中解决;http.md「版本」改述 |
| D:A-03 | 把各仓现状整理成表 | 已在 plan 修订中解决;对照表在 plan「调研依据」 |
| D:A-04 | 为近期平台变化附官方来源与适用版本 | 同 plan/01/A-03 |

## 修复对照

本轮为第 1 轮,不适用。

| 评审问题编号 | 严重度 | 修复方式 |
|---|---|---|

## 评审建议处置

本轮为第 1 轮,不适用。

| 编号 | 处置 | 理由 |
|---|---|---|

## 测试结果

留证命令(仓库根):
`bash .ai-workflow/scripts/evidence.sh TC-NN -- bash .ai/2026-12-02/worker-rpc-http-standard/assets/tests/run.sh tcNN`。
各用例的断言数:TC-01 13 条、TC-02 38 条、TC-03 21 条、TC-04 6 条、TC-05 12 条,全部成立。
TC-03 的状态码表检查实际解析到 10 行带错误码的记录;夹具(让 `UNAVAILABLE` 同时对应 503
与 500)被检查函数判为失败。

| 编号 | 档位 | 结果 | 证据 |
|---|---|---|---|
| TC-01 | A | pass | TC-01.log |
| TC-02 | A | pass | TC-02.log |
| TC-03 | A | pass | TC-03.log |
| TC-04 | A | pass | TC-04.log |
| TC-05 | A | pass | TC-05.log |

## 与方案的偏差

无。

| 编号 | 类型 | 内容 | 原因 | 处置 |
|---|---|---|---|---|

## 停车场

- **规范里待实测的两点**:service token 请求下 `ctx.access` 与 `getIdentity()` 的实际内容;
  `ctx.access.aud` 的具体形态。要等第一个下游仓实际接入 Cloudflare Access 时验证,之后回写
  `skills/stack-worker`。
- **下游仓的迁移**(plan 非目标第 1 条):telegram、catalog 迁到 `src/` 与具名 RPC 入口;link
  对齐标准形态;frontend 改用生成的类型并合并两个封装里重复的逻辑;各仓把存量不符之处记为
  已知偏离。各自在自己的仓里做。
- **frontend 可能的线上问题**(plan 非目标第 6 条):服务端请求 `https://link.cs.cheap/markets`
  失败时不记日志,而它自己的部署文档提醒过同一个 zone 下 Worker 之间的请求可能返回 404;
  仓里没有证据说明这条请求在线上是否成功。
- **本机的 Cloudflare 官方 skills 是 2026-07-17 的版本**,有两处已落后于官方文档(测试包的
  名字、`nodejs_compat`)。
- **新 Worker 放单仓还是一仓一个**(plan 非目标第 3 条):未定。官方文档与工具链按单仓示例;
  单仓下类型共享几乎没有成本。
- **上一任务 TC-03 的"每个 skill 恰有三个文件"断言**:stack-worker 现在多了 `references/`,
  那条历史用例若重跑会不通过。它是上一任务的产物,不回改;`skills/README.md` 本来就写明
  `references/` 按需。
