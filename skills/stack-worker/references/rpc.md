# Service Binding RPC 约定

同一账号下 Worker 之间的调用一律走 Service Binding RPC,不为它们开 HTTP 接口、不走
公网 URL(官方建议同此)。绑定即授权:RPC 不做调用方鉴权,入参里的 `userId` 之类身份
由调用方负责核实后再传。

本文分「提供方」「调用方」两部分;框架应用与只作为调用方的应用同样适用。

## 提供方

### 入口

- RPC 方法放在具名的入口类里,不放在默认导出上:

  ```ts
  // src/rpc.ts
  import { WorkerEntrypoint } from "cloudflare:workers";

  export class CatalogRpc extends WorkerEntrypoint<Env> {
    async getItem(input: GetItemInput): Promise<RpcResult<ItemView | null>> {
      return service(this.env).getItem(input);
    }
  }
  ```

  ```ts
  // src/index.ts
  export { CatalogRpc } from "./rpc";
  export default { fetch, scheduled } satisfies ExportedHandler<Env>;
  ```

- 类名 `<Name>Rpc`。类上**只有** RPC 方法:没有辅助方法、没有 `fetch` / `scheduled` /
  `queue` 这类平台事件处理器(它们放在默认导出上)、没有 getter(类上的公开成员都会
  暴露给调用方)。每次调用新建服务实例,不在类上存状态。
- 按受众分入口:管理类、运维类的方法放单独的 `<Name>AdminRpc`,不和普通方法混在一个
  类里。具名入口只有显式声明了绑定的 Worker 才能访问,这就是它的权限边界。

### 方法签名

- **入参是单个对象**:`method(input: XxxInput)`。没有入参的方法不带参数。以后加可选
  字段不会破坏已有调用方。
- **返回类型显式写出**,不靠推断;入参类型、结果类型、错误码类型都从 `src/rpc.ts`
  导出——调用方靠它们生成类型。
- 方法一律 `async`。

### 结果

可预期的结果一律用返回值表达,形态只有一种:

```ts
export type RpcResult<T, C extends string = never> =
  | { ok: true; data: T }
  | { ok: false; error: { code: C | CommonRpcErrorCode; message: string } };

export type CommonRpcErrorCode = "INVALID_INPUT" | "UNAVAILABLE";
```

| 情形 | 怎么返回 |
|---|---|
| 成功 | `{ ok: true, data }` |
| 查询类方法查不到 | `{ ok: true, data: null }`;批量查询返回数组,顺序同入参,查不到的位置为 `null` |
| 入参不合法 | `{ ok: false, error: { code: "INVALID_INPUT", … } }` |
| 命令类方法因业务状态做不成 | `ok: false` 加该方法的领域错误码(如 `NOT_BOUND`、`ALREADY_BOUND`) |
| 可预期的依赖故障(D1、上游超时或 5xx、配置缺失) | `{ ok: false, error: { code: "UNAVAILABLE", … } }`,并记一条日志 `{ event: "rpc_unavailable", method, reason }` |
| 未预期的异常 | 不捕获,原样抛出(平台会记录未捕获异常) |

- **不靠抛异常传递业务含义**。异常跨过 RPC 边界后不保留类的身份,`instanceof` 失效;
  调用方把任何抛出都当作"不可用"处理。
- 错误码用 SCREAMING_SNAKE_CASE。每个方法的领域错误码以字面量联合写进它的返回类型
  (`RpcResult<Data, "NOT_BOUND" | "BLOCKED">`),并在契约文档里列全。
- `message` 是给开发者看的英文短句,不展示给最终用户,不含敏感信息;调用方只按 `code`
  分支。
- 需要随错误带回的额外信息作为 `error` 的附加字段,字段名带单位(如 `retryAfterMs`)。

### 入参校验

- 把入参当 `unknown` 校验:类型只在编译期成立,双方部署版本错位时不保证。
- 校验写在服务层(`app.ts` 或领域模块),不写在入口类里;长度、条数、取值范围都给上限。
- 未知字段默认忽略(便于调用方先行升级);有外部副作用的方法可以改为拒绝未知字段,
  须在契约文档里写明。

### 数据形态

- 字段名 camelCase(HTTP 接口用 snake_case,见 http.md)。
- 时间用 Unix 毫秒(number),字段名以 `At` 结尾;时长带单位后缀(`Ms`、`Seconds`)。
- id 一律字符串。缺失值用 `null`,不用省略字段表达"没有"(可选入参除外)。
- 只传纯数据。不返回类实例、函数或带方法的对象:普通类实例过不了 RPC 边界,而返回
  可调用对象会产生需要显式释放的远程引用。
- 批量方法给条数上限并写进契约(单次 RPC 消息上限 32 MiB)。

### 幂等

有外部副作用、且调用方可能重试的写方法,入参带 `idempotencyKey`:

- 同键同请求再次调用:返回首次的结果,不重复执行;
- 同键但请求内容不同:`IDEMPOTENCY_MISMATCH`;
- 结果无法确定(已发出但没收到确认):返回明确的错误码(如 `UNKNOWN_OUTCOME`),并在
  契约里写明调用方该怎么处置。

参照实现:cscheap-telegram 的 `send`。

## 调用方

### 绑定

```jsonc
"services": [
  { "binding": "CATALOG", "service": "cscheap-catalog", "entrypoint": "CatalogRpc" }
]
```

- `binding` 用大写蛇形;`entrypoint` 写入口类名。
- `services` 不被环境继承,每个环境各写一份。
- 被调方必须先于调用方部署。

### 类型

- 用官方的多配置类型生成,不手写被调方的接口,不手抄它的结果结构:

  ```bash
  wrangler types -c ./wrangler.jsonc -c ../<被调方仓>/wrangler.jsonc
  ```

  生成的绑定类型形如 `Service<import("../<被调方仓>/src/index").CatalogRpc>`,方法签名与
  结果类型都来自被调方源码。
- 这要求被调方仓检出在约定的相对路径:本地并排检出;CI 里加一步检出被调方仓。
- 环境类型不由 `wrangler types` 生成的框架应用,同样以被调方导出的类型为源(对被调方
  仓做 `import type`),不维护一份手写副本。
- 有了生成的类型,不要求再对同账号 Worker 的返回值做运行时逐字段校验;版本错位靠
  「契约演进」的部署顺序避免。项目可以自行加校验,但不得用手抄的结构替代生成的类型。

### 封装

每个绑定一个封装模块(如 `lib/catalog.ts`),业务代码不直接碰 `env.CATALOG`。封装负责:

- **取绑定**:绑定不存在(本地开发、配置遗漏)时记 `{ event: "binding_missing", binding }`,
  与对方故障分开,不混成同一种"不可用";
- **捕获异常**:任何抛出都按不可用处理并记日志;
- **超时**:用 `Promise.race` 设上限。注意超时只是不再等待,并不取消对方的执行——所以
  写方法要配合幂等键;
- **分支**:按 `ok` 与 `error.code` 分支;对不认识的错误码必须有默认分支(按不可用处理),
  这样被调方新增错误码不会打挂调用方;
- **映射**:把结果转成本地的领域类型再交给业务代码。

多个封装共用同一段"取绑定、超时、捕获、记日志"的逻辑时,抽成一个通用函数,不逐个复制。

## 契约演进

双方独立部署,任何时刻都可能是"新调用方对旧被调方"或反过来,所以:

1. 被调方先改、先部署,且改动必须兼容:新增方法、新增可选入参、新增返回字段、新增
   错误码;
2. 再迁移调用方;
3. 最后删除被调方里不再使用的旧方法或旧字段。

不兼容的变更(删字段、改字段含义、改必填项)不在原方法上做:加一个新方法,旧方法保留到
所有调用方迁完。

## 测试

- 每个 RPC 方法至少一条用例经真实的 RPC 面调用:`exports.CatalogRpc.getItem(...)`
  (`import { exports } from "cloudflare:workers"`),以覆盖序列化;其余用例可以直接测
  服务类。
- 断言入口类的公开方法集合与契约一致,防止辅助方法被意外暴露。
- `INVALID_INPUT`、每个领域错误码、`UNAVAILABLE` 各有用例。
- 调用方用注入的假绑定测封装的各个分支:成功、各错误码、未知错误码、抛出、超时、
  绑定缺失。

## 契约文档

写在项目 `docs/architecture/` 的契约文里,RPC 一节包含:

1. 调用方需要的绑定配置片段(含 `entrypoint`);
2. 方法表,表头固定为:

   | 方法 | 入参 | 成功时 data | 错误码 | 说明 |
   |---|---|---|---|---|

3. 入参与结果的类型表(字段、类型、说明);
4. 幂等、上限、一致性等调用方必须知道的语义。
