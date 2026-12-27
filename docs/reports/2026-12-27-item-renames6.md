# 物品改名·第六份（2026-12-27）

照 `docs/design/items/art/batches/renames6.md`（44 件，含后加的冰淇淋、煎蛋、大滚筒）改了 name、thing、闲话；编号、规则、数值不动。`tools/export/renamed.py` 的 SAME 已登记，`--check` 一致，`data/run/renamed.json` 不变。

| 编号 | 原名 | 新名 | 闲话 |
|---|---|---|---|
| qidou | 气兜 | 烟囱 | 冒一口，再冒一口。 |
| dongua | 冬瓜 | 大南瓜 | 让让，它要滚了。 |
| biaqiandai | 瘪钱袋 | 空钱包 | 花光了，一身轻。 |
| zhutong | 竹筒 | 提灯 | 里头亮了，才走夜路。 |
| nixie | 泥鞋 | 泥靴子 | 走一步，甩一坨。 |
| guduping | 鼓肚瓶 | 炸弹 | 可别碰火。 |
| mabu | 抹布 | 鸡毛掸子 | 掸一掸，精神了。 |
| budou | 布兜 | 大围巾 | 一裹全带走。 |
| longti | 笼屉 | 辣椒 | 来一口，劲就上来了。 |
| shiziguan | 石子罐 | 骰子 | 再掷一把。 |
| zhakoudai | 扎口袋 | 大奶酪 | 再放放，更香。 |
| jianghu | 喷筒 | 墨水瓶 | 泼你一身黑。 |
| koowan | 扣碗 | 乌龟壳 | 缩着也不耽误。 |
| songshuiguan | 送水罐 | 火柴 | 还有谁没点着？ |
| suoyi | 竹帘 | 翅膀 | 装上就快。 |
| jielouwan | 接漏碗 | 杯子塔 | 满了就往下流。 |
| qiangtoucao | 墙头草 | 风向标 | 往哪边吹，往哪边转。 |
| xiezi | 楔子 | 剪刀 | 一刀两半。 |
| yulou | 鱼罩 | 刨丝器 | 滚一圈，薄一层。 |
| zhaolingwan | 找零碗 | 金条 | 沉，是真的沉。 |
| huililan | 回礼篮 | 奖杯 | 办成一件，重一分。 |
| miantuan | 面团 | 布丁 | 晃啊晃，粘一嘴。 |
| qianxiazi | 钱匣子 | 珍珠项链 | 再串一颗。 |
| shuizhaban | 水闸板 | 螃蟹钳 | 涨水了，夹一口。 |
| kualan | 饭盒 | 烤鸡 | 再来一块。 |
| madai | 麻袋 | 火钳 | 夹过来吧你。 |
| qiangui | 钱柜 | 大钢琴 | 只砸一次。 |
| huqiangshua | 糊墙刷 | 奶油派 | 你动一下，我扔一个。 |
| qizi | 起子 | 发条钥匙 | 拧两圈，更带劲。 |
| koubei | 回声杯 | 留声机 | 再放一遍。 |
| feishuitong | 肥水桶 | 牛奶罐 | 喝不完，给瘦的。 |
| nipen | 泥盆 | 一盘面条 | 缠上了，慢慢吃。 |
| famianpen | 面缸 | 面粉袋 | 一拍，一脸白。 |
| loushao | 漏勺 | 潜水头盔 | 下去看看，捞点上来。 |
| maoxiantuan | 纺锤 | 棉花糖 | 越绕越大。 |
| roumianpen | 揉面盆 | 陶轮 | 转着转着，就成了。 |
| gaojiaogui | 高脚柜 | 书架 | 塞满了，才不倒。 |
| diaotong | 吊桶 | 木马 | 越摇越来劲。 |
| jian | 蚕茧 | 小树苗 | 再浇两回，就结果。 |
| zhenglong | 双层蒸笼 | 大蛋糕 | 都来一块。 |
| zhaoli | 捞面勺 | 木鸭子 | 掉下去，又浮上来。 |
| fengtiao | 死结 | 冰淇淋 | 冻得张不开嘴。 |
| biegguo | 瘪锅 | 煎蛋 | 趁热，再来一个。 |
| shiniezi | 石碾子 | 大滚筒 | 推不动了，歇会儿。 |

## 别处跟着改的

- 对手的招、搭手说明、台词（`data/foes/`）：珍珠项链、棉花糖、陶轮、一盘面条、烟囱、炸弹、剪刀、空钱包、大南瓜、螃蟹钳、书架、奖杯、牛奶罐、金条、墨水瓶、冰淇淋。招式里四个字的「一盘面条」照文字闸加了「」，那两条招式缩成「「一盘面条」让你正对面的物品减速，你金币越多越久。」（上限 28 字）。
- 台词改写：「大南瓜挂最里头，其余的往外一个挨一个。」「有人让我带句话：泼水盆挂里头，剪刀挨着它。」；死结那三句改成「今晚就一支冰淇淋，够了。」「冰淇淋是我的，婴儿车是我旁边那位的。」「冰淇淋是别人寄在我这儿的。你可别舔。」
- 结局拱里的句子：「大南瓜在拱里一磕，满街的球都滚了一段。」「大滚筒在拱里转，碾过的路面都平了。」
- 路口卡片上挂的两件（`src/view/screens/map.gd`）：榔头、起子 → 榔头、发条钥匙（画按编号取，不受影响）。
- 界面样例、组合说明、测试里的说明和注释跟着换名。

## 没动的

- 木板「楔子板」、配件「楔子底」、木板「抹布板」不是物品，名字不动。
- `tests/rules/reading_test.md`、`tests/view/battle/BLIND.md`、`tests/rules/text_mismatch.md`、`tests/systems/break_lab/` 是当时的记录；`tests/rules/frozen/`、`tests/fixtures/quiz.json`、`tests/rules/quiz_parts.json` 是冻结题；`src/view/common/item_art.gd` 和 `tests/view/battle/gallery.gd` 里是老名字对照，留着。
- `tools/audio/cues.py` 里的「楔子」说的是垫子身上的纹，不是物品。

## 再换两件（12-27）

麦垛改大奶酪，绳套改刨丝器（绳圈容易让人想到上吊）。库里除了物品本身，没有别处用这两个名字；两件已在 `renamed.py` 登记过，表里上面两行已改成新名。
