---
status: approved
task: worker-rpc-http-standard
date: 2026-12-02
approved_at: 2026-12-02 12:16 (用户确认:"确认")
evidence_format: v1
plan_review_model: gpt-6-astra
plan_review_effort: high
impl_review_model: gpt-6-astra
impl_review_effort: high
---

# 方案:stack-worker 2.0.0——补 RPC / HTTP / 鉴权约定,目录与入口对齐官方做法

## 需求原文

> 开始下一个任务,先整理三个 Worker 仓的对照表,然后你要并入下一个任务的一起并入。

> 我觉得需要是了解这种 worker 小项目的最佳实践

> 你提的事情我可以全部按你推荐的来。
> 然后我还有个疑问,rpc 的调用都是内部的无需鉴权,如果我有些功能希望直接通过 API 进行调用,
> 鉴权的最佳实践是怎样的?这个管理员鉴权功能是否也需要共通约束?

> 过一下 codex 的审核。

背景中的更早原话(上一任务的起因):"我开始开发大量的 Cloudflare worker 项目,然后需要更明确
的、针对目录结构、RPC 调用规范、api 调用规范等的约束"。

对齐中已定的结论:

- 以"小型 Worker 项目的最佳实践"为基准,对照五个仓的现状给出推荐;用户对我列出的六个决策点
  回复"全部按你推荐的来":① RPC 入口用具名类;② RPC 入参用单个对象;③ RPC 结果用
  `ok` + `data` + 错误对象;④ HTTP 错误体用 `{error:{code,message}}`;⑤ 目录改 `src/`;
  ⑥ 类型共享用官方多配置生成。
- 鉴权:用户提问后我给出推荐(首选 Cloudflare Access、备选 Bearer 密钥,并把管理端点的共同
  规则写成共通约束)。**用户尚未对鉴权一节逐条表态**,只指示先过 Codex 评审;这一节在提交前
  仍由用户确认。
- 上一任务汇报里说过"并入下一个任务"的两项:README 里指向 `skills/README.md` 的相对链接改成
  模板仓的绝对链接;stack-worker 加"平台通用问题以官方文档与官方 skills 为准"的指引。

**本任务交付**:`skills/stack-worker` 升到 2.0.0——新增 RPC 与 HTTP(含鉴权)两篇约定,目录、
入口与 `nodejs_compat` 三处对齐官方现行做法;模板侧做与之配套的最小改动并发 1.7.1。

**关于流程的说明**:本任务起初按 `skills/README.md` 写明的"Markdown 内容适用纯文档例外"直接
改了文件,没有走 rawf。用户随后要求过 Codex 评审,而评审只能经 `review.sh` 触发,所以补建
本任务目录。**下文描述的改动已经在工作区里**(未提交),本方案是对它们的如实描述;plan 评审
若指出设计错误,先改本方案,方案确认后再相应改文件。

**评审流程记录**:plan 评审先用 Codex 默认模型跑过一次(fail,2 条 major、4 条建议)。用户
指出评审模型应为 `gpt-6-astra` / high,要求先不修订、换模型重评;那一次因此不计入轮次,
评审文件留存在 `assets/plan-review-default-model-voided.md`。换模型后的第 1 轮(fail,1 条
major、3 条建议)即本目录的 `plan-review-round-01-fail.md`。用户随后裁定:两次的阻断问题与
建议全部并入本次修订;结构化日志格式的约束保留。下文以〔A:编号〕标注来自 gpt-6-astra
第 01 轮的条目,以〔D:编号〕标注来自默认模型那一次的条目。

## 背景与目标

### 调研依据

2026-12-02 做了四路只读调研,并抽查了关键结论:

1. **RPC 提供方现状**(cscheap-telegram、cscheap-catalog、cscheap-press 的 blog 与 wiki):
   - 入口:telegram、catalog 是默认导出类,RPC 方法与 `fetch`、`scheduled` 同处一类;press
     是具名类 `BlogRpc` / `WikiRpc`,只放 RPC 方法。
   - 入参:telegram、catalog 位置参数;press 单个对象。
   - 结果:telegram 用 `ok` 判别(`getBinding` 用 `bound`);catalog 返回 `T | null`;press 用
     `status: 'ok' | 'not-found' | 'invalid' | 'unavailable'`。
   - 入参非法:telegram 一个仓内三种处理(`createLinkToken` 返回 `INVALID_USER_ID`,
     `getBinding` / `unbind` 抛 `TypeError`,`send` 返回 `INVALID`);catalog 抛 `TypeError`;
     press 返回 `invalid`。
   - 字段:telegram 输出与 press 用 camelCase,catalog 用 snake_case;时间有 Unix 毫秒与 ISO
     字符串两种。
2. **调用方现状**(cscheap-frontend):手写接口,方法返回 `Promise<unknown>`,另手写 zod 结构;
   抛错、超时、形态不符一律压成"不可用",只有 `ALREADY_BOUND` 一个业务码被保留;"3 秒超时 +
   校验 + 记日志"在 telegram 与 catalog 两个封装里各写了一遍;绑定只在 preview / production
   环境声明。
3. **HTTP 现状**(link、telegram、catalog、press):错误体有 `{error:{code,message}}`(link)
   与 `{ok:false,error:"CODE"}`(telegram、catalog)两种;健康检查有 `/health` 与 `/healthz`;
   telegram 有同一错误码对应两个状态码的情况;只有 link 在统一出口设置响应头。
4. **官方与社区的最佳实践**(Cloudflare 官方文档各页的修改日期在 2026-04 至 2026-12 之间):
   - RPC:异常跨边界后是新的错误对象,不保留类的身份,官方建议按 `name`、`code` 等字段判断;
     具名入口只有显式绑定才能访问;官方没有给"返回值还是抛异常""位置参数还是对象"的规则;
     类型共享的官方做法是 `wrangler types -c 自己 -c ../对方/wrangler.jsonc`;契约演进是
     被调方先部署、先兼容扩展再迁移再删旧。
   - 目录:官方脚手架(C3 `hello-world`)是 `src/index.ts` 加 `test/`;内部怎么分没有规定。
   - `nodejs_compat`:兼容日期在 2026-08-04 及之后默认开启,官方要求新配置省略该标志。
   - HTTP:官方对路由框架无规则(列出的 API 框架只有 Hono);错误体唯一的标准是 RFC 9457,
     但 Cloudflare 应用层示例并不采用;健康检查无标准。
   - 鉴权:Cloudflare Access for Workers 提供 `ctx.access`(`getIdentity()`、`aud`),"无需
     解析 JWT";未经 Access 认证时 `ctx.access` 为 `undefined`;机器调用用 service token
     (`CF-Access-Client-Id` / `CF-Access-Client-Secret`,策略动作 Service Auth);本地用
     wrangler 配置的 `access.dev` 块模拟;官方 Basic 鉴权示例写明不适合生产并建议 Access;
     `timingSafeEqual` 示例要求不因长度不同提前返回。官方没有一页对几种方式做比较。

各仓现状对照表〔D:A-03〕:

| 维度 | telegram | catalog | press(blog / wiki) | link |
|---|---|---|---|---|
| RPC 入口 | 默认导出类,与 `fetch`、`scheduled` 同类 | 同 telegram | 具名类,只放 RPC 方法 | 无 RPC |
| RPC 入参 | 位置参数 | 位置参数 | 单个对象 | — |
| RPC 结果 | `ok` 联合(`getBinding` 用 `bound`) | `T` 或 `null` | `status` 联合,成功时包 `data` | — |
| 入参非法 | 返回错误码与抛 `TypeError` 并存 | 抛 `TypeError` | 返回 `invalid` | — |
| 依赖故障 | `send` 返回错误码,其余原样抛 | 原样抛 | 返回 `unavailable` | — |
| RPC 字段与时间 | camelCase,Unix 毫秒 | snake_case,Unix 毫秒 | camelCase,ISO 字符串 | — |
| HTTP 错误体 | `ok: false` 加 `error` 码 | 同 telegram | 纯文本或 HTML | `error` 对象含 `code` 与 `message` |
| HTTP 成功体 | 包 `ok: true` | 包 `ok: true` | 非 JSON | 直接返回资源 |
| 健康检查 | `/healthz`,查配置 | `/healthz`,查配置 | 无 | `/health`,不查配置 |
| 鉴权 | Bearer 与回调密钥头,常量时间比较 | 无入站鉴权 | 无 | 无(公开 API) |
| 目录 | 根目录平铺 | 根目录平铺 | `apps/*/src/`(框架) | `worker/` 子目录 |

调用方 cscheap-frontend:手写接口加 zod,所有失败压成"不可用"(见上文第 2 点)。

官方来源与页面修改日期〔A:A-03、D:A-04〕(均为 developers.cloudflare.com 下的路径,由本任务
的调研在 2026-12-02 读取;评审者未联网复核,下游采用前可按此表复查):

| 结论 | 页面 | 修改日期 |
|---|---|---|
| `nodejs_compat` 自兼容日期 2026-08-04 起默认开启,新配置省略该标志 | `/workers/runtime-apis/nodejs/` | 2026-08-12 |
| 测试经 `cloudflare:workers` 的 `exports` 访问 Worker,`SELF` 为旧写法 | `/workers/testing/vitest-integration/test-apis/` | 2026-11-30 |
| `ctx.access`(`getIdentity()`、`aud`)、`access.dev`、不经 Service Binding 传递 | `/workers/configuration/cloudflare-access/` | 2026-11-02 |
| 校验 Access 令牌时须核对 `aud` 与应用的 AUD 标签 | `/cloudflare-one/access-controls/applications/http-apps/authorization-cookie/validating-json/` | 2026-11-17 |
| service token 的请求头、有效期、轮换与 Service Auth | `/cloudflare-one/access-controls/service-credentials/service-tokens/` | 2026-11-17 |
| RPC 异常跨边界后的形态;增强的错误序列化自兼容日期 2026-04-21 起默认 | `/workers/runtime-apis/rpc/error-handling/` | 2026-09-04 |
| 具名入口与 `entrypoint`;多配置 `wrangler types` | `/workers/runtime-apis/bindings/service-bindings/rpc/`、`/workers/runtime-apis/rpc/typescript/` | 2026-11-12、2026-04-23 |
| 脚手架目录 `src/index.ts` 加 `test/` | workers-sdk 仓 `packages/create-cloudflare/templates/hello-world/ts` | 2026-10-20 |

这张来源表同时写进 `skills/stack-worker/CHANGELOG.md` 的 2.0.0 条目。

### 现行规范(stack-worker 1.0.0)中与上述不符之处

- 写"`nodejs_compat` 默认不开"——四个 Worker 仓的兼容日期都晚于 2026-08-04,实际已是开启。
- 目录为根目录平铺——官方脚手架没有采用这种布局的。
- 入口为"`WorkerEntrypoint` 默认导出:`fetch`、`scheduled`、公开方法即 RPC"——与 press 的
  具名类并存,纯 Worker 与框架应用是两条规则。
- 明确把"RPC 入参与返回、HTTP 路径与错误码、幂等"留给各项目——结果是上面的分叉。

### 目标

1. 一份规范覆盖 Worker 之间的 RPC 与 Worker 对外的 HTTP(含鉴权),纯 Worker、框架应用、
   仅调用方三类应用都能用。
2. 与官方现行做法一致的地方直接采用;官方没有指引的地方做出选择并写明理由。
3. 只约束新代码;存量不符之处由各仓记为已知偏离。

## 改动范围

共 10 个文件(不含本任务目录)。

| 文件 | 改什么 |
|---|---|
| `skills/stack-worker/SKILL.md` | 版本 2.0.0;新增「怎么用这份规范」(分篇索引、适用范围、存量处理、与官方的分工);标准栈三行改写(运行时、入口、测试)并加选型说明;「目录」改为 `src/` 布局;工程约定改写入口一条、口径里的"根"改为"`src/` 根"、新增结构化日志一条;契约文档一节指向两篇 |
| `skills/stack-worker/references/rpc.md` | 新增 |
| `skills/stack-worker/references/http.md` | 新增 |
| `skills/stack-worker/review-focus.md` | 新增 RPC、HTTP、鉴权三组关注点 |
| `skills/stack-worker/CHANGELOG.md` | 新增 2.0.0 条目:不兼容项与迁移、新增、修正、取舍记录、待实测 |
| `AGENTS.md` | 「目录约定」原则第一条:"应用一律平铺,不建 `src/`"改为"以所遵循的栈规范为准;栈规范没有规定时平铺"(不改就与 stack-worker 2.0.0 直接冲突) |
| `README.md` | 「栈规范 skills」末尾的相对链接改为模板仓绝对链接(上一任务评审建议 A-01) |
| `docs/decisions/t0013-workers-standard-stack.md` | 顶部补注:哪几条已被 stack-worker 2.0.0 改变(决策文件要能指到现行位置) |
| `CHANGELOG.md` | 新增 `[1.7.1]` 条目(含升级指引) |
| `.ai-workflow/TEMPLATE-VERSION` | `version: 1.7.1` |

明确不动:其余三个栈规范与 `skills/README.md`;全部脚本、hooks、评审指令与评审标准、rawf
流程 skill;`CLAUDE.md`;各下游仓。

## 非目标

1. 改动任何下游仓(迁移到 `src/`、改 RPC 入口、frontend 改用生成的类型等)。
2. 给规范配机检脚本、脚手架模板或共享运行时包。
3. 决定"新 Worker 放单仓还是一仓一个"。
4. 重审公网文档三件套里 `/reference.json` 与 `/openapi.json` 的取舍(现行条款原样保留)。
5. 采用 `cf` CLI、Previews 工作流、`secrets.required`、source map 上传等本次调研看到但未
   列入决策的官方新特性。
6. 处理调研中看到的下游问题(frontend 服务端请求 `link.cs.cheap/markets` 失败时不记日志等)。
7. 更新本机安装的 Cloudflare 官方 skills。
8. 把 t0013 整条改写或迁走(只加注)。

## 实现方案

### 1. SKILL.md(形态与基座)

- **适用范围**:目录约定只适用于纯 Worker 应用;框架应用目录从框架,但两篇约定同样适用;
  只作为调用方的应用适用 rpc.md「调用方」。
- **存量**:规范约束新代码与新接口;存量不符之处在项目 decisions 记为已知偏离,改到时再迁。
- **与官方的分工**:平台通用问题以官方文档与官方 skills 为准;二者不一致时以文档为准。
- **标准栈**:
  - 运行时:`compatibility_date` 钉定、新项目取当天;不写 `nodejs_compat` 标志。
  - 入口:`src/index.ts` 的默认导出承载本 Worker 用到的**平台事件处理器**(`fetch`、
    `scheduled`、`queue` 等——它们只能放在默认导出上);**业务 RPC 方法**放具名类
    `<Name>Rpc`(`src/rpc.ts`),由 `index.ts` 再导出。〔D:R-02〕
  - 测试:经 `cloudflare:workers` 的 `exports` 访问 Worker,不用旧的 `SELF`。
  - 其余各行不变(TypeScript strict、D1 按需、原生 fetch、wrangler、ESLint / Prettier、pnpm、
    配置与密钥、可观测)。
- **目录**:`src/`(`index.ts`、`rpc.ts`、`app.ts`、`config.ts`、`http.ts`、协议目录、领域
  目录)、`test/`、`migrations/`、`public/`,配置文件在根。横切模块、外部协议、领域逻辑三类
  的判定口径原样保留,只把"平铺于根"改为"平铺于 `src/` 根"。
- **工程约定**:`index.ts` 默认导出一个处理器对象(`satisfies ExportedHandler<Env>`),按需
  包含 `fetch`、`scheduled`、`queue` 等处理器,各自只做转交;RPC 类上只放 RPC 方法。新增
  一条:结构化日志统一为 `JSON.stringify({ event, ... })`,`event` 用 snake_case,不记录
  凭据与请求体原文(用户 2026-12-02 裁定保留这条约束)。

### 2. references/rpc.md

提供方:

- **入口**:具名类 `<Name>Rpc extends WorkerEntrypoint<Env>`;类上只有 RPC 方法(无辅助
  方法、无 `fetch` / `scheduled` / `queue` 等平台事件处理器、无 getter);管理类方法放单独的
  `<Name>AdminRpc`。
- **签名**:入参是单个对象;返回类型显式写出;类型从入口文件导出。
- **结果**:

  ```ts
  type RpcResult<T, C extends string = never> =
    | { ok: true; data: T }
    | { ok: false; error: { code: C | CommonRpcErrorCode; message: string } };
  type CommonRpcErrorCode = "INVALID_INPUT" | "UNAVAILABLE";
  ```

  成功 `data`;查询类查不到 `data: null`(批量为数组,对应位置 `null`);入参非法
  `INVALID_INPUT`;命令类因业务状态做不成用领域错误码;可预期的依赖故障 `UNAVAILABLE` 并记
  日志;未预期的异常不捕获、原样抛出。不靠抛异常传递业务含义。
- **入参校验**:当 `unknown` 校验,写在服务层;未知字段默认忽略,有外部副作用的方法可改为
  拒绝并写进契约。
- **数据形态**:camelCase;时间用 Unix 毫秒、字段名以 `At` 结尾;id 为字符串;缺失用 `null`;
  只传纯数据;批量给上限。
- **幂等**:有外部副作用且可能被重试的写方法带 `idempotencyKey`(重放、内容不符、结果不确定
  三种情形各有规定)。

调用方:

- **绑定**:`services` 里写 `entrypoint`;每个环境各写一份;被调方先部署。
- **类型**:`wrangler types -c ./wrangler.jsonc -c ../<被调方仓>/wrangler.jsonc`;不手写被调方
  接口;被调方仓须检出在约定的相对路径(CI 里加一步检出);环境类型不由 `wrangler types`
  生成的框架应用以 `import type` 取被调方导出的类型。不要求再做运行时逐字段校验。
- **封装**:每个绑定一个封装模块,负责取绑定(缺失单独记日志)、捕获异常、超时(并说明超时
  不取消对方执行)、按 `ok` 与 `error.code` 分支(对未知错误码要有默认分支)、映射为本地类型。

契约演进(被调方先兼容扩展并部署 → 迁移调用方 → 删旧;不兼容变更用新方法)、测试(每个
方法至少一条经 `exports.<Name>Rpc.<方法>()`;断言公开方法集合)、契约文档(绑定片段 + 固定
表头的方法表)。

### 3. references/http.md

- **什么时候提供 HTTP**:只给公网匿名调用方、第三方回调、Cloudflare 之外的自有服务、人工
  运维;Worker 之间不用 HTTP。
- **协议归属**〔A:R-01〕:本篇关于路径、字段命名、请求体格式、成功体与错误体、幂等键的
  约定只约束**自有接口**——契约由我们自己定义的接口。**第三方回调**的请求格式、验签所用的
  原始报文、确认响应的格式与状态码一律遵循上游协议:不改写对方的字段,不要求对方带
  `idempotency_key`;去重用上游提供的可信事件标识或协议认可的机制。回调路由仍然适用的只有:
  按对方规定的方式校验来源(密钥只放 secret、常量时间比较)、日志约定,以及在不与上游要求
  冲突的前提下的统一响应头。
- **路由**:纯 Worker 手写精确匹配;路由超过 5 条或需要中间件、OpenAPI 时引入 Hono 并记
  decisions。**框架应用沿用框架自己的路由机制**,这条选型规则不适用于它们〔A:A-01〕。
  自有接口的路径小写加连字符,查询参数与 JSON 字段 snake_case;404、405(带 `Allow`)、HEAD。
- **响应体**:成功直接返回资源;失败 `{ "error": { "code", "message" } }`;不采用 RFC 9457
  (写明理由)。
- **状态码与通用错误码**:一个错误码只对应一个状态码。通用表:400 `INVALID_INPUT`、401
  `UNAUTHORIZED`、403 `FORBIDDEN`、404 `NOT_FOUND`、405 `METHOD_NOT_ALLOWED`、409 与 422
  为领域错误码、413 `PAYLOAD_TOO_LARGE`、429 `RATE_LIMITED`(带 `Retry-After`)、500
  `INTERNAL_ERROR`、503 `UNAVAILABLE`、503 `CONFIG_MISSING`。
- **响应头**:统一出口设置 `Cache-Control: no-store` 与 `X-Content-Type-Options: nosniff`;
  CORS 默认不开。
- **入参**:当 `unknown` 校验;请求体设字节上限。
- **健康检查**:`GET /health`(及 HEAD)返回 `{ "status": "ok" }`;配置不全 503
  `CONFIG_MISSING`;不探测下游。
- **版本**〔D:A-02〕:公网接口在响应头 `X-Contract-Version` 与机器契约文档里**声明**契约
  版本——它只是说明,不是让调用方选择旧行为的机制。兼容的新增升次版本;不兼容的变更不在
  原端点上做:新开一个端点(新路径),旧端点保留到调用方迁完,主版本随之上升。不预先加
  `/v1` 路径前缀。需要鉴权的非公网接口不做版本号。
- **鉴权**:
  - 先选通道:同账号 Worker 走 RPC(管理类方法放 `<Name>AdminRpc`);主站后台的管理操作由
    主站核实身份后走 RPC;本人与 Cloudflare 之外的自有服务走 HTTP;第三方回调用对方规定的
    校验;公网匿名接口不鉴权。
  - 共同规则:管理端点统一在 `/admin/` 前缀下;在前缀的分发处统一检查(默认拒绝);401 与
    403 的区分;**鉴权配置缺失返回 503,不得退化为不鉴权**;管理操作记审计日志(记身份不记
    凭据);有副作用用 POST。耗时操作分两种〔A:A-02、D:A-01〕:需要可靠完成的(如触发一次
    同步)在**持久化入队成功后**返回 202,含义是"已受理"而不是"已完成",结果另行查询或看
    日志;只是收尾性质、允许丢失的短时工作才用 `ctx.waitUntil`——它在响应之后有执行时限,
    也不会重试。
  - 方式一(首选)Cloudflare Access〔D:R-01〕:为管理端点建**专门的** Access 应用,把它的
    AUD 标签作为非密配置交给 Worker(每个环境各一个值)。Worker 里按顺序检查:AUD 没有配置
    → 503 `CONFIG_MISSING`;`ctx.access` 为 `undefined` → 401;`ctx.access.aud` 与配置的 AUD
    不符 → 403。只检查 `ctx.access` 是否存在是不够的:它只说明请求通过了**某个** Access
    应用,同一个 Worker 经多个主机名或多个 Access 应用提供服务时,通过普通应用认证的人不能
    因此进入 `/admin/`。谁是管理员由这个 Access 应用的策略决定;`getIdentity()` 只用来取
    审计身份,不自己解析 JWT。机器用 service token 与 Service Auth;本地用 `access.dev`;
    三点注意(不经 Service Binding 传递、静态资源路由不带、Worker 级策略下 WebSocket 升级
    被拒);注明两点需首次接入时实测:service token 下能拿到哪些身份字段,`ctx.access.aud`
    的具体形态(单个值还是列表,列表时以"包含配置值"为准)。
  - 方式二(备选)Bearer 密钥:`Authorization: Bearer`,401 带 `WWW-Authenticate: Bearer`;
    至少 32 字节随机值,只放 secret;两边 SHA-256 后 `timingSafeEqual`;每个调用方一把;
    轮换时同时接受当前与下一把两个变量。
  - 第三方回调:对方规定的校验方式,常量时间比较;处理须幂等,去重用上游的事件标识(见
    「协议归属」)。
  - 不采用:HTTP Basic、自定义头明文比较、只靠来源 IP 或路径不公开。
- 幂等:**自有的**、有副作用且可能被重试的 POST 接口带 `idempotency_key`;第三方回调不
  适用。测试(经 `exports.default.fetch`)、契约文档表头。

### 4. review-focus.md 与 skill 的 CHANGELOG

- `review-focus.md` 新增 RPC、HTTP、鉴权三组代码级反模式,每条都对应上面两篇里的某条规则。
- `CHANGELOG.md` 的 2.0.0 条目分五部分:不兼容(目录、RPC 入口,各附迁移做法)、新增、修正
  (`nodejs_compat`)、取舍记录(逐项写依据)、待实测(service token 下的 `ctx.access`)。
  按 t0017 第 6 条,栈层面的取舍记在这里,不新增 `t` 系列决策。

### 5. 模板侧与发版

- `AGENTS.md` 原则一条改写;`README.md` 链接改绝对地址;t0013 顶部补注。
- 模板发 **1.7.1**(PATCH):没有闸门、脚本、评审指令的变化,只是文案让位于栈规范与一处
  链接修正。`[1.7.1]` 升级指引:`.ai-workflow/`(仅 TEMPLATE-VERSION)与 t0013 可整体替换;
  `AGENTS.md` 一行与 `README.md` 一处需人工合并。
- `stack-worker` 的版本(2.0.0)与模板版本(1.7.1)各自独立(t0017)。

## 测试用例

规范是 Markdown,用例验证的是:结构与版本正确、已定的决策确实落到了文本、规范内部自洽、下游
按名安装能拿到完整内容、模板侧配套改动到位。测试脚本放 `assets/tests/run.sh`(用法
`bash run.sh tcNN`,每条断言打印 `[OK]` / `[FAIL]`,全部成立 exit 0)。留证命令在仓库根执行:
`bash .ai-workflow/scripts/evidence.sh TC-NN -- bash .ai/2026-12-02/worker-rpc-http-standard/assets/tests/run.sh tcNN`。
TC-04 在项目外(`mktemp -d`)建临时目录,用 `npx --yes skills@1.9.1`,设
`DISABLE_TELEMETRY=1 DO_NOT_TRACK=1`,前置条件是能访问 npm registry。

| 编号 | 档位 | 前置条件 | 步骤 | 预期结果 | 证据形态 |
|---|---|---|---|---|---|
| TC-01 | A | 改后的工作区;基线为 tag `v1.7.0` | 检查 `skills/` 的结构与版本 | `stack-worker/SKILL.md` 的 frontmatter:`name` 为 `stack-worker`、`description` 非空、`metadata.version` 为 `2.0.0`;`references/rpc.md` 与 `references/http.md` 存在且非空;SKILL.md 里指向这两个文件的相对链接各出现至少一次且目标存在;该 skill 的 CHANGELOG 有 `## 2.0.0` 条目且排在 `## 1.0.0` 之前;`skills/stack-next`、`skills/stack-fastapi`、`skills/stack-scrapy` 与 `skills/README.md` 相对 `v1.7.0` 没有任何差异 | `evidence.sh` 产出的 `evidence/TC-01.log` |
| TC-02 | A | 改后的工作区 | 逐项检查六个决策与鉴权方案是否落到文本 | ① rpc.md 含 `extends WorkerEntrypoint<Env>`、`<Name>Rpc`、`<Name>AdminRpc`,绑定示例含 `"entrypoint"`;SKILL.md「标准栈」入口一行含 `<Name>Rpc` 与 `queue`,且不含"只承载"。② rpc.md 含"入参是单个对象"。③ rpc.md 含 `RpcResult<T, C extends string = never>`、`{ ok: true; data: T }`、`INVALID_INPUT`、`UNAVAILABLE`。④ http.md 含 `{ "error": { "code"` 且含"不采用 RFC 9457"。⑤ SKILL.md 含 `src/index.ts`、`src/rpc.ts`,不含"平铺于根"(允许"平铺于 `src/` 根")。⑥ rpc.md 含 `wrangler types -c ./wrangler.jsonc -c`。鉴权:http.md 含 `/admin/`、`ctx.access`、`ctx.access.aud`、`getIdentity()`、`CF-Access-Client-Id`、`Service Auth`、`access.dev`、`timingSafeEqual`、`WWW-Authenticate: Bearer`、"不得退化为不鉴权"。协议归属:http.md 含"自有接口"与"遵循上游协议",幂等一节写明第三方回调不适用。耗时操作:http.md 含 `202` 与"已受理"。版本:http.md 含"不是让调用方选择旧行为的机制"。路由:http.md 含"框架应用沿用框架自己的路由机制"。修正项:SKILL.md 含"不写 `nodejs_compat` 标志"且不含"默认不开";含 `exports` 的测试写法 | `evidence/TC-02.log` |
| TC-03 | A | 改后的工作区;检查函数 `check_status_table <文件>`:解析 http.md「状态码与通用错误码」一节的表格,取每行的状态码与反引号里的错误码 | (1) 对 http.md 运行检查函数;(2) 检查两篇与 review-focus 之间的一致性;(3) 夹具:把 http.md 拷到临时目录,在该表格末尾追加一行(状态 500、错误码 `UNAVAILABLE`),再运行检查函数 | (1) 通过:表内每个错误码只对应一个状态码;通用错误码至少包含 `INVALID_INPUT`、`UNAUTHORIZED`、`FORBIDDEN`、`NOT_FOUND`、`METHOD_NOT_ALLOWED`、`RATE_LIMITED`、`INTERNAL_ERROR`、`UNAVAILABLE`、`CONFIG_MISSING`。(2) 两篇里未预期错误的兜底码只有 `INTERNAL_ERROR`,不出现单独的 `INTERNAL` 码;rpc.md 的两个通用码 `INVALID_INPUT`、`UNAVAILABLE` 在 http.md 的表里同名存在;review-focus.md 提到的 `/admin/`、`ctx.access`、`Retry-After`、`Allow` 在 http.md 里都有出处,提到的幂等键与未知错误码默认分支在 rpc.md 里都有出处。(3) 检查函数以非 0 退出并指出 `UNAVAILABLE` 对应了两个状态码(异常路径:证明该检查不是空转) | `evidence/TC-03.log` |
| TC-04 | A | 临时目录(空);源为本工作区根 | `skills add <源> --skill stack-worker --agent claude-code codex -y` | 退出码 0;`.agents/skills/stack-worker/` 下恰有 5 个文件:`SKILL.md`、`review-focus.md`、`CHANGELOG.md`、`references/rpc.md`、`references/http.md`,与源目录 `diff -r` 无差异;`.claude/skills/stack-worker` 是指向它的符号链接;`skills-lock.json` 只有 `stack-worker` 一个键 | `evidence/TC-04.log` |
| TC-05 | A | 改后的工作区 | 检查模板侧 | `TEMPLATE-VERSION` 为 `version: 1.7.1`;CHANGELOG 有 `## [1.7.1]`、排在 `[1.7.0]` 之前、含 `### 升级指引`;`AGENTS.md` 不含"应用一律平铺",含"以所遵循的栈规范为准",且「目录约定」之外的各节与 `v1.7.0` 逐字节相同;`README.md` 不含 `](skills/README.md)`,含 `https://github.com/senjianlu/ai-workflow-template/blob/master/skills/README.md`;t0013 含 `stack-worker` 与 `2.0.0`;相对 `v1.7.0` 有改动的文件恰为「改动范围」表列出的 8 个已跟踪文件,新增的未跟踪文件(本任务目录除外)恰为 `references/` 下两个 | `evidence/TC-05.log` |

## 风险与回滚

- **规范里有未经实测的条款**:`ctx.access` 相关规则依据的是 2026-11 的官方文档,本机没有跑过
  带 Access 的 Worker;service token 下的身份字段与 `ctx.access.aud` 的具体形态尤其没有官方的
  明确说明。规范正文与 CHANGELOG 都标为"首次接入时实测"。
- **2.0.0 让两个参考仓变成不合规**:telegram 与 catalog 的目录和 RPC 入口都要迁。规范写明
  存量记为已知偏离、改到时再迁,不要求立即动。
- **类型共享的代价**:调用方 CI 要检出被调方仓;frontend 现行做法(手写接口加 zod,它自己的
  ADR 0071)与规范相反,需要该仓自己决定何时迁。
- **官方做法会继续变**:`cf` CLI 转正、Previews 取代部分环境用法等,规范在 SKILL.md 与
  CHANGELOG 里记了当前的选择与日期,便于以后复核。
- **AGENTS.md 一行的改动影响所有栈**:新表述是"栈规范没有规定时平铺",对没有栈规范或栈规范
  未提目录的项目,行为与原来相同。
- **回滚**:`git revert` 即可;规范与模板都没有数据或脚本层面的迁移。已安装 2.0.0 的下游持有
  的是入库副本,不受回滚影响。

<!-- 过程产物落点:A 档证据由 evidence.sh 落任务目录 evidence/,其它体量
     较大的验证证据(日志、截图)同放 evidence/;引用素材(Design 稿、参考图)
     放 assets/;二者须在评审前落盘。 -->
