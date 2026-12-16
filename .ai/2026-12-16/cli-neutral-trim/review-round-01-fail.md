# 评审:第 01 轮

> 评审方:codex;模型:gpt-6.3-astra;强度:high

## 问题清单
- [major] R-01 显式指定评审方时会跳过 developer 必填值与格式校验。
  - 位置:.ai-workflow/scripts/reviewer-lib.sh:51
  - 失败场景:新任务沿用模板中空的 developer 字段，同时按用户要求填写 plan_reviewer: codex。plan-review.sh 和 __reviewer 都会直接接受该配置，正式评审还会启动 Codex 并消耗轮次，与方案要求的 exit 3 不符。impl_reviewer 存在时同样如此。
  - 详情:resolve_reviewer 在识别合法的阶段评审方后立即返回，后面的 developer 校验无法执行。方案第 4 节明确要求已出现但留空或非法的 developer 拒绝启动。建议先独立校验 developer，再按阶段指定值优先、默认映射其次的顺序选择评审方，保留旧任务缺字段时的兼容处理。
- [major] R-02 实现评审期间的写入规则错误地豁免了整个 .claude/ 目录。
  - 位置:.ai-workflow/workflow.md:90
  - 失败场景:开发 AI 在后台实现评审期间按该规则修改 .claude/skills/ 下的项目 skill。该文件属于评审清单，review.sh 在评审结束后重算清单时发现变化，导致本轮评审作废并退出 3。
  - 详情:方案第 10 节第⑩条要求实现评审运行时不改项目内任何文件，偏差表未声明该例外。review.sh 第 331、395–398、993–997 行仍将 .claude/ 下通常的项目文件纳入清单一致性核对。建议删除整目录豁免，必要时单独解释 CLI 自动维护的 settings.local.json 不计入清单。

## 测试缺口(不计入 pass/fail)
- T-01 .ai-workflow/scripts/reviewer-lib.sh:46–68 未覆盖合法的阶段评审方与空值或非法 developer 同时出现时，两个正式入口及 __reviewer 的拒绝行为。
- T-02 .ai-workflow/scripts/reviewer-lib.sh:262–275 未覆盖同一 Claude 事件流中存在多个 result、最后一个结果为错误或缺少结构化输出时，是否会误用先前的成功结果。
- T-03 .ai-workflow/scripts/review.sh:868–871 未覆盖 HEAD diff 生成失败时拒绝启动评审、保留当前轮次并允许恢复后重跑的行为。

## 建议(不计入 pass/fail)
- A-01 .agents/skills/rawf-implement/SKILL.md:16 建议注明用户裁决要求追加修改的例外，避免与 workflow.md 第 196–199 行规定的评审通过后重新开轮冲突。
- A-02 README.md:256–257 建议区分实现评审的工作区指纹与方案评审的 plan.md 快照核对，避免读者误以为两阶段都检查整个工作区。

## 范围核对
无

## 总评
评审方适配、公共库抽取、HEAD diff 生成及流程裁剪整体与方案一致。发现显式指定评审方绕过开发方校验，以及实现评审期间的写入规则与清单核对机制冲突两处问题。本轮仅作只读静态评审，未运行测试。

VERDICT: fail
