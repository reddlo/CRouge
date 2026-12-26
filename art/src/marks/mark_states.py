"""同一个接雨口。糊看垂丝，盖看扣肩，敞看外翻的口和直下的雨。"""

from pressmarks import DROP, LID, LIP, LOOP, at, p, plum, white


# 黑的断面只画到肩膀，口沿必须留个缺，不能和整件家当混淆。
neck = p("M8 39L31 38L40 51L65 47L71 38L93 41L84 82L63 91L64 64L36 64L39 89L16 83Z")
smear = (p("M12 60L29 48L32 88L17 83ZM70 49L91 55L83 82L66 91Z")
         + plum("M0 28L8 14L25 16Q44 -6 62 10L70 18L86 13L101 23L98 49L92 55L83 53L83 36"
                "Q66 24 63 48L60 86Q55 107 42 96L38 84L41 54Q41 28 28 37L25 52L17 60L9 54L10 38L0 39Z")
         + white("M19 23L40 18L36 26L15 33Z"))
closed = (neck + at(LOOP, 48, 21, 42) + at(LID, 50, 37, 110, 2)
          + p("M14 42L86 43L88 57L14 54Z") + white("M12 43L91 46L90 52L9 50Z"))
opened = (p("M-5 38L10 32L29 56L72 57L92 29L107 36L91 72L76 77L72 96L59 96L60 72L41 72"
            "L43 96L25 94L23 77L7 71Z")
          + at(LIP, 51, 65, 82) + at(DROP, 52, 23, 43)
          + p("M12 6L23 13L28 38L9 23ZM82 7L94 13L72 40L74 21Z"))

ART = {"goo": ("糊住", smear), "lid": ("盖住", closed), "open": ("敞开", opened)}
