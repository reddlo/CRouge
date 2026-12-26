"""只往本线目录写贴图和 .import。复用物品线的 Godot 4.8 无界面导入与读回。"""

import shutil
import sys
from pathlib import Path
from tempfile import TemporaryDirectory

from portraits import HERE, ROOT

ITEMS = HERE.parent / "items"
sys.path.append(str(ITEMS))
from engine import run, seed


def prepare(folder, files, update):
    pairs = []
    for image in files:
        relative = image.relative_to(ROOT)
        path = "res://" + relative.as_posix()
        staged = folder / relative
        staged.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(image, staged)
        sidecar = image.with_suffix(".png.import")
        temporary = staged.with_suffix(".png.import")
        if update:
            temporary.write_text(seed(path), encoding="utf8", newline="\n")
        else:
            shutil.copyfile(sidecar, temporary)
        pairs.append((path, temporary, sidecar))
    return pairs


def verify(files, update=False):
    work = HERE / ".scratch"
    work.mkdir(exist_ok=True)
    with TemporaryDirectory(dir=work) as tmp:
        folder = Path(tmp)
        (folder / "project.godot").write_text("config_version=5\n", encoding="utf8")
        shutil.copyfile(ITEMS / "textures.gd", folder / "textures.gd")
        pairs = prepare(folder, files, update)
        refs = "\n".join(ref for ref, _, _ in pairs)
        (folder / "paths.txt").write_text(refs, encoding="utf8", newline="\n")
        run(folder, ["--import"])
        log = run(folder, ["--script", "res://textures.gd"])
        if f"MIP_OK={len(pairs)}" not in log.splitlines():
            raise ValueError(f"Godot 未能读回全部贴图 {log}")
        for ref, temp, sidecar in pairs:
            text = temp.read_text("utf8")
            if "mipmaps/generate=true" not in text or ref not in text:
                raise ValueError(f"{ref} 缺多级贴图或路径不匹配")
            if update:
                sidecar.write_text(text, encoding="utf8", newline="\n")
            elif text != sidecar.read_text("utf8"):
                raise ValueError(f"{ref} 重导入时配置发生了变化")
        print(f"Godot 4.8 无界面读回 {len(pairs)} 张，多级贴图通过")
