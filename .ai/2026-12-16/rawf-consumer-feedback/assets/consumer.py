"""Run the template entry point externally and check project boundaries."""
import hashlib
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

base = Path.cwd()
runner = base / 'scripts/rawf-tests/run.sh'
with tempfile.TemporaryDirectory(prefix='rawf-check-', dir='/tmp') as d:
    work = Path(d)
    project = work / 'other project'
    project.mkdir()
    for f in ('.ai-workflow', '.agents', '.claude/skills'):
        shutil.copytree(base/f, project/f, symlinks=True)
    for f in ('AGENTS.md', 'CLAUDE.md', '.gitignore'):
        shutil.copy2(base/f, project/f)
    extra = project/'.claude/skills/rawf-stack-local'
    extra.mkdir()
    (extra/'SKILL.md').write_text("local skill")
    (project/'.claude/settings.json').write_text("{}")
    (project/'.ai-workflow/local-notes.txt').write_text('must not be copied')
    marker = work/'called'
    for cli in ('claude','codex'):
        stub = work/cli
        stub.write_text("""#!/bin/bash
set -eu
echo "$0 $*" | head -c 160 >> "$MARKER"
echo >> "$MARKER"
test "$PWD" != "$ORIGINAL"
test "$TMPDIR" != "$ORIGINAL"
test ! -e .ai/active
test ! -e .ai-workflow/local-notes.txt
test ! -e .claude/settings.json
test -z "${GIT_DIR:-}"
case "$MODE" in
  error) exit 2 ;;
  empty) exit 0 ;;
esac
if [[ "$0" == */claude ]]; then
  [[ " $* " == *' --model model1 --effort medium '* ]]
else
  [[ " $* " == *' -m model1 -c model_reasoning_effort="medium" '* ]]
fi
p=.ai/2000-01-01/example
if [[ -f "$p/implementation-round-01.md" ]]; then
 output='{"issues":[],"test_gaps":[],"advisories":[],"scope_findings":[],"overall":"ok"}'
else
 output='{"issues":[{"id":"R-01","severity":"major","category":"requirement","summary":"x","consequence":"y","detail":"z"}],"advisories":[],"scope_findings":[],"overall":"x"}'
fi
if [[ "$0" == */claude ]]; then
  printf '{"type":"result","is_error":false,"structured_output":%s}\\n' "$output"
else
  while [ "$1" != --output-last-message ]; do shift; done
  echo "$output" > "$2"
fi
""")
        stub.chmod(0o755)
    def snapshot():
        return {str(p.relative_to(project)): (p.lstat().st_mode, os.readlink(p) if p.is_symlink()
                else hashlib.sha256(p.read_bytes()).hexdigest() if p.is_file() else None)
                for p in project.rglob('*')}
    def run(*args, good=True, mode="ok"):
        before = snapshot()
        r = subprocess.run(['bash',runner,*args], env=dict(os.environ, MARKER=str(marker),
                MODE=mode, ORIGINAL=str(project), RAWF_PROJECT_DIR=str(project),
                CLAUDE_PROJECT_DIR=str(project), GIT_DIR=str(work/'invalid'),
                TMPDIR=str(project), PATH=f'{work}:/usr/bin:/bin'), cwd=work,
                stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        print(args, r.returncode, r.stdout[:2500], flush=True)
        assert (r.returncode == 0) == good, args
        assert snapshot() == before
        return r.stdout
    target = ['--project', project.name]
    if sys.argv[1]=='default':
        output = run(*target)
        for msg in ('structure','legacy 14 + 20','fields','streams','paths','size'):
            assert '[OK] '+msg in output
        assert not marker.exists()
    else:
        (project/'.ai/active').mkdir(parents=True)
        (project/'.ai/.current-task').write_text('.ai/active')
        (project/'.ai/active/plan.md').write_text('must not be sent')
    if sys.argv[1]=='structure':
        run(*target,'--structure')
        run(good=False)
        run('--project','missing',good=False)
        run(*target,'--bogus',good=False)
        run(*target,'--live','abc',good=False)
        run(*target,'--effort','medium',good=False)
        run(*target,'--live','codex','--model','oops\nextra: no',good=False)
        link=project/'.claude/skills/rawf-plan'
        where=os.readlink(link)
        link.unlink()
        link.symlink_to('../../.agents/skills/rawf-review')
        run(*target,'--structure',good=False)
        link.unlink()
        link.symlink_to(where)
        script=project/'.ai-workflow/scripts/review.sh'
        script.write_text("if; then")
        run(*target,'--structure',good=False)
        script.write_text("#!/bin/bash\nexit 0\n")
        run(*target,'--offline',good=False)
        assert not marker.exists()
    if sys.argv[1]=='live':
        for cli in ('codex','claude'):
            marker.write_text('')
            flags=[*target,'--live',cli,'--model','model1','--effort','medium']
            output=run(*flags)
            assert 'plan-review-round-01-fail.md' in output and 'review-round-01-pass.md' in output
            assert marker.read_text().count(str(work/cli))==2
            run(*flags,mode='error',good=False)
            run(*flags,mode='empty',good=False)
            assert marker.read_text().count(str(work/cli))==4
    print('PASS', sys.argv[1])
