# t0019:工作流与 CLI 解耦,评审方按开发方互换

> 2026-12-16 补充。[t0022](t0022-project-workflow.md) 补充项目约定的优先级与实现轮边界。2.1 起，评审拒绝重复的受管字段及损坏的 Claude 事件行。

- 日期:2026-12-16
- 背景:到 1.8.1 为止,rawf 是"Claude Code 开发、Codex 评审"的固定搭配:规则写在
  `CLAUDE.md`(只有 Claude Code 读),四个流程 skill 在 `.claude/skills/`(只有
  Claude Code 发现),两个评审脚本写死 `codex exec`。别的 CLI 进仓库既读不到规则,
  也没法充当评审方。用户要求:任何 CLI 都可以、也都需要遵循工作流(用户明确不走的
  除外);默认仍由 Claude 与 Codex 两个 CLI 参与——开发方是 Claude 就由 Codex 评审,
  是 Codex 就由 Claude 评审,其它 CLI 做开发时仍由 Codex 评审。
- 决定:
  1. **规则入口是 AGENTS.md。**硬规则写在 AGENTS.md「rawf 工作流」(开放标准,
     Codex 等直接读;Claude Code 经只有一行 `@AGENTS.md` 的 `CLAUDE.md` 读到同一份)。
     流程正文在新文件 `.ai-workflow/workflow.md`,是跨阶段规则的唯一落点。
  2. **流程 skill 的正文在 `.agents/skills/rawf-*`**,`.claude/skills/rawf-*` 是指向
     它们的相对符号链接。skill 只写本阶段的步骤,不重复 workflow.md。它们由模板
     管理、随模板升级整体替换,不入 `skills-lock.json`。
  3. **评审方由脚本按 plan.md 决定。**本阶段写了 `plan_reviewer` / `impl_reviewer`
     (用户点名,可以点名与开发方相同的 CLI)就用它;否则按新的必填字段
     `developer`(当前承担开发的 CLI):`codex` → `claude` 评审,其它任何值 → `codex`
     评审。`developer` 写了但留空或不合法、评审方 CLI 不在本机 → 脚本以 3 退出,
     不换评审方,也不让开发方自审。没有这个字段的旧 plan 按 `codex` 评审并在 stderr
     提示补写。两个脚本的 `__reviewer` 入口只打印将使用的评审方。
  4. **评审方适配只做 Codex 与 Claude 两个**,集中在 `scripts/reviewer-lib.sh`。
     Codex 的调用与 1.8.1 相同。Claude 用
     `claude -p --safe-mode --tools "Read,Grep,Glob" --permission-mode dontAsk
     --json-schema <schema> --output-format stream-json --verbose
     --no-session-persistence`:`--safe-mode` 不加载项目的 hook、skill、CLAUDE.md 与
     MCP,评审者只有读取与检索工具;结果取事件流里最后一个结果事件的
     `structured_output`。点名别的评审方时脚本报错。
  5. **实现评审把已跟踪文件相对 HEAD 的 diff 写成文件**
     (`.review-raw-<NN>.head.diff`),在指令里给出路径——没有 shell 的评审方不需要
     自己跑 `git diff`。评审文件头增加一行,记录本轮的评审方、模型与强度。
  6. 四个模型字段(t0016)按评审方翻译:Codex 是 `-m` 与
     `-c model_reasoning_effort`,Claude 是 `--model` 与 `--effort`。
  7. **项目根覆盖变量改名为 `RAWF_PROJECT_DIR`**。五个脚本原先用 Claude Code 的
     变量名 `CLAUDE_PROJECT_DIR`;旧名保留为回退(Claude Code 在部分上下文里会设置
     它,历史任务的测试套件与下游的包装脚本也可能在用),两个都设时以新名为准,
     都不设时取当前 git 仓库的根。不设弃用期限。两个评审脚本取到项目根后规范成
     物理绝对路径(`cd -P` 后取 `pwd -P`),覆盖值是相对路径、带末尾斜杠或经过符号
     链接时,各入口的解析一致,评审方返回的绝对路径也对得上项目根前缀。
  - 被否:
    - 给每个 CLI 各写一份规则文件、各放一份 skill——同一条规则有多份,必然漂移。
    - 评审方适配做成可插拔(任意 CLI)——每个 CLI 的只读保证、结构化输出与进度
      信号都不一样,没有实测就写不出可信的适配;先只做两个,够用再加。
    - 评审方 CLI 不可用时退回另一个 CLI 或让开发方自审——交叉评审的前提就没了。
    - 由脚本探测"当前是哪个 CLI"——没有可靠的环境信号,而开发方自己知道;写进
      plan.md 还能留痕、能交接。
- 影响:
  - `developer` 是新的必填字段:在途任务升级后须在 plan.md 补写。跨 CLI 交接时
    接手方改写该字段,默认评审方随之重新确定(workflow.md「跨 CLI 交接」)。
  - Claude 充当评审方时,只读靠工具裁剪而不是操作系统沙箱;评审前后的工作区指纹
    核对(t0005)照旧兜底。评审标准不再要求运行任何命令。
  - 评审者读到的 AGENTS.md 里有开发流程规则:AGENTS.md 末条与两份评审指令的首段
    都写明评审会话不走开发流程。
  - t0001、t0005、t0009、t0016 里"Codex 评审""codex 的只读沙箱""Claude Code 后台
    运行"等说法按本条理解为"评审方 CLI";t0018 由 t0021 取代。
  - 涉及面:AGENTS.md、CLAUDE.md、`.ai-workflow/workflow.md`、
    `.agents/skills/rawf-*`、`.claude/skills/rawf-*`(符号链接)、两个评审脚本与
    `reviewer-lib.sh`、两份评审指令、review-standards.md、plan 模板、README。
