---
name: stack-worker
description: Cloudflare Worker 应用的栈规范:标准栈、目录与入口形态、工程约定、Service Binding RPC 约定、HTTP 接口约定(含鉴权与健康检查)、对外契约文档。新建 Worker 应用,或为 Worker 应用出方案、写代码、写测试,以及任何应用要提供或调用 Worker 之间的 RPC、要在 Workers 上提供 HTTP 接口时使用。
metadata:
  version: "2.0.1"
---

# stack-worker:Cloudflare Worker 栈规范

单个 Cloudflare Worker 应用(参考 senjianlu/cscheap-telegram)。
本规范定**形态、基座与对外接口的写法**:目录、入口形态、工具链、RPC 与 HTTP 接口的
约定、对外契约文档的形态。业务规则、数据模型、D1 写入纪律、各接口具体的错误码与
限额,由项目在自己的 docs/ 中约定。版本以 pnpm-lock.yaml 为准,表格只在大版本
升级时更新。

## 怎么用这份规范

| 要做的事 | 读哪里 |
|---|---|
| 新建 Worker、调整目录或工具链 | 本文 |
| 提供或调用 Worker 之间的 RPC | [references/rpc.md](references/rpc.md) |
| 提供 HTTP 接口(含鉴权、健康检查、公网文档) | [references/http.md](references/http.md) |

- **适用范围**:本文的目录约定只适用于纯 Worker 应用。跑在 Workers 上的框架应用
  (Astro、Next 等)目录从框架,但 RPC 与 HTTP 两篇同样适用;只作为调用方的应用适用
  rpc.md 的「调用方」一节。
- **存量**:规范约束新代码与新接口。存量不符之处在项目 docs/decisions/ 记为已知偏离,
  改到那部分代码时再迁,不为对齐而单独重写。
- **与官方的分工**:平台通用的问题(API 用法、限额、配置项、反模式)以 Cloudflare 官方
  文档和官方 skills(`workers-best-practices`、`wrangler` 等)为准,本规范只记选型与
  有意的偏离。官方 skill 与官方文档不一致时以文档为准——skill 可能滞后于平台。

## 标准栈

| 类别 | 技术 | 版本 |
|---|---|---|
| 运行时 | Cloudflare Workers(workerd;`compatibility_date` 钉定,新项目取当天;不写 `nodejs_compat` 标志——兼容日期在 2026-08-04 及之后平台默认开启) | — |
| 语言 | TypeScript(strict + noUncheckedIndexedAccess) | 5.x |
| 入口 | `src/index.ts` 的默认导出承载本 Worker 用到的平台事件处理器(`fetch`、`scheduled`、`queue` 等,它们只能放在默认导出上);业务 RPC 方法放具名的 `WorkerEntrypoint` 类 `<Name>Rpc`(`src/rpc.ts`),由 `index.ts` 再导出 | — |
| 数据 | D1 按需(有持久状态时;SQL 迁移在 `migrations/`,wrangler 管理);KV / R2 / Queues 按需;无状态服务不绑定数据层 | — |
| 出站 | 原生 fetch,不引 SDK(按需引入记 decisions) | — |
| 部署 CLI | wrangler(与 vitest 插件成对钉版本) | 4.x |
| 测试 | Vitest + @cloudflare/vitest-plugin(测试与 Worker 同 isolate,本地绑定);经 `cloudflare:workers` 的 `exports` 访问 Worker,不用旧的 `SELF` | 5.x / 1.x |
| Lint / 格式化 | ESLint flat + typescript-eslint(类型感知的 Promise 规则)/ Prettier | 9.x / 8.x / 3.x |
| 包管理 | pnpm(安装脚本白名单在 pnpm-workspace.yaml) | 11.x |
| 配置与密钥 | wrangler.jsonc 放非密配置与绑定,`wrangler types` 生成运行时类型;本地 `.dev.vars`(`.dev.vars.example` 入库);远端 secret 经 `wrangler secret` 或外部密钥管理同步(项目决策;外部同步时 `keep_vars: true`) | — |
| 可观测 | `observability.enabled: true`,结构化 JSON 日志 | — |

选型说明:

- 不采用官方新出的 `cf` CLI 与 `cloudflare.config.ts`:2026-12 时仍是候选发布版,官方
  对已有的 Wrangler 项目也建议继续用 Wrangler。转正后再议。
- 不把 HTTP 框架定为标准,理由与引入条件见 http.md「路由」。

## 目录

与官方脚手架一致:源码在 `src/`,测试在 `test/`,配置在根。

| 位置 | 放什么 |
|---|---|
| `src/index.ts` | 入口:默认导出(`fetch`、`scheduled`、`queue` 等平台事件处理器),并再导出 RPC 类 |
| `src/rpc.ts` | RPC 入口类(有 RPC 时) |
| `src/app.ts` | 组合根:配置、依赖、服务类 |
| `src/config.ts` | 环境配置的读取与校验 |
| `src/http.ts` | HTTP 路由与响应(有 HTTP 时) |
| `src/<协议>/` | 每个外部协议一个目录(口径见下文「工程约定」) |
| `src/<领域>/` | 领域逻辑超过三个文件成目录(口径见下文「工程约定」) |
| `test/` | 测试(vitest 插件,含集成路径;离线样本放 `test/fixtures/`) |
| `migrations/` | 有 D1 时;SQL,wrangler 管理 |
| `public/` | 仅自托管文档 / 资源时,ASSETS 绑定 |
| 根 | wrangler.jsonc、package.json、pnpm-workspace.yaml、.dev.vars.example |

线上验收脚本随任务放 `.ai/<任务>/assets/`,不进 `test/`。

## 工程约定

- `index.ts` 只做入口适配:默认导出一个处理器对象(`satisfies ExportedHandler<Env>`),
  按需包含 `fetch`、`scheduled`、`queue` 等平台事件处理器,各自只做转交(`fetch` 交给
  `http.ts`,其余交给 `app.ts`)。RPC 类的公开方法会整体暴露给调用方,类上只放 RPC
  方法,不放辅助方法,也不放平台事件处理器;实现在 `app.ts`(组合根:配置、依赖、
  服务类)
- 横切单文件模块平铺于 `src/` 根;每个外部协议一个目录;领域逻辑超过三个文件成目录。
  判定口径:
  - **横切模块**:与具体业务无关的基座与通用工具——入口、组合根、配置、HTTP
    适配,以及解析、编码、国际化这类通用工具。单文件平铺于 `src/` 根,不计入领域计数
  - **外部协议**:对接一个外部系统的协议代码(客户端、类型、回调解析)。有两个
    及以上源文件时成目录;只有一个源文件(含单函数适配)时平铺于 `src/` 根
  - **领域逻辑**:本仓业务规则及其数据读写。只数源文件、不含测试;达到四个
    (即"超过三个")时收进领域目录,三个及以下平铺于 `src/` 根
  - 例(成目录):对接 Telegram 的 `api.ts` + `webhook.ts` 两个文件 → `telegram/`
  - 例(不成目录):`src/` 根上除基座外有 `items.ts`、`sync.ts`(领域,2 个)、
    `ndjson.ts`(通用解析,横切)、`link.ts`(单函数外部适配)→ 全部平铺
- 出站 fetch 与时钟经依赖注入,单元测试不访问真网
- 环境形态二选一并记 decisions:单环境(无状态,或派生数据可重建),或 preview +
  production(顶层配置仅供本地,远端一律 `--env`);部署经 Workers Builds 或 CI
  `wrangler deploy`
- 结构化日志统一写成 `console.log(JSON.stringify({ event, ... }))`(错误用
  `console.error`),`event` 用 snake_case;不记录凭据、令牌与请求体原文

## 对外契约文档

分三层:

1. **仓内**:`docs/architecture/` 至少 overview(生态位置、模块、数据模型)、契约
   (RPC 方法表 + HTTP 接口表)、deploy(环境、变量、runbook、回滚)三篇;README
   列 Cron / HTTP / RPC 三类入口。RPC 与 HTTP 两张表的表头分别见 rpc.md、http.md
2. **面向公网调用方的服务**:自托管参考文档 `/`(HTML)+ `/llms.txt` + 机器契约
   (`/reference.json` 或 `/openapi.json`),与路由、校验共用同一份契约定义,带版本
   与更新日期;静态资源经 ASSETS 绑定
3. **RPC 调用方**:契约 = RPC 入口文件导出的类型(调用方以 `wrangler types` 同时传入
   双方配置生成)+ 仓内契约文,不另做公网文档
