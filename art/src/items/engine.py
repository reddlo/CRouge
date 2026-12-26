"""在独立导入目录验证项目的 Godot 4.8 贴图，源目录不产生引擎缓存。"""

import hashlib
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

from parts import HERE, ROOT
from pack import OUT

GODOT = os.environ.get("GODOT", "F:/Tools/Godot/Godot_v4.8-stable_win64/"
                       "Godot_v4.8-stable_win64_console.exe")


def seed(resource):
    # 物品与层名相同，重建得到相同的 Godot UID。让导入器补齐所有平台参数。
    raw = hashlib.sha256(resource.encode()).digest()
    uid = "b" + "".join(chr(97 + x % 25) for x in raw[:12])
    return ('[remap]\nimporter="texture"\ntype="CompressedTexture2D"\n'
            f'uid="uid://{uid}"\n\n[params]\nmipmaps/generate=true\n')


def run(folder, args):
    cmd = [GODOT, "--headless", "--path", str(folder), *args]
    result = subprocess.run(cmd, text=True, encoding="utf8", errors="replace",
                            capture_output=True, timeout=55)
    if result.returncode or "ERROR:" in result.stderr:
        raise RuntimeError(result.stderr + result.stdout[-1000:])
    return result.stdout


def prepared(key, work, update):
    for file in sorted((OUT / key).glob("*.png")):
        target = work / file.relative_to(ROOT)
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(file, target)
        config = file.with_suffix(".png.import")
        temp = target.with_suffix(".png.import")
        resource = "res://" + file.relative_to(ROOT).as_posix()
        if update:
            temp.write_text(seed(resource), encoding="utf8", newline="\n")
        else:
            shutil.copyfile(config, temp)
        yield (temp, config, resource)


def verify(keys, update=False):
    scratch = HERE / ".scratch"
    scratch.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(dir=scratch) as tmp:
        work = Path(tmp)
        (work / "project.godot").write_text("config_version=5\n", encoding="utf8")
        shutil.copyfile(HERE / "textures.gd", work / "textures.gd")
        files = [entry for key in keys for entry in prepared(key, work, update)]
        if len(files) != 12 * len(keys):
            raise ValueError("每件需要 12 张成品贴图")
        paths = "\n".join(entry[2] for entry in files)
        (work / "paths.txt").write_text(paths, encoding="utf8", newline="\n")
        run(work, ["--import"])
        output = run(work, ["--script", "res://textures.gd"])
        if f"MIP_OK={len(files)}" not in output:
            raise RuntimeError(output)
        for src, dest, resource in files:
            config = src.read_text("utf8")
            if "mipmaps/generate=true" not in config or resource not in config:
                raise ValueError(f"{dest} 贴图路径或 mipmap 失效")
            if update:
                dest.write_text(config, encoding="utf8", newline="\n")
            elif config != dest.read_text("utf8"):
                raise ValueError(f"{dest} 引擎重导入改变了配置")
        print("Godot 无界面加载与 mipmap 验证通过", len(files), "张")
