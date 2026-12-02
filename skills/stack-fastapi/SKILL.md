---
name: stack-fastapi
description: Python / FastAPI 后端应用的栈规范:标准表、依赖与工具链、应用内目录与部署约定。新建后端应用,或为后端应用出方案、写代码、写测试时使用。
metadata:
  version: "1.0.0"
---

# stack-fastapi:FastAPI 后端栈规范

版本号:后端约束写在 pyproject.toml(无锁文件);表格只在大版本升级时更新,括号
内的注记是选型决策,不随版本浮动。

## 标准栈

一套标准栈(参考 senjianlu/dopilot 的 apps/server 与
senjianlu/cscheap-api)。全面异步:ORM 走 async engine,阻塞库经
asyncio.to_thread 下沉线程池,不得直接混入事件循环。

| 类别 | 技术 | 版本 |
|---|---|---|
| 语言 | Python | ≥3.11,新项目取 3.12 |
| Web 框架 | FastAPI + uvicorn | 0.110+ / 0.27+ |
| 校验与配置 | Pydantic(+ pydantic-settings 管环境配置) | 2.x |
| ORM 与数据库 | SQLAlchemy(asyncio)+ psycopg[binary],Postgres | 2.0.x / 3.x |
| 数据库迁移 | Alembic(schema 需演进时引入) | 1.x |
| 缓存与消息 | redis-py(Valkey 兼容;跨进程传输用 Redis Streams) | 5.x+ |
| HTTP 客户端 | httpx(异步;FastAPI TestClient 也依赖它) | 0.27+ |
| 任务调度 | APScheduler(按需) | 3.x |
| 打包 | hatchling 或 setuptools,提供 console-script 入口 | — |

依赖注意:解析易出事故的依赖(如 psycopg)可用 == 精确钉死并注明
理由,升级须手动、刻意。

开发与测试工具:

| 类别 | 技术 | 版本 |
|---|---|---|
| 测试 | pytest(异步用例开 asyncio_mode=auto);替身按需 fakeredis、aiosqlite | 8.x |
| Lint | ruff(select 至少 E / F / I / W / UP / B;行宽 88 或 100,项目内统一) | 0.x |
| 类型检查 | 暂未引入 | — |

## 应用内目录

应用内(扁平态与 apps/ 态规则一致):

| 位置 | 后端应用 |
|---|---|
| 源码 | `<snake_name>/` 具名 Python 包,按领域分子模块(routes/、jobs/、models/……) |
| 单元测试 | `tests/` 与包平级,镜像包结构 |
| 端到端 | —(集成测试并入 tests/) |
| 数据迁移 | `migrations/` + alembic.ini(需要时) |
| 静态资源 / 国际化 | — |
| 应用配置 | pyproject.toml |

原则:

- `app/` 这个名字只属于 Next 路由目录;Python 包一律具名——多应用
  同仓时 `import app` 会撞车
- 多 Python 应用同仓时,根 pyproject.toml 只放共用 dev 工具配置
  (pytest 聚合 testpaths + importlib mode、ruff),不是可安装包

## 部署

- Docker(Dockerfile,必要时 docker-compose)
- GitHub Actions(.github/workflows/)
