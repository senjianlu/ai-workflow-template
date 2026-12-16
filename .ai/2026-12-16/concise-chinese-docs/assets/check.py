"""在模板仓根目录运行，按本任务的原始基线检查现行文档。"""
from pathlib import Path
from urllib.parse import urlsplit, unquote
import json
import re
import subprocess
import sys

import yaml
from markdown_it import MarkdownIt

BASE = "789110d"
TASK = ".ai/2026-12-16/concise-chinese-docs"
STACKS = ("fastapi", "next", "scrapy", "worker")
STAGES = ("plan", "implement", "review", "report")
TEMPLATES = ("plan", "implementation-round", "summary")
DOCS = set("""
README.md AGENTS.md CHANGELOG.md .ai-workflow/workflow.md .ai-workflow/review-standards.md
.ai-workflow/prompts/plan-review.md .ai-workflow/prompts/review.md
docs/README.md docs/architecture/README.md docs/decisions/README.md
scripts/rawf-tests/README.md skills/README.md
skills/stack-worker/references/http.md skills/stack-worker/references/rpc.md
""".split())
DOCS.update(f".ai-workflow/templates/{name}.md" for name in TEMPLATES)
DOCS.update(f".agents/skills/rawf-{name}/SKILL.md" for name in STAGES)
DOCS.update(f"skills/stack-{stack}/{file}.md" for stack in STACKS
            for file in ("SKILL", "CHANGELOG", "review-focus"))
md = MarkdownIt("commonmark").enable("table")


def git(*args):
    return subprocess.check_output(["git", *args]).decode()


def old(p):
    return git("show", BASE + ":" + str(p))


def read(p):
    return Path(p).read_text()


def current(p, s):
    if p == "CHANGELOG.md":
        return s[:s.index("## [2.0.0]")]
    if p.endswith("/CHANGELOG.md"):
        first = old(p).split("\n## ", 1)[1].splitlines()[0]
        return s[:s.index("\n## " + first)]
    return s


def body(s):
    return s.split("\n---\n", 1)[1] if s.startswith("---\n") else s


def code(s):
    return [(t.type, t.info, t.content) for t in md.parse(body(s))
            if t.type in ("code_block", "fence")]


def links(s):
    result = []
    for t in md.parse(body(s)):
        for child in t.children or []:
            if child.type in ("link_open", "image"):
                result.append(child.attrGet("href") or child.attrGet("src"))
    return sorted(result + re.findall(r'<img .*?src="([^"]+)"', s))


# review-product-gate tc06 对以下一处半角逗号逐字断言。降级标记也须与脚本一致。
SCOPE = "`scope_findings` 由用户裁决,不属于 requirement"
MARKS = ("〔降级:非产品路径〕", "〔降级:缺失败场景〕")


def style(s):
    lines = body(s).splitlines()
    for t in md.parse(body(s)):
        if t.type in ("code_block", "fence"):
            for i in range(*t.map):
                lines[i] = ""
    errors = []
    for line in lines:
        text = line.replace("<!-- TEMPLATE:", "").replace(SCOPE, "")
        for literal in MARKS:
            text = text.replace(literal, "")
        text = re.sub(r'`[^`\n]+`', 'X', text)
        text = re.sub(r'\]\([^)]+\)|https?://\S+|\*\*', '', text)
        if re.search(r'[一-鿿][A-Za-z0-9,;:?"()]|[A-Za-z0-9,;:?"()][一-鿿]', text):
            errors.append(line)
        if '`' in text or '�' in line:
            errors.append(line)
    return errors


def typography():
    assert style("中文AI") and style("2个") and style("中文`code`") and style("中文,标点")
    assert not style("标记 `TEMPLATE:` 和 `--live`。")
    assert not style("中文 AI 有 2 个 `code`，标点正确。")
    assert not style("```sh\n中文AI,例外\n```\n" + SCOPE + "".join(MARKS))
    print("混排与标点反例被检出，代码、历史用例字面量和降级标记豁免")
    before = after = nlinks = nfences = 0
    failures = []
    for p in sorted(DOCS):
        a, b = (current(p, s) for s in (old(p), read(p)))
        count = lambda s: len("".join(s.split()))
        x, y = count(a), count(b)
        before += x
        after += y
        print(f"{p:<54} {x:5} -> {y:5} ({y-x:+})")
        assert code(a) == code(b), (p, "代码块变化")
        nfences += len(code(b))
        assert links(a) == links(b), (p, links(a), links(b))
        for href in links(b):
            nlinks += 1
            parts = urlsplit(href)
            if not parts.scheme and not parts.netloc:
                assert (Path(p).parent / unquote(parts.path)).exists(), (p, href)
        assert a.count("<!-- TEMPLATE:") == b.count("<!-- TEMPLATE:"), p
        assert b.count("<!--") == b.count("-->"), p
        for token in md.parse(body(b)):
            if token.type == "inline":
                assert not any(child.type == "text" and ("**" in child.content or "`" in child.content)
                               for child in token.children), (p, token.content)
        failures.extend((p, line) for line in style(b))
    print(f"检查 {len(DOCS)} 份现行文档，{nlinks} 个链接，{nfences} 个代码块")
    print(f"非空白字符（含 Markdown、代码和新增条目，排除既有版本记录）{before} -> {after}，减少 {(before-after)/before:.2%}")
    assert after < before
    for p, line in failures:
        print("排版异常", p, line)
    assert not failures


def front(s):
    assert s.startswith("---\n")
    return s.split("\n---\n", 1)[0]


def contains(file, *terms):
    missing = [term for term in terms if term not in read(file)]
    assert not missing, (file, missing)
    print(file, len(terms), "项约束或关键字通过")


def heads(s):
    tokens = md.parse(body(s))
    remove_quotes = str.maketrans('', '', '「」"')
    return [re.split(r'[（(]', t.content)[0].translate(remove_quotes).replace(':', '：')
            for prev, t in zip(tokens, tokens[1:])
            if prev.type == "heading_open" and prev.tag != "h1"]


def table_rows(s):
    return [line for line in s.splitlines() if line.strip().startswith("|")]


def placeholders(s):
    return re.findall(r'\{\{[A-Z_]+\}\}', s)


def workflow():
    # 继承 cli-neutral-trim/assets/tests/run.sh tc15 规则词，补入 2.1.0 分支。
    wf = ".ai-workflow/workflow.md"
    std = ".ai-workflow/review-standards.md"
    assert read("CLAUDE.md").strip() == "@AGENTS.md"
    contains("AGENTS.md", wf, "默认评审方", "开发方是 codex 时由 claude 评审",
             "不得以自查代替", "评审会话", "不入 `skills-lock.json`", "用户确认方案前",
             "不得汇报完成", "推送另需明确授权", "本项目的工作流约定", "只增不改")
    contains(wf, *"拿不准就走 选评审账号 请重跑评审 同一次评审合计只重跑一次 范围外的顺手项不做 用户指定的身份 原生账号 托管账号 排除名单 场景对照 __reviewer developer plan_reviewer impl_reviewer 不打印".split(),
             "以退出码 0 为通过", "评审 pass 之后", "只在这些情况找用户", "改回 draft", "65 分钟",
             "实现评审运行时不改项目内任何文件", "不覆盖已有轮次", "RAWF_PROJECT_DIR", "CLAUDE_PROJECT_DIR",
             "以 3 退出", "不得重复", "3 轮", "15 分钟", "60 分钟", "32768 字节", "不自审",
             "跨 CLI 交接", "最后一个 result", "原样转述", "先裁决", "同轮执行", "触发来源", "只读核对",
             "不耗轮次", "重新留证", "不单独开轮", "受影响用例", "沉默不算同意", "实现轮送审前")
    rows = table_rows(read(wf).split("\n场景对照", 1)[1].split("\n\n与 cordee", 1)[0])
    assert len(rows) == 9 and all(row.count('|') == 4 for row in rows)
    for row, term in zip(rows[2:], ("没装 cordee", "环境指定身份", "无托管账号", "只有一个托管账号",
                                    "原生与托管账号均有效", "原生不可用", "取不到托管登录目录")):
        assert term in row and "报用户" in row, row
    for file in (wf, std, "AGENTS.md", "README.md", "skills/README.md"):
        assert heads(old(file)) == heads(read(file)), (file, heads(old(file)), heads(read(file)))
    contains(std, *MARKS, "正常使用", "攻击者可控", "1 MiB", "不耗轮次", "禁止运行任何测试",
             "不计入 pass/fail", "只有方案评审将 plan-blocker 计入 fail", "整份视为本轮变化",
             "5 分钟", "A-NN", "T-NN", "R-NN", "rawf-evidence v1", "EXTRA-ROW", "机械性更正",
             "scope_findings", "plan_review_max_rounds", "至多 3 条", "5 条", "不得下调", "不得作为唯一证据",
             *sorted(set(re.findall(r'\b[A-Z]+(?:-[A-Z]+)+\b', old(std)))))
    for template in TEMPLATES:
        p = f".ai-workflow/templates/{template}.md"
        a, b = old(p), read(p)
        assert front(a) == front(b) and heads(a) == heads(b) and table_rows(a) == table_rows(b), p
        assert re.findall(r"^## .*$", a, re.M) == re.findall(r"^## .*$", b, re.M)
        print(p, "字段、二级标题和表头逐字一致")
    for stage, terms in zip(STAGES, (("原样转述", "approved_at", "plan-review.sh", "不改实现范围"),
                                     ("approved", "blocked", "impl_fix_max_rounds", "触发来源"),
                                     ("不得以自查代替", "原样转述", "只重跑一次", "review.sh"),
                                     ("只读", "pass.md", "默认只提交", "用户明确同意前"))):
        p = f".agents/skills/rawf-{stage}/SKILL.md"
        assert front(old(p)) == front(read(p))
        contains(p, "AGENTS.md", wf, "项目约定", *terms)
    for name in ("plan-review", "review"):
        p = f".ai-workflow/prompts/{name}.md"
        a, b = old(p), read(p)
        assert heads(a) == heads(b), p
        assert placeholders(a) == placeholders(b)
        assert placeholders(a) != placeholders(b.replace("{{ROUND_CONTEXT}}", ""))
        schema = json.loads(read(f".ai-workflow/schemas/{name}.schema.json"))
        item = schema["properties"]["issues"]["items"]
        vocab = schema["required"] + item["required"] + item["properties"]["severity"]["enum"]
        vocab += item["properties"].get("category", {}).get("enum", [])
        contains(p, *vocab, std, "项目约定", "5 分钟", "独立评审者", "不运行测试" if name == "review" else "运行测试",
                 "不要给出 pass/fail", "5 条", "上一轮 R-NN 未解决", "至多 minor", "R-01")
        print(name, "占位符顺序与数量保持", placeholders(b), "，删除反例被检出")
    contains(".ai-workflow/prompts/plan-review.md", SCOPE, "调查按需", "方案与你认为的最佳实践有出入",
             "方案存在明显的逻辑问题", "单纯的范围扩张不可阻断", "一次列全", "六个维度", "实现后果")
    contains(".ai-workflow/prompts/review.md", "3 条", "失败场景", "轮间差异", "非产品路径",
             "攻击者可控", "不逐条核验证据", "EXTRA-ROW", "不计入结论")
    contains("CHANGELOG.md", "三个模板", "plan.md、implementation-round.md、summary.md",
             *(f"rawf-{stage}" for stage in STAGES), "docs/architecture/README.md", "skills/README.md")
    contains("scripts/rawf-tests/README.md", "`/tmp`", "`/usr/bin`", "`/bin`", "--offline", "--live")


def changelog(p):
    original = old(p)
    marker = "## [2.0.0]" if p == "CHANGELOG.md" else "\n## "
    tail = original[original.index(marker):]
    assert Path(p).read_bytes().endswith(tail.encode()), p
    print(p, "既有版本记录逐字节一致")


def stacks():
    comparisons = {
        "fastapi": ("async engine", "asyncio.to_thread", "psycopg[binary]", "ruff", "importlib mode", "docker-compose"),
        "next": ('output: "export"', "radix-nova", "new-york", "Next.js", "16.x", "Playwright", "tsc --noEmit", "docker-compose"),
        "scrapy": ("schedule.json", "addversion.json", "scrapyd-deploy --build-egg", "entry_points=", "DropItem", "scrapy check", "CLOSESPIDER_ITEMCOUNT=N", "deferToThread"),
        "worker": ("WorkerEntrypoint", "nodejs_compat", "2026-08-04", "wrangler deploy", "test/fixtures/", "references/http.md", "references/rpc.md"),
    }
    for stack in STACKS:
        root = f"skills/stack-{stack}/"
        skill = root + "SKILL.md"
        prior, new = ("2.0.1", "2.0.2") if stack == "worker" else ("1.0.0", "1.0.1")
        before = yaml.safe_load(front(old(skill)))
        after = yaml.safe_load(front(read(skill)))
        assert before["name"] == "stack-" + stack and before["description"]
        assert before["metadata"]["version"] == prior
        before["metadata"]["version"] = new
        assert before == after and front(old(skill)).replace(prior, new) == front(read(skill))
        log = root + "CHANGELOG.md"
        changelog(log)
        assert re.findall(r"^## (.+?) - ", read(log), re.M)[:2] == [new, prior]
        contains(skill, *comparisons[stack])
        contains(root + "review-focus.md", "评审标准")
        print(stack, prior, "->", new)
        for p in sorted(DOCS):
            if not p.startswith(root) or p == log:
                continue
            a, b = old(p), read(p)
            # 保留旧标题（允许标点统一），表格行数、代码示例与技术标识。
            assert all(h in heads(b) for h in heads(a)), p
            assert len(table_rows(a)) == len(table_rows(b)), p
            assert code(a) == code(b)
            def tokens(s):
                return set(re.findall(r"[A-Za-z0-9][A-Za-z0-9_.-]*", body(s)))
            assert not (tokens(a) - tokens(b) - {"skill"}), (p, tokens(a) - tokens(b))
            def literals(s):
                return set(c.content for t in md.parse(body(s)) for c in (t.children or []) if c.type == "code_inline")
            assert literals(a) <= literals(b), (p, literals(a) - literals(b))
    contains("skills/stack-worker/references/http.md", "GET /health", "CONFIG_MISSING", "ctx.access.aud", "idempotency_key", "Retry-After", "32 字节")
    contains("skills/stack-worker/references/rpc.md", "IDEMPOTENCY_MISMATCH", "32 MiB", "UNKNOWN_OUTCOME", "idempotencyKey", "wrangler types", "Promise.race")
    contains("skills/README.md", "skills-lock.json", "--skill", "PATCH", "review-focus.md", "独立安装")


def scope():
    assert len(DOCS) == 33
    changed = set(git("diff", "--name-only", BASE, "--").splitlines())
    untracked = set(git("ls-files", "--others", "--exclude-standard").splitlines())
    actual = {p for p in changed | untracked if not p.startswith(TASK + "/")}
    assert actual == DOCS, sorted(actual ^ DOCS)
    git("diff", "--check", BASE)
    version = ".ai-workflow/TEMPLATE-VERSION"
    assert read(version) == old(version) and read(version).startswith("version: 2.1.0\n")
    for p in sorted(DOCS):
        if p.endswith("CHANGELOG.md"):
            changelog(p)
    for stage in STAGES:
        link = Path(f".claude/skills/rawf-{stage}")
        assert link.is_symlink() and link.resolve(strict=True) == Path(f".agents/skills/rawf-{stage}").resolve()
    print("限定的 33 份文档和本任务目录。模板版本 2.1.0、脚本、schema、编号决策、历史任务未改，四个链接正常。git diff --check 通过。")


if __name__ == "__main__":
    assert __debug__, "检查需要启用断言"
    {"01": typography, "02": workflow, "03": stacks, "05": scope}[sys.argv[1]]()
