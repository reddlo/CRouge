"""重建整套母版、位图、字库和总览。指定 --skip-font 时使用已交付字库。"""

import argparse
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--skip-font", action="store_true")
    args = parser.parse_args()
    scripts = [
        "items",
        "residents",
        "blocks",
        "places",
        "tableau",
        "market",
        "atlas",
        "check",
    ]
    if not args.skip_font:
        scripts.insert(0, "font/build")
    for name in scripts:
        print(f"生成与复核 {name}", flush=True)
        subprocess.run([sys.executable, "-B", str(ROOT / (name + ".py"))], check=True)


if __name__ == "__main__":
    main()
