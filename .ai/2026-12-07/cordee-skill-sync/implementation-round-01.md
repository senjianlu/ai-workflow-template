---
task: cordee-skill-sync
round: 01
date: 2026-12-07
---

# 实现记录:第 01 轮

本轮按方案实现(用户 2026-12-07 17:33 确认,发版号定为 1.8.1)。评审模型未点名,plan
评审与实现评审都用 Codex 默认配置,plan.md frontmatter 不写模型字段。

## 本轮改动

| 文件 | 改动摘要 |
|---|---|
| `.claude/skills/cordee-codex/SKILL.md` | 换成本机 apt 安装的 cordee 0.2.0 的 `/usr/share/cordee/skills/cordee-codex/SKILL.md` 的逐字节副本(与 cordee 仓库 `v0.2.0` tag 的同名文件也相同) |
| `.claude/skills/rawf-review/SKILL.md` | 第 1 步「发起前选 Codex 账号」:删去"skill 里写在 `codex` 前面的环境……这里写在 `bash …review.sh` 前面"的转述,改为照该 skill「脚本写法」③(包装脚本)选号并启动,写明 ③ 里的 `bash "$script"` 就是 `bash .ai-workflow/scripts/review.sh`;回退一条补一句:所有账号都已耗尽时把哪些账号有重置卡告诉用户,用不用由用户决定,照旧直接运行脚本、不等回复。其余各条未改 |
| `.claude/skills/rawf-plan/SKILL.md` | 第 6 步同名段做同样的改动(脚本为 `plan-review.sh`);改动处之后的两句(每次重新选号、回显)只重新折行,文字未变 |
| `CHANGELOG.md` | 新增 `[1.8.1]` 条目(Changed 与升级指引,写明副本对应 cordee 0.2.0);头部归类行未改 |
| `.ai-workflow/TEMPLATE-VERSION` | `version: 1.8.0` → `version: 1.8.1` |
| `.ai/2026-12-07/cordee-skill-sync/assets/tests/run.sh` | 测试脚本(tc01 至 tc08) |

两处 rawf 文字都不出现 cordee 的具体命令(`cordee codex …`、`--max-age`),只点名 skill、
规则与小节(TC-03 断言)。

## plan 评审 minor 与建议交接

| 来源 | 内容 | 处置 |
|---|---|---|
| plan/01/A-01 | 补重置卡提示的验收:区分 all_exhausted 与其他选号失败,覆盖查询失败仍不阻断评审、不代用户用卡 | 已在 plan 修订中解决(部分):TC-03 断言两处 rawf 文字把重置卡那一句限定在"所有账号都已耗尽"时,并写明"由用户决定""不等用户回复";TC-02 断言副本的规则 6 与"不替用户执行 `cordee codex reset use`"在位;TC-06 ① 断言退出码 4 时走回退、脚本照常运行。行为级验证不处理:这句提示由主会话读 skill 文字执行,没有可自动化的被测对象,"所有账号耗尽"在真机上也无法按需触发 |

## 修复对照

无(第 1 轮)。

## 评审建议处置

无(第 1 轮)。

## 测试结果

| 编号 | 档位 | 结果 | 证据 |
|---|---|---|---|
| TC-01 | A | pass | TC-01.log |
| TC-02 | A | pass | TC-02.log |
| TC-03 | A | pass | TC-03.log |
| TC-04 | A | pass | TC-04.log |
| TC-05 | A | pass | TC-05.log |
| TC-06 | A | pass | TC-06.log |
| TC-07 | A | pass | TC-07.log |
| TC-08 | A | pass | TC-08.log |

TC-05 走的是"选中"一支:真实 `cordee codex pick` 以 0 退出,探针看到的 `CODEX_HOME` 是
cordee 账号表里某个账号的 home(留证这次选中的是 `rabbir`;同一时段先前的试跑选中的是
`rabbir-workspace-01`,刚被选过的账号有 60 秒冷却),两个 API 变量已被清除。stderr 里的
`cordee: warning: CODEX_API_KEY and CODEX_ACCESS_TOKEN set in this environment …` 是预期的:
用例故意在调用方环境里放了这两个占位变量,③ 只对脚本子进程清除它们。

## 与方案的偏差

无。

## 停车场

无。
