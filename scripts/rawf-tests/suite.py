"""在隔离的临时 Git 仓库中验证受信任项目的 rawf 脚本。"""

import argparse
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

TEMPLATE = Path(__file__).resolve().parents[2]
WORKFLOW = Path(".ai-workflow")
TASK = Path(".ai/2000-01-01/example")
STAGES = ("plan-review", "review")
ENTRIES = (*STAGES, "evidence", "evidence-check")
LIBS = ("rawf-lib", "reviewer-lib")
TEMPLATES = ("plan", "implementation-round", "summary")
SKILLS = ("rawf-plan", "rawf-implement", "rawf-review", "rawf-report")

# 只读模板中的历史资产。tc12 使用 baseline.txt 固定的 20 条用例。
# tc22 的静态部分断言相同代码出现六遍，动态覆盖由 paths 接替。
LEGACY = Path(".ai/2026-12-16/cli-neutral-trim/assets")
OFFLINE = (*range(1, 12), 16, 21, 23)
BASELINE = LEGACY / "baseline.txt"
SUITES = {
    LEGACY: ("stub-common.sh", "stub-claude-bin/claude", "stub-codex-bin/codex"),
    Path(".ai/2026-12-05/review-cordee-pick/assets"): ("stub-codex-bin/codex",),
    Path(".ai/2026-11-24/review-model-override/assets"): ("stub-codex-bin/codex",),
    Path(".ai/2026-11-24/review-product-gate/assets"): ("stub-codex-bin/codex", "fake-cp-bin/cp"),
    Path(".ai/2026-11-24/snapshot-excludes-prompt-limit/assets"): (),
}


def check(ok, message):
    if not ok:
        raise ValueError(message)


def command(cwd, env, *args, codes=(0,)):
    result = subprocess.run(args, cwd=cwd, env=env, stdin=subprocess.DEVNULL,
                            capture_output=True, text=True, errors="replace")
    if result.returncode not in codes:
        raise ValueError(f"{args[0]} exited {result.returncode}\n{result.stdout}{result.stderr}")
    return result


def contents(path):
    text = path.read_text(encoding="utf-8")
    check(text.strip(), f"空文件 {path}")
    return text


def structure(project, env):
    workflow = project / WORKFLOW
    for name in (*ENTRIES, *LIBS):
        script = workflow / "scripts" / (name + ".sh")
        contents(script)
        command(project, env, "bash", "-n", script)
        if name in ENTRIES:
            check(os.access(script, os.X_OK), f"缺可执行位 {script}")
    for stage in STAGES:
        contents(workflow / "prompts" / (stage + ".md"))
        schema = workflow / "schemas" / (stage + ".schema.json")
        spec = json.loads(contents(schema))
        check(isinstance(spec, dict) and spec.get("type") == "object", f"无效 schema {schema}")
    for name in TEMPLATES:
        contents(workflow / "templates" / (name + ".md"))
    for name in SKILLS:
        path = Path(".agents/skills") / name
        skill = contents(project / path / "SKILL.md").split("---", 2)
        check(len(skill) == 3 and not skill[0].strip() and f"name: {name}" in skill[1].splitlines(),
              f"skill 名称错误 {name}")
        link = project / ".claude/skills" / name
        check(link.is_symlink() and os.readlink(link) == f"../../{path}", f"链接不匹配 {link}")
    contents(workflow / "workflow.md")
    contents(workflow / "review-standards.md")
    contents(project / ".gitignore")
    version = contents(TEMPLATE / WORKFLOW / "TEMPLATE-VERSION").splitlines()[0]
    check(contents(workflow / "TEMPLATE-VERSION").splitlines()[0] == version, f"需要 {version}")
    agents = project / "AGENTS.md"
    check(".ai-workflow/workflow.md" in contents(agents), "AGENTS.md 缺少工作流入口")
    check("@AGENTS.md" in contents(project / "CLAUDE.md").splitlines(), "CLAUDE.md 未引用 AGENTS.md")
    size = agents.stat().st_size
    if size > 32768:
        print(f"警告：AGENTS.md 为 {size} 字节，超过默认合并预算 32768", file=sys.stderr)
    print(f"[OK] structure ({version}, AGENTS.md {size} bytes)")


def copy_workflow(project, dest):
    dest.mkdir(parents=True)
    # 只带入受管文件，不能把项目放在工作流目录下的其他内容带进真实评审。
    managed = ["TEMPLATE-VERSION", "workflow.md", "review-standards.md",
               *(f"scripts/{name}.sh" for name in (*ENTRIES, *LIBS)),
               *(f"prompts/{stage}.md" for stage in STAGES),
               *(f"schemas/{stage}.schema.json" for stage in STAGES),
               *(f"templates/{name}.md" for name in TEMPLATES)]
    for path in [Path(".gitignore"), *(WORKFLOW / name for name in managed)]:
        source = project / path
        check(source.resolve(strict=True) == source and source.is_file(), f"需要常规文件 {path}")
        (dest / path).parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(source, dest / path)


def offline_path(work):
    tools = work / "tools"
    tools.mkdir()
    for folder in (Path("/usr/bin"), Path("/bin")):
        for tool in folder.iterdir():
            if tool.name in ("claude", "codex"):
                continue
            link = tools / tool.name
            if not link.is_symlink():
                link.symlink_to(tool)
    return str(tools)


def legacy(project, work, env):
    mirror = work / "legacy"
    copy_workflow(project, mirror)
    assets = [BASELINE]
    for root, files in SUITES.items():
        assets.extend(root / "tests" / name for name in ("run.sh", *files))
    for path in assets:
        (mirror / path).parent.mkdir(parents=True, exist_ok=True)
        source = TEMPLATE / path
        if path.name in ("cp", "codex", "claude"):
            check(os.access(source, os.X_OK), f"缺少可执行桩 {source}")
        shutil.copy2(source, mirror / path)
    # 旧 tc04 用 /usr/bin:/bin 表示不含真实 CLI 的路径。部分 Linux 发行版会把
    # CLI 装进这两个目录，临时副本使用和其他离线用例一样的过滤路径。
    entry = mirror / LEGACY / "tests/run.sh"
    entry.write_text(contents(entry).replace("/usr/bin:/bin", env["PATH"]))
    # 只允许固定的离线基线。历史脚本中另有使用真实 CLI 的用例。
    baseline = re.findall(r"^(\.ai/\S+) tc\d+$", contents(mirror / BASELINE), re.M)
    check(len(baseline) == 20 and all(Path(x) / "assets" in SUITES for x in baseline),
          "模板历史基线不完整")
    for number in (*OFFLINE, 12):
        case = f"tc{number:02}"
        result = command(mirror, env, "bash", LEGACY / "tests/run.sh", case)
        check(result.stdout.rstrip().endswith("PASS"), case + " 未完成")
        print(f"[OK] {case} ({result.stdout.count('[OK]')} checks)", flush=True)
    print(f"[OK] legacy {len(OFFLINE)} + {len(baseline)}")


def api(root, env, script, *args, cwd=None, codes=(0,)):
    return command(cwd or root, env, "bash", root / WORKFLOW / "scripts" / (script + ".sh"),
                   *args, codes=codes)


def plan(root, fields, status="approved"):
    text = f"""---
status: {status}
task: example
date: 2000-01-01
approved_at:
evidence_format: v1
{fields}
---

# 方案

## 需求原文
> 让 answer.txt 只含一行 42。

本任务交付该文件。

## 非目标
不修改其他文件。

## 实现方案
把 answer.txt 的一行 41 改为 42。

## 测试用例
| 编号 | 档位 | 前置条件 | 步骤 | 预期结果 | 证据形态 |
|---|---|---|---|---|---|
| TC-01 | A | 文件存在 | grep -x 42 answer.txt | 匹配 | TC-01.log |
| TC-02 | A | 文件存在 | 核对完整内容及换行 | 不含其他行 | TC-02.log |
"""
    (root / TASK / "plan.md").write_text(text)


def fixture(project, root, env):
    copy_workflow(project, root)
    (root / "answer.txt").write_text("41\n")
    command(root, env, "git", "init", "-q")
    command(root, env, "git", "add", "-f", "answer.txt", WORKFLOW, ".gitignore")
    command(root, env, "git", "-c", "user.name=fixture", "-c", "user.email=test@example.invalid",
            "commit", "-qm", "fixture")
    (root / TASK).mkdir(parents=True)
    (root / ".ai/.current-task").write_text(f"{TASK}\n")
    plan(root, "developer: codex")


def implementation(root, env):
    (root / "answer.txt").write_text("42\n")
    api(root, env, "evidence", "TC-01", "--", "grep", "-x", "42", "answer.txt")
    api(root, env, "evidence", "TC-02", "--", "bash", "-c", r"printf '42\n' | cmp - answer.txt")
    (root / TASK / "implementation-round-01.md").write_text("""# 实现记录

## 本轮改动
answer.txt 改为 42。

## 测试结果
| 编号 | 档位 | 结果 | 证据 |
|---|---|---|---|
| TC-01 | A | pass | TC-01.log |
| TC-02 | A | pass | TC-02.log |

## 与方案的偏差
无
""")


def live(project, work, env, args):
    root = work / "live"
    fixture(project, root, env)
    # 用户已选择真实 CLI。仅评审进程继承调用者身份，仍隔离项目与 Git 环境。
    live_env = {k: v for k, v in os.environ.items()
                if not k.startswith(("GIT_", "RAWF_", "STUB_"))
                and k not in ("CLAUDE_PROJECT_DIR", "CDPATH", "BASH_ENV")}
    live_env.update(RAWF_PROJECT_DIR=str(root), TMPDIR=str(work),
                    GIT_CONFIG_GLOBAL="/dev/null", GIT_CONFIG_NOSYSTEM="1")
    reviewer = args.live
    developer = "codex" if reviewer == "claude" else "claude"
    fields = [f"developer: {developer}"]
    for stage in ("plan", "impl"):
        for key, value in (("model", args.model), ("effort", args.effort)):
            if value:
                fields.append(f"{stage}_review_{key}: {value}")
    for stage in STAGES:
        is_plan = stage == "plan-review"
        plan(root, "\n".join(fields), "draft" if is_plan else "approved")
        if not is_plan:
            implementation(root, env)
        check(api(root, env, stage, "__reviewer").stdout.strip() == reviewer, "评审方不匹配")
        result = api(root, live_env, stage, codes=(0, 1))
        verdict = "pass" if result.returncode == 0 else "fail"
        name = f"{stage}-round-01-{verdict}.md"
        report = contents(root / TASK / name)
        check(f"评审方:{reviewer};" in report and report.rstrip().endswith(f"VERDICT: {verdict}"),
              f"{name} 评审方或结论不符")
        print(f"[OK] live {reviewer} {name}（仅验证评审发布）", flush=True)


def duplicate_fields(root, env):
    implementation(root, env)
    td = root / TASK
    headers = contents(td / "plan.md").split("---")[1].strip()
    optional = ("plan_reviewer", "impl_reviewer", "plan_review_model", "impl_review_model",
                "plan_review_effort", "impl_review_effort", "plan_review_max_rounds",
                "impl_fix_max_rounds")
    for key in [line.split(":")[0] for line in headers.splitlines()] + list(optional):
        value = "duplicate"
        if key == "developer":
            value = "claude"
        elif key == "status":
            value = "approved"
        elif key == "approved_at":
            value = ""
        first = f"{key}: {value}\n" if key in optional else ""
        (td / "plan.md").write_text(f"---\n{headers}\n{first}{key}: {value}\n---\n")
        for script, options in [("evidence-check", ()), ("plan-review", ("__resolve_max_rounds", td / "plan.md")),
                                *((stage, opt) for stage in STAGES for opt in ((), ("__reviewer",)))]:
            r = api(root, env, script, *options, codes=(3,))
            check(key in r.stderr and "重复" in r.stderr, f"{key} {script} {options}: {r.stderr}")
        check(not list(td.glob(".*review-raw-*")) and not list(td.glob("*review-round-*"))
              and not Path(env["CALLS"]).exists(), f"重复 {key} 却启动了评审或生成了产物")
    plan(root, "developer: codex\n# developer: claude\nextra: a\nextra: b")
    with (td / "plan.md").open("a") as f:
        f.write("\ndeveloper: claude\n")
    check(api(root, env, "review", "__reviewer").stdout.strip() == "claude", "误判正文")
    plan(root, "project: demo")
    check(api(root, env, "review", "__reviewer").stdout.strip() == "codex", "旧任务兼容")
    plan(root, "developer: ")
    api(root, env, "review", "__reviewer", codes=(3,))
    plan(root, "developer: codex")
    path = td / "plan.md"
    path.write_text(contents(path).replace("evidence_format: v1", "evidence_format: v2"))
    check("NO-FORMAT" in api(root, env, "evidence-check", codes=(1,)).stderr, "证据格式错误")


def output(stage, overall):
    obj = dict(issues=[], advisories=[], scope_findings=[], overall=overall)
    if stage == "review":
        obj["test_gaps"] = []
    return json.dumps(dict(type="result", is_error=False, structured_output=obj))


def streams(root, env):
    td = root / TASK
    implementation(root, env)
    for stage in STAGES:
        raw = td / f".{stage}-raw-01.json"
        events = td / f".{stage}-raw-01.events.jsonl"
        early = output(stage, "earlier") + "\n"
        last = output(stage, "latest")
        for suffix in ('{"type":"result"', 'bad\n' + last, '123', '"string"', 'null',
                       '{"type":"result","is_error":true}', '{"type":"result","is_error":false}'):
            r = api(root, dict(env, STREAM=early + suffix), stage, codes=(3,))
            if "is_error" not in suffix:
                check(events.name in r.stderr and r.stderr.rstrip().endswith("请重跑评审"), r.stderr)
            check(events.read_text() == early + suffix and not raw.exists()
                  and not list(td.glob(stage + "-round-*")), f"损坏事件误发布 {stage}")
        stream = early + " \n" + last + ('\n{"type":"system"}\n' if stage == "review" else "")
        api(root, dict(env, STREAM=stream), stage)
        check("latest" in contents(td / f"{stage}-round-01-pass.md"), "沿用了较早的 result")


def paths(root, env):
    other = root.parent / "other"
    shutil.copytree(root, other)
    plan(other, "developer: claude")
    (other / "answer.txt").write_text("other\n")
    # 两个项目有不同评审方、不同指纹，分别验证取根优先级与物理路径。
    target_hash = api(root, env, "review", "__workspace_hash").stdout
    active = dict(env, RAWF_PROJECT_DIR=str(other))
    other_hash = api(root, active, "review", "__workspace_hash").stdout
    check(target_hash != other_hash, "指纹应区分两个项目")
    for index, (raw, old, expected) in enumerate((
            (None, None, root), (other, None, other), (None, other, other),
            ("", other, other), (root, other, root))):
        config = dict(env)
        if raw is not None:
            config["RAWF_PROJECT_DIR"] = str(raw)
        if old is not None:
            config["CLAUDE_PROJECT_DIR"] = str(old)
        for stage in STAGES:
            check(api(root, config, stage, "__reviewer").stdout.strip() ==
                  ("claude" if expected == root else "codex"), "项目根优先级错误")
        check(api(root, config, "review", "__workspace_hash").stdout ==
              (target_hash if expected == root else other_hash), "指纹使用了错误的根")
        # 留证器在调用处执行，核验器只读选定项目。用独立副本验证正式入口，
        # 使每组仍从首轮开始，另一根保持不变。
        a, b = root.parent / f"a{index}", root.parent / f"b{index}"
        for src, dst in ((root, a), (other, b)):
            shutil.copytree(src, dst)
        dest, unused = (a, b) if expected == root else (b, a)
        options = dict(env)
        if raw is not None:
            options["RAWF_PROJECT_DIR"] = str(dest) if raw else ""
        if old is not None:
            options["CLAUDE_PROJECT_DIR"] = str(b)
        plan(dest, "developer: codex")
        if raw is None and old is None:
            for script in ("review", "evidence-check"):
                r = api(a, options, script, codes=(3,))
                check("尚无实现记录" in r.stderr and not Path(env["CALLS"]).exists(),
                      "无实现记录却启动了评审")
        implementation(dest, env)
        api(a, options, "evidence", "TC-03", "--", "pwd")
        check(f"cwd: {a}\n" in contents(dest / TASK / "evidence/TC-03.log"), "留证命令 cwd 错误")
        api(a, options, "evidence-check")
        for stage in STAGES:
            api(a, dict(options, STREAM=output(stage, "right")), stage)
            check((dest / TASK / f"{stage}-round-01-pass.md").exists(), "选错项目")
            check(contents(Path(env["CALLS"])).splitlines()[-1].endswith(f"/claude {dest}"),
                  "评审方工作目录错误")
        check([p.name for p in (unused / TASK).iterdir()] == ["plan.md"], "其他根被改动")
    cwd = root.parent / "caller"
    cwd.mkdir()
    (cwd / "via").symlink_to(root / ".ai", target_is_directory=True)
    (cwd / "wrong").mkdir()
    for name in ("-repo", "-", "with space"):
        (cwd / name).symlink_to(root, target_is_directory=True)
        (cwd / "wrong" / name).symlink_to(other, target_is_directory=True)
    implementation(root, env)
    target_hash = api(root, env, "review", "__workspace_hash").stdout
    for name in ("-repo", "-", "with space", "via/.."):
        cfg = dict(env, RAWF_PROJECT_DIR=name, CLAUDE_PROJECT_DIR=str(other),
                   OLDPWD=str(other), CDPATH=str(cwd / "wrong"))
        for stage in STAGES:
            check(api(root, cfg, stage, "__reviewer", cwd=cwd).stdout == "claude\n", name)
        check(api(root, cfg, "review", "__workspace_hash", cwd=cwd).stdout == target_hash, name)
        api(root, cfg, "evidence-check", cwd=cwd)
    api(root, cfg, "evidence", "TC-03", "--", "pwd", cwd=cwd)
    check(f"cwd: {cwd}\n" in contents(root / TASK / "evidence/TC-03.log"), "留证目录错误")
    for stage in STAGES:
        api(root, dict(cfg, STREAM=output(stage, "right")), stage, cwd=cwd)
        check((root / TASK / f"{stage}-round-01-pass.md").exists(), "错误的评审目录")
    before = contents(Path(env["CALLS"]))
    for invalid, message in ((dict(env, RAWF_PROJECT_DIR="missing"), "无法进入项目目录"),
                             (env, "无法定位项目根")):
        for stage in ENTRIES:
            args = ["TC-04", "--", "true"] if stage == "evidence" else []
            r = api(root, invalid, stage, *args, cwd=cwd, codes=(3,))
            check(message in r.stderr, r.stderr)
        api(root, invalid, "review", "__workspace_hash", cwd=cwd, codes=(3,))
        for stage in STAGES:
            api(root, invalid, stage, "__reviewer", cwd=cwd, codes=(3,))
    check(not (cwd / "missing").exists() and contents(Path(env["CALLS"])) == before,
          "在无效根创建了目录或启动了评审")
    check(other_hash == api(root, active, "review", "__workspace_hash").stdout, "另一项目发生变化")


def size_warning(root, env):
    implementation(root, env)
    for size in (0, 32768, 32769):
        if size:
            (root / "AGENTS.md").write_bytes(b"x" * size)
        for stage in STAGES:
            check(not api(root, env, stage, "__reviewer").stderr, "只读查询出现警告")
            r = api(root, dict(env, STREAM='{"type":"system"}'), stage, codes=(3,))
            check(("32769" in r.stderr) == (size > 32768) and
                  r.stderr.rstrip().endswith("请重跑评审"), r.stderr)
    for stage in STAGES:
        r = api(root, dict(env, STREAM=output(stage, "ok")), stage)
        check("32769" in r.stderr and r.stdout.strip() == f"{stage}-round-01-pass.md", r.stderr)


CASES = {"fields": duplicate_fields, "streams": streams, "paths": paths, "size": size_warning}


def boundaries(project, work, env, selected):
    fake = work / "bin"
    fake.mkdir()
    for cli in ("claude", "codex"):
        program = fake / cli
        program.write_text('#!/bin/bash\necho "$0 $PWD" >> "$CALLS"\nprintf %s "$STREAM"\n')
        program.chmod(0o755)
    for name, case in CASES.items():
        if selected and name != selected:
            continue
        folder = work / name
        root = folder / "project"
        fixture(project, root, env)
        case(root, dict(env, CALLS=str(folder / "calls"), PATH=f"{fake}:{env['PATH']}"))
        print(f"[OK] {name}", flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__, allow_abbrev=False)
    parser.add_argument("--project", type=Path, required=True)
    group = parser.add_mutually_exclusive_group()
    group.add_argument("--structure", action="store_true", help="只检查项目结构")
    group.add_argument("--offline", action="store_true", help="只运行离线回归")
    group.add_argument("--case", choices=CASES, help="单独运行一项边界检查")
    group.add_argument("--live", choices=("claude", "codex"), help="真实评审，会消耗额度")
    parser.add_argument("--model")
    parser.add_argument("--effort")
    args = parser.parse_args()
    for value, pattern in ((args.model, r"[A-Za-z0-9][A-Za-z0-9._:/-]*"), (args.effort, "[a-z]+")):
        if value is not None and (not args.live or not re.fullmatch(pattern, value)):
            parser.error("--model 和 --effort 仅接受合法的真实评审参数")
    project = args.project.resolve(strict=True)
    print(f"project: {project}", flush=True)
    check((project / WORKFLOW).is_dir(), "没有 .ai-workflow 目录")
    with tempfile.TemporaryDirectory(prefix="rawf-", dir="/tmp") as tmp:
        work = Path(tmp)
        home = work / "home"
        home.mkdir()
        env = dict(PATH=offline_path(work), HOME=str(home), TMPDIR=tmp, LC_ALL="C.UTF-8",
                   GIT_CONFIG_NOSYSTEM="1", GIT_CONFIG_GLOBAL="/dev/null",
                   GIT_CEILING_DIRECTORIES=tmp, RAWF_REVIEW_POLL_SECONDS="1")
        if args.live:
            live(project, work, env, args)
        elif args.case:
            boundaries(project, work, env, args.case)
        else:
            if not args.offline:
                structure(project, env)
            if not args.structure:
                boundaries(project, work, env, None)
                legacy(project, work, env)


if __name__ == "__main__":
    try:
        main()
    except (ValueError, OSError) as error:
        sys.exit(f"[FAIL] {error}")
