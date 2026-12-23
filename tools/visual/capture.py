"""Windows only. Requires pywin32. Never switch to the capture desktop."""
import sys, time, uuid, subprocess
from pathlib import Path
import win32gui, win32process, win32service, win32event

root = Path(__file__).resolve().parents[2]
engine = Path('F:/Tools/Godot/Godot_v4.8-stable_win64/Godot_v4.8-stable_win64.exe')
out = root / '.visual-check'

def isolated(cwd, args):
    before = win32gui.GetForegroundWindow()
    name = 'CR' + uuid.uuid4().hex
    desktop = win32service.CreateDesktop(name, 0, 0x1ff, None)
    startup = win32process.STARTUPINFO()
    startup.lpDesktop = name
    proc, thread, *_ = win32process.CreateProcess(None, subprocess.list2cmdline(args), None, None,
        False, 0x08000000, None, str(cwd), startup)
    observed = {before}
    deadline = time.monotonic() + 180
    count = peak = 0
    while True:
        observed.add(win32gui.GetForegroundWindow())
        count += 1
        if count % 8 == 0:
            peak = max(peak,win32process.GetProcessMemoryInfo(proc)['PeakWorkingSetSize'])
        if win32event.WaitForSingleObject(proc, 2) == 0:
            break
        if time.monotonic() > deadline:
            win32process.TerminateProcess(proc, 1)
            raise TimeoutError()
    time.sleep(.15)
    after = win32gui.GetForegroundWindow()
    desktop.CloseDesktop()
    print('peak working set MiB', round(peak/1048576,1))
    print('focus', before, observed, after, 'samples', count, 'exit', win32process.GetExitCodeProcess(proc))
    if not before or observed != {before} or after != before or win32process.GetExitCodeProcess(proc):
        raise RuntimeError('foreground changed or process failed')

if __name__ == '__main__':
    out.mkdir(exist_ok=True)
    isolated(root, [engine, '--audio-driver', 'Dummy', '--resolution', '320x180', '--quit-after', '12',
                    '--log-file', out/'probe.log', '-s', 'tools/visual/probe.gd'])

    if len(sys.argv)>1:
        from PIL import Image
        width, height = map(int,sys.argv[1].split("x"))
        profile = '--profile-run' in sys.argv
        folder = out / ('performance' if profile else 'paint') / sys.argv[1]
        folder.mkdir(exist_ok=True, parents=True)
        log = folder/'game.log'
        timing = [] if profile else ['--fixed-fps','60']
        isolated(root, [engine, *timing, '--audio-driver','Dummy','--borderless','--resolution',sys.argv[1],
            '--log-file',log,'res://visual/main.tscn','--','--tour',folder,'--profile-run' if profile else '--input-check'])
        trace = log.read_text(encoding='utf8')
        print(trace)
        expect = ['TOUR_DONE 1','PAGE_PASS']
        expect += ['FRAME_STATS'] if profile else ['MOMENT ferry pact_trigger','MOMENT ferry strike','INPUT_PASS','SKIP_PASS','KEY_PASS','CLICK_PASS','SETTINGS_PASS']
        if any(key not in trace for key in expect) or 'ERROR' in trace:
            raise RuntimeError('incomplete tour')
        for path in folder.glob('*.png'):
            with Image.open(path) as im:
                assert im.size == (width,height), im.size
