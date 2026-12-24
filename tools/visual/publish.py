"""Build from runtime files only, test before replacement. Saves live in user://visual."""
import sys, re, hashlib, os, shutil, tempfile, uuid, subprocess
from pathlib import Path
from capture import isolated, root, engine, out

target = Path(os.getenv("CROUGE_PLAY_DIR",root.parents[2]/"play")).resolve()/"CRouge-visual"
target.parent.mkdir(exist_ok=True, parents=True)
stage = Path(tempfile.mkdtemp(prefix="CRouge-stage-",dir=target.parent))
backup = target.with_name("CRouge-backup-"+uuid.uuid4().hex)
out.mkdir(exist_ok=True)
for folder in ['scripts/tp','data/tp','data/visual','visual']:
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
project.write_text(project.read_text(encoding="utf8").replace('scenes/campfire_main.tscn','visual/main.tscn')+'\n[visual]\nrelease_copy=true\n',encoding="utf8")
subprocess.run(["py","-3",str(root/'tools/visual/capture.py')],check=True)
def check(path, first=False):
    # Launch from another working directory, including when the path contains &.
    launcher = path/'Play.cmd'
    if first:
        assert not any((Path(os.environ["APPDATA"])/"Godot/app_userdata/CRouge/visual").glob("*"))
    log = out/'cmd.log'
    log.unlink(missing_ok=True)
    isolated(out,[os.environ['COMSPEC'],'/d','/c','call',launcher,'--audio-driver','Dummy',
                   '--log-file',log,'--quit-after','4000','--','--verify-first' if first else '--tour'],real_data=first)
    trace = log.read_text(encoding='utf8')
    print(trace)
    expected = ['FIRST_PASS title fresh'] if first else ['TOUR_DONE 8','MEMORY_PASS 3','STORAGE_PASS']
    if any(marker not in trace for marker in expected) or 'ERROR' in trace:
        raise RuntimeError('launcher verification failed')
def in_use(folder):
    # Get the executable paths without matching process titles or exposing save data.
    result = subprocess.run(["powershell.exe","-NoProfile","-NonInteractive","-Command",
        "[Console]::OutputEncoding=[Text.Encoding]::UTF8; Get-Process -Name Game -ErrorAction SilentlyContinue | ForEach-Object { if ($_.Path) { $_.Path } else { 'unknown' } }; exit 0"],
        encoding="utf8",capture_output=True,creationflags=subprocess.CREATE_NO_WINDOW,check=True)
    return any(line=="unknown" or Path(line).resolve().is_relative_to(folder)
               for line in result.stdout.splitlines())

check(stage)
side_by_side = "--side-by-side" in sys.argv or in_use(target)
if side_by_side:
    target = target.with_name("CRouge-visual-flow")
    print("Original copy kept, publishing to",target)
    if in_use(target):
        raise RuntimeError("Side copy is running")
if target.exists():
    target.rename(backup)
try:
    stage.rename(target)
    check(target)
    if "--verify-first" in sys.argv:
        check(target,first=True)
    with tempfile.TemporaryDirectory(prefix="CRouge-portable-", dir=target.parent) as tmp:
        portable = Path(tmp)/"中文 & 独立 副本"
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

def prune_backups():
    # Accept older unmarked releases only with the original launcher fingerprint.
    legacy = "f538c182135003b25ad4c37a57240732eb283d4ccfcfb4249baa3da906320b99"
    launchers = {legacy, hashlib.sha256(cmd).hexdigest()}
    pattern = r"CRouge-backup-[0-9a-f]{12}4[0-9a-f]{3}[89ab][0-9a-f]{15}"
    valid = []
    for path in target.parent.glob("CRouge-backup-*"):
        if (not re.fullmatch(pattern,path.name) or not path.is_dir() or
                path.is_symlink() or os.path.isjunction(path) or path.resolve()!=path):
            print("KEEP unknown path",path)
            continue
        entries = list(path.rglob("*"))
        if any(f.is_symlink() or os.path.isjunction(f) for f in entries):
            print("KEEP linked content",path)
            continue
        if any(f.name.lower().startswith(("memory.","run.","settings.","save","user_data")) for f in entries):
            print("KEEP possible save",path)
            continue
        if (any(not (target/f.relative_to(path)).exists() for f in entries) or
                not all((path/name).is_file() for name in ["Game.exe","Play.cmd","project.godot","visual/main.tscn"]) or
                hashlib.sha256((path/"Play.cmd").read_bytes()).hexdigest() not in launchers):
            print("KEEP unrecognized content",path)
            continue
        valid.append(path)
    for path in sorted(valid,key=lambda p:p.stat().st_mtime_ns,reverse=True)[2:]:
        if path.resolve()!=path or path.parent!=target.parent or path==target:
            raise RuntimeError(path)
        print("Removing verified release backup",path)
        shutil.rmtree(path)

if not side_by_side:
    prune_backups()
