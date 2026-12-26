"""凹痕。交货留下工具的断端，输过留下水线，老邻居留下另一件的样子。"""

from pressmarks import (AIR, BALL, BELL, DIPPER, DROP, FLOOD, LID, LIP, NAIL, PIN, POINT,
                        RIM, SQUARE, VIAL, at, moss, p, plum, wet, white)


# 交货。尖扎到气，沿在最外头吃住圆，滑的口沿把外来的泥甩到旁边。
sharp = (at(AIR, 51, 74, 98) + white("M32 43L66 48L55 79L39 77Z") + at(POINT, 50, 30, 73)
         + p("M8 34L12 20L30 41L22 45ZM77 26L91 14L95 28L72 44Z"))
bubble = (at(AIR, 48, 64, 98) + p("M5 32L15 28L93 29L98 42L4 46Z")
          + moss("M74 84Q86 78 88 91Q85 103 73 97L70 90ZM76 90Q80 85 83 91Q81 96 76 92Z")
          + at(BELL, 44, 6, 43, -8) + at(AIR, 24, 96, 37))
rim = (at(BALL, 36, 43, 64) + p("M0 80L88 79L86 96L4 99Z") + at(RIM, 80, 60, 76))
sticky = (at(SQUARE, 25, 33, 46, -9) + at(BALL, 75, 37, 53, 5)
          + plum("M2 51L35 43Q55 71 80 53L99 56L95 69L79 70L76 83Q63 96 60 75Q48 64 45 89"
                 "L38 97L28 92L30 73Q21 60 17 76L8 74Z") + white("M13 52L28 49L42 60L26 56Z"))
slick = (p("M3 33L18 30L28 53L71 68L96 54L101 72L75 91L17 71Z") + at(LIP, 49, 64, 84, 19)
         + plum("M32 13L75 30Q87 33 88 45Q73 55 60 48L60 36L24 25ZM84 16L94 7L103 22L99 30L88 26Z")
         + p("M5 6L23 14L17 21L4 17Z"))
apart = (at(VIAL, 18, 69, 38, -7) + at(VIAL, 82, 50, 37, 8)
         + p("M47 6L62 1L61 44L49 46L56 52L53 95L37 99Z") + at(DROP, 20, 26, 29))

# 倒灌过一只向里弯的管。贴着的半圆半方共一条印。水斗在第一格打实。
backflow = (p("M4 46L33 13L35 29L73 23Q104 24 98 61L80 68L77 47L31 53L32 71Z")
            + wet("M14 44L26 30L26 39L81 32L89 45L79 39L26 46L25 54Z")
            + at(DROP, 84, 84, 36) + at(LIP, 29, 87, 54))
copy_half = (at(SQUARE, 29, 62, 57) + white("M23 47L35 23L54 12L77 14L94 34L91 67L56 72L43 61Z")
             + at(BALL, 65, 35, 61) + moss("M18 11L28 5L47 69L75 91L62 100L35 75Z"))
first = (at(DIPPER, 51, 61, 76, -8) + at(DROP, 52, 10, 32)
         + p("M24 14L33 0L34 22ZM79 4L91 11L71 18Z")
         + plum("M22 71L87 61L88 74L24 84Z"))
more = (p("M9 9L20 9L23 52L42 58L43 77L59 74L61 58L78 55L82 8L96 10L90 87L73 95L25 98L8 80Z")
        + at(SQUARE, 48, 30, 34, -8) + moss("M34 55L49 48L64 56L63 73L43 77L30 65Z"))
quick = (at(PIN, 25, 36, 50) + at(DROP, 72, 27, 46)
         + p("M3 62L22 60L37 81L63 82L77 60L97 57L89 93L15 99Z") + at(LIP, 49, 78, 63))
stand = (p("M0 79L39 76L42 86L52 75L97 72L98 92L4 96Z") + plum("M15 55L80 52L84 75L20 77Z")
         + at(NAIL, 48, 35, 78, 13) + white("M60 63L79 49L66 67Z"))

# 两手一起还、带个小的、空壳回声、镜子照着做、收声、叠一层。
credit = (at(BELL, 26, 18, 35) + at(BELL, 68, 18, 35, 10)
          + p("M6 44L93 40L92 50L5 55Z") + at(SQUARE, 18, 76, 35) + at(SQUARE, 57, 76, 35)
          + moss("M80 58L97 57L98 91L81 94Z"))
small = (at(SQUARE, 67, 63, 64) + at(SQUARE, 14, 82, 29, -8)
         + plum("M52 4L67 2L62 23L55 28ZM81 1L92 6L82 25L75 29ZM7 39L20 35L14 61L10 64Z"))
empty = (p("M1 42L21 38L54 7L54 88L21 62L0 61ZM13 46L26 45L43 30L43 65L24 54L14 54Z")
         + plum("M66 28Q86 47 66 68L60 59Q70 50 59 37ZM82 11Q117 47 81 88L73 78Q99 44 73 22Z"))
mirror = (p("M26 11Q70 -14 90 22L97 43Q95 78 59 77L56 101L40 98L46 77Q15 73 12 40Z")
          + white("M32 23Q66 0 81 33L82 51L68 63L42 63L26 48L26 35Z") + at(BELL, 53, 38, 40, 8)
          + plum("M3 73L29 61L18 87L3 92Z"))
hush = (at(BELL, 44, 38, 62, -24) + plum("M1 41L27 55L76 39L82 55L67 71L79 84L71 95L25 85L8 61Z")
        + white("M10 52L51 71L65 83L36 76Z") + p("M82 21Q98 27 95 45L87 40L78 28Z"))
gain = (p("M4 68L22 66L22 98L6 97ZM29 50L47 49L47 95L31 97ZM54 34L72 30L73 95L54 94Z"
          "M81 11L98 11L99 94L79 96Z") + at(SQUARE, 31, 19, 31, -12))

# 输过。雨一来就有存水，斗中第二格撞到舌头，熬过三道水线。
stifled = (at(DROP, 15, 23, 35) + at(DROP, 49, 14, 35) + at(DROP, 85, 23, 35)
           + at(LID, 50, 54, 96) + p("M12 68L88 67L81 95L25 97Z")
           + wet("M26 74L48 81L76 75L72 88L32 91Z"))
second = (at(DIPPER, 34, 61, 72)
          + wet("M15 50L36 55L58 42L60 79L21 79Z") + p("M3 48L40 46L42 56L4 59ZM6 68L41 66L43 75L9 79Z")
          + white("M43 41L62 16L84 14L99 43L80 63L44 56Z") + at(BELL, 78, 20, 59, 27))
endure = (at(FLOOD, 49, 22, 101) + at(FLOOD, 49, 51, 88, 0, True) + at(FLOOD, 49, 78, 78))

# 老邻居。两耳相扣、以大护小、断绳的另一头只剩一个空影。
familiar = (at(VIAL, 23, 62, 48, -9) + at(VIAL, 77, 62, 48, 9)
            + p("M9 25Q8 1 32 2L50 14L69 1Q95 2 90 27L77 33L62 24L48 33L30 21L16 34Z"
                "M21 15L27 11L37 16L23 21ZM65 15L76 9L82 17L76 22Z"))
shelter = (p("M46 38Q68 21 94 38L99 52Q76 46 43 54Z")
           + at(VIAL, 23, 55, 76, 14) + at(VIAL, 82, 77, 45, -6)
           + moss("M49 6L83 13L70 30L51 23Z"))
memory = (at(VIAL, 27, 70, 54, -9)
          + plum("M12 35Q24 3 49 21L57 4L61 23L51 36L44 29Q32 15 12 35Z")
          + p("M70 9L95 8L92 24L101 36L99 56L70 60L62 42L74 23ZM80 17L84 16L81 28L93 39L91 48"
              "L75 51L72 39L82 25Z") + moss("M58 74L66 70L73 79L62 86Z"))

ART = {
    "jian": ("尖", sharp), "daiqi": ("带气", bubble), "yan": ("沿", rim), "furuan": ("服软", sticky),
    "gai": ("滑", slick), "gezhe": ("隔着", apart), "daoliu": ("倒流", backflow),
    "tiezhe": ("贴着", copy_half), "qiangsheng": ("抢声", first), "busuan": ("不算", more),
    "ji": ("急", quick), "zhanzhu": ("站住", stand), "she": ("赊", credit),
    "daixiao": ("带小", small), "kongxiang": ("空响", empty), "zhaozhe": ("照着", mirror),
    "xiaosheng": ("小声", hush), "tiantou": ("添头", gain), "men": ("闷", stifled),
    "aishu": ("挨数", second), "duban": ("熬过", endure), "shu": ("熟", familiar),
    "rang": ("让", shelter), "nian": ("念", memory),
}
