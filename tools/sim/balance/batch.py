"""排队跑 drive.py 的活，可断点续跑：结果行数够了的跳过。脱离终端起（见文末），不受两小时上限管。

  py -3 -X utf8 tools/sim/balance/batch.py jobs.txt        每行：<base|pro> <tag> <runs> [别的参数…]，# 开头是注释
日志写 tools/sim/out/bal/queue.log，全部跑完写一行 ALLDONE。
"""
import subprocess
import sys
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import drive  # noqa: E402


def main():
    jobs = [ln.split() for ln in Path(sys.argv[1]).read_text(encoding="utf-8").splitlines() if ln.strip() and not ln.startswith("#")]
    log = drive.OUT / "queue.log"
    drive.OUT.mkdir(parents=True, exist_ok=True)
    for job in jobs:
        if job[0] == "sh":           # 「sh 命令…」：两组之间改一处数据用
            subprocess.run(" ".join(job[1:]), shell=True)
            continue
        cmd, tag, runs, *rest = job
        full = tag if cmd == "pro" else f"{tag}_{rest[rest.index('--bots') + 1]}"
        if len(drive.load(full)) >= int(runs):
            continue
        t = time.time()
        got = subprocess.run([sys.executable, "-X", "utf8", str(HERE / "drive.py"), cmd, "--tag", tag, "--runs", runs] + rest,
                             capture_output=True, text=True, encoding="utf-8", errors="replace")
        with log.open("a", encoding="utf-8") as f:
            f.write((got.stdout.strip() or "失败：" + got.stderr.strip()[-400:]) + f"  ({time.time() - t:.0f} 秒)\n")
    with log.open("a", encoding="utf-8") as f:
        f.write("ALLDONE\n")


if __name__ == "__main__":
    main()
