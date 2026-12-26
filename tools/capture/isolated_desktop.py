"""Windows only. Requires pywin32. Never switch to the capture desktop."""
import ctypes, os, shutil, tempfile, sys, time, uuid, subprocess
from pathlib import Path
import win32gui, win32process, win32service, win32event

root = Path(__file__).resolve().parents[2]
engine = Path(os.getenv("CROUGE_GODOT") or shutil.which("godot") or
              Path(root.anchor)/"Tools/Godot/Godot_v4.8-stable_win64/Godot_v4.8-stable_win64.exe")
out = root / '.visual-check'

def isolated(cwd, args, real_data=False):
    env = dict(os.environ, NoDefaultCurrentDirectoryInExePath="1")
    with tempfile.TemporaryDirectory(dir=out) as sandbox:
        if not real_data:
            env["APPDATA"] = sandbox
        run_desktop(cwd, args, env)

def run_desktop(cwd, args, env):
    before = win32gui.GetForegroundWindow()
    name = 'CR' + uuid.uuid4().hex
    desktop = win32service.CreateDesktop(name, 0, 0x1ff, None)
    startup = win32process.STARTUPINFO()
    startup.lpDesktop = name
    proc, thread, pid, _ = win32process.CreateProcess(None, subprocess.list2cmdline(args), None, None,
        False, 0x08000000, env, str(cwd), startup)
    # A user can change apps during a long run. Audit ownership of each change,
    # including child windows launched by cmd on this private desktop.
    observed = {before}
    stolen = set()
    user = ctypes.WinDLL("user32", use_last_error=True)
    user.GetThreadDesktop.restype = ctypes.c_void_p
    def observe():
        hwnd = win32gui.GetForegroundWindow()
        if hwnd and hwnd not in observed:
            tid, owner = win32process.GetWindowThreadProcessId(hwnd)
            desk = ctypes.c_void_p(user.GetThreadDesktop(tid))
            label = ctypes.create_unicode_buffer(256)
            needed = ctypes.c_uint()
            user.GetUserObjectInformationW(desk, 2, label, ctypes.sizeof(label), ctypes.byref(needed))
            if owner == pid or label.value == name:
                stolen.add(hwnd)
        observed.add(hwnd)
        return hwnd
    deadline = time.monotonic() + 180
    count = peak = 0
    while True:
        observe()
        count += 1
        if count % 8 == 0:
            peak = max(peak,win32process.GetProcessMemoryInfo(proc)['PeakWorkingSetSize'])
        if win32event.WaitForSingleObject(proc, 2) == 0:
            break
        if time.monotonic() > deadline:
            win32process.TerminateProcess(proc, 1)
            raise TimeoutError()
    time.sleep(.15)
    after = observe()
    desktop.CloseDesktop()
    print('peak working set MiB', round(peak/1048576,1))
    print('focus', before, len(observed), after, 'test_foreground', stolen, 'samples', count, 'exit', win32process.GetExitCodeProcess(proc))
    if not before or stolen or win32process.GetExitCodeProcess(proc):
        raise RuntimeError('foreground changed or process failed')

def overview(folder):
    from PIL import Image, ImageDraw
    files = sorted(folder.glob('*.png'))
    for start in range(0,len(files),12):
        sheet = Image.new("RGB",(1440,1200),"#191717")
        draw = ImageDraw.Draw(sheet)
        for i,path in enumerate(files[start:start+12]):
            x,y = i%3*480,i//3*300
            with Image.open(path) as im:
                sheet.paste(im.resize((480,270),Image.Resampling.LANCZOS),(x,y))
            draw.text((x+8,y+276),path.stem,fill="#f1d59a")
        sheet.save(folder/f"overview_{start//12+1:02}.jpg", quality=92)

if __name__ == '__main__':
    out.mkdir(exist_ok=True)
    isolated(root, [engine, '--audio-driver', 'Dummy', '--resolution', '320x180', '--quit-after', '12',
                    '--log-file', out/'probe.log', '-s', 'tools/visual/probe.gd'])

    if '--portraits' in sys.argv:
        folder = out/'portraits'
        folder.mkdir(exist_ok=True)
        for width in (1280,1920):
            log = folder/f'faces_{width}.log'
            isolated(root,[engine,'--audio-driver','Dummy','--borderless','--resolution',f'{width}x{width*9//16}',
                           '--quit-after','60','--log-file',log,'-s','tools/visual/portrait_proof.gd','--',folder,str(width)])
            trace = log.read_text(encoding='utf8')
            print(trace)
            if 'FACES_PASS' not in trace or 'ERROR' in trace:
                raise RuntimeError('portrait verification failed')
    elif len(sys.argv)>1:
        from PIL import Image
        width, height = map(int,sys.argv[1].split("x"))
        profile = '--profile-run' in sys.argv
        final = '--final' in sys.argv
        folder = out / ('performance' if profile else 'final' if final else 'paint') / sys.argv[1]
        folder.mkdir(exist_ok=True, parents=True)
        log = folder/'game.log'
        timing = [] if profile else ['--fixed-fps','60']
        isolated(root, [engine, *timing, '--audio-driver','Dummy','--borderless','--resolution',sys.argv[1],
            '--log-file',log,'res://visual/main.tscn','--','--tour',folder,'--profile-run' if profile else '--input-check',
            *(['--gallery'] if final else [])])
        trace = log.read_text(encoding='utf8')
        print(trace)
        expect = ['TOUR_DONE 1','PAGE_PASS']
        if final:
            expect += ["GALLERY_PASS 10", "ABSENT_PASS original=true"]
        expect += ['FRAME_STATS'] if profile else ['MOMENT ferry pact_trigger','MOMENT ferry strike','INPUT_PASS','GUARD_PASS motion=true','GUARD_PASS motion=false','SKIP_PASS','KEY_PASS','CLICK_PASS','SETTINGS_PASS','FLOW_LEVELS_PASS']
        if any(key not in trace for key in expect) or 'ERROR' in trace:
            raise RuntimeError('incomplete tour')
        for path in folder.glob('*.png'):
            with Image.open(path) as im:
                assert im.size == (width,height), im.size
        if final:
            overview(folder)
