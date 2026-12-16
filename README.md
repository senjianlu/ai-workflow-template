<p align="center">
  <img src="./logo.svg" alt="ai-workflow-template logo" width="240">
</p>

# ai-workflow-template

rawf 让两个 AI 编码工具分工开发与评审。用户确认方案和提交，脚本根据评审问题推导结论，方案、实现记录和评审结果随代码入库。遇到范围争议等例外，由用户裁决。

## 依赖

开发方可用任意 AI 编码 CLI，评审方须用另一个 CLI。默认由 Claude 评审 Codex 的工作，其余开发方由 Codex 评审。用户可按阶段点名。

| 组件 | 要求 |
|---|---|
| OpenAI Codex CLI | 已执行 `codex login`，支持 `codex exec --output-schema` 和 `--json` |
| Claude Code | `claude -p` 支持 `--json-schema`、`--safe-mode`、`--tools` 和 `--output-format stream-json`（已测 2.1.348） |
| Linux 工具 | jq 解析和渲染结果。锁与看门狗依赖 util-linux（flock、setsid）和 procps（pgrep），缺失时脚本报错退出 |
| cordee（可选） | 评审前查询账号和额度。已核对 0.7.1，具体命令见随包说明 |

## 工作流

```
方案(rawf-plan)→ plan 评审 → 【人工确认方案】→ 实现(rawf-implement)→ 实现评审(rawf-review)
  → 先处理需要用户裁决的事项，再按结论分流
  → fail 时修复，已裁决的范围回退可同轮执行
  → pass 后收尾(rawf-report)→ 【人工确认提交】→ 任务关闭
```

方案评审和实现评审各默认最多 3 轮，用户可明确放宽。架构与关键决策文档随实现送审，收尾只读核对。发现必要回写缺口或用户裁决要求改动时，开新轮并重新评审。

| 入口 | 用途 |
|---|---|
| `AGENTS.md` | 通用约束和项目约定。`CLAUDE.md` 仅含 `@AGENTS.md` |
| `.ai-workflow/workflow.md` | 适用条件、任务交接、评审账号、异常处置和授权 |
| `.agents/skills/rawf-*` | 四个阶段的步骤。Claude Code 通过 `.claude/skills/` 下的相对符号链接发现 |

每个任务在 `.ai/<yyyy-mm-dd>/<task-slug>/` 保存 `plan.md`、`plan-review-round-NN-<pass|fail>.md`、`implementation-round-NN.md`、`review-round-NN-<pass|fail>.md` 和 `summary.md`。当前任务指针 `.ai/.current-task` 不入库。

## 开新项目

1. 在 GitHub 选 **Use this template**，克隆新仓库。
2. 新仓库已包含完整基线，在 `.ai-workflow/TEMPLATE-VERSION` 填写采用日期 `adopted`。
3. 重置 `CHANGELOG.md`，替换或删除 `logo.svg` 并更新本页引用。删除模板带来的 `.ai/` 历史任务、顶层 `skills/` 和 `scripts/rawf-tests/`，保留项目自有脚本。保留 `docs/decisions/` 的 `t` 系列，项目决策从 `0001` 编号。
4. 每次克隆后执行 `git config core.hooksPath .githooks && git config commit.template .gitmessage`。
5. 搜索 `TEMPLATE:`，填写技术栈、Skill 基线和文档骨架。将通用规则与「本项目的工作流约定」放在根 AGENTS.md 的技术栈之前。建议文件控制在 24–28 KiB 以内，细节放入 docs 并给出入口。[Codex 项目指令](https://developers.openai.com/codex/guides/agents-md) 默认合计 32 KiB。两级评审只对超限的根文件发出警告。
6. 按「栈规范 skills」安装所需规范，在 AGENTS.md「技术栈」写明入口。其他内建 skill 也要入库，每机自装的列入「Skill 基线」。
7. 模板未覆盖的栈可自建 skill，避开 `rawf-` 前缀。在 SKILL.md 说明初始化、编码和测试约定，评审关注点写入 `docs/review-focus.md`。按需在 `.github/workflows/` 添加 CI。
8. 生成应用骨架。栈规范有「初始化」时按其执行。架构写入 `docs/architecture/`，README 只做汇总与导航。
9. 在 AI 编码 CLI 中提出第一个任务，从 `rawf-plan` 开始。

## 存量项目迁移

依次完成以下步骤，先保留项目知识再替换工作流。

1. **迁移知识**。把旧 CLAUDE.md 等文件中的决策、硬约束和现状逐条迁入 `docs/decisions/` 与 `docs/architecture/`。合并已有文档，避免覆盖。
2. **替换工作流**。按「升级流程」引入整体替换项，在 `.claude/skills/` 建立四个相对链接，如 `ln -s ../../.agents/skills/rawf-plan .claude/skills/rawf-plan`。把项目规则并入按模板重写的 AGENTS.md，再把 CLAUDE.md 换成 `@AGENTS.md`。按项目填写栈、安装规范并补充 `docs/review-focus.md`。退役旧代理治理文档及角色、流程章节，保留历史阶段产物。
3. **认领版本**。无版本记录时先记 `version: unknown`，按选定版本的模板克隆做全量对齐。整体替换项全部引入，人工合并项逐文件核对。完成后才能在 `.ai-workflow/TEMPLATE-VERSION` 填写 `version` 和 `adopted`。
4. **核对依赖**。见「依赖」及「开新项目」第 4 步。
5. **衔接提交规范**。保留已有提交历史。新提交按 AGENTS.md 中基于 Conventional Commits 的约定执行。

## 机制速览

脚本位于 `.ai-workflow/scripts/`。机器检查集中在 `plan-review.sh`、`review.sh` 和 `evidence-check.sh`，不依赖工作流 hook。

| 阶段 | 检查与处置 |
|---|---|
| 方案 | 每个任务都评审。只拦设计错误，major 按是否需要返工判定，验收和用例意见仅作建议。首轮一次列全设计错误，按需调查。后续核验上轮阻断项和修订部分，未修订部分仅 plan-blocker 可阻断。脚本保存快照，修订 diff 超过 16 KiB 时改传文件路径 |
| 实现 | 与 plan 逐条核对用例、档位和 pass 结果。A 档由 `evidence.sh` 以 rawf-evidence v1 记录命令、完整输出和退出码，证据须完整、归属正确且退出码为 0。B、C 档证据栏须非空。核验失败则列出补交项，不启动评审、不耗轮次 |
| 实现评审 | 只拦产品缺陷。只读评审原仓库，脚本提供相对 HEAD 的 diff 和本轮清单，记录内容快照。非产品路径或缺失败场景的问题按规则降级。剩余 blocker 或 major 使本轮失败，plan-blocker 单独交用户 |
| 修复 | 先核上轮阻断项，再审轮间差异及其引发的回归。无关新发现只允许 blocker 阻断，其余至多 minor。已裁决的范围回退可同轮处理。记录触发来源，受影响用例重新留证 |

- **授权和范围**。方案必须含「需求原文」与「非目标」。增减范围先问用户，等价偏差写入实现记录，范围外事项列入「后续事项」。两级范围核对只列待裁决项，不计入结论。
- **评审方**。`developer` 非法、留空或评审 CLI 缺失时拒绝启动。用 `plan-review.sh __reviewer` 或 `review.sh __reviewer` 查询。仅在用户点名时填写 `plan_reviewer`、`impl_reviewer` 或相应阶段的 `plan_review_model`、`plan_review_effort`、`impl_review_model`、`impl_review_effort`。默认沿用 CLI 配置，指定值仅在本任务生效。脚本将其转换为 Codex 的 `-m`、`-c model_reasoning_effort` 或 Claude 的 `--model`、`--effort`。
- **账号**。开发方按 workflow.md「选评审账号」查询和刷新，评审脚本只继承环境。托管账号仅在启动命令上指定 `CODEX_HOME` 或 `CLAUDE_CONFIG_DIR`，不打印目录。
- **只读与超时**。`.ai-workflow/scripts/reviewer-lib.sh` 使用 `codex exec --json --sandbox read-only --output-schema` 或 `claude -p --safe-mode --tools "Read,Grep,Glob" --json-schema`。Claude 不加载项目 hook、skill 和 CLAUDE.md。两者的 stdin 接 `/dev/null`。事件流静默 15 分钟或总时长达 60 分钟时终止会话并以 3 退出，可用 `RAWF_REVIEW_IDLE_SECONDS` 和 `RAWF_REVIEW_MAX_SECONDS` 调整。flock 随进程退出释放。
- **结论和记录**。脚本校验 JSON 后推导结论，文件头记录评审方、模型和强度。同轮拒绝重评。minor、测试缺口、建议和降级项由开发方处置，不单独开轮或逐条记账，可用 `plan-review.sh __minors` 和 `review.sh __minors` 汇总。
- **评审标准**。严重度、分轮规则和例外见 `.ai-workflow/review-standards.md`。输出协议见同目录的 `schemas/` 与 `prompts/`，两者须与脚本解析和渲染逻辑同步。已安装栈规范属于既有约定。评审者读取已有的 `.agents/skills/*/review-focus.md` 和 `docs/review-focus.md`。

## 栈规范 skills

顶层 `skills/` 保存独立版本的栈规范，默认不加载。按项目选择 `stack-worker`（Cloudflare Worker）、`stack-next`（Next.js）、`stack-fastapi`（Python / FastAPI）或 `stack-scrapy`（Scrapy）。在使用规范的项目根目录执行以下命令（已测 skills CLI 1.9.1）。

```bash
npx skills add senjianlu/ai-workflow-template --skill stack-worker --agent claude-code codex -y
npx skills update -p -y                                # 跟进本仓 master 上的更新
npx skills experimental_install -a claude-code codex   # 新克隆后按 skills-lock.json 还原
```

安装务必指定 `--skill`，否则会同时列出流程 skill。将 `.agents/skills/<名>/`、`.claude/skills/<名>` 符号链接和 `skills-lock.json` 一并提交，在 AGENTS.md「技术栈」写明入口。

各栈的 SKILL.md 和 CHANGELOG.md 单独记版本，推到 master 即生效，无须打标签，不随模板升级。详见模板仓的 [skills/README.md](https://github.com/senjianlu/ai-workflow-template/blob/master/skills/README.md)。

## 版本与升级

模板按 [SemVer](https://semver.org/lang/zh-CN/) 发版，以评审脚本、schema、产物命名和流程步骤的兼容性分级。

| 版本位 | 适用改动 |
|---|---|
| MAJOR | 协议或步骤不兼容 |
| MINOR | 向后兼容的新能力，如新增流程 skill |
| PATCH | 向后兼容的缺陷或文字修正 |

**维护者裁量**。若不兼容改动只需先收尾在途任务再常规升级，无须迁移历史产物或项目自有内容，维护者可按 MINOR 发布。该版 CHANGELOG 开头须用「不兼容提示」说明影响和升级前提，先例见 1.5.0。

**发布纪律**。发版提交同步更新 CHANGELOG.md 和 `.ai-workflow/TEMPLATE-VERSION`，随后打 `v<版本>` 标签并创建同名 GitHub Release，说明取自对应条目。受管文件仅可点名发版时已推送、相关内容可远端复核的参考仓。

### 升级流程

从 `.ai-workflow/TEMPLATE-VERSION` 取旧版。版本未知时先按「存量项目迁移」全量对齐。请在**单独的模板克隆**运行以下命令，把示例标签换成实际版本。项目与模板的 Git 历史独立，不要给项目添加模板 remote 或标签。

```bash
git clone https://github.com/senjianlu/ai-workflow-template /tmp/awt
cd /tmp/awt
OLD=v1.8.1 NEW=v2.0.0
git checkout --detach "$NEW"
# 两次比较都把重命名拆成删除和新增，避免同内容的占位文件被误配。
git diff --name-status --no-renames "$OLD" "$NEW"
# 聚焦工作流与会影响项目的参考文件，跨 1.x 时也包含旧占位文件。
git diff --name-status --no-renames "$OLD" "$NEW" -- .ai-workflow .agents/skills .claude \
  .codex .githooks .gitmessage 'docs/decisions/t*' docs/decisions/README.md \
  CLAUDE.md AGENTS.md README.md docs/README.md .gitignore
# 清点新版全树。ls-tree 先按目录取文件，再过滤模板决策。
git ls-tree -r --name-only "$NEW"
git ls-tree -r --name-only "$NEW" -- docs/decisions/ | grep -E '^docs/decisions/t[0-9]{4}-.*\.md$'
```

1. 通读跨过的各版 CHANGELOG「升级指引」。清点新版全树，按全量差异另核删除与可能的重命名。将项目中的整体替换项与 `git show "$OLD:路径"` 对照，链接比较目标。已分叉的逐项决定跟随上游还是保留差异，记录决定。
2. 按下表处理。删除前核对归属，保留本地设置、自有 skill 和 `adopted` 等记录。更新 `version`，在升级决策记下新标签与提交。
3. 在模板克隆用匹配版本的套件验证，再做项目自有测试。续做时核对 `developer`，不给归档或中止任务批量补字段。

| 归属 | 默认做法 |
|---|---|
| 整体替换 | `.ai-workflow/`、四个流程 skill 与相对链接、`.githooks/`、`.gitmessage`、模板决策 `tNNNN-*.md`。合并采用记录，重放已确认的 `review.sh` 路径清单定制 |
| 人工合并 | AGENTS.md、CLAUDE.md、README.md、docs/README.md、docs/decisions/README.md、.gitignore。保留项目约定和决策索引 |
| 项目自有 | 历史任务、纯数字决策、架构正文、业务文档、CHANGELOG、logo、CI、应用配置、其他 skill 和锁文件。模板变动仅供参考 |
| 模板专用 | 顶层 `skills/` 及 `scripts/rawf-tests/`。从模板克隆使用，不拷进项目 |

### 跨项目回归

从 2.1.0 起，在匹配版本的模板克隆中验证**受信任**的本地项目。Linux 另需 Python 3.9+，只用标准库。保留模板克隆中已入库的历史测试资产，目标项目无须复制，也无须添加 Git remote。

```bash
bash scripts/rawf-tests/run.sh --project /path/to/project
```

默认执行结构检查和离线回归。加 `--structure` 或 `--offline` 可单独运行。套件只读检查项目，在临时目录执行目标脚本，不提供恶意代码沙箱。非零退出表示失败。项目若定制了路径分类或忽略规则，逐项核对与模板基线的差异，另做项目验收。

只有 `--live claude` 或 `--live codex` 会使用登录态并消耗额度。先按工作流选好身份，可传 `--model` 和 `--effort`。套件用合成任务各调用一次方案与实现评审，文件发布且结论与退出状态一致即通过，含评审结论为 fail 的情况。详见 [套件说明](scripts/rawf-tests/README.md)。

## 已知限制

- 确认方案后才动手、每轮实现都送审，均靠开发方遵守。`approved` 可能误填，可查 `approved_at` 及评审记录（t0020）。
- Claude 只提供读取和检索工具，未使用系统沙箱。方案评审核对 plan.md 与快照，实现评审核对工作区清单和指纹，包括未跟踪文件的内容、类型与可执行位。不一致时本轮作废。
- 评审方仅支持 Codex 和 Claude。环境不支持符号链接时，Claude Code 可直接读取 `.agents/skills/rawf-*/SKILL.md`。
- 评审者不复跑测试、不核验证据、不评价测试充分性。机器只核对记录和证据结构等规定项，测试有效性由开发方负责，用户可抽查。若发生造假或空转，可另立决策引入抽查（t0005、t0015）。
