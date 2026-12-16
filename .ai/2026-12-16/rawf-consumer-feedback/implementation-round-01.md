---
task: rawf-consumer-feedback
round: 01
date: 2026-12-16
---

# 实现记录:第 01 轮

## 本轮改动

首轮按已确认的 2.1.0 方案实施。用户授权方案通过后直接实施，范围不变的评审修订可自行处理。开发方是 Codex。首轮方案评审实际使用 Claude Fable 5.2 high，随后按用户指令将两阶段后续评审改为 `claude-fable-5-2`、`medium`，本轮由 Claude 评审。范围仍限模板仓，保留可选真实测试、项目结构兼容检查和可定制的提交确认范围。本仓推送仍需单独授权。

| 文件 | 改动摘要 |
|---|---|
| `.ai-workflow/scripts/rawf-lib.sh`、四个入口及 `reviewer-lib.sh` | `rawf_project_root` 统一物理路径。`read_plan_fields` 拒绝重复的 14 个受管字段，含两处评审方查询、轮次上限查询和独立核验。正式实现评审在核验证据前先查重。 |
| `.ai-workflow/scripts/reviewer-lib.sh` | `warn_agents_size` 只在正式启动前提醒。`collect_reviewer_output` 逐行解析 Claude 事件，仅使用末次结果。无效行保留事件流，提示重跑。 |
| `AGENTS.md`、`.ai-workflow/workflow.md`、四个 rawf skill | 前置通用规则和项目约定，先裁决再分流，按授权合并回退和修复，明确送审前回写、续做和选号边界。 |
| 评审标准、两份评审提示词、实现记录模板、`docs/README.md` | 指明项目约定的查阅位置、文档偏差和新轮触发来源。保留原表头、证据格式和路径判定。 |
| `docs/decisions/` | 新增并索引 t0022、t0023，给 t0016、t0019、t0020、t0021 增补沿革。先记录决策，再建顶级 `scripts/`。 |
| `scripts/rawf-tests/` | `run.sh` 调用标准库套件。`structure`、`boundaries`、`legacy` 覆盖结构、边界、14 + 20 项回归。`live` 仅在显式选择时执行。夹具只取目标工作流受管文件和忽略规则，模板侧历史资产从固定清单复制。 |
| `README.md`、`CHANGELOG.md`、`.ai-workflow/TEMPLATE-VERSION` | 版本记为 2.1.0，列出不兼容点、四类升级动作和核对命令。没有打标签或发布。 |
| 任务目录 `assets/`、`evidence/` | `consumer.py` 在仓库外检查项目隔离、错误传播及两种 CLI 替身。`check.py` 核对规则、升级示例和改动范围。 |

## 修复对照

首轮，无上一轮实现问题。方案评审 R-01 至 R-03 已在本轮处理，保留被复用历史用例依赖的诊断、实施记录标题和表头。

## 测试结果

| 编号 | 档位 | 结果 | 证据 |
|---|---|---|---|
| TC-01 | A | pass | TC-01-final.log |
| TC-02 | A | pass | TC-02-final.log |
| TC-03 | A | pass | TC-03-final.log |
| TC-04 | A | pass | TC-04-final.log |
| TC-05 | A | pass | TC-05-final.log |
| TC-06 | A | pass | TC-06-final.log |
| TC-07 | A | pass | TC-07-final.log |
| TC-08 | A | pass | TC-08-final.log |
| TC-09 | A | pass | TC-09-final.log |
| TC-10 | A | pass | TC-10-final.log |
| TC-11 | A | pass | TC-11-final.log |

TC-07 从没有历史任务的临时项目运行默认套件。TC-09 的两种 CLI 都是本地替身，未发起额外的真实计费评审。规则文字检查只验证约定落点。TC-10 首次核对失败，Git 把两个删除的占位文件识别为跨目录重命名。全量和过滤比较均改用 `--no-renames` 后复测通过，得到 170 条全量增删改、51 条相关差异、21 份模板决策，示例目标版本 v2.0.0 的 860 个路径全部归类。保留最初的失败日志。

## 与方案的偏差

| 编号 | 内容 | 原因 | 用户确认 |
|---|---|---|---|
| 1 | 损坏事件按瞬时异常提示「请重跑评审」，末次结果明确报错仍按执行失败处理。 | 细化方案评审 R-01，沿用一次重跑限制。 | 范围内细化 |
| 2 | 窗口偏好先筛出具备该时长窗口的有效候选，再沿用原排序。 | 明确 R-02 所问的匹配规则。 | 范围内细化 |
| 3 | 历史 tc22 用动态场景接替，新增 `--case` 单组入口。临时副本把硬编码的系统 PATH 换成剔除真实 CLI 的路径。 | 保留历史原件和隔离保证。 | 等价实现 |

## 后续事项

用户随后要求「额度这个事情等到第一轮改修和 review 完成后，停下然后我再跟你讨论吧。后面可能要调整。」本轮评审结束即暂停，保留当前任务和工作区，暂不提交、不发起下一轮。文档中文排版和精简属于后续独立任务。
