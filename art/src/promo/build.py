"""直接执行 build.py 重出成品与校样，build.py check 只读检查。"""

import argparse

from layout import PRINTS, artwork
from audit import pair, verify_prints
from shelf import artwork_name, compare, mix
from marks import icons, verify_icons
from exclusion import verify_package


def posters():
    for view, w, h in PRINTS:
        pair(artwork_name(view, w, h), artwork(view, w, h))
    verify_prints()
    compare()
    for view, w, h in PRINTS:
        mix(view, w, h)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("task", choices=("all", "prints", "icons", "check"), nargs="?", default="all")
    action = parser.parse_args().task
    if action in ("all", "prints"):
        posters()
    if action in ("all", "icons"):
        icons()
    if action == "check":
        verify_prints()
        verify_icons()
    if action in ("all", "check"):
        verify_package()
