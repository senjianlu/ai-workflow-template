---
name: stack-scrapy
description: Scrapy 爬虫应用的栈规范:标准表、部署链路(scrapyd / egg)、工程约定,以及初始化、编码与测试的操作细则。新建爬虫应用,或为爬虫应用出方案、写代码、写测试时使用。
metadata:
  version: "1.0.1"
---

# stack-scrapy · Scrapy 爬虫栈规范

## 标准栈

数据层、配置与工具链尽量复用 stack-fastapi。

| 类别 | 技术 | 版本 |
|---|---|---|
| 语言 | Python | ≥3.11，新项目取 3.12 |
| 爬虫框架 | Scrapy（2.13+ 默认启用 asyncio reactor，即 `TWISTED_REACTOR = "twisted.internet.asyncioreactor.AsyncioSelectorReactor"`。不得改回旧 reactor） | 2.13+ |
| 解析 | parsel（Scrapy 内置 Selector）。beautifulsoup4 按需 | — / 4.x |
| 数据落地 | SQLAlchemy（asyncio） + psycopg[binary]，Postgres | 2.0.x / 3.x |
| 缓存、去重与队列 | redis-py（Valkey 兼容） | 5.x+ |
| 配置 | pydantic-settings 管环境配置 | 2.x |
| 辅助 HTTP | httpx | 0.27+ |
| 打包 | scrapyd-client（`scrapyd-deploy --build-egg` 构建 `.egg`）。依赖约束仍写 pyproject.toml，setup.py 仅承担 .egg 打包，且**必须**声明 scrapyd 入口点 `entry_points={"scrapy": ["settings = <snake_name>.settings"]}`（scrapyd 靠它从 egg 定位 settings、发现 spider，缺失则注册后无法调度） | 2.x |

**开发与测试工具**

| 类别 | 技术 | 版本 |
|---|---|---|
| 测试 | pytest（异步用例启用 `asyncio_mode=auto`），按需用 fakeredis、aiosqlite 作替身 | 8.x |
| Lint | ruff（select 至少 E / F / I / W / UP / B。行宽 88 或 100，项目内统一） | 0.x |

## 部署链路

1. CI（GitHub Actions）用 `scrapyd-deploy --build-egg` 产出 `.egg`（egg 内含上表的 `scrapy` settings 入口点）。
2. CI 将 `.egg` 上传 GitHub Release。
3. dopilot 按 `dopilot.toml` 拉取 Release 产物，调用 scrapyd `addversion.json` 注册，必填 project、version、egg。

**定时与手动触发一律经 scrapyd `schedule.json`**。必填 project 和 spider，按需用 `_version` 固定版本。`-a key=value` 对应表单参数，`-s KEY=VALUE` 对应 `setting` 参数。禁止在 shell 直接执行 `scrapy crawl` 绕过已注册的 egg 版本。

不经 dopilot 直连 scrapyd 的项目，改在 `scrapy.cfg` 配置 `[deploy]` target（url/project），用 `scrapyd-deploy <target>` 一次完成构建和注册，调度同样经 `schedule.json`。两条路径都以 scrapyd 为运行时，`scrapy.cfg` 的 `[settings]` 段必须存在（本地 `scrapy crawl` 开发调试用）。

egg 只含项目代码，scrapyd 注册时**不安装依赖**。运行环境须按 `pyproject.toml` 预装 SQLAlchemy、psycopg、redis-py 等依赖。dopilot 管理的 scrapyd 基础镜像随依赖变更重建。直连时由宿主运维方负责。

### 工程约定

- 包须具名（如 `<snake_name>/`），**禁止命名为 `app`**。`app/` 仅供 Next 路由使用，多应用同仓时 `import app` 会冲突。模块文件名用 snake_case。
- 按 Scrapy 惯例分模块，`spiders/`（含 base.py 基类）、`pipelines/`、`middlewares/`、`extensions/`（按需）、`items.py`、`settings.py`。`scrapy.cfg` 在应用根。`tests/` 与包平级镜像包结构。
- 多 Python 应用同仓时，根 `pyproject.toml` 仅配置共用 dev 工具（pytest 聚合 testpaths + importlib mode、ruff），不作为可安装包。

## 初始化

新建应用用具名包 `<snake_name>`，按以下顺序初始化。

1. `pyproject.toml`：运行时依赖（scrapy、sqlalchemy、psycopg、redis、pydantic-settings、httpx 等）与 dev 工具（pytest、ruff）都写在这里，它是依赖版本约束的唯一权威。ruff / pytest 配置见上文「开发与测试工具」表。
2. 建立以下包结构。
   - `<snake_name>/spiders/base.py`（spider 基类：统一 item 标注、信号挂接等横切逻辑）
   - `<snake_name>/settings.py`（Scrapy settings。敏感与环境相关值经 pydantic-settings 读入，不硬编码）
   - `<snake_name>/items.py`
   - `<snake_name>/pipelines/`、`<snake_name>/middlewares/`（包目录，模块文件名 snake_case）
3. `scrapy.cfg` 在应用根：`[settings]` 段必有。不经 dopilot 直连 scrapyd 部署时加 `[deploy]` target。
4. `setup.py`：只承担 `.egg` 打包，**必须**声明 `entry_points={"scrapy": ["settings = <snake_name>.settings"]}`，否则 scrapyd 注册后无法定位 settings 与 spider。
5. `tests/` 与包平级、镜像包结构。响应样本放 `tests/fixtures/`。
6. `.env.example`：列出全部环境变量及注释，不含真实值。

## 编码

- 配置一律走 pydantic-settings 的 Settings 类，settings.py 从中取值。禁止在代码里手拼连接串。
- 新 spider 继承 `spiders/base.py` 基类，站点差异收敛在子类 `custom_settings` 内。
- 阻塞调用（同步驱动、重计算）不得混入 reactor 或事件循环，须交给 `asyncio.to_thread` 或 Twisted `deferToThread`。
- selector 取值必须有防御：用 `.get(default=...)` / `.getall()`，不裸下标。页面结构变化时报告数据缺失，避免崩溃。
- pipeline / middleware 不得静默吞异常。丢弃 item 用 `DropItem` 并记日志。
- 可选扩展（浏览器渲染与指纹对抗、抓包代理、跨系统消息、AI 辅助解析、对象存储上传等）按需引入，在项目 `docs/decisions/` 记录理由。模板只列类别，具体选型留在项目内。

## 测试

- spider 解析逻辑离线测：HTML / JSON fixture 放入 `tests/fixtures/`，用 `scrapy.http.HtmlResponse` / `TextResponse` 构造响应喂给 parse 方法，断言产出的 item。单元测试不访问真网。
- pipeline 用替身测：Redis 用 fakeredis，数据库用 aiosqlite（或按需内存实现），不依赖外部服务。
- `scrapy check` 与 `scrapy crawl <spider> -s CLOSESPIDER_ITEMCOUNT=N` 仅作本地冒烟，不进 CI 断言。
