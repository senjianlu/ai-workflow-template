---
name: stack-next
description: Next.js 前端应用的栈规范:共享底座与两套标准栈(静态导出 / 全栈一体)的选型、应用内目录与部署约定。新建前端应用,或为前端应用出方案、写代码、写测试时使用。
metadata:
  version: "1.0.0"
---

# stack-next:Next.js 前端栈规范

版本号:前端以各项目锁文件(pnpm-lock.yaml)实际解析结果为准;表格只在大版本升级时更新,括号
内的注记是选型决策,不随版本浮动。

## 标准栈

两套标准栈,新项目二选一。共享底座:

| 类别 | 技术 | 版本 |
|---|---|---|
| 框架 | Next.js(App Router) | 16.x |
| UI 库 | React / React DOM | 19.x |
| 语言 | TypeScript | 5.x |
| 样式 | Tailwind CSS(@tailwindcss/postcss)+ tw-animate-css | 4.x / 1.x |
| 组件体系 | shadcn/ui(手写组件入库,非 npm 包) | — |
| 无障碍基座 | radix-ui(umbrella 包,聚合各 @radix-ui/*) | 1.x |
| 图标 | lucide-react | 1.x |
| 工具类 | clsx、tailwind-merge、class-variance-authority | — |
| 主题 | next-themes(light / dark / system) | 0.4.x |
| 包管理 | pnpm | — |

### 栈 A:前后端分离、静态导出(参考 senjianlu/dopilot 的 apps/web)

Next `output: "export"` 产出纯静态文件,由后端(FastAPI)静态托管,
无 Node 生产运行时;数据一律经 axios 调后端 API。shadcn 取 new-york
风格、slate 基色。

业务相关库:

| 用途 | 库 | 版本 |
|---|---|---|
| 国际化 | i18next + react-i18next | 24.x / 15.x |
| HTTP 客户端 | axios | 1.x |
| 图表 | recharts | 3.x |
| 通知 toast | sonner | 2.x |

开发与测试工具:

| 类别 | 技术 | 版本 |
|---|---|---|
| 单元测试 | Vitest + jsdom + @testing-library(react / jest-dom / user-event) | 2.x / 25.x |
| E2E | Playwright | 1.x |
| Lint | ESLint(flat config)+ typescript-eslint + react-hooks 插件 | 9.x / 8.x |
| 类型检查 | tsc --noEmit(独立 script,不阻塞构建) | — |

### 栈 B:Next 全栈一体(参考 cscheap-frontend)

独立 Next 应用,SSR 与服务端能力齐备,认证与数据层都在 Next 内解决。
shadcn 取 radix-nova 风格、neutral 基色。

业务相关库:

| 用途 | 库 | 版本 |
|---|---|---|
| 国际化 | next-intl | 4.x |
| 认证 | better-auth | 1.x |
| ORM 与数据库 | drizzle-orm / drizzle-kit + Neon serverless Postgres | 0.45.x / 0.31.x |
| 表单与校验 | react-hook-form + @hookform/resolvers + zod | 7.x / 5.x / 4.x |
| 文档站 | fumadocs(core / mdx / ui) | 16.x |
| 动画 | motion | 12.x |
| 字体 | geist | 1.x |

开发与测试工具:

| 类别 | 技术 | 版本 |
|---|---|---|
| Lint | ESLint + eslint-config-next + eslint-config-prettier | 9.x / 16.x |
| 格式化 | Prettier | 3.x |
| 单元测试 | 暂未引入 | — |

## 应用内目录

应用内(扁平态与 apps/ 态规则一致):

| 位置 | 前端应用 |
|---|---|
| 源码 | `app/`(Next 路由,框架固定)+ `components/`(`ui/` shadcn 手写件、`features/` 业务件)+ `lib/`、`hooks/` |
| 单元测试 | `__tests__/` 随源码同置 |
| 端到端 | `e2e/`(specs/ + helpers/) |
| 数据迁移 | — |
| 静态资源 / 国际化 | `public/`;`i18n/` + `messages/`(next-intl 栈) |
| 应用配置 | next.config.mjs、components.json |

原则:

- `app/` 这个名字只属于 Next 路由目录;Python 包一律具名——多应用
  同仓时 `import app` 会撞车

## 部署

- Docker(Dockerfile,必要时 docker-compose)
- GitHub Actions(.github/workflows/)
