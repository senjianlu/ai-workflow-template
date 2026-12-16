# Changelog · stack-worker

按模板仓 `skills/README.md` 分级。MAJOR 使合规存量项目不再合规，MINOR 只对新代码增加要求，PATCH 仅修订措辞。

## 2.0.2 - 2026-12-16

- 统一中文排版，精简规范与评审关注点，保留技术约束和验收要求。

## 2.0.1 - 2026-12-02

- `references/http.md`「响应体」:写明该节与「状态码与通用错误码」只约束自有的 JSON
  接口;自托管的 HTML 参考文档、纯文本、静态资源与框架应用渲染的页面按各自的内容类型
  返回,不套用 JSON 响应体与错误体。规则本身没有变化,只是把适用边界写清——此前的写法
  会与本篇列出的自托管文档用途、以及 SKILL.md 对 HTML 文档的要求读起来冲突(2.0.0 实现
  评审的建议)。

## 2.0.0 - 2026-12-02

依据:2026-12-02 对 cscheap-telegram、cscheap-catalog、cscheap-press、cscheap-link 与
调用方 cscheap-frontend 的现状调研,以及当日的 Cloudflare 官方文档(来源见本条末尾)。
各项取舍经用户确认,并经过两轮 plan 评审修订(过程见模板仓
`.ai/2026-12-02/worker-rpc-http-standard/`)。存量不符之处按 SKILL.md「存量」处理:在
项目 decisions 记为已知偏离,改到时再迁。

### 不兼容

- **目录改为 `src/` 加 `test/`**(原为根目录平铺)。官方两套脚手架、文档示例与多配置
  类型生成的示例路径都是 `src/index.ts`,跑在 Workers 上的框架应用本来也是 `src/`;
  官方没有任何来源采用根目录平铺。取代模板决策 t0013 里"被否:`src/` 布局"一项。
  迁移:源文件移入 `src/`,同步调整 `wrangler.jsonc` 的 `main` 与 tsconfig、eslint、
  vitest 里的路径;内部的分层规则(横切模块平铺、协议成目录、领域逻辑四个文件成目录)
  不变。
- **RPC 入口改为具名类 `<Name>Rpc`**,默认导出只承载平台事件处理器(`fetch`、
  `scheduled`、`queue` 等),不再承载业务 RPC 方法。官方说明具名入口只有显式绑定才能
  访问,可按受众分入口;这样纯 Worker 与框架应用用同一条规则。迁移:新增具名类并保留
  默认导出上的旧方法 → 调用方绑定加 `entrypoint` 并切换 → 删除旧方法。

### 新增(只约束新代码与新接口)

- `references/rpc.md`:入参用单个对象;结果统一为
  `{ ok: true, data } | { ok: false, error: { code, message } }`;可预期的失败一律用
  返回值,不靠抛异常;通用错误码 `INVALID_INPUT`、`UNAVAILABLE`;camelCase 与 Unix
  毫秒;幂等键;调用方用官方多配置类型生成、每个绑定一个封装模块;契约演进三步;
  测试与契约文档的固定写法。
- `references/http.md`:什么时候才提供 HTTP;协议归属(约定只约束自有接口,第三方
  回调遵循上游协议);手写路由与引入 Hono 的条件(只针对纯 Worker,框架应用沿用框架
  路由);成功直接返回资源、失败用 `{ error: { code, message } }`;一个错误码只对应
  一个状态码与通用错误码表;统一出口设置响应头;`GET /health`;公网接口用契约版本头
  声明版本、不兼容变更新开端点;鉴权(先选通道、`/admin/` 前缀与默认拒绝、耗时操作
  区分已受理与已完成、Cloudflare Access 首选并核对管理应用的 AUD、Bearer 密钥备选、
  第三方回调)。
- SKILL.md:适用范围(框架应用、仅调用方)、与官方文档和官方 skills 的分工、结构化
  日志的统一写法、测试经 `exports` 访问 Worker。
- `review-focus.md`:新增 RPC、HTTP、鉴权三组关注点。

### 修正

- **`nodejs_compat`**:由"默认不开"改为"不写该标志,随平台默认"。官方自兼容日期
  2026-08-04 起默认开启,并要求新配置省略该标志;按原规范写的仓实际上已经是开启状态。
  取代模板决策 t0013 第 5 条。

### 取舍记录

- **RPC 可预期的失败用返回值**:官方没有给"返回还是抛出"的规则,但写明异常跨边界后
  不保留类的身份;调研中调用方把所有抛出都压成了同一种"不可用",被调方区分的错误
  没有被用上。
- **RPC 入参用单个对象**:官方无指引(示例是位置参数)。选对象是为了加可选字段时不
  破坏已有调用方。
- **HTTP 错误体不采用 RFC 9457**:它是唯一的标准,但 Cloudflare 自己的应用层示例与
  多数公开 API 都不用;`{ error: { code, message } }` 能与 RPC 的错误对象保持同形,
  也是 cscheap-link 已经公开的契约。
- **不把 Hono 定为标准**:官方对路由没有规则;几条路由的分发用不上框架。超过 5 条或
  需要中间件、OpenAPI 时引入并记决策。
- **类型共享用官方多配置生成**:代价是调用方的 CI 要检出被调方仓。
- **鉴权首选 Cloudflare Access**:官方在示例里对"生产可用的鉴权"给的建议;Worker 里
  不用保管密钥。Bearer 密钥留作备选,并补上轮换与"配置缺失不得放行"的约束。
- **Access 之下仍核对 AUD**:`ctx.access` 存在只说明请求通过了某个 Access 应用;同一个
  Worker 可能经多个应用提供服务,所以要核对它是不是管理应用(plan 评审指出)。
- **第三方回调不套用自有接口的约定**:回调的报文、验签原文、确认响应属于上游协议;
  强行要求 `idempotency_key` 会拒绝正常回调,改写字段可能破坏验签(plan 评审指出)。
- **默认导出承载平台事件处理器**:`queue` 这类处理器只能放在默认导出上;移到具名类的
  只是业务 RPC 方法(plan 评审指出)。
- **结构化日志格式统一**:`{ event, … }`、事件名 snake_case。评审认为这不属于六项决策
  而单列,用户裁定保留。
- **不采用 `cf` CLI**:2026-12 时为候选发布版,官方对已有的 Wrangler 项目也建议继续
  用 Wrangler。

### 待实测

- service token 请求下 `ctx.access` 与 `getIdentity()` 的实际内容(http.md 已注明)。
- `ctx.access.aud` 的具体形态——单个值还是列表(http.md 已注明)。

### 官方来源

均为 developers.cloudflare.com 下的路径,2026-12-02 读取;平台做法会变,采用前可按此表
复查。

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

## 1.0.0 - 2026-12-02

- 自 ai-workflow-template 1.6.0 原样迁入:AGENTS.md「技术栈 > Cloudflare Worker」、「目录约定」"应用内"表的 Worker 应用列、review-standards.md「技术栈评审关注点」的 TypeScript 与 Cloudflare Workers 两条。规范内容未变,只修正了指向旧位置的指代。
