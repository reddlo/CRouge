# 模拟台

用大量自动对局把物品和系统调到「很多打法都能赢，没有一套通吃」。战斗用 `tools/proto/heavy`（Python 对照实现），这里只管造阵容、成批打、出报告、写 `data/tune.json`。

只用标准库，Python 3.14。同时至多 5 个进程（`--procs`，默认 5，`boot.MAX_PROCS` 封顶），一律低优先级启动。控制台乱码加 `-X utf8`。

```
py -3 -X utf8 tools/sim/sim.py check                     入库检查，不打仗，一秒出报告；有「错」时退出码 1
py -3 -X utf8 tools/sim/sim.py all --days 3,5,8          全部实验跑一遍再出报告（三天约五分钟）
py -3 -X utf8 tools/sim/sim.py run marginal --changed    只量上次量过以后改过的物品（连 tune 一起比）
py -3 -X utf8 tools/sim/sim.py run marginal --since origin/feat/v2   和某个提交比，改过的物品
py -3 -X utf8 tools/sim/sim.py run marginal --items niwanzi,menkan  只量这几件
py -3 -X utf8 tools/sim/sim.py report --days 3,5,8       只把存下的结果写成报告
```

报告写到 `docs/reports/<日期>-<名字>.md`（`--name` 改名字）。中间结果在 `tools/sim/out/`，不进库，删了就重算。

## 步

| 步 | 做什么 | 一天大约 |
|---|---|---|
| `greedy` | 贪心阵容 24 套当底子、12 套当对手，存盘 | 5 秒 |
| `marginal` | 每件放进 12 套底子，每套试至多 3 个同大小的位置，取最合适的那个，和同大小同档白板比胜率；记下最合算的位置 | 30 秒 |
| `evolve` | 每天独立演化 6 轮（每轮 40 套养 16 代），每轮留 4 套 | 30 秒 |
| `strong` | 强阵容的头名对「贪心 + 别的轮次头名」的胜率，逐件换白板掉多少 | 10 秒 |
| `synergy` | 强阵容里挨着的两件，超额联动 | 20 秒 |
| `days` | 随机、贪心、演化三种对手各配 800 场：时长、断数、领先者输 | 10 秒 |
| `carry` | 强阵容终局压力里最大的一件占多少，最贵的挂在哪 | 10 秒 |

## 报告里的每一项和警戒线

警戒线写在 `analyze.py` 的 `LINES`，报告末尾会原样列出。

| 项 | 怎么量 | 警戒线 |
|---|---|---|
| 入库检查 | 格式、零件认不认得、指纹、配额、重名、thing/flavor 画不画得出来、四档编不编得出来 | 「错」必须是 0 |
| 边际胜率 | 换成同大小同档的白板件，胜率差几个百分点 | ±8 |
| 最合算的位置 | 挪位置量；五类：最里那格、近段、中段、梢段、最外那格；每件在 12 套底子里取最常见的一类 | 任何一类不超过按格数应占份额（11/22/33/22/11%）的 1.5 倍 |
| 老出现的物品 | 某天强阵容里出现的比例 | 40% |
| 各族占比 | 强阵容占格 ÷ 池子占格，桥件两族各算一半 | 0.6–1.8 倍 |
| 有效打法数 | 每套强阵容按占格最多的两族贴标签，1 ÷ Σ占比² | 不少于 6 |
| 超额联动 | 两件一起的好处 − 各自单独的好处 | +20 |
| 时长 | 中位 16–24 秒，九成五不超过 34 秒 | |
| 断数率 | 断过数的对局 | 不少于 40% |
| 领先者输 | 第 8–12 秒领先的一方最后输 | 20%–40% |
| 大件撑 | 终局压力里最大一件占比的中位 | 55% |

## 跳过的物品

- 带 `needs` 的：零件还在收编，默认不量（`SIM_WITH_NEEDS=1` 时量）。
- id 跨文件重复的：按 id 建表时后读的会盖掉前一件，物品线改名以前不量、不校准。
- 原型 `ext/` 里和 `heavy/` 重名的零件：以 `heavy` 为准（`boot.py`），报告开头会列出来。

## 文件

| 文件 | 管什么 |
|---|---|
| `boot.py` | 接上原型，处理 ext 撞名，把跳过的物品排出池子 |
| `pool.py` | 读物品、tune、找改过的物品 |
| `gate.py` | 入库检查 |
| `bench.py` | 对局实验，结果存 `out/` |
| `analyze.py` | 把结果算成数，和警戒线比 |
| `report.py` | 写中文报告 |
| `sim.py` | 入口 |
| `tune.py` | 按边际、强阵容、族占格拧 `data/tune.json`（`--only` 只拧几件） |
| `nested.py` | 肚里真的套一件小件再量边际（卡壳、夹层壶这类） |
| `ills.py` / `tune_solo.py` | 只摆一件打当天预制住户；第 3、4 晚超两成的压系数 |
| `smart.py` | 起 Godot 用骨架线的自动玩家（会摆的 BotSmart、随手的 BotBrain）打整局、逐套量住户 |
| `soften.py` / `retier.py` | 第 1、2 晚放软；第 3–8 晚按会摆的玩家重分住户档次（pts_pct） |
| `bot_good.gd` / `bot_vet.gd` | BotGood（定难度的标准玩家，`--fast` 快档）；老手（`--bot vet_<族>`，只买一族） |
| `precise.py` | 边际量准一点：两批贪心底子合起来，单天误差约 ±4 |
| `star_tune.py` / `tiers.py` | 改物品的 star.tune（3、4 级）；量升一档多赢几成 |
| `slope.py` / `rank_foes.py` | 难度坡度：拿陪衬、乘份额；难度档 1–3 的 by_rank |
| `trial_table.py` / `fights.py` / `slow_items.py` | 整局结果出表：每晚输率、时长、没动过的物品、剩余金币 |

## 整局怎么量（各线统一）

```
py -3 -X utf8 tools/sim/smart.py run --runs 100 --seed 901 --bot good --fast --detail --tag <前缀>_<名字>_good
py -3 -X utf8 tools/sim/smart.py run --runs 100 --seed 901 --bot random --detail --tag <前缀>_<名字>_random
py -3 -X utf8 tools/sim/smart.py run --runs 100 --seed 901 --bot vet_滚 --detail --tag <前缀>_<名字>_vet
py -3 -X utf8 tools/sim/trial_table.py <前缀> <名字> random,vet,good
```

难度 0、每晚的对手按局号轮换 data/foes 那一天的一套（`--game-foes` 改成游戏自己挑）；5 个低优先级进程。
会摆的用 BotGood 快档（一局约 55 秒）；BotSmart（src/cli）比它弱一截，过第八晚差三十来点，别混着比。
100 局每晚输率误差约 ±10 点，40 局约 ±15 点。

## 难度档（by_rank）

`data/foes/d<天>.json` 每套可写 `by_rank {"1","2","3"}`，各是 `{pts_pct, items}`；游戏在这一局难度档 1–3 时用它，
第 4 档起照第 3 档，没写的照 `items`（`RunFoes.rank_items`，测试 `tests/run/t_rank_foes.gd`）。

- 改：`py -3 -X utf8 tools/sim/rank_foes.py out/d3.s0 … out/d8.s0`。`out/d<天>.s0` 是改坡度前的旧阵容
  （测试用的副本在 `tests/fixtures/foes_old/`）。第 3–5 晚往旧阵容插 FRAC（50%/80%/100%），第 6–8 晚每档份额多 STEP_68（12%）。
  花招件不拿、不跨★线；招和话只在第 0 档写一份。改完跑 tests/run。
- 量：`smart.py run … --bot good --fast --foe-rank <档> --tag rk_r<档>_good`，再 `trial_table.py rk r<档> good`。
- 2026-12-27 的数（会摆的各 40 局，过第八晚）：第 0 档 62%、第 1 档 52%、第 2 档 52%、第 3 档 28%；
  第 3–7 晚平均输 0.53、0.75、1.50、1.93 晚。第 6–8 晚对手多数已是 4 级，份额再加涨不上去。
