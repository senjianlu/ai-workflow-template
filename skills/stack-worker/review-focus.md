# stack-worker:评审关注点

代码级反模式清单,供评审者对照。只提示往哪里看;问题是否成立、严重度如何,按项目的
评审标准判定。

- TypeScript:类型逃逸(as any / @ts-ignore)、未处理的 Promise、状态管理一致性
- Cloudflare Workers:未处理的 Promise(未 await / return / `ctx.waitUntil`);
  模块级可变状态跨请求共享;无界请求 / 响应体整体缓冲(应流式);
  `WorkerEntrypoint` 把辅助方法暴露成 RPC;密钥进日志或以普通字符串比较
  (应先哈希再 `timingSafeEqual`);`passThroughOnException` 代替显式错误处理;
  Cron / 后台任务超出 CPU 与时长预算而未分页推进
- RPC:靠抛异常或错误类传递可预期的失败(应返回 `ok: false` 与错误码);RPC 入口类上
  出现辅助方法或 `fetch`、`scheduled`、`queue` 这类平台事件处理器;入参未当 `unknown`
  校验;有外部副作用、可能被重试的写方法没有幂等键;调用方手写被调方接口,或绕过
  封装模块直接使用绑定;调用方对未知错误码没有默认分支
- HTTP:同一错误码对应多个状态码;响应头分散设置而非统一出口;405 不带 `Allow`、
  429 不带 `Retry-After`;500 把内部错误信息返回给调用方;请求体没有大小上限;
  需要可靠完成的任务未持久化就返回已受理;把自有接口的字段或幂等键规则强加给
  第三方回调,或在验签之前改写了原始报文
- 鉴权:管理端点不在 `/admin/` 下,或进入处理前没有统一的鉴权检查;依赖 Cloudflare
  Access 却不检查 `ctx.access`,或只检查它是否存在而不核对管理应用的 AUD;密钥写进
  `vars` 或仓库;鉴权配置缺失时放行而不是返回 503
