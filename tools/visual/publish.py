"""Build from runtime files only, test before replacement. Saves live in user://visual."""
import os, shutil, tempfile, uuid, subprocess
from pathlib import Path
from capture import isolated, root, engine, out

target = Path("F:/Git/LiWork/play/CRouge-visual")
target.parent.mkdir(exist_ok=True, parents=True)
stage = Path(tempfile.mkdtemp(prefix="CRouge-stage-",dir=target.parent))
backup = target.with_name("CRouge-backup-"+uuid.uuid4().hex)
out.mkdir(exist_ok=True)
for folder in ['scripts/tp','data/tp','visual']:
    shutil.copytree(root/folder,stage/folder,ignore=shutil.ignore_patterns("*.import","*.uid","*.psd","*.py","*.gdignore"))
for name in ['Play.cmd','project.godot','tools/visual/tour.gd','tools/tp_strat.gd']:
    (stage/name).parent.mkdir(exist_ok=True,parents=True)
    shutil.copy2(root/name,stage/name)
report = out/'publish-fallbacks.json'
subprocess.run(["py","-3","-X","utf8",str(root/'tools/visual/check_assets.py'),str(stage),str(report)],check=True)
shutil.copy2(engine,stage/'Game.exe')
cmd = (stage/'Play.cmd').read_bytes()
assert cmd.isascii() and b'\n' not in cmd.replace(b'\r\n',b'')
project = stage/'project.godot'
project.write_text(project.read_text(encoding="utf8").replace('scenes/campfire_main.tscn','visual/main.tscn'),encoding="utf8")
subprocess.run(["py","-3",str(root/'tools/visual/capture.py')],check=True)
def check(path):
    log = out/'cmd.log'
    log.unlink(missing_ok=True)
    isolated(path,[os.environ['COMSPEC'],'/d','/c','Play.cmd','--audio-driver','Dummy',
                   '--log-file',log,'--quit-after','2000','--','--tour'])
    trace = log.read_text(encoding='utf8')
    print(trace)
    if 'TOUR_DONE 8' not in trace or 'MEMORY_PASS 3' not in trace or 'ERROR' in trace:
        raise RuntimeError('launcher verification failed')
check(stage)
if target.exists():
    target.rename(backup)
try:
    stage.rename(target)
    check(target)
    with tempfile.TemporaryDirectory(prefix="CRouge-portable-", dir=target.parent) as tmp:
        portable = Path(tmp)/"独立副本"
        shutil.copytree(target,portable)
        check(portable)
    print("PORTABLE_PASS", tmp, "removed", not Path(tmp).exists())
except BaseException:
    if target.exists():
        target.rename(stage)
    if backup.exists():
        backup.rename(target)
    raise
print(target, 'previous:',backup if backup.exists() else 'none')
