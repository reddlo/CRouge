# 规则层（GDScript）

细则 `docs/design/02-combat.md` 的正式实现。对照实现是 `tools/proto/`（Python），两份逐行比日志。

## 入口

```gdscript
Battle.run(me: Dictionary, foe: Dictionary, opts: Dictionary) -> Dictionary     # src/rules/battle.gd
Phrase.item_lines(id: String, tier: int) -> Array      # 卡片的 lines
Phrase.def_lines(def: Dictionary, tier: int) -> Array  # 换过件的现拼定义
PhraseLive.side_cards(side: Dictionary) -> Array       # 一边阵容里每件「现在的样子」：[{cell,id,name,plank,lines,n}]
PhraseLive.preview(now_side, after_side, cell) -> {now, after}   # 换件、套、升档、装衬之前并排两张卡、两个主数
LogRead.names_of(log) -> Dictionary                    # 日志里的「谁」→ 名字；板材写「0:板1」，别拆格号
LogRead.say(log, i, names) -> String                  # 日志第 i 条说成战斗横幅的一句话
```

卡上的数（`PhraseLive`）：用规则层自己把这一边摆上架，按每件身上的加值、百分比、肚子和板材倍率、套娃力道、照做的肚量比算，写的就是它头一块真会落的数；「每捎一晚」这类开场就定的数直接算进去，「那一下」「每杯来水」这类随场上变的照旧写说法。`tests/rules/t_cards.gd` 每件每档真打一场核对（574 件次对得上），也扫全表的卡面、板材和零件表，不许有占位符、开发备注、英文、拍。

- `opts` 认 `line` `nails` `call_ticks` `log`；另外认 `catalog`（换一张物品表）、`end_tick`（提前收场），给自测和模拟台用。
- 结果 `{winner, reason, ticks, pressure, log}`。阵容有错时多一个 `error`（哪一边、哪一格、哪件、错在哪），`winner` 是 −1，不开打，同时 `push_error`。
- 传进来的阵容不会被改。JSON 读进来的浮点会先换成整数。
- 物品表默认读 `data/items/*.json`、`data/blanks.json`、`data/planks/*.json`（有就读），校准系数读 `data/tune.json`（有就读，盖过物品里的 `tune`；不盖 `def`，`def` 是完整定义）。

## 文件

| 文件 | 管什么 |
|---|---|
| `battle.gd` | 入口；上架、邻居、正对面、板材、排队次序 |
| `b_base.gd` | 状态、日志、板上的事（落、挪、掉水、换形、钉、戳气、滚、临时的臂） |
| `b_water.gd` | 灌溢、糊盖敞、挑物品、挑块堆、触发和条件 |
| `b_acts.gd` | 动作解释器（`abil` 的 `do`），断声抢声、潮 |
| `b_core.gd` | 逐拍九步、连锁、数数、收场 |
| `catalog.gd` | 物品表、数据检查、预算公式、编成四档整数、缓存 |
| `board.gd` `types.gd` | 十二堆和压力；物品、口、事件这些小类型 |
| `log_text.gd` | 日志规范文本（第 18 节末） |
| `phrase.gd` | 卡片句子（英文，写法见 docs/design/22-english.md 第 2 节；中文段落是换字前的旧说明） |

加零件：动作加在 `types.gd` 的 `ACTIONS` 末尾和 `b_acts.gd` 的 `run_act`；触发加在 `types.gd` 的 `TRIGGERS`；条件加在 `CONDITIONS` 末尾和 `b_water.gd` 的 `cond_ok`。Python 那份同时补，再跑核对。

## 测试

```
F:/Tools/Godot/Godot_v4.8-stable_win64/Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/rules/run.gd
    [-- --only=quiz,fixtures,errors,speed,cross,phrase]
```

| 段 | 内容 | 结果（2026-12-26） |
|---|---|---|
| quiz | 十道规则题 + 新零件的五道（`tests/rules/quiz_parts.json`，101–105） | 15/15 |
| fixtures | `tests/fixtures/battles/*.json` 14 场，加 `tests/rules/frozen/` 三场（物品定义内嵌成 def，不随物品表变） | 全部一字不差 |
| errors | 7 种坏阵容要报清楚，输入不许被改 | 过 |
| speed | 单线程 headless 不记日志 600 场 | 机器空时每秒 410–430 场；同一台机器同时跑着别的线时 290–380 |
| cross | 2550 场随机对局两份实现逐行比 md5，每个零件、开关至少出场 30 场 | 差错 0 |
| phrase | 物品表每件四档的卡片句子 | 1268 件次 2364 行全在 3 行内，超 22 字 77 行（逐条印在 `src/cli/rules_phrase.gd`） |

整套 18 秒上下。`cross_cases.json` 由 `tools/proto` 下 `py -3 -m heavy.crosscheck` 生成：随机货，四场里三场随机拨上第 19 节全部开关（`flat pct belly plank speed start_water tags nailed split inner calls_need arms money nails call_ticks`），一半铺测试板材，一成多的物品换成现拼的 `def`（A 的口配 B 的底），套着的也有 `def`。对不上的第一场会把 GDScript 日志写到 `.scratch/cross_K.txt`，`py -3 -m heavy.crosscheck --show K` 出原型那份。

速度：水位按需算（`Unit.water` 是带 getter 的属性，记着起点、速率，到哪一拍接满排进雨钟），不再每拍给每件加水；改速率的地方（糊盖敞、加快、用完了、盖着照接雨）调 `rerate`。现拼的 `def` 按「同一份字典」认得过就不再算哈希和检查——调用方别在两场之间原地改同一份 def 字典（键数一样时认不出来）。

速度注意：同一个进程里先跑过大量带日志的对局（几十万个字典），Godot 的分配器变碎，之后不记日志的速度会掉到每秒 210 上下。不是漏（物件数稳定），模拟台批量跑最好不开日志，或者分进程。

## 和原型对不上、以细则为准改了两份的

1. **套着的、照做的不吃加值**（第 4 节）。原型拿「力道是不是 100%」来判断，力道正好 100% 时（带「容」且秒数一样，或葫芦瓢★照做肚量不比自己大的）会吃加值、还记成自己的「上一块」。两份都改成按「是不是在替别人做」判断。14 场样本不受影响。
2. **条件 `dumped`（这一场倒过）原型里从没记过数**，永远不成立。两份都补上：倒一次记一次。现有 69 件没用到。

## 细则没写清、我定的

1. **板材**（第 19 节末段）：
   - 日志写 `边:板k`，k 是它在阵容 `planks` 里排第几（从 1 起）。同一段可以铺几块，用段号会撞。「开场」事件 `x` 带 `cells=0 seg=段`。
   - 排队：格号小的先；同格物品先于板材；再先手方先；同边同格几块板材按阵容次序。
   - 不当邻居、不当正对面，挑物品（`out` `front` `opp_fast` 之类）挑不到它；它自己的 `outs` `ins` 按它的格号算。
   - 板材带「沿」也管它那一段的滚，找沿时物品和板材按上面的次序排，取最里一件。
   - 必须 `rain: none`，否则当场报错。定义从 `def` 来，没有就按 `id` 查物品表。
2. **`def` 的缓存**按内容：内容一样就是同一件（共用「每场几次」的计数口径和原型一致）。照做一件 `def` 物品时按照做者的档次重编那份 `def`。
3. **对换**遇到骑界的二格件：原型先看外头那段，对面空着再看里头那段；细则只说「自己开口那一段」。照原型。
4. **倒**（dump）对象肚里空的时候，「没成：肚里空的」记在被倒的那件名下，不是动手那件。照原型。
5. **卡片 22 个字**不算空格（数字和字母算）。拼法：每个口一行；超三行先把同一触发、条件不同的并成「低着落圆 21；平着落方 16」，再把做的事一样的触发并成「板子放平、己方变低」；一行超长先省掉默认的「正下方」，还长又有空行，就在动作之间拆开，后一半写「随后」。`to` 是这一行第一个动作的对象，后面动作对象不同的写在动作前头。
6. 「每块没花的钱」的 `per_max` 正好是规则本来的上限 20 块时卡片上不写。

## 零件表（`data/parts/*.json`）加的字段

只加不改：`actions` 加了 `card`（卡片短说法）、`unit`（cup/sec/call 换算）、`limit`、`card_neg` `card_own` `card_n`，占位符多了 `{side}` `{ticks}` `{who}`；`triggers` 加了几条 `card`；`conditions` 加了 `short`；`targets` 加了 `per`、`per_max`、`card_items`。各线新零件请照着写 `card`，不写就用 `cn`。

## 要别的线配合

- **统筹**：契约三可以补三句——板材在日志里写 `边:板k`、「开场」带 `seg`；结果出错时有 `error`；`opts` 另认 `catalog` `end_tick`。
- **画面线**：「开场」里 `cells=0` 的是板材，按 `seg` 画在那一段；`s` 是 `边:板k` 的事件是板材做的。
- **功能系统**：板材定义放 `data/planks/*.json`（物品格式，`rain: "none"`，要写 `secs` 和 `cells`，预算按它们算），或者阵容里直接给 `def`。
- **模拟台**：批量跑别开日志；`Battle.run` 的 `opts.catalog` 可以换物品表做实验。
