---
task: cli-neutral-trim
round: 03
date: 2026-12-16
---

# 实现记录:第 03 轮

本轮不是修复轮:第 02 轮实现评审已 pass。用户随后裁决把三条遗留事项本次做掉
("1、2、4 都做"),方案据此改回 draft、增补第 13 节,经 plan 评审第 04 轮 pass 并由
用户重新确认(`approved_at: 2026-12-16 17:12`;plan 评审上限按用户的选择放宽为
`plan_review_max_rounds: 4`)。本轮只做第 13 节。

## 本轮改动

| 文件 | 改动摘要 |
|---|---|
| `.ai-workflow/scripts/evidence.sh`、`evidence-check.sh`、`plan-review.sh`、`review.sh`、`reviewer-lib.sh` | 13.1:六处取项目根的写法统一为 `${RAWF_PROJECT_DIR:-${CLAUDE_PROJECT_DIR:-$(git rev-parse --show-toplevel …)}}`(新名优先,旧名回退,都没有取 git 仓库根),各处原有的 `2>/dev/null` 与失败处理未动;`evidence.sh`、`review.sh` 两条提示文案与 `review.sh` 一处注释改为点名新变量;四处赋值上方各加一行说明注释 |
| `.ai-workflow/scripts/evidence.sh`、`evidence-check.sh` | 13.2:两处注释改为与新规则一致的措辞(不再提 `codex exec`、不再写"也应自跑");核验规则、证据格式、退出码未动 |
| `.ai-workflow/workflow.md` | 「任务目录与 plan.md 字段」加一条:脚本默认以当前 git 仓库根为项目根,需要指定时把 `RAWF_PROJECT_DIR` 设为绝对路径,旧名仍有效 |
| `CHANGELOG.md` | 2.0.0 条目:Changed 加项目根变量一条;升级指引第 5 条加一句(包装脚本里的旧变量不用改);第 2 条后补一段 skills CLI 清掉 `.agents/skills/rawf-*` 时从模板重新拷入(plan「风险与回滚」已承诺,前两轮漏写) |
| `docs/decisions/t0019-cli-neutral-workflow.md` | 决定里补第 7 条:项目根覆盖变量改名与保留旧名的理由 |
| `.ai/2026-12-16/cli-neutral-trim/assets/tests/run.sh`、`stub-claude-bin/claude` | 夹具统一改用 `RAWF_PROJECT_DIR`;新增 tc22(五种取法 × 五个入口、不存在的目录、静态检索);13.3:tc06 加"结果事件缺 `is_error`""`is_error` 是字符串"两种情形(桩新增两个模式);tc14 加 13.2 两处注释的检索 |
| `.ai/2026-12-16/cli-neutral-trim/plan.md` | 修订(见上):frontmatter、需求原文追加、改动范围与明确不动、非目标、第 13 节、用例表(TC-03、TC-06、TC-11、TC-14 的描述与新增 TC-22)、风险 |

## 修复对照

上一轮(第 02 轮)评审为 pass,没有阻断问题。本轮对应的是用户裁决的三项追加:

| 来源 | 内容 | 处理 |
|---|---|---|
| 遗留事项 1(第 01 轮「后续事项」) | 两个证据脚本的注释措辞 | 13.2,已改 |
| 遗留事项 2(第 01 轮「后续事项」) | `CLAUDE_PROJECT_DIR` 带着 Claude 的名字 | 13.1,改为 `RAWF_PROJECT_DIR` 优先、旧名回退 |
| 遗留事项 4(impl/02/T-01) | 结果事件缺 `is_error` 的拒绝行为没有用例 | 13.3,并入 TC-06 |
| 遗留事项 3 | 选评审账号规则的可执行检查 | 用户裁决放弃,写入 plan「非目标」 |

## 测试结果

| 编号 | 档位 | 结果 | 证据 |
|---|---|---|---|
| TC-01 | A | pass | TC-01-r03.log |
| TC-02 | A | pass | TC-02-r03.log |
| TC-03 | A | pass | TC-03-r03.log |
| TC-04 | A | pass | TC-04-r03.log |
| TC-05 | A | pass | TC-05-r03.log |
| TC-06 | A | pass | TC-06-r03.log |
| TC-07 | A | pass | TC-07-r03.log |
| TC-08 | A | pass | TC-08-r03.log |
| TC-09 | A | pass | TC-09-r03.log |
| TC-10 | A | pass | TC-10-r03.log |
| TC-11 | A | pass | TC-11-r03.log |
| TC-12 | A | pass | TC-12-r03.log |
| TC-13 | A | pass | TC-13-r03.log |
| TC-14 | A | pass | TC-14-r03.log |
| TC-15 | A | pass | TC-15-r03.log |
| TC-16 | A | pass | TC-16-r03.log |
| TC-17 | A | pass | TC-17-r03.log |
| TC-18 | A | pass | TC-18-r03.log |
| TC-19 | A | pass | TC-19-r03.log |
| TC-20 | A | pass | TC-20-r03.log |
| TC-21 | A | pass | TC-21-r03.log |
| TC-22 | A | pass | TC-22-r03.log |

本轮改了全部五个脚本取项目根的那一行,测试夹具也改用新变量名,所以 22 条全部以
`-l r03` 重新留证(在本轮全部改动完成之后运行)。TC-12 的历史套件仍用旧名
`CLAUDE_PROJECT_DIR` 指向夹具,20 条全部通过,即旧名回退的兼容证据;新名的优先级、
空值回退与"都不设"由 TC-22 覆盖。

## 与方案的偏差

无新增。plan 评审第 04 轮的一条 minor 与两条建议在 pass 之后就地写进了 plan 第 13 节
与 TC-22(覆盖变量须是绝对路径,只写进文档、不改脚本;TC-22 两个夹具的评审方与证据
状态不同;注明 plan-review.sh 项目根不存在时沿用 `cd` 失败的原有行为),已在请用户
重新确认时说明,上限已用完未再评审。

更正第 02 轮记录的一句话:该记录写"`developer` 校验发生在取锁与生成任何产物之前",
实际是先取锁、再校验,准确的说法是"发生在生成本轮任何产物之前"(impl/02/A-01)。
历史轮次文件不回改,在此更正。

## 后续事项

- 覆盖变量给相对路径时,两个评审脚本与其余入口的解析结果不一致(plan 评审第 04 轮
  R-01)。本次按方案只在文档里写明"须是绝对路径",没有在脚本里转换或校验。
- `plan-review.sh` 在项目根不存在时由 `cd` 失败直接结束,退出码不是 3(原有行为,
  plan 评审第 04 轮 A-02);`review.sh` 与两个证据脚本是明确的 exit 3。
