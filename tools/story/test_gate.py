"""文字闸自测：py -3 -X utf8 tools/story/test_gate.py"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gate  # noqa: E402

CASES = [
    # (文字, 说话的人, 该不该退)
    ("里头是满的。请勿提。", "封口", False),
    ("里头是满的，我不怕。", "封口", True),
    ("本户很沉。", "封口", True),
    ("二十比二十。——表决。", "一堆", True),
    ("{vote:20}。——表决。", "一堆", False),
    ("它仿佛在笑。", None, True),
    ("不是我不帮，而是帮不了。", "浅浅", True),
    ("您说——它歪。", "倒倒", True),
    ("撑着说她明晚——", "过堂", False),
    ("……刚才那句不算……这句也不算。", "一肚子", True),
    ("天坠到架子顶。", None, False),
    ("第二年再来。", None, True),
    ("他有些失落。", None, True),
    ("那是{vote:22}。", "过堂", True),
    ("我们其实只有四十个。——表决。", "一堆", True),
    ("斗舀满三格就赢。", None, True),
    ("斗舀满三瓢就赢。", None, False),
    ("架上一格也没空着。", None, False),
]


def main():
    bad = 0
    for text, who, should in CASES:
        errs, warns = [], []
        gate.check_text(text, who, "t", errs, warns)
        if bool(errs) != should:
            bad += 1
            print(f"不对：{who}「{text}」该{'退' if should else '过'}，实际 {errs}")
    assert gate.render("{vote:29}") == "二十九比十一"
    assert gate.cn_num(40) == "四十" and gate.cn_num(10) == "十" and gate.cn_num(21) == "二十一"
    print(f"文字闸 {len(CASES)} 条，错 {bad} 条")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
