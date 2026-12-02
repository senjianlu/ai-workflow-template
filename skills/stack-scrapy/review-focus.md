# stack-scrapy:评审关注点

代码级反模式清单,供评审者对照。只提示往哪里看;问题是否成立、严重度如何,按项目的
评审标准判定。

- Scrapy:阻塞调用混入 reactor/事件循环、selector 取值无防御(裸下标/
  无 default 导致页面结构变化即崩)、pipeline/middleware 异常吞噬致
  item 静默丢失、去重/限速/重试配置被关闭或绕过
