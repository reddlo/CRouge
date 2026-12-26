"""用本项目 Windows 预设在临时项目中验 .gdignore。不会运行游戏或生成发行包。"""

import os
from pathlib import Path
import shutil
import subprocess
from tempfile import TemporaryDirectory
from zipfile import ZipFile

from plates import HERE, OUT, ROOT
from audit import expect
from layout import PRINTS
from marks import SIZES, name
from shelf import artwork_name

GODOT = os.environ.get("GODOT", "F:/Tools/Godot/Godot_v4.8-stable_win64/"
                       "Godot_v4.8-stable_win64_console.exe")


def run(work, *args):
    result = subprocess.run([GODOT, "--headless", "--path", str(work), *args],
                            cwd=work, capture_output=True, timeout=45,
                            text=True, encoding="utf8", errors="replace")
    output = result.stdout + result.stderr
    if result.returncode or "ERROR:" in output:
        raise RuntimeError(output[-2300:])
    return output.splitlines()[0]


def prepare(work):
    (work / "project.godot").write_text('config_version=5\n[application]\n'
                                       'config/name="PromoExportTest"\nrun/main_scene="res://entry.tscn"\n',
                                       encoding="utf8")
    (work / "entry.tscn").write_text('[gd_scene format=3]\n[node name="Control" type="Node"]\n', "utf8")
    shutil.copyfile(ROOT / "export_presets.cfg", work / "export_presets.cfg")
    (work / "tools/export").mkdir(parents=True)
    shutil.copyfile(ROOT / "tools/export/icon.ico", work / "tools/export/icon.ico")
    shutil.copytree(OUT, work / "assets/promo")
    # 同一张 PNG 放到隔离目录外作阳性对照。避免空导出误判为排除成功。
    shutil.copyfile(OUT / "handle-16.png", work / "assets/control.png")
    (work / "art/src/promo").mkdir(parents=True)
    shutil.copyfile(ROOT / "art/.gdignore", work / "art/.gdignore")
    shutil.copyfile(HERE / "svg/handle-16.svg", work / "art/src/promo/probe.svg")


def verify_package():
    expected = [artwork_name(*v) + ".png" for v in PRINTS] + [name(n) + ".png" for n in SIZES]
    expect({p.name for p in OUT.iterdir()} == {*expected, ".gdignore"}, "缺少成品或混入多余文件")
    scratch = HERE / ".scratch"
    scratch.mkdir(exist_ok=True)
    with TemporaryDirectory(dir=scratch) as tmp:
        work = Path(tmp) / "project"
        work.mkdir()
        prepare(work)
        version = run(work, "--import")
        expect((work / "assets/control.png.import").is_file(), "对照图未被导入")
        expect(not list((work / "assets/promo").rglob("*.import")), "成品被导入")
        expect(not list((work / "art/src/promo").rglob("*.import")), "源图被导入")
        archive = Path(tmp) / "test.zip"
        run(work, "--export-pack", "Windows", str(archive))
        with ZipFile(archive) as pack:
            files = pack.namelist()
        expect("assets/control.png.import" in files and any("control.png-" in p for p in files),
               f"未找到对照资源 {files}")
        leaked = [p for p in files if "promo/" in p or "probe.svg" in p or any(f in p for f in expected)]
        expect(not leaked, f"宣传图进入导出包 {leaked}")
        print(f"{version}  Windows 预设隔离验证通过。对照图入包，宣传图 0/{len(expected)}，源图 0/1。")


if __name__ == "__main__":
    verify_package()
