# HTTP 接口约定

## 什么时候提供 HTTP

同账号 Worker 之间只用 RPC（见 rpc.md）。仅为下列调用方提供 HTTP。

| 调用方 | 例子 |
|---|---|
| 公网上的匿名调用方 | 公开 API、自托管的参考文档 |
| 第三方平台的回调 | webhook |
| Cloudflare 之外的自有服务 | 跑在别处的后端、脚本 |
| 人工运维 | 你本人用浏览器或 curl |

没有这些调用方的 Worker 不开公网入口（`workers_dev: false`、不配路由），只留健康检查供本地使用。

## 协议归属：自有接口与第三方回调

路径、字段命名、请求体格式、成功体、错误体和幂等键约定只适用于自行定义契约的**自有接口**。

**第三方回调**（webhook）由上游定义契约，一律遵循上游协议。

- 请求的路径参数、字段名、请求体格式一律按上游协议接收，不改写对方的字段，不要求对方带 `idempotency_key`。
- 验签用上游规定的方式和**原始报文**（先验签、后解析，不对报文做任何规范化）。
- 确认响应的状态码与格式按上游要求（很多平台只认 2xx，或以非 2xx 触发重投）。
- 去重用上游提供的可信事件标识，或协议认可的其他机制。

回调路由仍然适用的只有：校验来源时密钥只放 secret 并做常量时间比较、日志约定，以及在不与上游要求冲突的前提下的统一响应头。

## 路由

- 纯 Worker 手写分发：精确匹配路径与方法，不做前缀匹配和尾斜杠兼容。
- 路由超过 5 条，或需要中间件、OpenAPI 生成时，引入 Hono（Cloudflare 官方列出的 API 框架）并记入项目 decisions。其余情况不引框架，保持零运行时依赖。
- **框架应用沿用框架自己的路由机制**，上面两条不适用于它们。本篇其余约定（响应体、状态码、响应头、鉴权等）对它们提供的自有接口照常适用。
- 路径用小写、单词间用连字符。查询参数与 JSON 字段用 snake_case。
- 未知路径 404。路径存在但方法不对 405 并带 `Allow`。
- 提供 GET 的路由同时响应 HEAD，在统一出口去掉响应体。

## 响应体

本节和「状态码与通用错误码」只约束**自有的 JSON 接口**。自托管 HTML 参考文档、`/llms.txt` 等纯文本、静态资源和框架渲染页面按各自内容类型返回，出错时也一样（如 HTML 错误页）。

- **成功**：直接返回资源本身（JSON 对象），不包 `ok`、`data` 之类的信封。成败由状态码表达。
- **失败**时返回以下结构。

  ```json
  { "error": { "code": "INVALID_INPUT", "message": "app_id must be a positive integer" } }
  ```

  `error` 对象与 RPC 结果里的 `error` 同形（只是字段命名风格不同）。额外信息作为 `error` 的附加字段，字段名带单位。
- JSON 响应的内容类型为 `application/json; charset=utf-8`。
- `message` 是给开发者看的英文短句，不含内部细节与敏感信息。调用方只按 `code` 分支。

不采用 RFC 9457（`application/problem+json`）：它是这方面唯一的标准，但 Cloudflare 自己的应用层示例与多数公开 API 都不用它，而 `{ error: { code, message } }` 能与 RPC 的错误对象保持一致。

## 状态码与通用错误码

一个错误码只对应一个状态码。下表是通用部分，领域错误码由项目定义并在契约文档里列全。

| 状态 | code | 用途 |
|---|---|---|
| 400 | `INVALID_INPUT` | 请求格式或参数不合法，含 JSON 解析失败 |
| 401 | `UNAUTHORIZED` | 没带凭据或凭据无效。带 `WWW-Authenticate` |
| 403 | `FORBIDDEN` | 身份有效但无权执行 |
| 404 | `NOT_FOUND` | 路径或资源不存在 |
| 405 | `METHOD_NOT_ALLOWED` | 带 `Allow` |
| 409 | 领域错误码 | 与当前状态冲突，如幂等键冲突 |
| 413 | `PAYLOAD_TOO_LARGE` | 请求体超过上限 |
| 422 | 领域错误码 | 请求合法，但业务上不支持 |
| 429 | `RATE_LIMITED` | 带 `Retry-After` 头 |
| 500 | `INTERNAL_ERROR` | 未预期的异常。`message` 固定，不透出内部信息。记日志 |
| 503 | `UNAVAILABLE` | 依赖不可用。可带 `Retry-After` |
| 503 | `CONFIG_MISSING` | 必需的配置或密钥没有配齐 |

## 响应头

所有响应头在**同一个出口**统一设置，禁止分散到各处理函数。

- 默认 `Cache-Control: no-store`。可缓存的端点须显式覆盖并记入契约。
- `X-Content-Type-Options: nosniff`。
- HTML 文档页另加 `Content-Security-Policy` 与 `Referrer-Policy`。

CORS 默认不开。需要时在项目 decisions 记理由并限定来源。带凭据的接口不得使用 `Access-Control-Allow-Origin: *`。

## 入参

- 查询参数与请求体都当 `unknown` 校验：字段白名单、类型、长度与取值范围。
- 带请求体的接口设字节上限，超过返回 413。不把无界的请求体整个读进内存。
- 校验失败返回 400 `INVALID_INPUT`，`message` 指出是哪个字段。

## 健康检查

- `GET /health`（同时响应 HEAD），不鉴权。
- 正常返回 200 `{ "status": "ok" }`，可以附带非敏感字段（如 `env`）。
- 必需的配置没有配齐时返回 503 `CONFIG_MISSING`——只说明缺配置，不列出变量的值。
- 不探测下游依赖：健康检查用来确认「这个 Worker 部署对了」，下游故障不该让它变红。

## 版本

- **公网接口**：在响应头 `X-Contract-Version` 和机器契约文档里**声明**契约版本（SemVer）。它只是说明，不是让调用方选择旧行为的机制。
  - 兼容的新增：升次版本。
  - 不兼容的变更：不在原端点上做。新开一个端点（新路径），旧端点保留到调用方迁完再下线，主版本随之上升。文档里标明旧端点的下线时间。
  - 不预先加 `/v1` 这样的路径前缀。
- **需要鉴权的非公网接口**：不做版本号，按 rpc.md「契约演进」的三步（先兼容扩展、再迁移调用方、最后删旧）演进。

## 鉴权

### 先选通道

先按调用方选择通道。

| 调用方 | 通道 | 鉴权 |
|---|---|---|
| 同账号的 Worker | Service Binding RPC | 不需要，绑定即授权。管理类方法放单独的 `<Name>AdminRpc` 入口 |
| 主站后台里的管理操作 | 主站核实管理员身份后经 RPC 调用 | 由主站负责，Worker 不开 HTTP |
| 你本人、Cloudflare 之外的自有服务 | HTTP | Cloudflare Access（首选）或 Bearer 密钥 |
| 第三方平台的回调 | HTTP | 对方规定的签名或密钥头 |
| 公网匿名调用方 | 公开 HTTP API | 不鉴权。只提供只读、幂等的操作 |

### 需要鉴权的端点：共同规则

- **管理端点统一放在 `/admin/` 下**，与公开路由和健康检查分开，便于应用访问策略和识别特权入口。
- **默认拒绝**。在 `/admin/` 分发处统一鉴权一次，新增路由漏检也须返回 401。
- 没带凭据或凭据无效返回 401 `UNAUTHORIZED`。身份有效但不在允许范围返回 403 `FORBIDDEN`。响应体不解释具体原因。
- **鉴权所需的配置缺失时返回 503 `CONFIG_MISSING`，不得退化为不鉴权。**
- 管理操作记审计日志：`{ event: "admin_action", action, actor }`。`actor` 取已验证的身份（邮箱、service token 的标识或密钥的名字），不记凭据本身。
- 有副作用的操作用 POST。耗时操作按可靠性要求异步处理，避免长时间占用请求。
  - 须可靠完成的任务（如同步）先持久化，入队或落库成功后返回 202。202 只表示「已受理」，完成情况另行查询或看日志。
  - **只是收尾性质、允许丢失的短时工作**：才用 `ctx.waitUntil`。它在响应之后有执行时限，失败了也不会重试。

### 方式一（首选）：Cloudflare Access

身份在边缘校验，Worker 里不保管任何密钥。人用登录，机器用 service token——它可以设有效期、单独吊销，轮换时有宽限期。官方的鉴权示例对生产环境给的建议也是 Access。

- 在 Zero Trust 里为管理端点建一个**专门的** Access 应用（覆盖这个 Worker 的 `/admin/` 路径或整个主机名。只有管理端点的 Worker 可以直接对整个 Worker 开启）。谁是管理员由这个应用的策略决定。
- 把这个应用的 AUD 标签作为非密配置交给 Worker（标识按环境分别设置）。
- **Worker 仍须按以下顺序检查。**

  | 情形 | 返回 |
  |---|---|
  | 管理应用的 AUD 没有配置 | 503 `CONFIG_MISSING` |
  | `ctx.access` 为 `undefined`（请求没有经过 Access 认证） | 401 `UNAUTHORIZED` |
  | `ctx.access.aud` 与配置的 AUD 不符 | 403 `FORBIDDEN` |
  | 都通过 | 放行 |

  只检查 `ctx.access` 是否存在是不够的：多主机名或多应用共用 Worker 时，普通应用的认证不能授权访问 `/admin/`。
- `await ctx.access.getIdentity()` 只用来取审计身份，不用它判断权限。不自己解析 JWT。
- 机器调用方：建 service token，策略动作选 Service Auth。请求带 `CF-Access-Client-Id` 与 `CF-Access-Client-Secret` 两个头，并设置有辨识度的 `User-Agent`（访问 workers.dev 地址时，部分 HTTP 库的默认 UA 会在到达 Worker 之前被拦截，错误 1010）。
- 本地开发：在 wrangler 配置里加 `access.dev` 块模拟身份。测试覆盖「没有 `ctx.access`」与「有身份」两种情况。
- 以下两点官方文档未写清，首次接入须实测。
  - service token 请求下 `ctx.access` 与 `getIdentity()` 的实际内容（文档明确描述的是登录用户和 Worker 发起子请求两种情形）。
  - `ctx.access.aud` 的具体形态——单个值还是列表。列表须包含配置的 AUD。
- 注意三点：`ctx.access` 不会经 Service Binding 传给下游 Worker。静态资源的路由不带它。对整个 Worker 开启策略时 WebSocket 升级会被拒绝（需要 WebSocket 的改用按主机名的 Access 应用）。

### 方式二（备选）：Bearer 密钥

调用方无法接入 Access 或只有简单机器接口时可用 Bearer。共享密钥长期有效，不含身份，平台不负责轮换。

- 请求头 `Authorization: Bearer <token>`。401 响应带 `WWW-Authenticate: Bearer`。
- 密钥是至少 32 字节的随机值，只放 secret（方式见 SKILL.md 标准栈「配置与密钥」），不放 `vars`、不进仓库、不进日志。
- 比较：两边先各自做 SHA-256，再用 `crypto.subtle.timingSafeEqual`。不用 `===`，不因长度不同提前返回。
- 每个调用方一把密钥，变量名里带上调用方。权限不同的操作不共用同一把。
- 轮换：同时接受「当前」与「下一把」两个变量（如 `…_TOKEN` 与 `…_TOKEN_NEXT`）——先配上新密钥，迁完调用方，再撤掉旧的。

### 第三方回调

用对方规定的校验方式（签名头或密钥头）。密钥同样只放 secret、常量时间比较。校验失败时的响应按上游要求，上游没有要求时返回 401。对方通常会重投，所以回调处理必须幂等，去重用上游的事件标识（见「协议归属」）。

### 不采用

HTTP Basic（官方示例注明不适合生产）、自定义请求头加 `===` 明文比较、只靠来源 IP 或「路径不公开」。

## 幂等

**自有的**、有副作用且调用方可能重试的 POST 接口，请求体带 `idempotency_key`，语义同 rpc.md「幂等」。第三方回调不适用这一条：它们按「协议归属」用上游的事件标识去重。

## 测试

- 经 `exports.default.fetch(...)` 测（`import { exports } from "cloudflare:workers"`）。
- 每条路由覆盖：成功、方法不对（405 与 `Allow`）、入参不合法。需要鉴权的路由另加没带凭据、凭据无效、鉴权配置缺失三种。
- 断言统一出口设置的响应头，以及未知路径的 404。

## 契约文档

项目 `docs/architecture/` 契约文档中，HTTP 接口表须使用以下表头。

| 方法 | 路径 | 鉴权 | 入参 | 成功响应 | 错误码 |
|---|---|---|---|---|---|

面向公网调用方的服务另按 SKILL.md「对外契约文档」第 2 层自托管参考文档。
