"""每段板只留一道主刻口。先取表中物件或动势，再在断茬上刻它实际动的那一手。"""

from pressmarks import (AIR, ARROW, BALL, BIND, DROP, FLOOD, HAMMER, LID, LIP, LOOP,
                        NAIL, PUSH, SOFT, SPRAY, SQUARE, THUD, at, p, plum, wet, white)
from wood import plate


# 上大下小，头重脚轻。绊子钉蹭着滚动的球。齐平的板用三道齐高的铁齿。
heavy_head = (at(SQUARE, 57, 25, 60, 12) + p("M11 41L57 62L40 83L70 86L66 99L8 95L27 71L2 57Z"))
trip = (at(BALL, 28, 67, 54) + at(NAIL, 73, 36, 62, 12)
        + p("M64 93L66 73L50 80L61 59L66 65L90 50L88 69L105 76L93 87Z"))
iron = (p("M1 21L100 16L96 81L3 86Z")
        + white("M18 35L30 34L32 74L17 71ZM42 33L56 32L57 70L44 68ZM69 31L82 28L84 65L70 66Z"))
gourd = (p("M34 33Q21 4 53 7L59 -7L71 -4L65 10Q87 20 68 38L83 49Q105 89 60 96Q21 104 21 69Q16 53 38 41Z")
         + white("M31 39L70 31L70 42L37 48ZM32 73Q36 55 50 59L39 81Z")
         + at(ARROW, -1, 42, 41, 90))
drift = (at(FLOOD, 52, 76, 108, -5) + at(SQUARE, 59, 35, 44, 17)
         + p("M1 9L57 4L38 19L12 22ZM-2 37L25 33L30 44L4 50Z"))
drag = (p("M51 5L82 6L67 57L98 74L92 94L27 87L30 71L45 58Z") + at(BIND, 59, 47, 52, 11)
        + p("M55 46L50 63L3 68L0 49Z") + white("M12 54L43 52L34 58L14 61Z"))
# 烧饼刚翻过平锅。包袱角只有皮，空心留纸；拍的是桌沿，震下的东西照敲算。
cake = (p("M-2 59L60 55L114 46L111 62L70 69L51 90L14 90Z")
        + p("M12 37Q1 10 37 0Q63 -2 63 15Q61 32 12 37Z") + white("M23 24L48 6L39 19Z")
        + p("M65 2L82 10L79 24L68 37L71 17Z"))
wrap = (p("M3 39L33 21L17 2L47 14L64 0L83 19L69 27L100 44L86 89L18 96Z")
        + white("M12 48L37 33L45 48L29 61L66 43L86 51L76 77L44 71L23 81Z")
        + plum("M26 42L64 26L74 40L36 56Z"))
table = (p("M1 51L99 46L95 60L84 63L82 96L68 94L68 64L28 67L24 99L10 98L13 64L1 66Z")
         + at(PUSH, 51, 19, 60, -9) + p("M2 24L18 27L24 40L9 37ZM81 35L98 17L98 34Z"))
splash = at(SPRAY, 50, 62, 100) + at(BALL, 46, 19, 43)
bolt = (p("M10 3L32 3L29 99L8 89ZM62 7L89 1L94 90L62 92Z")
        + white("M4 37L96 30L98 65L4 72Z")
        + p("M0 44L91 38L100 55L3 65Z") + p("M44 27L55 25L58 52L43 54Z"))
ruts = (p("M0 95L32 5L48 6L29 96ZM60 97L57 6L74 6L91 95Z")
        + white("M7 66L40 54L37 64L2 76ZM53 34L84 19L85 31L60 44ZM61 79L93 65L95 75L57 89Z")
        + at(BALL, 48, 42, 27))

ONE = {
    "kanban": ("头重脚轻", heavy_head, ""), "dingjiaoban": ("绊子钉", trip, ""),
    "pingban": ("铁板一块", iron, ""), "qiyanban": ("按下葫芦", gourd, "气"),
    "jinban": ("跟水走", drift, "推"), "poban": ("拖后腿", drag, "推"),
    "fanban": ("翻烧饼", cake, "变"), "baofupi": ("包袱皮", wrap, ""),
    "zhenban": ("拍桌子", table, "敲"), "jianban": ("扑通一声", splash, "水"),
    "shuanban": ("上闩", bolt, "钉"), "caoban": ("旧车辙", ruts, "变"),
}


# 陷坑张开，两边一高一低。弹弓兜圆，找零掉的是小方块。吃过一堑的板头重新打桩。
pit = (p("M0 18L35 20L32 38L19 37L24 82L77 78L81 25L67 24L66 8L103 5L96 98L3 101Z")
       + at(BALL, 51, 52, 43) + p("M32 69L44 92L24 92ZM55 85L68 66L77 92Z"))
sling = (p("M8 12L27 20L28 41L55 49L65 71L48 94L30 85L34 65L7 53Z")
         + p("M15 12L52 1L95 32L82 40L48 16L21 24Z") + p("M15 51L26 39L90 28L96 41L34 56Z")
         + at(BALL, 85, 36, 35))
change = (p("M1 13L69 5L81 31L10 50Z") + white("M22 21L58 17L63 24L26 33Z")
          + at(SQUARE, 75, 58, 31, 19) + at(SQUARE, 35, 82, 33, -8))
trench = (p("M0 21L38 31L26 56L36 97L5 91ZM66 47L99 34L98 96L59 99Z")
          + at(NAIL, 74, 23, 52, -12) + at(DROP, 46, 67, 26))
backwash = (p("M1 70Q6 5 62 7L56 0L99 27L60 63L62 43Q37 41 35 66L47 78L21 92Z")
            + at(FLOOD, 56, 87, 86))
boot = (p("M4 17L34 16L27 67L84 71L100 90L95 100L3 97Z")
        + white("M11 31L30 28L27 40L9 42ZM32 87L87 81L88 90Z")
        + p("M52 10L83 4L102 30L83 50L46 43L38 20ZM62 17L75 13L58 31Z")
        + p("M45 67L40 49L66 65L81 53L88 74Z"))
rack = (p("M2 28L98 21L98 34L5 41ZM3 65L95 59L96 78L3 82Z")
        + p("M3 6L16 1L19 99L0 96ZM81 5L97 0L99 99L84 94Z")
        + at(SQUARE, 34, 12, 24) + at(SQUARE, 64, 10, 22) + at(BALL, 47, 52, 19))
stretch = (p("M2 80L20 85L30 31L50 30L75 72L91 67L96 91L62 95L43 59L38 97L4 103Z")
           + p("M-6 13L14 4L25 35L0 26ZM41 -2L56 1L44 25ZM67 26L94 8L98 25L77 34Z"))
see = (p("M0 68L99 23L103 38L7 84ZM48 59L77 93L26 98Z")
       + at(SQUARE, 19, 40, 32, -20) + at(BALL, 76, 10, 24))
puff = (p("M2 47L19 27L26 50L50 18L41 47L74 23L68 45L97 39L83 61L12 65Z")
        + at(AIR, 47, 87, 100) + at(ARROW, 38, 7, 32, -75))
fasten = (p("M4 73L91 58L99 84L10 98Z") + at(NAIL, 42, 28, 76, -18)
          + white("M55 76L85 70L70 79Z"))
wallop = (p("M1 19L29 5L92 45L95 62L77 60L11 40Z")
          + white("M17 20L32 17L57 38Z") + at(THUD, 30, 73, 52))

TWO = {
    "xianban": ("陷坑", pit, "敲"), "tanban": ("弹弓", sling, "推"),
    "buban": ("找零", change, "方"), "shiban": ("吃一堑", trench, ""),
    "langban": ("回头浪", backwash, "推"), "zhuangban": ("搬石砸脚", boot, "劈"),
    "niuban": ("晾坯架", rack, ""), "qingban": ("伸懒腰", stretch, ""),
    "taiban": ("跷跷板", see, "推"), "tiaoban": ("不服气", puff, ""),
    "xiangban": ("板上钉钉", fasten, "水"), "chuiban": ("当头一棒", wallop, "劈"),
}

# 破泡漏下方块。门扇吃水拱起，面杖擀软方块。起床时气把整个床底托高。
leak = (at(AIR, 53, 22, 103) + white("M34 26L69 29L57 71L42 59Z")
        + p("M4 46L19 49L15 78ZM87 48L100 54L88 78Z") + at(SQUARE, 52, 79, 38, 9))
door = (p("M7 92L5 6L86 1L96 89L80 84L73 17L20 21L24 87Z")
        + p("M28 24L68 17Q82 37 69 74L29 83ZM55 42L68 41L66 53L54 52Z")
        + at(FLOOD, 51, 91, 98))
pin = (p("M1 59L23 46L19 36L62 11L71 19L94 4L102 18L79 31L85 44L37 69L30 59L10 75Z")
       + white("M30 42L62 26L64 36L40 48Z") + at(SOFT, 65, 86, 67))
bed = (p("M-3 -2L12 -4L15 33L84 32L86 4L98 6L100 76L85 74L83 54L16 54L16 78L3 80Z")
       + p("M19 28Q17 8 35 8L50 14L48 27Z") + at(AIR, 54, 79, 70))
save_water = (p("M6 44L24 46L31 82L82 78L82 47L98 42L96 93L17 99Z")
              + at(DROP, 54, 48, 53) + p("M11 35Q9 1 51 0L51 14Q25 13 26 34Z"
                                        "M68 14L66 -8L95 7L88 35Z"))
hungry = (p("M4 50L30 73L83 42L101 53L76 95L32 95Z")
          + p("M24 41Q31 12 65 21L68 5L86 13L77 27Q90 52 53 66L60 51L73 41L58 35Z")
          + at(DROP, 15, 13, 28))
root = (at(NAIL, 40, 23, 64, 24)
        + p("M25 43L42 48L37 59L82 38L99 47L70 55L62 66L92 81L85 96L56 77L35 74L28 100"
            "L13 96L22 73L-5 82L-2 65L20 60Z"))
batter = (at(SQUARE, 38, 31, 58, 12)
          + white("M8 29L60 18L81 29L70 65L-2 64Z")
          + p("M2 44L51 28L88 38L94 59L77 71L70 47L60 69L46 98L36 78L42 53L23 57L15 79L2 66Z"))
swap_post = (p("M3 9L93 5L98 24L12 31ZM8 33L31 34L25 100L12 98ZM82 36L98 41L74 101L60 95Z")
             + at(ARROW, 53, 44, 41) + at(ARROW, 47, 71, 42, 180))
slide = (p("M1 89L2 14L39 8Q54 76 102 68L99 94Q43 91 27 28L16 29L16 98Z")
         + p("M9 45L34 42L39 52L8 58ZM5 71L35 69L36 79L7 84Z") + at(SQUARE, 75, 22, 31, -22))
gather = (at(BALL, 50, 21, 39) + at(BALL, 28, 58, 40) + at(BALL, 72, 58, 40)
          + p("M-1 59L20 80L51 87L88 74L100 48L99 81L65 98L24 96L0 81Z"))
pebbles = (p("M3 65Q15 42 32 45L41 59L37 71L14 86L4 80ZM38 89Q50 65 82 61L99 73L86 91L55 96Z")
           + at(BALL, 64, 29, 49))

THREE = {
    "poqiban": ("一漏全漏", leak, ""), "chaoban": ("胀住的门", door, "钉"),
    "yaban": ("擀面杖", pin, "变"), "kaimenban": ("起床气", bed, ""),
    "jieshuiban": ("肥水不外流", save_water, ""), "yicaoban": ("馋醒了", hungry, ""),
    "dingban": ("落地生根", root, ""), "hupiban": ("裹层面糊", batter, "变"),
    "chengban": ("偷梁换柱", swap_post, ""), "xiepoban": ("滑梯", slide, "推"),
    "shouban": ("抱团", gather, ""), "luoban": ("鹅卵石", pebbles, "变"),
}


# 船靠掌推，球靠钩留。车轮顶开半扇墙，长耙把靠水的圆往回搂。
boat = (p("M0 49L48 54L102 42L74 76L24 77ZM36 4L50 1L53 51L41 53Z")
        + p("M56 7L83 40L58 43Z") + at(FLOOD, 46, 90, 86))
hook = (p("M59 2L103 4L98 16L90 16L90 66Q90 105 40 95L12 77L1 48L34 62L23 68Q50 90 71 65"
          "L73 18L58 16Z") + at(BALL, 45, 42, 46))
crash = (at(BALL, 28, 66, 56) + p("M49 5L99 4L94 96L68 95L81 52L64 41L81 19L48 36Z")
         + p("M2 16L32 26L23 32L2 28ZM8 1L32 4L41 17L16 11Z"))
rake = (p("M9 11L18 1L62 44L88 25L96 37L40 81L28 69L47 54Z")
        + p("M35 75L44 66L64 88L50 96ZM53 61L62 53L82 72L70 84ZM73 45L86 38L99 55L91 69Z")
        + at(BALL, 12, 83, 32))
pot = (p("M2 46L10 50L15 30L86 36L85 48L99 45L98 58L86 63L75 94L23 92L14 61L1 61Z")
       + white("M22 46L73 47L68 74L37 80L24 73Z") + p("M30 61L74 -1L90 5L52 57L72 61L39 72Z"))
ram = (p("M2 64L98 49L90 81L6 90ZM30 2L45 8L57 59L41 68ZM62 6L75 1L81 57L66 68Z")
       + p("M3 20L95 1L93 15L8 36Z") + p("M10 93L38 89L65 95L93 85L77 104L27 100Z"))
oil = (p("M1 42L13 9L62 26L65 73L12 87ZM13 45L24 26L44 36L48 53L19 64Z")
       + p("M47 29L64 3L97 17L97 33L71 24L59 45Z") + at(DROP, 89, 68, 44))
sigh = (at(AIR, 31, 72, 67) + p("M25 54Q11 10 56 27Q88 38 83 6L96 9Q102 59 58 44L43 38Q29 36 38 51Z"
                                 "M42 13L48 3L70 6L72 21ZM58 64L98 51L90 69L50 76Z"))
gap = (p("M0 13L32 7L43 32L80 14L102 22L74 51L38 43L21 57L4 45Z"
         "M3 84L29 61L49 80L72 63L100 53L93 83L50 100Z") + at(SQUARE, 58, 57, 19, -15))
sweet = (p("M28 33L1 12L4 49L24 46ZM75 53L99 46L92 88L67 70Z") + at(BALL, 49, 47, 52)
         + p("M25 68Q41 55 60 68L61 94L50 98L46 79L27 87Z") + at(DROP, 79, 11, 29))
saw = (p("M0 63L65 8L76 23L87 16L103 37L75 61L64 45L57 58L47 57L47 73L33 70L32 85L19 79L6 92Z"
         "M74 30L82 25L91 36L82 43Z") + p("M48 99L73 68L82 77L67 98Z"))
anvil = (p("M1 52L95 49L86 64L70 68L63 81L83 92L31 99L37 74L13 69Z")
         + at(HAMMER, 40, 21, 53, -42) + p("M67 36L86 21L85 40Z"))

FOUR = {
    "dangban": ("顺水推舟", boat, "推"), "zhuaban": ("来了就别走", hook, ""),
    "songban": ("车过墙裂", crash, "劈"), "liuban": ("往回扒拉", rake, "推"),
    "guaban": ("刮锅底", pot, "敲"), "dunban": ("打夯号子", ram, "变"),
    "youban": ("抹油溜", oil, "变"), "ganban": ("叹口气", sigh, "尖"),
    "chenban": ("贪嘴缝", gap, ""), "huichaoban": ("受潮的糖球", sweet, "变"),
    "fengban": ("锯短一截", saw, ""), "zhenyuban": ("趁热打铁", anvil, ""),
}

# 草堵在缝里，开闸木拔起带两股水。鸡毛只留几道宽豁。锅盖的口朝上扬。
grass = (p("M1 64L42 59L32 71L32 97L4 95ZM66 62L99 60L99 98L47 98Z")
         + p("M41 68Q39 34 1 19L26 16L46 43L38 -3L57 6L58 43L79 17L107 12Q75 36 57 78Z"))
gate = (p("M1 3L13 6L18 79L1 81ZM84 1L99 3L96 77L82 76Z")
        + p("M19 25L39 24L41 5L58 5L59 23L79 20L77 51L18 58Z")
        + p("M7 91Q41 76 38 61L52 59Q51 91 14 100ZM59 61L68 59Q73 79 98 88L89 98Q60 86 59 61Z"))
ooze = (p("M0 68L32 62L39 94L0 99ZM67 64L99 56L96 95L53 96Z")
        + p("M38 80L30 31L16 55L1 46L19 8L56 11L90 1L98 38L84 52L69 25L58 82Z"))
duster = (p("M0 89L30 52L42 61L15 103Z")
          + p("M21 50L9 21L28 26L42 1L51 13L73 -1L82 11L107 5L87 31L95 43L52 48"
              "L70 56L32 71Z") + white("M21 57L65 20L47 43ZM37 34L30 19L43 25Z"))
steam = (p("M1 59L98 54L81 88L63 96L23 91Z") + at(LID, 35, 21, 74, -29)
         + at(LOOP, 28, 9, 26, -29) + p("M37 50L47 28L53 48ZM65 44L77 2L92 27L77 49Z"))
quilt = (at(BALL, 32, 19, 36) + at(SQUARE, 75, 22, 33, 9)
         + p("M0 31L48 45L86 34L100 85L16 96Z") + white("M18 51L67 63L88 47L87 66L61 79L22 66Z")
         + p("M82 34L102 18L91 51Z"))
follow = (at(BALL, 74, 22, 53) + at(BALL, 35, 55, 38) + at(BALL, 12, 86, 24)
          + p("M48 3L32 17L27 4ZM84 56L102 56L93 68L67 74L63 95L45 98L53 69Z"))
fence = (p("M4 20L19 6L28 12L24 95L8 100ZM67 28L80 12L93 27L95 91L79 98Z")
         + p("M0 34L99 40L99 53L2 48ZM1 85L63 63L96 58L99 71L6 100Z")
         + at(BIND, 50, 48, 58, -22))
egg = (p("M17 69Q4 35 40 6Q63 -6 77 38L68 54L52 43L43 61L34 54Z")
       + p("M7 78L36 63L55 77L78 64L99 90L49 99L2 89Z")
       + white("M32 33L51 17L43 31L44 42Z") + p("M84 2Q67 17 92 30L89 45Q107 22 94 17L99 3Z"))
chock = (at(BALL, 36, 30, 65) + p("M-1 86L33 81L83 49L99 95L1 99Z")
         + white("M63 83L80 66L83 80Z"))
borrow = (p("M3 17L44 8L47 46L16 53ZM58 47L98 41L89 97L50 93Z")
          + white("M65 58L86 54L79 85L61 82Z")
          + wet("M25 31L48 27L67 38L67 60L85 61L78 83L63 83L57 45L28 46Z")
          + p("M25 56L38 54L36 73L48 68L31 92L11 75L24 75Z"))
paste = (p("M2 20L32 6L56 16L87 9L102 28L91 49L61 37L55 68L43 79L36 62L36 35L23 54L8 49Z")
         + at(LIP, 55, 90, 91))

FIVE = {
    "diaoban": ("堵缝草", grass, "水"), "tuoban": ("开闸木", gate, "水"),
    "kongban": ("冒浆缝", ooze, "软"), "qiaoban": ("鸡毛掸子", duster, "敲"),
    "xiehuban": ("揭锅气", steam, ""), "jiban": ("挤被窝", quilt, ""),
    "lunban": ("跟屁虫", follow, ""), "weiban": ("亡羊补牢", fence, "推"),
    "fanpuban": ("臭鸡蛋", egg, "变"), "jiaodiban": ("塞轮石", chock, "钉"),
    "chouban": ("先放我这儿", borrow, "水"), "mianban": ("糊口泥", paste, ""),
}


# 扣帽、掀被。木头续一截用真榫眼。账本只画夹进去的一块，不在纸上写字。
hat = (p("M1 61L15 55L26 8L64 4L83 48L98 50L101 68L13 77Z")
       + white("M20 46L79 37L80 46L18 57Z") + at(LIP, 48, 88, 64))
fling = (p("M5 40L52 49L89 7L97 55L65 82L16 97Z")
         + white("M16 55L55 64L90 27L78 57L55 80L22 74Z")
         + p("M6 28L22 -1L43 12L29 15L38 42L25 36L18 22Z"))
splice = (p("M0 28L47 17L53 35L39 39L46 60L59 59L65 83L9 89Z")
          + p("M60 13L92 2L101 70L74 77L67 52L52 54L49 43L69 39Z") + at(ARROW, 22, 7, 41))
ledger = (p("M1 13L46 4L53 17L94 9L98 88L57 98L43 88L4 95Z")
          + white("M12 24L39 16L43 72L16 78ZM58 25L83 20L84 75L61 82Z")
          + at(SQUARE, 30, 38, 18, -9) + p("M62 14L76 13L81 58L68 44Z"))
tar = (at(BALL, 32, 38, 63) + p("M0 65L23 75L45 75L63 51L94 37L85 80L60 98L10 93Z")
       + white("M25 80L60 81L83 61L63 90L36 86Z") + p("M64 21L74 1L88 7L77 31ZM82 39L99 14L104 29Z"))
tree = (p("M12 96L18 77L37 57Q11 54 17 33L39 21Q43 2 71 5L85 23Q109 32 88 54L60 51L48 71"
          "L37 87L58 99Z") + white("M39 36L81 19L65 36Z") + p("M-2 5L31 6L21 14L-2 16ZM1 24L16 24L8 32Z"))
melon = (p("M2 53Q2 14 39 9L35 44L53 54L37 91Q2 86 2 53Z"
           "M59 6Q96 10 97 53Q95 91 58 94L71 50L54 38Z")
         + white("M9 56Q12 25 28 25L20 58L28 75ZM72 17Q101 45 74 79Q86 38 72 17Z"))
wall = (p("M64 3L94 8L100 92L66 99Z") + white("M63 28L99 25L98 35L65 39ZM65 64L96 60L98 67L66 73Z")
        + at(BALL, 35, 62, 51) + p("M1 17L27 19L20 29L1 28ZM41 17L57 5L58 36Z"))
barrier = (p("M2 83L37 81L36 57L64 57L66 29L86 25L84 4L98 1L98 95L1 99Z")
           + at(BALL, 29, 26, 48) + white("M54 69L71 63L63 82L41 89Z"))
crouch = (p("M9 42L84 39L94 66L64 82L94 86L95 98L18 97L11 84L43 68L6 62Z")
          + p("M6 16L27 5L33 36ZM42 3L61 7L52 30ZM69 28L89 7L101 21Z"))
stir = (p("M3 59Q42 38 97 49L78 90L41 99L12 82Z") + p("M41 60L72 3L87 7L64 57Z")
        + white("M19 66Q69 38 82 60L71 79L38 80L49 70L63 71L66 61Z") + at(BALL, 17, 25, 35))
bull = (p("M4 6L20 40L43 25L56 27L78 40L93 3L99 39L81 61L69 53L57 89L38 97L23 55L10 61L0 36Z")
        + white("M28 42L42 50L47 90L35 72Z"))

SIX = {
    "gaiban": ("扣帽子", hat, "盖"), "qiaoqiban": ("掀被子", fling, ""),
    "gangban": ("续一截", splice, ""), "sheban": ("我记着呢", ledger, "方"),
    "zhanban": ("粘泥坑", tar, "变"), "zaban": ("树大招风", tree, "敲"),
    "liegeban": ("磕西瓜", melon, "劈"), "qiangban": ("迎面墙", wall, "变"),
    "bianban": ("最后一道坎", barrier, "变"), "tuban": ("吓蹲了", crouch, "方"),
    "youniban": ("和稀泥", stir, "变"), "dingtouban": ("顶牛", bull, "推"),
}


# 气从瘪垫中间跑掉，死胡同只留进路。方尺、矮凳、搓丸子，板缝漏气时肚里有水。
cushion = (p("M2 19L15 5L32 28L67 37L89 13L102 28L92 52L99 71L89 89L70 76L28 84L10 94L0 78L10 52Z")
           + white("M11 36L49 50L92 32L77 53L40 65L18 55Z"))
flat = (at(AIR, 58, 67, 90, 28) + white("M42 29L64 43L45 59L35 49Z")
        + p("M41 41L16 41L1 23L24 24ZM57 31L39 16L48 0L59 15ZM75 42L80 13L99 17Z"))
dead = (p("M1 96L2 3L100 4L94 99L77 94L81 22L20 23L22 95Z")
        + at(BALL, 50, 48, 40) + p("M42 72L53 75L57 100L46 95Z"))
even = (at(ARROW, 51, 22, 89) + at(ARROW, 50, 80, 88, 180)
        + white("M1 37L96 35L93 61L1 66Z") + at(SQUARE, 22, 50, 28) + at(BALL, 78, 47, 28))
rule = (p("M5 4L24 8L17 75L101 73L96 92L0 97Z")
        + white("M13 21L29 18L28 29L10 30ZM10 40L26 39L24 52L9 51ZM29 72L40 71L40 86L29 88Z"
                "M61 72L71 73L70 84L61 87Z") + at(SQUARE, 62, 31, 47, 10))
stool = (p("M0 30L98 23L99 45L82 49L94 94L75 96L65 50L36 51L26 99L5 96L20 50L2 49Z")
         + at(DROP, 52, 4, 37) + p("M24 62L71 59L74 69L23 73Z"))
mud = (at(SQUARE, 27, 23, 42, 10) + at(BALL, 82, 45, 41)
       + at(SOFT, 46, 71, 100) + p("M6 42L13 53L24 40L30 61L11 63Z"))
roll = (at(BALL, 46, 47, 54) + at(ARROW, 45, 9, 64, -9)
        + at(ARROW, 57, 85, 69, 168) + p("M5 29L14 32L11 67L0 52ZM80 29L96 26L93 62L85 69Z"))
out = (p("M0 5L45 9L45 25L18 23L13 92L0 99ZM24 32L55 42L61 95L26 87Z")
       + at(ARROW, 78, 56, 53) + white("M37 54L46 52L46 63L36 66Z"))
bubbles = (p("M0 51L21 55L30 72L74 78L91 49L102 55L92 97L8 96Z")
           + p("M30 22Q33 -5 59 6Q80 26 56 41Q31 45 30 22ZM41 22Q41 12 51 13Q60 14 59 23Q58 32 50 32Q41 32 41 22Z"
               "M6 23Q20 13 27 30Q25 48 6 40ZM67 42Q94 22 91 49Q83 67 69 58Z"))
rag = (p("M3 65L35 6L94 16L82 43L101 58L78 91L32 72L15 88Z")
       + white("M17 59L37 20L65 25L46 32L28 63ZM56 63L87 53L77 69Z")
       + p("M0 98L33 85L81 99L29 99Z"))
mat = (p("M2 27L50 1L97 27L89 84L41 99L5 81Z")
       + white("M9 41L44 20L79 34L69 40L47 33L13 51ZM14 68L53 45L59 56L21 77ZM35 81L64 65L69 75L45 87Z")
       + at(DROP, 84, 71, 48))

SEVEN = {
    "ganzhaban": ("瘪坐垫", cushion, "气"), "louqiban": ("泄了气", flat, "尖"),
    "zuban": ("死胡同", dead, "钉"), "fenban": ("两清", even, ""),
    "hanban": ("立规矩", rule, "变"), "pingdiban": ("坐得住", stool, ""),
    "ruanban": ("烂泥塘", mud, "变"), "shuaban": ("搓汤圆", roll, "变"),
    "geban": ("送客", out, "推"), "xianyuban": ("冒泡沟", bubbles, "软"),
    "caban": ("抹布头", rag, ""), "tuoshuiban": ("吸饱的草席", mat, ""),
}

ENGRAVINGS = {**ONE, **TWO, **THREE, **FOUR, **FIVE, **SIX, **SEVEN}
ART = plate(ENGRAVINGS)
