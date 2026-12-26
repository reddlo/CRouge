"""直接执行 build.py 重出成品与校样，build.py check 只读检查。"""

import argparse

from layout import PRINTS, artwork
from audit import pair, verify_prints
from shelf import artwork_name, compare, mix


def posters():
    for view, w, h in PRINTS:
        pair(artwork_name(view, w, h), artwork(view, w, h))
    verify_prints()
    compare()
    for view, w, h in PRINTS:
        mix(view, w, h)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("task", choices=("prints", "check"), nargs="?", default="prints")
    action = parser.parse_args().task
    if action == "prints":
        posters()
    else:
        verify_prints()
