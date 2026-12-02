---
task: worker-rpc-http-standard
date: 2026-12-02
rounds: 1
verdict: pass
---

# 任务小结:stack-worker 2.0.0——补 RPC / HTTP / 鉴权约定,目录与入口对齐官方做法

## 改动

| 文件 | 摘要 |
|---|---|
| `skills/stack-worker/SKILL.md` | 版本 2.0.0:分篇索引、适用范围、存量处理、与官方的分工;标准栈改运行时(不写 `nodejs_compat` 标志)、入口(默认导出承载平台事件处理器,业务 RPC 放具名类)、测试(经 `exports`)三行;目录改 `src/`;新增结构化日志约定 |
| `skills/stack-worker/references/rpc.md` | 新增:具名入口、单个对象入参、`RpcResult` 结果形态、入参校验、数据形态、幂等;调用方的绑定、多配置类型生成、封装模块;契约演进、测试、契约文档 |
| `skills/stack-worker/references/http.md` | 新增:何时提供 HTTP、协议归属(自有接口与第三方回调)、路由、响应体、状态码与通用错误码、响应头、入参、健康检查、版本、鉴权(含 Access 的 AUD 校验与 Bearer 备选)、幂等、测试、契约文档 |
| `skills/stack-worker/review-focus.md` | 新增 RPC、HTTP、鉴权三组评审关注点 |
| `skills/stack-worker/CHANGELOG.md` | 2.0.0 条目:不兼容项与迁移、新增、修正、取舍记录、待实测、官方来源表 |
| `AGENTS.md`、`README.md`、`docs/decisions/t0013-…md` | 目录原则让位于栈规范;一处链接改绝对地址;t0013 补注 |
| `CHANGELOG.md`、`.ai-workflow/TEMPLATE-VERSION` | 模板 1.7.1 条目与升级指引;版本号 |
| `.ai/2026-12-02/worker-rpc-http-standard/assets/tests/run.sh` | 5 条用例的断言脚本 |

## 评审历程

评审模型按用户指示用 `gpt-6-astra`、推理强度 high(plan.md frontmatter 的四个字段)。plan
评审起初用 Codex 默认模型跑过一次(fail,2 条 major、4 条建议);用户指出模型不对并要求
先不修订、换模型重评,那一次不计入轮次,评审文件留存在
`assets/plan-review-default-model-voided.md`,其意见经用户裁定全部并入。

| 轮次 | 结论 | 关键问题 |
|---|---|---|
| plan(默认模型,不计轮次) | fail | 2 条 major:Access 鉴权只检查 `ctx.access` 是否存在、没有核对管理应用的 AUD;默认入口"只承载 `fetch` 与 `scheduled`"与队列消费冲突。另 4 条建议 |
| plan 01 | fail | 1 条 major:第三方回调被统一的请求格式与幂等键规则覆盖,会与上游协议冲突。另 3 条建议 |
| plan 02 | pass | 问题清单与建议均为空;三条 major 的修订逐条核验通过 |
| impl 01 | pass | 问题清单为空;2 条测试缺口、1 条建议 |

两级评审都说明了同一个局限:评审者没有联网,规范引用的近期平台行为(`nodejs_compat`
默认值、`ctx.access` 等)它没有独立核实;依据是本任务当天读取的官方文档,来源表在 plan 与
skill 的 CHANGELOG 里。

## 范围核对

交付与「需求原文」一致:以小型 Worker 项目的最佳实践为基准,给出目录、RPC、HTTP 接口的
约定,并回答了"直接经 API 调用时怎么鉴权、是否需要共通约束"。

- **用户在过程中的裁定**(均为 2026-12-02):
  1. 六个决策点"全部按你推荐的来":RPC 具名入口、单个对象入参、`ok` + `data` + 错误对象、
     HTTP 错误体 `{error:{code,message}}`、目录改 `src/`、类型共享用官方多配置生成;
  2. 要求过 Codex 评审,评审模型用 `gpt-6-astra` / high;
  3. 默认模型那一次的两条 major 与建议并入修订;结构化日志格式的约束保留;
  4. 确认方案(含鉴权一节:首选 Access 并核对 AUD、备选 Bearer 密钥、管理端点放 `/admin/`
     且默认拒绝)。
- **追加类偏差**:无。**其余偏差**:无。
- **plan 评审「范围核对」节**:第 01 轮指出结构化日志格式不属于六项决策、交用户裁决——用户
  裁定保留;其余条目均判为对应需求或有承接依据。第 02 轮三条均判为评审修订的承接,无新增
  交付项。
- **实现评审「范围核对」节**:无。
- **停车场条目**(见实现记录)及用户裁定(2026-12-02:"停车场按建议"):
  1. 规范里待实测的两点(service token 下 `ctx.access` 的内容;`ctx.access.aud` 的形态)
     ——**记入后续**;
  2. 下游仓的迁移与"已知偏离"登记——**记入后续**;
  3. frontend 可能的线上问题(请求 `link.cs.cheap/markets` 失败时不记日志)——**记入后续**,
     在 frontend 仓里查;
  4. 本机的 Cloudflare 官方 skills 版本落后——**放弃**(用户自行更新);
  5. 新 Worker 放单仓还是一仓一个——**记入后续**;
  6. 上一任务 TC-03"每个 skill 恰有三个文件"的历史断言——**放弃**(历史产物)。
- **提交与发布**:用户 2026-12-02 同意提交并推送("提交并推送,停车场按建议"),模板打
  `v1.7.1` tag。

## 遗留 minor 及处置

取自 `review.sh __minors`:实现评审没有 minor。plan 评审正式两轮也没有遗留的 minor。

## 评审建议及处置

取自 `review.sh __minors`(实现评审 2 条测试缺口、1 条建议):

| 编号 | 内容 | 处置 | 理由 |
|---|---|---|---|
| impl/01/T-01 | 没有运行时用例覆盖 Access 的 AUD 匹配、其他应用身份被拒、service token 的审计身份获取 | 建议记入后续 | 本仓只有规范文本,没有可运行的 Worker;这正是停车场第 1 条,要在第一个下游仓实际接入 Access 时验证,结果回写规范 |
| impl/01/T-02 | 没有跨仓类型生成与编译的用例覆盖具名入口、相对路径与多环境绑定的组合 | 建议记入后续 | 规范写的是官方文档给出的命令形式,但确实没有在真实的两个仓之间跑过。第一个下游仓迁到具名入口时验证(并入停车场第 2 条),不通再改规范 |
| impl/01/A-01 | http.md 的 JSON 响应体与内容类型规则宜写明只适用于 JSON 接口,排除 HTML 文档、静态资源与框架页面 | 建议记入后续 | 说得对,是一处措辞上的边界没写清。评审已通过,不为一句话再开修复轮;提交后按 `skills/` 的纯文档流程做一个 2.0.1 的措辞修正 |
