#!/usr/bin/env python3
"""TC-01:迁移无丢失。

把 v1.6.0 基线里的栈内容拆成单元(表格行按单元格拆,其余按行),逐个到它**该去的
文件**里找(删去全部空白后做子串包含判断)。被改写或删除的原文单元登记在
migration-allowlist.txt(每行:原文单元<TAB>理由)。

用法:python3 tc01_migration.py <项目根>      退出码 0 = 全部断言成立
"""
import re
import subprocess
import sys
from pathlib import Path

PROJ = Path(sys.argv[1])
BASE = "v1.6.0"
ALLOW = Path(__file__).with_name("migration-allowlist.txt")

NEXT = "skills/stack-next/SKILL.md"
FAST = "skills/stack-fastapi/SKILL.md"
SCR = "skills/stack-scrapy/SKILL.md"
WRK = "skills/stack-worker/SKILL.md"
AG = "AGENTS.md"
F_NEXT = "skills/stack-next/review-focus.md"
F_FAST = "skills/stack-fastapi/review-focus.md"
F_SCR = "skills/stack-scrapy/review-focus.md"
F_WRK = "skills/stack-worker/review-focus.md"


def base(path):
    out = subprocess.run(
        ["git", "-C", str(PROJ), "show", f"{BASE}:{path}"],
        check=True, capture_output=True, text=True,
    ).stdout
    return out.split("\n")


def norm(s):
    return re.sub(r"\s+", "", s)


def strip_marker(line):
    s = line.strip()
    s = re.sub(r"^(?:[-*]\s+|\d+\.\s+|>\s*)", "", s)
    return s.strip()


SEP = re.compile(r"^\|[\s:|-]+\|$")


def units(lines, first, last):
    """产出 (行号, 列号或 None, 单元原文)。行号 1 起;跳过标题、HTML 注释块、分隔行、空行。"""
    in_comment = False
    for no in range(first, last + 1):
        raw = lines[no - 1]
        s = raw.strip()
        if in_comment:
            if "-->" in s:
                in_comment = False
            continue
        if s.startswith("<!--"):
            if "-->" not in s:
                in_comment = True
            continue
        if not s or s.startswith("#") or SEP.match(s):
            continue
        if s.startswith("|"):
            cells = [c.strip() for c in s.strip("|").split("|")]
            for i, c in enumerate(cells, 1):
                if c:
                    yield no, i, c
        else:
            u = strip_marker(raw)
            if u:
                yield no, None, u


# --- 来源 → 去向(与 plan 实现方案第 2 节的表一致)-------------------------------
agents = base("AGENTS.md")
old_skill = base(".claude/skills/rawf-stack-scrapy/SKILL.md")
standards = base(".ai-workflow/review-standards.md")

# (来源名, 行列表, 起, 止, 去向):去向是文件列表(单元须在**每一个**里都能找到),
# 或 {列号: 文件列表}(表格按列对应)。
PLAN = [
    ("AGENTS 导语", agents, 12, 12, [NEXT]),
    ("AGENTS 导语", agents, 13, 13, [FAST]),
    ("AGENTS 导语", agents, 14, 14, [NEXT, FAST]),
    ("AGENTS 前端", agents, 16, 80, [NEXT]),
    ("AGENTS 后端", agents, 82, 109, [FAST]),
    ("AGENTS 爬虫", agents, 111, 171, [SCR]),
    ("AGENTS Worker", agents, 173, 224, [WRK]),
    ("AGENTS 部署", agents, 226, 229, [NEXT, FAST]),
    ("AGENTS 目录约定(留在模板)", agents, 231, 253, [AG]),
    ("AGENTS 应用内表导语", agents, 254, 254, [NEXT, FAST, WRK]),
    ("AGENTS 应用内表", agents, 256, 263,
     {1: [NEXT, FAST, WRK], 2: [NEXT], 3: [FAST], 4: [WRK]}),
    ("AGENTS 原则(留在模板)", agents, 265, 268, [AG]),
    ("AGENTS 原则 app 命名", agents, 269, 270, [NEXT, FAST]),
    ("AGENTS 原则 根 pyproject", agents, 271, 272, [FAST, SCR]),
    ("AGENTS 原则(留在模板)", agents, 273, 273, [AG]),
    ("rawf-stack-scrapy 正文", old_skill, 5, len(old_skill), [SCR]),
    ("关注点 TypeScript", standards, 296, 296, [F_NEXT, F_WRK]),
    ("关注点 Python/FastAPI", standards, 297, 297, [F_FAST]),
    ("关注点 Scrapy", standards, 298, 300, [F_SCR]),
    ("关注点 Cloudflare Workers", standards, 301, 305, [F_WRK]),
]
# 自含检查:后端表 pytest、ruff 两行的各单元格须在 stack-scrapy 里
SELF_CONTAINED = [("后端表 pytest / ruff 行(自含)", agents, 107, 108, [SCR])]

# 基线锚点自检:行号若与基线对不上,整个映射就没有意义
ANCHORS = [
    (agents, 8, "## 技术栈"), (agents, 16, "### 前端"), (agents, 82, "### 后端"),
    (agents, 111, "### 爬虫"), (agents, 173, "### Cloudflare Worker"),
    (agents, 226, "### 部署"), (agents, 231, "## 目录约定"),
    (agents, 254, "应用内(扁平态与 apps/ 态规则一致,按应用类型取列):"),
    (agents, 265, "原则:"), (agents, 275, "## 通用硬规则(对任何 AI 工具生效)"),
    (old_skill, 6, "# rawf-stack-scrapy:Scrapy 栈约定"),
    (standards, 293, "## 技术栈评审关注点"),
]

fails = 0


def ok(msg):
    print(f"[OK] {msg}")


def ng(msg):
    global fails
    fails += 1
    print(f"[FAIL] {msg}")


for lines, no, text in ANCHORS:
    if lines[no - 1].strip() != text:
        ng(f"基线锚点不符:第 {no} 行应为「{text}」,实际「{lines[no - 1].strip()}」")
if fails == 0:
    ok(f"基线锚点 {len(ANCHORS)} 处全部对上({BASE})")

dest_cache = {}


def dest(path):
    if path not in dest_cache:
        p = PROJ / path
        dest_cache[path] = norm(p.read_text(encoding="utf-8")) if p.is_file() else None
    return dest_cache[path]


# 白名单:原文单元 -> 理由
allow = {}
for ln, raw in enumerate(ALLOW.read_text(encoding="utf-8").split("\n"), 1):
    if not raw.strip() or raw.startswith("#"):
        continue
    if "\t" not in raw:
        ng(f"白名单第 {ln} 行缺少 <TAB>理由")
        continue
    unit, reason = raw.split("\t", 1)
    if not reason.strip():
        ng(f"白名单第 {ln} 行理由为空")
    allow[norm(unit)] = [unit, reason.strip(), 0, False]   # 原文、理由、命中次数、是否对应基线单元

checked = found = allowed = 0
missing = []


def run(plan):
    global checked, found, allowed
    for name, lines, first, last, target in plan:
        for no, col, unit in units(lines, first, last):
            files = target.get(col, []) if isinstance(target, dict) else target
            if not files:
                continue
            checked += 1
            key = norm(unit)
            if key in allow:
                allow[key][3] = True
            lacking = [f for f in files if dest(f) is None or key not in dest(f)]
            if not lacking:
                found += 1
            elif key in allow:
                allowed += 1
                allow[key][2] += 1
            else:
                missing.append((name, no, col, unit, lacking))


run(PLAN)
for name, no, col, unit, lacking in missing:
    where = f"第 {no} 行" + (f"第 {col} 列" if col else "")
    ng(f"缺失:{name} {where}「{unit}」不在 {', '.join(lacking)}")
if not missing:
    ok("不在白名单里的单元全部能在各自的去向文件中找到(缺失数 0)")

stale = [v[0] for v in allow.values() if not v[3]]
unused = [v[0] for v in allow.values() if v[3] and v[2] == 0]
for u in stale:
    ng(f"白名单失效条目(对不上任何基线单元):「{u}」")
for u in unused:
    ng(f"白名单多余条目(原文其实原样保留了):「{u}」")
if not stale and not unused:
    ok(f"白名单 {len(allow)} 条全部对应基线单元且确有改写(无失效、无多余)")

before = len(missing)
missing.clear()
c0, f0 = checked, found
run(SELF_CONTAINED)
for name, no, col, unit, lacking in missing:
    ng(f"自含检查:{name} 第 {no} 行第 {col} 列「{unit}」不在 {', '.join(lacking)}")
if not missing:
    ok(f"自含检查成立:后端表 pytest、ruff 两行的 {checked - c0} 个单元格都在 stack-scrapy 里")

print(f"计数:检查单元 {c0},原样找到 {f0},白名单放行 {allowed},缺失 {before},"
      f"白名单条目 {len(allow)}(失效 {len(stale)},多余 {len(unused)})")
print("白名单明细:")
for unit, reason, hits, _ in allow.values():
    print(f"  - 「{unit}」→ {reason}")
print(f"失败断言数:{fails}")
sys.exit(1 if fails else 0)
