"""文字闸自测：py -3 -X utf8 tools/story/test_gate.py"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gate  # noqa: E402

CASES = [
    # (文字, 说话的人, 该不该退)
    ("I am full. Please do not lift.", "封口", False),
    ("I am full, and I'm not scared.", "封口", True),
    ("I am very heavy.", "封口", True),
    ("It's 20 to 20. Let's vote.", "一堆", True),
    ("It's {vote:20}. Let's vote.", "一堆", False),
    ("We are really 40 beans.", "一堆", True),
    ("That makes {vote:22}.", "过堂", True),
    ("Its eyes light up.", None, True),
    ("Come back next year.", None, True),
    ("It feels a little sad.", None, True),
    ("A deal is a deal.", "挨个儿", True),
    ("I said no; it said yes.", "浅浅", True),
    ("Wait... no... really?", "一肚子", True),
    ("Wait... really?", "一肚子", False),
    ("I'm gonna go.", "晒两天", True),
    ("这句还是中文。", None, True),
    ("He said \u201cno\u201d.", None, True),
    ("You owe me 2 coins.", "挨个儿", True),
    ("You owe me two coins.", "挨个儿", False),
    ("Tomorrow is Night 8, and I'll give you a level 4 item.", "封口", False),
    ("That was 2006 fights and 31 hits.", "垫子", False),
    ("You have a mousetrap on your shelf.", "晒两天", True),
    ("You have a Mouse Trap on your shelf.", "晒两天", False),
    ("Its Cash Box drops all its saved weight.", None, False),   # 物品名里的 Cash 不算忌讳词
    ("I have no cash.", "浅浅", True),
    ("Meet me on main street.", None, True),
    ("This sentence just keeps going and going and going and it never stops to take a breath and nobody can follow it at all.", None, True),
]


def main():
    bad = 0
    for text, who, should in CASES:
        errs, warns = [], []
        gate.check_text(text, who, "t", errs, warns)
        if bool(errs) != should:
            bad += 1
            print(f"不对：{who}「{text}」该{'退' if should else '过'}，实际 {errs}")
    assert gate.render("{vote:29}") == "29 to 11"
    assert gate.elen("One bean. {vote:20}") == 14, gate.elen("One bean. {vote:20}")
    errs = []
    gate.check_text("Give Drip 1 coin", None, "t", errs, [], digits=True)   # 选项、价钱里的数字写阿拉伯数字
    assert not errs, errs
    print(f"文字闸 {len(CASES)} 条，错 {bad} 条")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
