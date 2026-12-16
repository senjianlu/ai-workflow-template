---
task: concise-chinese-docs
round: 01
date: 2026-12-16
---

# 实现记录：第 01 轮

## 本轮改动

按已确认方案首次实施。用户授权方案评审通过后直接实施，确认保留离线环境说明、纳入四套栈规范并各升 PATCH。开发方为 Codex，两级评审均按用户指定使用 Claude Fable 5.2 medium。

| 文件 | 改动摘要 |
|---|---|
| README.md、AGENTS.md、CHANGELOG.md | 聚焦建仓、使用和升级。保留项目插槽、硬规则和已发布记录。按 plan/01/R-01 核对 2.1.0 升级清单，列全三个模板、四个流程 skill、手动合并项和仅供参考的文件。 |
| `.ai-workflow/` 的工作流、评审标准、两份提示词和三个模板 | 统一中文标点和间距，压缩重复说明。保留评审分支、七种账号场景、字段、表头、占位符和脚本字面量。 |
| `.agents/skills/rawf-*/SKILL.md` | 以分步操作为主，共用规则引用 workflow.md。按 plan/01/R-02 保留被引用的章节名称主干和各 skill 的 name、description。 |
| `docs/` 的三份 README、`scripts/rawf-tests/README.md`、`skills/README.md` | 精简文档分工、测试和安装说明。说明离线组工具来源与 `/tmp` 的执行要求。编号决策原样保留。 |
| `skills/stack-*/` | 整理四套栈规范、评审关注点和 Worker 的 HTTP、RPC 参考。FastAPI、Next、Scrapy 升至 1.0.1，Worker 升至 2.0.2。各自追加变更记录。 |
| 本任务的 `assets/check.py`、`evidence/` | 以 789110d 为基线，比对现行文档的混排、接口、技术标识和文件范围。保留所有测试证据。 |

本轮实现评审读取工作区刚修订的 `prompts/review.md` 和 `review-standards.md`。逐节对照时优先核对了问题类别、正常使用的失败场景、路径和降级规则、两阶段 plan-blocker 的不同处理、分轮模式及输出字段。再核对授权、异常重试、用例档位、栈规范的部署和测试要求。TC-02 沿用 cli-neutral-trim 的 tc15 关键约束并补入 2.1.0 的分支。静态检查只覆盖可判定部分。

## 修复对照

首轮，无上轮阻断项。

## 测试结果

| 编号 | 档位 | 结果 | 证据 |
|---|---|---|---|
| TC-01 | A | pass | TC-01-docs.log |
| TC-02 | A | pass | TC-02-docs.log |
| TC-03 | A | pass | TC-03-docs.log |
| TC-04 | A | pass | TC-04-docs2.log |
| TC-05 | A | pass | TC-05-docs.log |

33 份现行文档非空白字符从 71,232 减至 60,051，减少 15.70%。统计含 Markdown、代码与新条目，不含已发布版本记录。14 个链接目标和 16 个代码块均保持不变。

TC-04 首次运行失败，见 `TC-04-docs.log`。历史 review-product-gate 的 tc06 及两处嵌套调用逐字检查方案评审提示词。恢复五处短语，保留 `scope_findings` 对应句中的半角逗号，纳入 TC-02 检查。未改历史用例。完整重跑通过结构、四组边界和 14 + 20 项回归。未额外调用真实评审入口。

## 与方案的偏差

无。重跑按留证规则改用新标签。用户已就方案评审两项范围问题明确授权。

## 后续事项

无。
