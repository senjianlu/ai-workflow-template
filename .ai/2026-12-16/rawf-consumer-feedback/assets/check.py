"""Task-specific rule, upgrade and scope checks. Run at the template root."""
from collections import Counter
import os
from pathlib import Path
import re
import subprocess
import sys
from tempfile import TemporaryDirectory

workflow = Path('.ai-workflow')
rules = (workflow/'workflow.md').read_text()
readme = Path('README.md').read_text()
scripts = workflow/'scripts'
skills = {name: Path(f'.agents/skills/rawf-{name}/SKILL.md').read_text()
          for name in ('plan', 'implement', 'review', 'report')}


def has(text, *parts):
    for part in parts:
        assert part in text, part


def git(*args):
    return subprocess.check_output(['git', *args], text=True).splitlines()


def process():
    agents = Path('AGENTS.md').read_text()
    assert agents.index('## rawf 工作流') < agents.index('## 本项目的工作流约定') < agents.index('## 技术栈')
    has(agents, '实现轮送审前回写', '模板默认推送另需明确授权')
    has(rules, '用户当次明确指令优先', '其次是项目明文约定', '不能从沉默推断授权',
        '不能豁免方案确认、独立只读评审、如实留证和末轮通过要求，不能改变脚本判定',
        '实现评审先裁决，再分流', '可与修复同轮执行', '只回退点名项', '所有新轮注明触发来源',
        '受影响用例重新留证', '照常计入上限', '对 docs 只读核对', '与代码同轮送审')
    for text in skills.values():
        has(text, '先读 AGENTS.md 的项目约定')
    for name in ('prompts/review.md', 'prompts/plan-review.md', 'review-standards.md'):
        has((workflow/name).read_text(), '读取根 AGENTS.md 的项目约定', '不改变评审权限和判定标准')
    review = skills['review']
    assert review.index('先处理 plan-blocker、范围核对与阻断误报') < review.index('fail 回 rawf-implement')
    has(review, '等用户决定', '可同轮执行', 'pass 且用户裁决要求改动则开新轮', '已达上限')
    has(skills['implement'], 'impl_fix_max_rounds', '没有该字段按 3', '触发来源', '只补该缺口')
    has(skills['report'], '只读检查 docs 回写', '开新轮补齐并重新评审')
    has((scripts/'review.sh').read_text(), "\nproduct_globs=()\nnonproduct_globs=(\n  '/.ai/' '/docs/'")
    record = (workflow/'templates/implementation-round.md').read_text()
    has(record, '触发来源', '## 修复对照', '| 编号 | 档位 | 结果 | 证据 |')
    with TemporaryDirectory() as tmp:
        root = Path(tmp)
        task = root/'.ai/example'
        task.mkdir(parents=True)
        (root/'.ai/.current-task').write_text('.ai/example\n')
        (task/'plan.md').write_text('---\nstatus: approved\nevidence_format: v1\ndeveloper: codex\n---\n'
                                   '## 测试用例\n| 编号 | 档位 | 步骤 |\n|---|---|---|\n| TC-01 | B | 核对入口 |\n')
        (root/'docs').mkdir()
        (root/'docs/README.md').write_text('# 入口\n')
        record = record.replace('<NN>', '02').replace('<task-slug>', 'example').replace('<yyyy-mm-dd>', '2026-12-16')
        record = record.replace('## 本轮改动', '## 本轮改动\n收尾发现入口缺失，仅补写 docs/README.md。')
        header = '| 编号 | 档位 | 结果 | 证据 |\n|---|---|---|---|'
        has(record, header)
        (task/'implementation-round-02.md').write_text(record.replace(header, header + '\n| TC-01 | B | pass | docs/README.md:1 |'))
        subprocess.run(['bash', scripts/'evidence-check.sh', '02'], check=True,
                       env=dict(os.environ, RAWF_PROJECT_DIR=tmp))
    print('PASS project rules, review order, docs-only record and classification')


def preferences():
    has(rules, 'cordee 只用于查询与刷新', '环境里有用户指定的身份 → 不选号', '只用', '身份不可用',
        '不能换用其他身份', '有效候选须已登录', '不在本轮排除名单中', '窗口匹配指账号有该时长',
        '匹配组为空或无偏好就用全部有效候选', '最小值最大的账号', '并列优先原生账号',
        '任务偏好记在「需求原文」', '登录目录不打印、不写进任何文件', '首次启动时直接运行脚本',
        '同一次评审合计只重跑一次', '不凭缺少 summary 判定', '归档和已中止的历史不回改',
        '在途任务续做时先补齐或更新 `developer`')
    for text in skills.values():
        has(text, '.ai-workflow/workflow.md')
    for script in scripts.glob('*.sh'):
        assert not re.search(r'cordee|RAWF_.*(?:ACCOUNT|ALIAS|WINDOW|PREFERENCE)', script.read_text(), re.I), script
    assert not git('diff', 'HEAD', '--', '.ai-workflow/templates/plan.md')
    print('PASS preference fallback, exclusion, explicit identity, resume rules and script boundary')


def upgrade():
    section = readme.split('### 升级流程')[1].split('### 跨项目回归')[0]
    has(section, '整体替换', '人工合并', '项目自有', '模板专用', '已分叉', 'adopted', 'review.sh')
    example = section.split('```bash')[1].split('```')[0].replace('\\\n', ' ')
    lines = [s for s in example.splitlines() if s.startswith(('git diff ', 'git ls-tree '))]
    assert len(lines) == 4
    # Use the tags in the current template clone, never switch the working tree.
    assignment = 'OLD=v1.8.1 NEW=v2.0.0'
    has(example, assignment)
    all_diff, focus, tree, decisions = [subprocess.check_output(
        ['bash', '-eo', 'pipefail', '-c', assignment + '\n' + line], text=True).splitlines() for line in lines]
    assert len(focus) == 51 and set(focus) <= set(all_diff)
    assert {'D\t.codex/agents/.gitkeep', 'M\tdocs/README.md'} <= set(focus)
    assert len(decisions) == 21 and set(decisions) == {p for p in tree if p.startswith('docs/decisions/t')}
    def owner(path):
        if path in decisions or path == '.gitmessage' or path.startswith((
                '.ai-workflow/', '.agents/skills/rawf-', '.claude/skills/rawf-', '.githooks/')):
            return 'replace'
        if path in ('AGENTS.md','CLAUDE.md','README.md','docs/README.md','docs/decisions/README.md','.gitignore'):
            return 'merge'
        if path.startswith(('.ai/', '.github/','docs/architecture/')) or path in ('CHANGELOG.md','logo.svg'):
            return 'project'
        if path.startswith(('skills/', 'scripts/rawf-tests/')):
            return 'template'
        raise AssertionError(path)
    assert len(tree) == 860
    print('PASS v1.8.1 -> v2.0.0', len(all_diff), 'total changes,', len(focus), 'focused changes,',
          len(decisions), 'decisions,', len(tree), 'paths', dict(Counter(map(owner, tree))))


def scope():
    for file in [*scripts.glob('*.sh'), Path('scripts/rawf-tests/run.sh')]:
        subprocess.run(['bash', '-n', file], check=True)
    assert (workflow/'TEMPLATE-VERSION').read_text().splitlines()[0] == 'version: 2.1.0'
    changes = Path('CHANGELOG.md').read_text().split('## [2.0.0]')[0]
    has(changes, '## [2.1.0]', '不兼容提示', '### 升级指引', '实现轮送审前', '受管字段重复')
    has(changes.split('## [2.1.0]')[0], 'docs/README.md', '模板专用：scripts/rawf-tests/')
    has(readme.split('## 开新项目')[1].split('## 存量项目迁移')[0], '删除模板专用的 `scripts/rawf-tests/`')
    decisions = Path('docs/decisions')
    index = (decisions/'README.md').read_text()
    links = set(re.findall(r'\]\((t[0-9]{4}-[^)]+\.md)\)', index))
    assert {'t0022-project-workflow.md', 't0023-portable-regression.md'} <= links
    for file in links:
        assert (decisions/file).is_file(), file
    has((decisions/'t0023-portable-regression.md').read_text(), '顶级 `scripts/`', '`rawf-tests/`')
    for name in skills:
        link = Path(f'.claude/skills/rawf-{name}')
        assert os.readlink(link) == f'../../.agents/skills/rawf-{name}' and link.is_dir()
    task = Path('.ai/.current-task').read_text().strip()
    modified = git('diff', '--name-only', 'HEAD') + git('ls-files', '--others', '--exclude-standard')
    for file in modified:
        if file.startswith(task + '/') or file in ('README.md','AGENTS.md','CHANGELOG.md','docs/README.md',
                'docs/decisions/README.md', '.ai-workflow/workflow.md', '.ai-workflow/review-standards.md',
                '.ai-workflow/TEMPLATE-VERSION', '.ai-workflow/templates/implementation-round.md'):
            continue
        assert re.fullmatch(r'(\.agents/skills/rawf-(plan|review|report|implement)/SKILL\.md|'
                            r'\.ai-workflow/(scripts/((plan-)?review|evidence(-check)?|(reviewer|rawf)-lib)\.sh|prompts/(plan-)?review\.md)|'
                            r'docs/decisions/t00(16|19|20|21|22|23)-.*\.md|scripts/rawf-tests/(README\.md|run\.sh|suite\.py))', file), file
    git('diff', '--check', 'HEAD')
    print('PASS Bash syntax, version, upgrade instructions, decision links, skills, unchanged historical tasks, diff scope')


if __name__ == '__main__':
    if not __debug__:
        raise SystemExit('Assertions are required')
    {'05': process, '06': preferences, '10': upgrade, '11': scope}[sys.argv[1]]()
