# stack-worker:评审关注点

代码级反模式清单,供评审者对照。只提示往哪里看;问题是否成立、严重度如何,按项目的
评审标准判定。

- TypeScript:类型逃逸(as any / @ts-ignore)、未处理的 Promise、状态管理一致性
- Cloudflare Workers:未处理的 Promise(未 await / return / `ctx.waitUntil`);
  模块级可变状态跨请求共享;无界请求 / 响应体整体缓冲(应流式);
  `WorkerEntrypoint` 把辅助方法暴露成 RPC;密钥进日志或以普通字符串比较
  (应先哈希再 `timingSafeEqual`);`passThroughOnException` 代替显式错误处理;
  Cron / 后台任务超出 CPU 与时长预算而未分页推进
