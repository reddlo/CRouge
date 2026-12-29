"""从交付 Ogg 解码四段原电平试听，不重新定标。"""
import argparse
from pathlib import Path

import soundfile as sf

from music import MUSIC, RATE, blend_stems


def excerpt(key):
    return sf.read(MUSIC / (key + ".ogg"), frames=30*RATE, dtype="float32")[0]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path)
    folder = parser.parse_args().folder
    folder.mkdir(parents=True, exist_ok=True)
    for key in ("day", "dusk", "battle", "title"):
        if key == "battle":
            y = blend_stems([excerpt("battle-" + str(i)) for i in range(1, 4)])
        else:
            y = excerpt(key)
        sf.write(folder / (key + ".wav"), y, RATE, subtype="PCM_24")


if __name__ == "__main__":
    main()
