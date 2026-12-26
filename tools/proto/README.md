# 战斗原型

《沉的那头》压一晚的 Python 对照实现。规则出处是 `docs/design/02-combat.md`，代码注释里的 §n 就是那份的节号。以后 GDScript 规则层写出来，拿它逐行比日志。

只用标准库（演化、统计也没用 numpy），Python 3.14。

```
py -3 run.py                 自测：十道规则题、400 场日志重放、左右对调、物品入库检查
py -3 run.py story --day 4 --seed 12        随机两套阵容打一场，念成人话
py -3 run.py story --day 4 --seed 12 --raw  同一场的规范日志，给另一份实现逐行比
py -3 run.py exp days        细则第 20 节里的表都是 exp 跑出来的，名字见下
py -3 run.py tune margin     批量校准，只改 items.json 里的 tune
```

控制台如果出乱码，加 `-X utf8`。

## 文件

| 文件 | 管什么 | 细则 |
|---|---|---|
| `data/rules.json` | 战斗常数，全整数 | 全篇 |
| `data/prices.json` | 预算公式的常数和单价 | 4、20 |
| `data/items.json` | 69 件样品，一行一件。只写预算怎么分，数字由公式算 | |
| `data/blanks.json` | 三件白板，当尺子用 | |
| `data/quiz.json` | 十道规则题和手算的答案 | 21 |
| `data/evolved.json` | 演化出来的强阵容，`exp evolve` 写，别的实验读 | 20 |
| `heavy/engine.py` | 逐拍主循环、连锁、数数、水面、收场 | 2、7、12–16 |
| `heavy/plank.py` | 板上的事：落、挪、掉水、滚、钉、戳气、临时的臂 | 5、8、10、12 |
| `heavy/water.py` | 灌与溢、糊盖敞、记水位 | 6、9 |
| `heavy/board.py` | 十二堆、净分量、压力 | 5、7、8 |
| `heavy/units.py` | 物品上架、开口、邻居、正对面、速率 | 3、6、19 |
| `heavy/actions.py` `triggers.py` `targets.py` | 动作、触发和条件、挑目标。加零件只动这三个 | 11、12 |
| `heavy/formula.py` | 预算换算成四档整数 | 4 |
| `heavy/log.py` `replay.py` `story.py` | 日志格式、只读日志重放、念成人话 | 18 |
| `heavy/lineups.py` `lab.py` `experiments.py` `tune.py` | 造阵容、批量对打、出表、校准。这里才有随机数 | 20 |
| `heavy/quiz.py` `lint.py` `selftest.py` | 自测 | 21 |

依赖是单向的：`rules → board → targets/triggers → actions → plank/water → engine → lab → experiments/tune`。引擎不认识实验台，实验台不改规则。

## 实验

| 名字 | 回答什么 |
|---|---|
| `days` | 各天时长、断数、领先者输的比例，三种对手各一行 |
| `evolve` | 每天独立演化六轮，写进 `data/evolved.json` |
| `autopsy` | 强阵容逐件换成白板，看它靠谁 |
| `carry` | 终局压力有多少来自同一件，把钱摊平会怎样 |
| `big` `big_share` `no_big` | 大件占不占便宜：白板对打、强阵容里的占比、不许用大件还打不打得过 |
| `families` | 单族专精循环赛，漏 0 和漏两成各一遍，看溢强不强 |
| `order` | 同一批货只换摆法差多少 |
| `nails` | 第八晚的钉子 |
| `crowd` | 一秒响几下、同一拍挤几件 |
| `nested` | 套一件小的值多少 |
| `margin` | 单件换成同大小白板差多少 |

多数能加 `--days 3,5`。`autopsy` `carry` `big_share` `nails` 和 `days` 的演化那行要先跑过 `evolve`。最多开 8 个进程。整套跑一遍四十分钟上下，`evolve` 和 `days` 各占七八分钟，`families` `no_big` 各四五分钟，别的都在三分钟以内。

`tune margin` 和 `tune evolve` 轮着用：前者把放哪儿都弱的抬起来，后者把专门配起来太凶的压下去。只用前一个会把条件苛刻的物品抬到专精阵容里爆炸，我们踩过，细则第 20 节有记。

## 给另一份实现的人

1. 先过 `data/quiz.json`。题里物品的数写死，跟校准无关。
2. 再拿 `run.py story --raw` 的输出逐行比。第一行不一样的地方就是分歧点，之后的都别看。
3. 常见的岔路：除法一律向下取整；速率先加后乘再除；水每走一步取整一次；同一拍灌满的下一拍才响；姿态一拍只看一次；滚在雨前面。
4. 物品数字由 `formula.py` 从整数算出来，乘完再除，中间不取整的地方照抄，不要自己加取整。

## 和 GDScript 核对

`py -3 -m heavy.crosscheck` 生成 `tests/rules/cross_cases.json`（2400 场随机对局，带全部开关、板材和现拼的 def），GDScript 那边 `tests/rules/run.gd` 逐场比规范日志的 md5。`--show K` 打印第 K 场的原型日志。

各线试做的新零件放 `ext/<线名>.py`，加载时自动读进来，见 `heavy/ext.py`。

## 没做的

白天的钱和日子，用 `lineups.context()` 里的估值顶着；★ 做了战斗里的部分，「每天头一次重看免费」这类只写了字。
