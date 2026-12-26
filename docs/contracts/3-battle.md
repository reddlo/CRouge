# 契约三：一场战斗的输入和结果

规则在 `02-combat.md`。引擎只有一个入口，纯函数，不碰任何节点：

```gdscript
# src/rules/battle.gd   class_name Battle
static func run(me: Dictionary, foe: Dictionary, opts: Dictionary) -> Dictionary
```

`opts`：`line` 离水值，`nails`，`call_ticks`，`log`（要不要日志）。

一边的阵容，和原型的 `to_side()` 同一个样子：

```json
{"cells":7,"money":6,"arms":[1,2,3],"calls_need":3,"call_ticks":0,"ctx":{"nights":2,"losses":1,"delivered":1,"spent":4},
 "items":[{"id":"gundan","tier":1,"cell":1,"tags":"","flat":0,"pct":0,"belly":100,"plank":100,"speed":0,
           "start_water":0,"nailed":false,"split":false,"inner":{"id":"danzhu","tier":0},"ctx":{},"def":null}],
 "planks":[{"id":"…","seg":2,"tier":0,"def":{…}}]}
```

`call_ticks` 0 表示用整场的。`cell` 是最里那格。`def` 不空时用它代替物品表里的定义（换过件的物品由 `src/systems/assemble.gd` 现拼一份完整定义）。除 `id` `tier` `cell` 以外都可以省。

结果：`{"winner":0|1|-1,"reason":"数满|钉子没崩完|雨停","ticks":189,"pressure":[a,b],"log":[…]}`。日志格式在 `02` 第 18 节，一字不改。

画面只读三样：两边阵容、日志、物品表。真实样本在 `tests/fixtures/battles/*.json`：`{"day","line","nails","me","foe","result","log"}`，由原型导出，和正式引擎的输出一模一样。

补充（引擎定的，已生效）：板材在日志里写 `边:板k`，k 是它在 `planks` 里排第几；「开场」带 `cells=0 seg=段` 的就是板材。阵容有错时结果多一个 `error`，不开打。`opts` 另认 `catalog`（换一张物品表）和 `end_tick`（提前收场），只给测试和模拟用。
