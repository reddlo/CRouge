"""One private Windows desktop per take. Never launch the shell scene."""
from pathlib import Path
import json
import os
import shutil
import sys

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
OUT = Path("F:/Git/LiWork/tmp-view/trailer")
OUT.mkdir(exist_ok=True, parents=True)
sys.path[:0] = [str(HERE.parent / "capture"), str(HERE.parent / "audio"), str(OUT / "deps")]
os.environ["OPENBLAS_NUM_THREADS"] = "1"
from capture import engine
from isolated_desktop import run_isolated, sandbox_env
import win32api
import win32job


# Godot can raise its own priority during startup even when the process was
# created BELOW_NORMAL. Constrain just this python process and its children.
def batch_job():
    job = win32job.CreateJobObject(None, "")
    kind = win32job.JobObjectBasicLimitInformation
    limits = win32job.QueryInformationJobObject(job, kind)
    limits.update(LimitFlags=win32job.JOB_OBJECT_LIMIT_PRIORITY_CLASS, PriorityClass=0x4000)
    win32job.SetInformationJobObject(job, kind, limits)
    win32job.AssignProcessToJobObject(job, win32api.GetCurrentProcess())
    return job


_batch = batch_job()


PROJECT = OUT / "studio"


def prepare():
    for part in ("assets", "src", "data", "tools/trailer"):
        shutil.copytree(ROOT / part, PROJECT / part, dirs_exist_ok=True,
                        ignore=shutil.ignore_patterns("__pycache__"))
    shutil.copyfile(ROOT/"project.godot", PROJECT/"project.godot")
    env, holder = sandbox_env(OUT)
    with holder as home:
        info = run_isolated(PROJECT, [engine(""), "--path", PROJECT, "--headless", "--audio-driver",
            "Dummy", "--import", "--log-file", OUT/"import.log", "--", "--data", home], env, 900)
    (OUT/"import.json").write_text(json.dumps(info))
    print("Import", info["seconds"])


def run(name, script, *extra, movie=None, fps=30, width=960, folder=OUT):
    folder.mkdir(exist_ok=True, parents=True)
    project = PROJECT if movie else ROOT
    if movie:
        shutil.copytree(HERE, PROJECT/"tools/trailer", dirs_exist_ok=True)
        window = min(width,960)
        (PROJECT/"override.cfg").write_text(
            f'[display]\nwindow/stretch/mode="viewport"\nwindow/stretch/aspect="keep"\n'
            f"window/size/viewport_width={width}\nwindow/size/viewport_height={width*9//16}\n"
            f"window/size/window_width_override={window}\n"
            f"window/size/window_height_override={window*9//16}\n"
            "[editor]\nmovie_writer/video_quality=0.93\nmovie_writer/mix_rate_hz=48000\n")
    log = folder / (name + ".log")
    env, holder = sandbox_env(folder)
    with holder as home:
        args = [engine(""), "--path", project, "--audio-driver", "Dummy", "--log-file", log]
        if movie:
            args += ["--resolution", f"{window}x{window*9//16}", "--write-movie", movie,
                     "--fixed-fps", fps, "--quit-after", json.loads(Path(extra[0]).read_text())["frames"]+2, "--position", "0,0", "--disable-vsync"]
        else:
            args += ["--headless"]
        args += ["--script", "res://tools/trailer/"+script, "--", "--data", home, *extra]
        info = run_isolated(project, args, env, timeout=1500)
    (folder / (name+".json")).write_text(json.dumps(info, indent=2), encoding="utf8")
    report = log.read_text(encoding="utf8")
    if movie and ("PV Dummy 48000" not in report or f"{width}×{width*9//16} @ {fps} FPS" not in report):
        raise RuntimeError(report[:1400])
    if "ERROR:" in report or "PV_OK" not in report or "4.8.stable" not in report:
        raise RuntimeError(report[:1400])
    print(name, info["seconds"], "s", info["peak_mib"], "MiB", flush=True)


if __name__ == "__main__":
    run("scout", "scout.gd", OUT.as_posix())
