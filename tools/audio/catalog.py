"""从同一份配方出玩家侧声音清单和可直接交给外壳线的许可页。"""
from pathlib import Path

from cues import BATTLE, RESIDENTS, UI, Cue
from grain import SOURCES, sources_for
from instruments import BANK, PREFIX, VSCO, local
from render import ALL, ROOT, print_text
from score import TRACKS

LICENSE = Path(__file__).with_name("LICENSES") / "audio.md"
DOC = ROOT / "docs/design/09-audio.md"
GROUPS = {
    "air": "数声降 9 dB，斗响降 10.5 dB",
    "beam": "数声降 9 dB，斗响降 10.5 dB",
    "detail": "数声降 12 dB，斗响降 8.4 dB，最先让位",
    "action": "数声降 12 dB，斗响降 8.4 dB",
    "hit": "压过细响，斗响降 8.4 dB，数声降 12 dB",
    "bucket": "让板、雨、普通动作退后，遇数声排后",
    "count": "其余压低不收，最后一下敲完才舀",
    "result": "在末声之后，收掉板和雨",
    "ui": "不压音乐，数声降 12 dB",
    "resident": "对白压音乐，新句替旧句，数声降 12 dB",
}


def license_page() -> list[str]:
    rows = [
        "# 《沉的那头》声音来源与许可",
        "",
        "成品在 `assets/audio/`。下表“原创”指本项目自行编写的合成、编排与混音，随项目授权。"
        "有编号的素材是 [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) "
        "拟音录音，许可标记以各作者的原发布页为据。没有使用第三方配乐、旋律或人声。",
        "",
        "## 外部录音",
        "",
        "仅使用作者公开的高质量试听音轨。对下列截段取单声道、转为 48 kHz、调电平，"
        "以同编号 FLAC 保存在 `tools/audio/samples/`。在成品里另有切片、变速、滤波和叠加。",
        "",
        "| 编号 | 录音及原始发布页 | 作者 | 使用区间（秒） | 许可 |",
        "|---|---|---|---|---|",
    ]
    for n, (who, name, start, end) in SOURCES.items():
        url = f"https://freesound.org/people/{who}/sounds/{n}/"
        rows.append(f"| {n} | [{name}]({url}) | {who} | {start}–{end} | CC0 1.0 |")
    rows.extend(["", "## 乐器单音", "",
                 "[VSCO 2 Community Edition](https://versilian-studios.com/vsco-community/) 单音为 "
                 "[CC0 1.0](https://github.com/sgossner/VSCO-2-CE/blob/master/LICENSE)。"
                 "录音 Sam Gossner 和 Simon Dalzell，采样剪辑 Elan Hickler / Soundemote。"
                 "本地 FLAC 是原单音取开头、合单声道、转 48 kHz、调电平后的版本。"
                 "每个音的力度、音高、落点和时值由本项目原创谱决定。", "",
                 "| 乐器组 | 本地文件 | 原始单音 | 许可 |", "|---|---|---|---|"])
    for kind, notes in BANK.items():
        for _, name in notes:
            path = PREFIX[kind] + name + ".wav"
            url = VSCO + path.replace(" ", "%20")
            rows.append(f"| {kind} | {local(kind, name)}.flac | [{path.split('/')[-1]}]({url}) | CC0 1.0 |")
    rows.extend(["", "## 单项成品", "", "| 文件 | 合成与录音编号 | 许可 |", "|---|---|---|"])
    for track in TRACKS:
        rows.append(f"| music/{track.key}.ogg | 原创曲《{track.name}》 + {track.sources} | 项目授权，录音 CC0 1.0 |")
    rows.append("| ambient/shore.ogg | 项目原创，水面、风与木榫程序合成 | 项目授权 |")
    for cue in ALL:
        ids = "、".join(map(str, sources_for(cue.key)))
        source = f"项目原创 + {ids}" if ids else "项目原创"
        license_name = "项目授权，录音 CC0 1.0" if ids else "项目授权"
        for i in range(1, cue.takes + 1):
            rows.append(f"| sfx/{cue.stem(i)}.ogg | {source} | {license_name} |")
    return rows


def score_table() -> list[str]:
    rows = [
        "## 音乐", "",
        "成品为 48 kHz 立体声。整曲从第 0 帧循环到末帧之后，精确帧号在 "
        "`assets/audio/music/loops.json`。结局只放一次。压一晚三条同起同止，"
        "各自一份，层间按等功率混合，并随打击和拨弦的实际推子补 0–1.3 dB。"
        "数声时压到 35%，斗响、对白时降到 42%。转场最多同时一首新曲和一首淡出的旧曲。", "",
        "环境底 `ambient/shore.ogg` 为 36 秒立体声循环，素材平均电平 −24 dBFS RMS。"
        "标题、白天、傍晚、结局各有自己的音量，归环境轨。", "",
        "| 文件 | 曲名 | 触发 | 秒 | LUFS 目标 | 变体 | 同时 |", "|---|---|---|---:|---:|---:|---:|",
    ]
    for t in TRACKS:
        rows.append(f"| {t.key} | {t.name} | {t.trigger} | {t.seconds} | −19.1 | 1 | 1 |")
    return rows


def table(cues: list[Cue]) -> list[str]:
    rows = [
        "| 文件名 | 触发 | 听到什么 | 秒 | 峰值 dBFS | 变体 | 同时 | 压低关系 |",
        "|---|---|---|---:|---:|---:|---:|---|",
    ]
    for c in cues:
        rows.append(f"| {c.key} | {c.trigger} | {c.material} | {c.seconds} | {c.peak} | "
                    f"{c.takes} | {c.limit} | {GROUPS[c.group]} |")
    return rows


def main() -> None:
    print_text(LICENSE, license_page())
    token = "<!-- 声音清单 -->"
    intro = DOC.read_text(encoding="utf8").split(token)[0].rstrip()
    print_text(DOC, [intro, "", token, "", *score_table(), "", "## 压一晚", "", *table(BATTLE),
                     "", "## 界面", "", *table(UI), "", "## 居民", "", *table(RESIDENTS)])


if __name__ == "__main__":
    main()
