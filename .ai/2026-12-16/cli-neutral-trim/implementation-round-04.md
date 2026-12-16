---
task: cli-neutral-trim
round: 04
date: 2026-12-16
---

# 实现记录:第 04 轮

本轮不是修复轮:第 03 轮实现评审已 pass。用户随后要求把剩下的遗留也在本次做完
("遗留任务你觉得哪些需要做?本次再做,继续完成。"),开发 AI 的判断是四条都做。
方案据此改回 draft、增补第 14 节,经 plan 评审第 05 轮 pass 并由用户重新确认
(`approved_at: 2026-12-16 17:30`)。用户在确认时同意把两个上限各放宽一轮:
`plan_review_max_rounds: 5`、`impl_fix_max_rounds: 4`(已写入 plan frontmatter)。
本轮只做第 14 节。

## 本轮改动

| 文件 | 改动摘要 |
|---|---|
| `.ai-workflow/scripts/review.sh` | 14.1:进入项目根改为 `CDPATH= cd -P -- "$proj"`,成功后 `proj=$(pwd -P)`(物理绝对路径,不带末尾斜杠);调用证据核验时显式传入 `RAWF_PROJECT_DIR="$proj"`;注释同步 |
| `.ai-workflow/scripts/plan-review.sh` | 14.1:与 review.sh 相同的三步——取值失败 → `无法定位项目根…`,exit 3;`cd -P` 失败 → `无法进入项目目录:<值>`,exit 3;成功后 `proj=$(pwd -P)`(原先由 `set -e` 以 git 或 `cd` 的退出码结束) |
| `.ai-workflow/scripts/evidence.sh`、`evidence-check.sh` | 13.1 加的那行注释去掉"(绝对路径)",代码未动 |
| `.ai-workflow/workflow.md` | 覆盖变量不再要求绝对路径(相对路径按运行脚本时的当前目录解析);14.2:说明 `evidence.sh` 的覆盖变量只决定证据落到哪个任务目录与 `git_head` 取自哪个仓库,被包住的命令仍在调用方的当前目录执行 |
| `CHANGELOG.md`、`docs/decisions/t0019-cli-neutral-workflow.md` | 项目根变量一条改写(去掉"须是绝对路径",写明规范化);CHANGELOG 另加一条 plan-review.sh 定位失败改为 exit 3 |
| `.ai/2026-12-16/cli-neutral-trim/assets/tests/run.sh` | 新增 tc23(相对路径 × 六个入口、末尾斜杠、符号链接、符号链接加 `..`、不存在的目录、非 git 目录、不设覆盖变量);夹具根目录取物理路径 |
| `.ai/2026-12-16/cli-neutral-trim/plan.md` | 修订(见上):frontmatter、需求原文追加、改动范围、13.1 两条标注"已由第 14 节取代"、第 14 节、TC-23、风险 |

## 修复对照

上一轮(第 03 轮)评审为 pass,没有阻断问题。本轮对应第 03 轮 summary 里的四条遗留:

| 来源 | 内容 | 处理 |
|---|---|---|
| impl/03/R-01(minor)、impl/03/T-01 | 覆盖变量末尾带斜杠时,评审方返回的仓库内绝对路径认不出项目根前缀,文档问题不被降级 | 14.1:项目根规范化后不带末尾斜杠;TC-23 ② 覆盖 |
| plan/04/R-01(minor) | 覆盖变量给相对路径时,两个评审脚本与其余入口的解析结果不一致 | 14.1:规范成绝对路径,并显式传给证据核验;TC-23 ① 覆盖六个入口 |
| plan/04/A-02 | `plan-review.sh` 项目根不存在时退出码不是 3 | 14.1:显式 exit 3;TC-23 ④ 覆盖 |
| impl/03/A-01 | workflow.md 说明 `evidence.sh` 的覆盖变量管什么 | 14.2,已写 |

TC-23 先于修复写成,在修复前的脚本上运行有 19 条断言不成立(相对路径 exit 3、末尾
斜杠与符号链接 exit 1、plan-review.sh 的退出码 1 与 128),修复后 37 条全部成立。

## 测试结果

| 编号 | 档位 | 结果 | 证据 |
|---|---|---|---|
| TC-01 | A | pass | TC-01-r04.log |
| TC-02 | A | pass | TC-02-r04.log |
| TC-03 | A | pass | TC-03-r04.log |
| TC-04 | A | pass | TC-04-r04.log |
| TC-05 | A | pass | TC-05-r04.log |
| TC-06 | A | pass | TC-06-r04.log |
| TC-07 | A | pass | TC-07-r04.log |
| TC-08 | A | pass | TC-08-r04.log |
| TC-09 | A | pass | TC-09-r04.log |
| TC-10 | A | pass | TC-10-r04.log |
| TC-11 | A | pass | TC-11-r04.log |
| TC-12 | A | pass | TC-12-r04.log |
| TC-13 | A | pass | TC-13-r04.log |
| TC-14 | A | pass | TC-14-r04.log |
| TC-15 | A | pass | TC-15-r04.log |
| TC-16 | A | pass | TC-16-r04.log |
| TC-17 | A | pass | TC-17-r04.log |
| TC-18 | A | pass | TC-18-r04.log |
| TC-19 | A | pass | TC-19-r04.log |
| TC-20 | A | pass | TC-20-r04.log |
| TC-21 | A | pass | TC-21-r04.log |
| TC-22 | A | pass | TC-22-r04.log |
| TC-23 | A | pass | TC-23-r04.log |

本轮改的是两个评审脚本最前面的项目根定位,所有经评审脚本的用例都受影响,因此 23 条
全部以 `-l r04` 重新留证(在本轮全部改动完成之后运行)。不设覆盖变量时行为不变的
证据:TC-08(codex 的参数序列逐项相同)、TC-12(20 条历史用例)、TC-23 ⑤。

## 与方案的偏差

无新增。plan 评审第 05 轮的一条 minor 与三条建议在 pass 之后就地写进了 plan 第 14 节
与 TC-23(`cd` 改为 `CDPATH= cd -P --`;workflow.md 那句补上 `git_head`;TC-23 每一步
用独立夹具;请用户确认时列明两个上限的数值),已在请用户重新确认时说明,未再评审。

## 后续事项

无新增。第 03 轮「后续事项」的两条(相对路径、plan-review.sh 的退出码)本轮已做。
第 01 轮的三条里,两条已在第 03 轮做掉;"选评审账号规则的可执行检查"用户已裁决放弃。
