# 评审:第 01 轮

> 评审方:claude;模型:claude-fable-5-2;强度:medium

## 问题清单
- [minor] R-01 离线套件把工具来源写死为 /usr/bin 与 /bin、临时目录写死为 /tmp,非常规环境下整组无法运行
  - 位置:scripts/rawf-tests/suite.py:109
  - 失败场景:在 bash/git/jq 不位于 /usr/bin 或 /bin 的机器(NixOS、仅 /usr/local/bin 或 linuxbrew 装了 jq)或 /tmp 为 noexec 的主机上运行 run.sh --project <项目>:offline_path 生成的 PATH 里找不到所需命令,或 /tmp 下的评审方桩无法执行,套件以 [FAIL] 退出,但失败原因与目标项目无关。
  - 详情:offline_path(suite.py:106-116)只枚举 /usr/bin 与 /bin,main(suite.py:449)用 dir="/tmp" 且忽略 TMPDIR。失败是显式的非零退出,不会误报通过,所以只列 minor。可在启动时先检查 bash、git、jq、setsid、flock 等是否能在过滤后的 PATH 中找到并给出明确诊断;或改为从调用方 PATH 的各目录建链接并剔除 claude/codex;README 的依赖说明里写明这一前提。

## 测试缺口(不计入 pass/fail)
- T-01 reviewer-lib.sh:251-282 collect_reviewer_output:严格逐行解析只用桩验证过。真实 claude CLI 在 stdout 输出非 JSON 行(升级提示、告警)时,每次评审都会以 3 退出,这一风险没有任何用例覆盖(--live 本次只用替身跑过)。
- T-02 scripts/rawf-tests/suite.py:216-244 live():真实方案评审发布 fail 后继续跑实现评审、以及真实 CLI 非零退出时的错误传播,只经本地替身验证,真实 CLI 的参数与事件格式兼容性未覆盖。
- T-03 reviewer-lib.sh:32-39 warn_agents_size:TC-04 覆盖缺失、32768、32769 三种情况,AGENTS.md 不可读或为目录时「不阻断评审」的失败路径未覆盖。

## 建议(不计入 pass/fail)
- A-01 .ai-workflow/scripts/review.sh:835 注释「plan.md 已由上面的证据核验确认存在」已不准确:现在 821 行的 read_plan_fields 先读 plan.md,文件缺失时报的是「无法读取 plan.md 的 frontmatter」,建议在其前加显式存在性检查或更新注释。
- A-02 .ai-workflow/scripts/review.sh:819-821 read_plan_fields 插在「stdout 与 stderr 合并捕获」注释和 ev_rc=0 之间,把注释与它说明的代码隔开,建议挪到注释块之前。
- A-03 scripts/rawf-tests/suite.py:238 live 模式用 capture_output 收走评审脚本全部输出,真实评审最长可跑一小时且期间无任何进度,成功时评审方的 stderr 提示也不显示,建议把 stderr 透传。
- A-04 scripts/rawf-tests/README.md:3-5 依赖说明未写明离线组只从 /usr/bin 与 /bin 取工具、临时目录固定在 /tmp,建议补一句。
- A-05 docs/decisions/t0016-review-model-override.md:3-7 顶部现有两段日期相同的「补充」,建议合并成一段以免读者误以为是两次沿革。

## 范围核对
无

## 总评
未发现阻断问题,只有一条 minor。逐项对照 plan 核对了项目根解析(rawf_project_root)、受管字段查重(read_plan_fields 及五处调用)、Claude 事件流严格解析、AGENTS.md 体积提示和 scripts/rawf-tests 套件,行为与 plan 及偏差表一致,旧签名调用无残留,缺 developer、空 developer、NO-FORMAT 等原有语义保留。本次未运行任何命令或测试,结论来自读代码与检索;真实 CLI 下的事件流兼容性和 live 模式只有替身覆盖,已列入测试缺口。

VERDICT: pass
