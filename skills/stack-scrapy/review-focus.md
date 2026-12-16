# stack-scrapy：评审关注点

以下仅提示检查方向，按项目评审标准判定问题和严重度。

- Scrapy：阻塞调用混入 reactor 或事件循环、selector 取值无防御（裸下标/无 default 导致页面结构变化即崩）、pipeline/middleware 异常吞噬致 item 静默丢失、去重/限速/重试配置被关闭或绕过
